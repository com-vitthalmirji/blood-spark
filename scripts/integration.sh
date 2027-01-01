#!/bin/sh
# Purpose: Builds bspark, the library examples and the test helper programs, then runs the whole guide against a live local Spark Connect server on an ephemeral port.
# Needs: Blood on PATH or in $HOME/.blood/bin, JDK 21, Maven and Python 3.
# Run: sh scripts/integration.sh
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
cd "$ROOT"
PATH="$HOME/.blood/bin:$PATH"
export PATH

work=$(mktemp -d)
server=
release_client=
cleanup() {
  if [ -n "$release_client" ]; then
    kill "$release_client" 2>/dev/null || true
    wait "$release_client" || true
  fi
  if [ -n "$server" ]; then
    kill "$server" 2>/dev/null || true
    wait "$server" || true
  fi
  rm -rf "$work"
}
trap cleanup EXIT

# Build the session helper from tests/session.blood in a temporary copy so the
# checkout's apps/bspark/main.blood stays untouched.
mkdir "$work/probe"
cp -R workspace.blood package.lock apps examples spark "$work/probe/"
(
  cd "$work/probe"
  cp "$ROOT/tests/session.blood" apps/bspark/main.blood
  blood build bspark.main -o "$work/session"
  cp "$ROOT/tests/joins.blood" apps/bspark/main.blood
  blood build bspark.main -o "$work/joins"
  cp "$ROOT/tests/waiting.blood" apps/bspark/main.blood
  blood build bspark.main -o "$work/waiting"
  # Keep the analysis helper out of the shipped library and other callers.
  cp "$ROOT/tests/semantics.blood" spark/
  cp "$ROOT/tests/predicates.blood" "$ROOT/tests/aggregates.blood" "$ROOT/tests/edges.blood" apps/bspark/
  cp "$ROOT/tests/ingestion.blood" "$ROOT/tests/checked_csv.blood" apps/bspark/
  cp "$ROOT/tests/batch.blood" apps/bspark/main.blood
  blood build bspark.main -o "$work/verify-batch"
)
blood build orders.totals.main -o "$work/shop-totals"
blood build orders.main -o "$work/orders"
blood build batch.main -o "$work/batch"
blood build payout.main -o "$work/payout"
blood build bspark.main -o "$work/bspark"
blood build job_counts.main -o "$work/job_counts"
blood build word_count.main -o "$work/word_count"
blood build reading_files.main -o "$work/reading_files"
cp "$ROOT/tests/Reference.scala" "$ROOT/tests/WordCount.scala" "$ROOT/tests/ShopTotals.scala" "$ROOT/tests/wordcount.py" "$work/"
cp "$ROOT"/fixtures/* "$work/"
mvn -B -f "$ROOT/tests/pom.xml" dependency:copy-dependencies -DoutputDirectory="$work/jars" >"$work/mvn.log" || {
  tail -20 "$work/mvn.log"
  exit 1
}
mvn -B -f "$ROOT/tests/pom-client.xml" dependency:copy-dependencies -DoutputDirectory="$work/client-jars" >"$work/mvn-client.log" || {
  tail -20 "$work/mvn-client.log"
  exit 1
}
python3 -m venv "$work/venv"
"$work/venv/bin/pip" install --quiet "pyspark[connect]==4.1.3" >"$work/pip.log" 2>&1 || {
  tail -20 "$work/pip.log"
  exit 1
}
"$work/venv/bin/python" "$ROOT/tests/completion.py" "$work/bspark" "$work/batch" "$work/orders" "$work/joins"
cd "$work"
export SPARK_LOCAL_IP=127.0.0.1
java -cp 'jars/*' scala.tools.nsc.Main -usejavacp Reference.scala
java -cp 'client-jars/*' scala.tools.nsc.Main -usejavacp WordCount.scala ShopTotals.scala
set -- java --add-opens=java.base/java.nio=ALL-UNNAMED --add-opens=java.base/sun.nio.ch=ALL-UNNAMED \
  '-Dspark.master=local[2]' -Dspark.app.name=blood-spark-test -Dspark.ui.enabled=false -cp '.:jars/*'
sed 's/-300/-200/;s/1300/1200/' payout.sql >match.sql
sed 's/1300/1400/' payout.sql >gap.sql
echo 'SELECT sum(id) FROM range(10)' >total.sql
"$@" Reference changes.sql payout.sql match.sql gap.sql total.sql >scala.log 2>&1 || { tail -30 scala.log; exit 1; }
# Split payout rows across IPC streams to test cumulative limits and ordering.
"$@" -Dspark.sql.execution.arrow.maxRecordsPerBatch=1 -Dspark.connect.grpc.binding.address=127.0.0.1 -Dspark.connect.grpc.binding.port=0 \
  org.apache.spark.sql.connect.service.SparkConnectServer >server.log 2>&1 &
server=$!
for _ in $(seq 1 60); do
  port=$(sed -n 's/.*Spark Connect server started at: 127\.0\.0\.1:\([0-9][0-9]*\).*/\1/p' server.log)
  if [ -n "$port" ] && [ "$port" != 0 ]; then break; fi
  kill -0 "$server" 2>/dev/null || break
  sleep 1
