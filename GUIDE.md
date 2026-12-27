# Check a payout with Spark from Blood

The deposit is 1000 cents. The approved entries are 1200 and -200.
The received entries are 1300 and -300. Both sets add up to the deposit.
[The query](examples/payout.sql) counts each transaction ID whose amount
or multiplicity differs, then adds one if the deposit differs. It returns 2.
The fixture covers one payout with non-null integer amounts in one currency.

## Run the experiment

From the repository root on a Unix host, put Blood 0.0.25, Rust with Cargo,
protoc, JDK 21 and Maven on PATH. The first run downloads build dependencies.
The tested Rust version was 1.98.1.

```sh
sh tests/run.sh
```

This builds the [example](examples/main.blood), runs the Blood tests on
native and VM engines, and checks a local Spark Connect server on an
ephemeral loopback port. No existing cluster is required. The test stops
its own server during the final query to simulate a lost connection.
Allow 30 seconds for the client to give up after that interruption.

| Query | Expected result |
| --- | --- |
| Sum 0 through 9 | 45 |
| Two changed amounts with the same total | 2 |
| Reordered matching entries | 0 |
| Two changes and a deposit gap | 3 |
| SQL null | NULL |

[Scala](tests/Reference.scala) executes the first four queries independently
using Spark SQL in local mode. The test compares each result with Blood and
with the expected number. Both paths use the same SQL. The literal expected
numbers check the business examples. The suite also rejects missing fields,
wrong result shapes, text results and non-SELECT statements.

## Share a session across related checks

Pass multiple SQL files to the example in the order you want them executed.
With two copies of the sample query you should see 2 on each of two lines.
From Blood, pass the queries together.

```blood
let checks: Vec<str> = Vec.new()
checks.push("SELECT sum(id) FROM range(10)")
checks.push("SELECT CAST(NULL AS BIGINT)")
let answers = spark.scalars(client, checks)?
```

This returns 45 followed by a missing value. An empty list returns immediately.
For a nonempty list, one bridge process owns one session. It checks all statement
prefixes before connecting, runs the queries sequentially and stops at the first
error. Query numbers start at 1. Blood checks the number and format of replies
before returning any values. The test compares session IDs and close events in
the Spark 4.1.3 server log on both success and failure.

The 30-second budget covers the whole group, including session release. All SQL
must fit in the operating system argument limit. Use small groups of trusted
queries. A second call opens an independent session. This avoids background
workers and idle sessions between calls, but cannot preserve interactive state.
A shared session gives no snapshot guarantee. Data can change between queries.
Discarding results cannot undo server work.

## Chain a query that depends on a previous answer

`spark.open(client)?` starts one bridge process that keeps a single Spark
session open across calls. Pass each one-line SELECT to
`session.scalar(mut session, sql)?` and close the session when done.

```blood
let session = spark.open(client)?
let first = session.scalar("SELECT sum(id) FROM range(10)")?
let next = match first {
    .Some(n) => session.scalar("SELECT CAST($n AS BIGINT) + 1")?,
    .None => .None,
}
session.close()?
```

Reading 45 then asking for 45 + 1 returns 46 from the same session, without
a second process. A session read waits up to 30 seconds per call. A reply
over 21 bytes or a query containing a newline fails without a retry.

Once a round trip fails, the session is poisoned: later `scalar` calls fail
immediately without touching the pipe, and `close` aborts the worker instead
of attempting a clean release. This avoids ever pairing a late reply with a
new request. The [dependent example](examples/main.blood) always closes the
session, even when the first query failed, so the worker process never leaks.

## Use your own local server

With a trusted Spark Connect server already listening on 127.0.0.1:15002
and Cargo's default target directory, run the following.

```sh
cargo build --locked --manifest-path bridge/Cargo.toml
blood build example.main -o ./bridge/target/scalar
./bridge/target/scalar "$PWD/bridge/target/debug/blood-spark-bridge" 15002 examples/payout.sql
```

In a Blood function with the Process capability that propagates
`spark.Failure`, the same interface accepts a query directly.

```blood
let client = spark.Local { bridge, port: 15002u16 }
let result = spark.scalar(client, "SELECT sum(id) FROM range(10)")?
```

See the [example dependency grant](examples/package.blood). The library is
a local workspace package. Each nonempty call starts a Rust process and opens a new
Spark session. The [bridge](bridge/src/main.rs) asks Spark for at most two
rows to detect excess rows. For a scalar, only one row with one integer or null is valid.
The row limit does not bound cell size, server work or memory use.

