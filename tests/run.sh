#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
server=
cleanup() {
  if [ -n "$server" ]; then
    kill "$server" 2>/dev/null || true
    wait "$server" || true
  fi
  rm -rf "$work"
}
trap cleanup EXIT
blood lint spark example
for engine in native vm; do
  BLOOD_NO_VERDICT_CACHE=1 blood test spark --engine "$engine"
done
blood build example.main -o "$work/scalar"
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$PWD/bridge/target}"
cargo build --locked --manifest-path bridge/Cargo.toml
cp "$CARGO_TARGET_DIR/debug/blood-spark-bridge" "$work/bridge"
cp tests/Reference.scala examples/payout.sql "$work/"
mvn -B -f tests/pom.xml dependency:copy-dependencies -DoutputDirectory="$work/jars" >"$work/mvn.log" || {
  tail -20 "$work/mvn.log"
  exit 1
}
cd "$work"
export SPARK_LOCAL_IP=127.0.0.1
java -cp 'jars/*' scala.tools.nsc.Main -usejavacp Reference.scala
set -- java --add-opens=java.base/java.nio=ALL-UNNAMED --add-opens=java.base/sun.nio.ch=ALL-UNNAMED \
  '-Dspark.master=local[2]' -Dspark.app.name=blood-spark-test -Dspark.ui.enabled=false -cp '.:jars/*'
sed 's/-300/-200/;s/1300/1200/' payout.sql >match.sql
sed 's/1300/1400/' payout.sql >gap.sql
echo 'SELECT sum(id) FROM range(10)' >total.sql
"$@" Reference payout.sql match.sql gap.sql total.sql >scala.log 2>&1 || { tail -30 scala.log; exit 1; }
"$@" -Dspark.connect.grpc.binding.address=127.0.0.1 -Dspark.connect.grpc.binding.port=0 \
  org.apache.spark.sql.connect.service.SparkConnectServer >server.log 2>&1 &
server=$!
for _ in $(seq 1 60); do
  port=$(sed -n 's/.*Spark Connect server started at: 127\.0\.0\.1:\([0-9][0-9]*\).*/\1/p' server.log)
  if [ -n "$port" ] && [ "$port" != 0 ]; then break; fi
  kill -0 "$server" 2>/dev/null || break
  sleep 1
done
if [ "${port:-0}" = 0 ]; then tail -20 server.log; exit 1; fi

check() {
  ./scalar "$work/bridge" "$port" "$1.sql" >actual
  cmp "$1.sql.expected" actual
  grep -Fx "$2" actual
}
check total 45
check payout 2
check match 0
check gap 3
echo 'SELECT CAST(NULL AS BIGINT)' >null.sql
echo NULL >null.sql.expected
check null NULL
for sql in 'SELECT 1 WHERE false' 'SELECT * FROM range(2)' 'SELECT 1,2' "SELECT 'x'" \
           'SELECT no_such_field' 'DROP TABLE example' 'SELECT 1; SELECT 2'; do
  echo "$sql" >bad.sql
  status=0
  ./scalar "$work/bridge" "$port" bad.sql >out 2>err || status=$?
  test "$status" = 1
  test ! -s out
  grep -q 'query failed' err
done

# Observe the session IDs on the server independently of the client.
session_ids() {
  sed -n 's/.*SessionHolder: .*sessionId: \([^ ]*\).*/\1/p' server.log | sort -u
}
session_ids >prior
./scalar "$work/bridge" "$port" total.sql null.sql payout.sql match.sql >actual
cat total.sql.expected null.sql.expected payout.sql.expected match.sql.expected >expected
cmp expected actual
session_ids >after
comm -13 prior after >fresh
test "$(wc -l <fresh)" -eq 1
grep 'SessionHolder: Closing session' server.log | grep -Fq "$(cat fresh)"

echo 'SELECT missing_column' >broken.sql
status=0
./scalar "$work/bridge" "$port" total.sql broken.sql match.sql >out 2>err || status=$?
test "$status" = 1
test ! -s out
grep -q 'query 2:' err
session_ids >failed
comm -13 after failed >fresh
test "$(wc -l <fresh)" -eq 1
grep 'SessionHolder: Closing session' server.log | grep -Fq "$(cat fresh)"
echo 'Shared session, independent calls and cleanup after failure passed'

# Interrupt a real job after the server starts a new task.
before=$(grep -c 'TaskSetManager: Starting task' server.log)
echo 'SELECT CAST(sum(sin(id)) AS BIGINT) FROM range(10000000000)' >long.sql
./scalar "$work/bridge" "$port" long.sql >out 2>err &
client=$!
for _ in $(seq 1 15); do
  if [ "$(grep -c 'TaskSetManager: Starting task' server.log)" -gt "$before" ]; then break; fi
  sleep 1
done
test "$(grep -c 'TaskSetManager: Starting task' server.log)" -gt "$before"
kill -KILL "$server"
wait "$server" 2>/dev/null || true
server=
status=0
wait "$client" || status=$?
test "$status" = 1
test ! -s out
grep -q 'query failed' err
echo 'Spark results, refusals and interrupted query passed'