done
if [ "${port:-0}" = 0 ]; then tail -20 server.log; exit 1; fi

bspark() {
  ./bspark --port "$port" "$@"
}

# Observe the session IDs on the server independently of the client.
session_ids() {
  sed -n 's/.*SessionHolder: .*sessionId: \([^ ]*\).*/\1/p' server.log | sort -u
}
fresh_sessions() {
  session_ids >after
  comm -13 "$1" after >fresh
  test "$(wc -l <fresh)" -eq "$2"
  while read -r sid; do
    test -z "$sid" && continue
    grep 'SessionHolder: Closing session' server.log | grep -Fq "$sid"
  done <fresh
  session_ids >"$1"
}
one_fresh_session() {
  fresh_sessions "$1" 1
}

session_ids >seen
bspark config spark.app.name >actual
printf 'spark.app.name\tblood-spark-test\n' >expected
cmp expected actual
one_fresh_session seen
./session "$port"
one_fresh_session seen
echo 'Config/Get over a pure Blood grpc.Channel, with a clean session release, passed'

./session "$port" sort
one_fresh_session seen
echo 'Sort keys match Spark SQL for nulls, ties and mixed directions'

./waiting "$port" limit waited
test ! -e waited-unsent
one_fresh_session seen
# Spark holds both jobs back for longer than any single wait.
./waiting "$port" read &
reading=$!
./waiting "$port" write waited
wait "$reading"
fresh_sessions seen 2
echo 'Jobs longer than one wait finish, and a limit leaves the session usable'

bspark sql 'SELECT sum(id) AS total FROM range(10)' >actual
printf '45\n' >expected
cmp expected actual
one_fresh_session seen

bspark sql "SELECT 'AB', CAST(NULL AS STRING)" >actual
printf 'AB\tNULL\n' >expected
cmp expected actual
one_fresh_session seen
for sql in "SELECT X'4142'" "SELECT X'00FF'" "SELECT CAST(NULL AS BINARY)" \
  "SELECT X'4142' WHERE false" "SELECT 1L, X'00FF'"; do
  status=0
  bspark sql "$sql" >out 2>err || status=$?
  test "$status" = 1
  test ! -s out
  grep -Fxq 'bspark: decode: unsupported BINARY column' err || { cat err; exit 1; }
  one_fresh_session seen
done

# Two different instants share a civil hour during the Los Angeles fall-back.
# The spring gap is a valid zone-free local value. No host offset applies.
temporal="SELECT DATE '1969-12-31', timestamp_micros(-1),
  TIMESTAMP_NTZ '1969-12-31 23:59:59.999999',
  TIMESTAMP_LTZ '2024-11-03 01:30:00-07:00', TIMESTAMP_LTZ '2024-11-03 01:30:00-08:00',
  TIMESTAMP_NTZ '2024-03-10 02:30:00', timestamp_micros(253402300799999999)"
printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' 1969-12-31 1969-12-31T23:59:59.999999Z \
  1969-12-31T23:59:59.999999 2024-11-03T08:30:00Z 2024-11-03T09:30:00Z \
  2024-03-10T02:30:00 9999-12-31T23:59:59.999999Z >expected
for zone in UTC America/Los_Angeles; do
  TZ="$zone" ./bspark --port "$port" sql "$temporal" >actual
  cmp expected actual
  one_fresh_session seen
done

# The server emits one row per batch. Compare the native decimal with Spark's
# own text and a fixed answer so that two missing values cannot pass.
bspark sql "SELECT amount, CAST(amount AS STRING) FROM (
  SELECT id, CAST(v AS DECIMAL(38,2)) AS amount FROM VALUES
    (1,'-123.45'), (2,'12.30'), (3,'0'), (4,NULL),
    (5,'999999999999999999999999999999999999.99'),
    (6,'-999999999999999999999999999999999999.99') AS t(id,v)
) ORDER BY id" >actual
printf '%s\n' '-123.45' '12.30' '0.00' 'NULL' \
  '999999999999999999999999999999999999.99' \
  '-999999999999999999999999999999999999.99' >digits