- A signed integer becomes `Some(i64)`. SQL null becomes `None`.
- An unsuccessful bridge exit, including a failed session close, yields
  `Failure.Query`. A process launch error or malformed reply has its own
  failure. The example prints errors to stderr and exits nonzero.
- The bridge waits up to 30 seconds for its worker. A timeout does not
  prove Spark cancelled the operation. No result is safe to infer.

## Scope and compatibility

Use trusted queries and a trusted bridge executable only. The query goes
through a process argument and may appear in process listings or logs.
Keep secrets out of it. The bridge requires SELECT as the first word and
rejects semicolons. This is a mistake check. Enforce permissions at the
server. This example uses local plaintext communication without authentication.

The [Apache Rust client](https://github.com/apache/spark-connect-rust)
4.3.0 handles the Spark protocol and Arrow decoding. These cases ran against
[Spark Connect 4.1.3](https://spark.apache.org/docs/4.1.3/spark-connect-overview.html).
Other version combinations and broader protocol compatibility are unverified.
The harness opens java.nio for Arrow on JDK 21 and includes Spark MLlib
because this server loaded its Connect helper during session cleanup.

The experiment covers scalar reads, bounded comparisons and a small composable
read over an arbitrary typed grid (below). It does not run Blood computations
on executors or establish a performance advantage.

## Find the changed transactions

For one small comparison, use `spark.changes(client, sql)?` with the
[detail query](examples/changes.sql). It returns a vector of `spark.Change`
values. Each has a string id and optional signed 64-bit expected and actual
amounts. The query owns the matching rules and the order. The reader
preserves the rows it receives. Use ORDER BY for deterministic results.

```sh
./bridge/target/scalar "$PWD/bridge/target/debug/blood-spark-bridge" 15002 --changes examples/changes.sql
```

The two lines show txn_A moving from 1200 to 1300 cents and txn_B from
-200 to -300. A missing side has a null amount. The fixture assumes non-null
input cents. The query flags repeated IDs but shows their aggregate amounts.
The separate deposit check remains in the scalar example.

The input schema must be id STRING, expected BIGINT, actual BIGINT in that
order, even for an empty result. The bridge checks the Spark schema, then
asks Spark to replace IDs over 128 UTF-8 bytes with null and return at most
101 rows. The bridge rejects a 101st row, null or empty IDs, tabs, CR,
LF and NUL. The complete reply including the count, separators and signed
numbers must fit in 16384 bytes. Any failure discards the result.

The Rust client collects Arrow batches after the projection and limit.
The bridge decodes their columns and sends typed values as delimited text
to Blood. These limits bound accepted data. They do not cap total Arrow
allocation, network traffic, error messages, Spark computation or process
memory. Schema analysis and execution are separate calls. Use stable inputs.

## Compose a bounded read over any typed grid

`spark.frame(base)?` starts a lazy, bounded plan from one trusted SELECT.
Nothing runs on Spark until `collect`. Compose it with `select`, `filter`
and `limit`, in any order, before collecting:

```blood
let rows = spark.frame(base)?
    .filter("approvals <> 1 OR items <> 1 OR NOT (expected <=> actual)")?
    .select(["id", "expected", "actual"])?
    .limit(100u32)
    .collect(client)?
for row in rows {
    match row[0] { .Str(id) => ..., _ => ... }
}
```

Unlike `scalar` and `changes`, which each assume one fixed schema, `collect`
accepts any schema of 1 to 64 columns typed `LONG`, `DOUBLE`, `STRING` or
`BOOLEAN`, and returns `Vec<Vec<spark.Cell>>` in column order. `select`
replaces the column list each time it is called, matching `selectExpr`
semantics; there is no column-add form yet. `filter` takes one boolean SQL
expression. `limit` is a soft cap: `collect` always bounds the result at 100
rows and 16384 bytes regardless, the same budget `changes` uses, and fails
the whole call rather than return a partial grid. There is no `order_by`;
sort in the query that supplies `base`, or treat row order as unspecified.

The [frame example](examples/main.blood) rebuilds the same payout
discrepancy as `changes`, adding a derived double and boolean column to
show every supported type end to end.

```sh
./bridge/target/scalar "$PWD/bridge/target/debug/blood-spark-bridge" 15002 --frame examples/frame.sql
```

`base` is still one trusted line, checked the same way as any scalar query.
The wire format is a header (`ncols`, a tab-separated type-code line, then
`nrows`) followed by one tab-separated line per row. A lone NUL byte in a
field means null; every other field is a literal for its column's type.
String cells may not contain a tab, newline, carriage return or NUL.

## A second path with no Rust at all

Everything above goes through the Rust bridge. The [native](native/) package is a
separate, additive proof that Blood does not need it: `pkg/grpc`, `pkg/proto` and
`apps/bproto` code generation are enough to talk to a real Spark Connect server
directly, with no subprocess and no non-Blood client library.

```sh
blood build native.main -o /tmp/native
/tmp/native 127.0.0.1 15002 spark.app.name
```

This opens a `grpc.Channel` straight to the Spark Connect server and calls its
`Config` RPC with a `Get` for the config key given on the command line, printing
`key<TAB>value` or `key<TAB>NULL`. `native/schema/` holds Spark Connect's real
proto schema (`base`, `relations`, `expressions`, `commands`, `catalog`, `types`,
`common`, plus the `ml`, `ml_common` and `pipelines` files Spark's own schema
pulls in transitively), copied from the Apache Spark Connect protobuf
definitions, unchanged except for two hand-written stand-ins for the well-known
types `bproto` does not bundle: `google/protobuf/any.proto` and
`timestamp.proto`. Both match the real wire layout field for field; nothing
here packs or unpacks an `Any` yet. `native/src/generated/` holds the
`bproto`-generated `.pb.blood` and `.grpc.blood` sidecars; regenerate them with

```sh
bproto generate --grpc --proto-path native/schema --out native/src/generated \
  google/protobuf/any.proto google/protobuf/timestamp.proto \
  spark/connect/base.proto spark/connect/relations.proto spark/connect/expressions.proto \
  spark/connect/commands.proto spark/connect/common.proto spark/connect/types.proto \
  spark/connect/catalog.proto spark/connect/ml.proto spark/connect/ml_common.proto \
  spark/connect/pipelines.proto
```

after editing the schema.

This does not replace `spark/` or `bridge/` yet. It answers one question first:
whether Blood's pure-Blood HTTP/2, gRPC and Protobuf stack actually interoperates
with Spark Connect's real server, which runs on grpc-java over Netty, not just
with itself. It does, for `Config`, and `tests/run.sh` asserts this on every run,
independently of the Rust-bridge checks.

## Build a real query plan in pure Blood

`native/relation.blood` builds an actual `spark.connect.Relation` tree, the same
kind of recursive, boxed structure Spark's own planner works with, and runs it
through `ExecutePlan`, a server-streaming RPC, decoding every returned Arrow IPC
batch with `pkg/arrow`. No subprocess, no Rust client, no text-based wire format
of our own:

```blood
let client = native.connect(host, port)?
let rows = native.query("SELECT id, id * 10 AS v FROM range(5)")?
    .select(["id", "v"])?
    .filter("id % 2 = 0")?
    .limit(2u32)
    .collect(mut client)?
client.close()
```

`query` wraps one trusted SQL statement in a `Sql` relation, exactly like
`spark.frame` did against the Rust bridge. `select` and `filter` build real
`Project` and `Filter` relations around it (each wraps its input in a
`std.Box<Relation>`, since a relation can nest another relation arbitrarily
deep), and `limit` builds a real `Limit` relation. `collect` sends the whole
tree in one `ExecutePlanRequest`, reads responses until `ResultComplete`, and
decodes each `ArrowBatch`'s bytes with `arrow.read_stream`, returning
`Vec<Vec<native.Cell>>` the same shape `spark.Frame.collect` returned.

A `native.Client` holds one `grpc.Channel` and one session id; reusing the same
`Client` across calls keeps one Spark session with no subprocess at all, which
is also what gives this path an equivalent to the Rust bridge's persistent
`Session` for free. `tests/run.sh` runs `--sql` (a plain query) and
`--relation` (the same payout-discrepancy demo `spark.Frame` used, rebuilt on
the real relation tree) against the live Spark Connect server, independently
of the Rust-bridge checks.

Bounds are intentionally the same as before: at most 100 rows, and the whole
call fails rather than returning a partial grid. Cell decoding currently
handles `Int64`, `Float64`, `Boolean` and `Utf8` columns; any other Arrow type
fails closed with an unsupported-column error rather than guessing at a
representation.