paste digits digits >expected
cmp expected actual
one_fresh_session seen

./payout 127.0.0.1 "$port" changes.sql >actual
cmp changes.sql.expected actual
printf 'txn_A\t1200\t1300\ntxn_B\t-200\t-300\n' >expected
cmp expected actual
one_fresh_session seen
echo "SELECT 'A' AS id, CAST(NULL AS BIGINT) AS expected, 0L AS actual" >nullable.sql
./payout 127.0.0.1 "$port" nullable.sql >actual
printf 'A\tNULL\t0\n' >expected
cmp expected actual
one_fresh_session seen
echo "SELECT 'A' AS id, 1L AS actual, 2L AS expected" >swapped.sql
status=0
./payout 127.0.0.1 "$port" swapped.sql >out 2>err || status=$?
test "$status" = 1
test ! -s out
grep -q 'expected id STRING' err
one_fresh_session seen
echo 'Typed payout rows from Arrow match Scala and reject swapped columns'

bspark relation frame.sql >actual
sort actual >sorted
printf 'txn_A\t1200\t1300\t1200.0\tfalse\ntxn_B\t-200\t-300\t-200.0\ttrue\n' | sort >expected
cmp expected sorted
one_fresh_session seen
echo 'ExecutePlan, Arrow decode and a real Project/Filter/Limit relation tree, no Rust, passed'

# Compare the structured predicate with the original SQL, including unknown results.
cat >pairs.sql <<'SQL'
SELECT * FROM VALUES
  ('equal', 5, 5, 1, 1),
  ('missing', 5, NULL, 1, 1),
  ('both_null', NULL, NULL, 1, 1),
  ('extra', 5, 5, 1, 2),
  ('unknown', 5, 5, NULL, 1),
  ('different', 5, 6, NULL, 1)
AS pairs(id, expected, actual, approvals, items)
SQL
bspark relation pairs.sql >actual
one_fresh_session seen
bspark sql "SELECT id, expected, actual, CAST(expected AS DOUBLE), actual < 0
  FROM ($(cat pairs.sql)) WHERE approvals <> 1 OR items <> 1 OR NOT (expected <=> actual)" >expected
one_fresh_session seen
sort actual >sorted
sort expected >reference
cmp reference sorted
cut -f1 sorted >ids
printf 'different\nextra\nmissing\n' >expected_ids
cmp expected_ids ids
echo 'Structured predicates match SQL for nulls and compound conditions'

wordcount_expected() {
  printf 'the\t4\ndog\t2\nfox\t2\nlazy\t2\nbrown\t1\njumps\t1\nover\t1\nquick\t1\n'
}

bspark sql "$(cat wordcount.sql)" >actual
wordcount_expected >expected
cmp expected actual
one_fresh_session seen
echo 'Word count by GROUP BY over a literal VALUES source, no RDD required, passed'

bspark sql --limit 5 "$(cat wordcount.sql)" >actual
printf 'the\t4\ndog\t2\nfox\t2\nlazy\t2\nbrown\t1\n' >expected
cmp expected actual
one_fresh_session seen
echo 'A typed limit composed on top of a SQL-sourced GROUP BY relation, passed'

bspark groupby --by word --agg 'count(*) AS n' "$(cat wordcount_base.sql)" >actual
sort actual >sorted
wordcount_expected | sort >expected
cmp expected sorted
one_fresh_session seen
echo 'Word count by the typed group_by/agg DataFrame API, no SQL GROUP BY in the text, passed'

./job_counts failed "$ROOT/fixtures/jobs.csv" "$port" >actual
printf 'alpha: 2\nbeta: 1\n' >expected
cmp expected actual
./job_counts ok "$ROOT/fixtures/jobs.csv" "$port" >actual
printf 'gamma: 2\nbeta: 1\n' >expected
cmp expected actual
./job_counts paused jobs.csv "$port" >actual
test ! -s actual
cp jobs.csv nullable-jobs.csv
echo ',failed' >>nullable-jobs.csv
./job_counts failed nullable-jobs.csv "$port" >actual
printf 'alpha: 2\n(missing): 1\n' >expected
cmp expected actual
status=0
./job_counts failed missing-jobs.csv "$port" >out 2>err || status=$?
test "$status" = 1
test ! -s out
grep -q 'PATH_NOT_FOUND' err
fresh_sessions seen 5
echo 'Job counts match the guide for both statuses, ties, no matches and missing input'

./word_count 127.0.0.1 "$port" >actual
wordcount_expected >expected
cmp expected actual
one_fresh_session seen
echo 'Word count from a standalone program against the spark library - col/explode/split/order_by, no bspark, no SQL text at all, passed'

"$work/venv/bin/python3" -c "
from pyspark.sql import SparkSession
spark = SparkSession.builder.remote('sc://127.0.0.1:$port').getOrCreate()
spark.createDataFrame([('alice', 30), ('bob', 40)], ['name', 'age']).write.mode('overwrite').parquet('people.parquet')
"
session_ids >seen
./reading_files 127.0.0.1 "$port" people.csv lines.txt people.parquet >actual
{
  printf 'alice\t30\nbob\t40\n'
  wordcount_expected
  printf 'alice\t30\nbob\t40\nalice\t30\nbob\t40\n'
} >expected
cmp expected actual
fresh_sessions seen 4
echo 'read_csv, read_text, values_csv and read_parquet over a real local CSV file, no SQL text, passed'

"$work/venv/bin/python3" wordcount.py "sc://127.0.0.1:$port" >actual
wordcount_expected >expected
cmp expected actual
echo 'The same word count from the PySpark Spark Connect client passed'

java --add-opens=java.base/java.nio=ALL-UNNAMED --add-opens=java.base/sun.nio.ch=ALL-UNNAMED \
  -cp '.:client-jars/*' WordCount "sc://127.0.0.1:$port" >actual
wordcount_expected >expected
cmp expected actual
echo 'The same word count from the Scala Spark Connect client passed'

# Order 7 belongs to another customer. A and B tie after filtering.
sales="SELECT * FROM VALUES
  (7L,8L,'A',99L),(8L,7L,'B',2L),(9L,7L,'A',5L),(10L,7L,'B',3L),
  (11L,7L,'C',8L),(12L,7L,'A',-1L),(13L,7L,'D',NULL),(14L,7L,'E',0L)
  AS t(order_id,customer_id,shop,qty)"
printf 'C\t8\nA\t5\nB\t5\n' >expected
bspark sql "SELECT shop, sum(qty) AS units FROM ($sales) WHERE customer_id = 7 AND qty > 0
  GROUP BY shop ORDER BY units DESC, shop ASC" >actual
cmp expected actual
java --add-opens=java.base/java.nio=ALL-UNNAMED --add-opens=java.base/sun.nio.ch=ALL-UNNAMED \
  -cp '.:client-jars/*' ShopTotals "sc://127.0.0.1:$port" "$sales" >actual
cmp expected actual
./shop-totals "$port" >actual
cmp expected actual
echo 'Customer totals match Spark SQL and Scala with overlapping IDs, nulls and ties'

./orders "$port" >actual
printf 'Order 2: 200 cents\nOrder 3: 300 cents\n' >expected
cmp expected actual
printf 'customer,amount,"bank,code"\n99,7,007\n' >ordered.csv
printf 'amount,customer,"bank,code"\n7,99,007\n' >swapped.csv
printf 'customer,amount\n99,7\n' >short.csv
printf 'CUSTOMER,amount,"bank,code"\n42,,003\n' >case.csv
printf 'customer,amount,"bank,code"\n99,bad,007\n' >malformed.csv
mkdir -p incomplete/customer=81 complete/customer=81
cp ordered.csv complete/customer=81/rows.csv
printf 'amount,"bank,code"\n7,007\n' >incomplete/customer=81/rows.csv
python3 - <<'CSV'
from pathlib import Path
Path("wide.csv").write_bytes(b"code\n" + b"x" * 1048570 + b"\n")
Path("pairs.csv").write_bytes(b"a,b\n" + b'"a,""b""",007\n' * 65536)
Path("extra.csv").write_bytes(b"x\n" + b"z\n" * 131073)
CSV
./verify-batch "$port"
"$work/venv/bin/python" "$ROOT/tests/batch.py" "$port" "$work/batch" "$work/joins"
echo 'Verified typed queries and all 150 saved totals'

# The preceding checks used several sessions, so resync before the Blood-only checks
# that follow assume exactly one new session per call.
session_ids >seen

scalar() {
  bspark scalar "$(cat "$1.sql")"
}
check() {
  scalar "$1" >actual
  grep -Fx "$2" actual
  one_fresh_session seen
}
check total 45
check payout 2
check match 0
# Spark must agree that each of these is a query.
for sql in 'WITH a(id) AS (SELECT 7L), b AS (TABLE a) SELECT id FROM b' 'VALUES (7L)' '(SELECT 7L)' \
  '-- note
/* outer /* inner */ */ SELECT 7L' "WITH a AS (SELECT ') INSERT' AS x, 7L AS id) (SELECT id FROM a)"; do
  bspark scalar -- "$sql" >out
  test "$(cat out)" = 7
  one_fresh_session seen
done
check gap 3
echo 'SELECT CAST(NULL AS BIGINT)' >null.sql
check null NULL
echo 'Typed scalar reads, nulls and payout reconciliation over the real relation tree passed'

refuse() {
  status=0
  bspark scalar "$1" >out 2>err || status=$?
  test "$status" = 1
  test ! -s out
  grep -q "$2" err || { cat err; exit 1; }
  one_fresh_session seen
}
# An invalid port would mask this local error if we opened the channel first.
status=0
./bspark --port 0 scalar 'DROP TABLE example' >out 2>err || status=$?
test "$status" = 1
test ! -s out
grep -q '^bspark: input: expected a query .* found DROP$' err || { cat err; exit 1; }
status=0
./bspark --port 0 scalar 'WITH a AS (SELECT 1L) INSERT INTO t SELECT * FROM a' >out 2>err || status=$?
test "$status" = 1
test ! -s out
grep -q '^bspark: input: expected a query .* found INSERT after WITH$' err || { cat err; exit 1; }
refuse 'SELECT 1 WHERE false' '^bspark: decode: expected exactly one row and one column'
refuse 'SELECT * FROM range(2)' '^bspark: decode: expected exactly one row and one column'
refuse 'SELECT 1,2' '^bspark: decode: expected exactly one row and one column'
refuse "SELECT 'x'" 'expected an integer'
refuse 'SELECT no_such_field' 'UNRESOLVED_COLUMN'
refuse 'SELECT 1; SELECT 2' 'PARSE_SYNTAX_ERROR'
echo 'Refusals for malformed, non-scalar and non-SELECT queries passed'

status=0
bspark sql 'SELECT id FROM range(150)' >out 2>err || status=$?
test "$status" = 1
test ! -s out
grep -q '^bspark: limit: more than 100 rows' err
one_fresh_session seen
echo 'Row bound enforced on an oversized result passed'
for sql in "SELECT repeat('x', 1048577)" "SELECT repeat('x', 600000) FROM range(2)"; do
  status=0
  bspark sql "$sql" >out 2>err || status=$?
  test "$status" = 1
  test ! -s out
  grep -q '^bspark: limit: more than 1 MiB' err || { cat err; exit 1; }
  one_fresh_session seen
done
echo 'Arrow IPC byte bound enforced within and across batches'

bspark dependent "$(cat total.sql)" >actual
printf '46\n' >expected
cmp expected actual
one_fresh_session seen
echo 'A dependent query stayed in one session with no subprocess passed'

# The first read succeeds, but adding one to Long.MaxValue fails in Spark.
# No intermediate value may escape, and the next call needs a fresh session.
status=0
bspark dependent 'SELECT 9223372036854775807L' >out 2>err || status=$?
test "$status" = 1
test ! -s out
grep -q 'ARITHMETIC_OVERFLOW' err || { cat err; exit 1; }
one_fresh_session seen
bspark dependent 'SELECT 0L' >actual
printf '1\n' >expected
cmp expected actual
one_fresh_session seen
echo 'A failed second read released its session and left the next call independent'

# Keep a successful read open until ReleaseSession can no longer reach Spark.
./session "$port" interrupt &
release_client=$!
for _ in $(seq 1 30); do
  if test -f ready; then break; fi
  kill -0 "$release_client" || exit 1
  sleep 1
done
test -f ready

# Interrupt a real job after the server starts a new task.
before=$(grep -c 'TaskSetManager: Starting task' server.log)
bspark sql 'SELECT CAST(sum(sin(id)) AS BIGINT) FROM range(10000000000)' >out 2>err &
client=$!
for _ in $(seq 1 15); do
  if [ "$(grep -c 'TaskSetManager: Starting task' server.log)" -gt "$before" ]; then break; fi
  sleep 1
done
test "$(grep -c 'TaskSetManager: Starting task' server.log)" -gt "$before"
kill -KILL "$server"
wait "$server" 2>/dev/null || true
server=
printf stopped >stopped
wait "$release_client"
release_client=
status=0
wait "$client" || status=$?
test "$status" = 1
test ! -s out
grep -q '^bspark: query: ' err
echo 'Interrupted query over a lost connection passed'
