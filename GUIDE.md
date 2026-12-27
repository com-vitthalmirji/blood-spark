# Check a payout with Spark from Blood

The deposit is 1000 cents. The approved entries are 1200 and -200.
The received entries are 1300 and -300. Both sets add up to the deposit.
[The query](fixtures/payout.sql) counts each transaction ID whose amount
or multiplicity differs, then adds one if the deposit differs. It returns 2.
The fixture covers one payout with non-null integer amounts in one currency.

Everything here is pure Blood: `pkg/grpc` for HTTP/2 and gRPC, `pkg/proto`
and `apps/bproto` for Protobuf code generation against Spark Connect's real
schema, and `pkg/arrow` for decoding Arrow IPC batches. There is no
subprocess, no Rust client and no text-based wire format of our own. The
[native](native/) package opens a `grpc.Channel` straight to a Spark Connect
server and speaks the real protocol end to end.

## Run the experiment

From the repository root on a Unix host, put Blood 0.0.25, JDK 21 and Maven
on PATH. The first run downloads build dependencies.

```sh
sh tests/run.sh
```

This lints and tests the [native](native/) package on both engines, builds
it, and checks a local Spark Connect server on an ephemeral loopback port.
No existing cluster is required. The test stops its own server during the
final query to simulate a lost connection.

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
numbers check the business examples.

## Read one scalar

`native.scalar(sql, client)?` runs one trusted SELECT expected to return
exactly one row and one integer or null column.

```blood
let client = native.connect(host, port)?
let total = native.scalar("SELECT sum(id) FROM range(10)", mut client)?
client.close()?
```

This returns `Some(45)`. SQL null becomes `None`. `scalar` rejects anything
that does not start with SELECT, and anything that is not exactly one row
and one integer column, before it ever reaches Spark or after, depending on
which check applies. A process launch is never involved; `connect` opens one
gRPC channel and the rest is RPCs over it.

```sh
blood build native.main -o /tmp/native
/tmp/native 127.0.0.1 15002 --scalar "SELECT sum(id) FROM range(10)"
```

## Reuse one session for a dependent query

Every `native.Client` holds one `grpc.Channel` and one session id. Reusing
the same `Client` across calls keeps one Spark session open, with no
subprocess and no special session type: it falls out of just not closing the
channel between calls.

```blood
let client = native.connect(host, port)?
let first = native.scalar("SELECT sum(id) FROM range(10)", mut client)?
let next = match first {
    .Some(n) => native.scalar("SELECT CAST($n AS BIGINT) + 1", mut client)?,
    .None => .None,
}
client.close()?
```

Reading 45 then asking for 45 + 1 returns 46 from the same session. `close`
releases the session server-side with `ReleaseSession`, then closes the
channel; a release failure is reported, but the channel still closes either
way, so the connection never leaks even when release fails.

```sh
/tmp/native 127.0.0.1 15002 --dependent "SELECT sum(id) FROM range(10)"
```

## Build a real query plan

`native.query(sql)?` wraps one trusted SELECT in a real `spark.connect.Relation`,
the same recursive, boxed structure Spark's own planner works with. Nothing
runs on Spark until `collect`. Compose it with `select` and `filter`, in any
order, then `limit`, before collecting:

```blood
let client = native.connect(host, port)?
let rows = native.query(base)?
    .filter("approvals <> 1 OR items <> 1 OR NOT (expected <=> actual)")
    .select(["id", "expected", "actual"])
    .limit(100u32)
    .collect(mut client)?
client.close()?
for row in rows {
    match row[0] { .Str(id) => ..., _ => ... }
}
```

`select` and `filter` build real `Project` and `Filter` relations around the
input (each wraps it in a `std.Box<Relation>`, since a relation can nest
another relation arbitrarily deep), and `limit` builds a real `Limit`
relation; none of the three can fail, since they only assemble data.
`collect` sends the whole tree in one `ExecutePlanRequest`, a server-streaming
RPC, reads responses until `ResultComplete`, and decodes each returned Arrow
IPC batch with `arrow.read_stream`, returning `Vec<Vec<native.Cell>>` in
column order. `select` replaces the column list each time it is called,
matching `selectExpr` semantics; there is no column-add form yet. There is no
`order_by`; sort in the query that supplies the base, or treat row order as
unspecified.

The [payout discrepancy demo](native/main.blood) rebuilds the same business
query as the scalar check above, adding a derived double and boolean column
to show every supported type end to end.

```sh
/tmp/native 127.0.0.1 15002 --relation fixtures/frame.sql
```

The two lines show txn_A moving from 1200 to 1300 cents and txn_B from -200
to -300. Cell decoding handles `Int64`, `Int32`, `Int16`, `Int8`, `Float64`,
`Float32`, `Boolean` and `Utf8` columns; any other Arrow type fails closed
with an unsupported-column error rather than guessing at a representation.
`collect` always bounds the result at 100 rows regardless of `limit`, and
fails the whole call rather than return a partial grid.

## Read configuration

`spark.app.name` and other session configuration are available through the
`Config` RPC directly, independent of the relation tree above.

```sh
/tmp/native 127.0.0.1 15002 spark.app.name
```

## Errors

Every failure surfaces as `native.Failure.Query(message)`. A query rejected
before it reaches Spark (not a SELECT) and a query Spark itself rejects both
end up here; the message in the second case is Spark's own analysis or parse
error, not a generic wrapper, since it propagates straight through the gRPC
status. An interrupted connection (the server disappearing mid-query) fails
the same way rather than hanging; `tests/run.sh` verifies this by killing the
test server mid-query and checking the client fails within the test's own
timeout, not by any cooperation from the client.

## Scope and compatibility

Use trusted queries only; enforce permissions at the server. This example
uses local plaintext communication without authentication. `grpc.ChannelConfig`
supports `use_ssl` and a bearer token for a remote cluster, both unexercised
here.

This ran against [Spark Connect 4.1.3](https://spark.apache.org/docs/4.1.3/spark-connect-overview.html),
whose server runs on grpc-java over Netty, a different HTTP/2 and gRPC stack
than Blood's own. Other version combinations and broader protocol
compatibility are unverified beyond what `tests/run.sh` exercises. Blood's
own HTTP/2, gRPC and Protobuf stack genuinely interoperates with that server;
it is not assumed, it is checked on every run.

The schema in `native/schema/` already covers joins, aggregates, window
functions, reads, writes, catalog operations and streaming control, carried
over from Spark Connect's real `.proto` files. Only `Config` and a small
`select`/`filter`/`limit` slice of `relations.proto` are wired up today; the
rest is schema, not yet a capability. See `native/schema/google/protobuf/`
for the two hand-written stand-ins for well-known types `bproto` does not
bundle; both match the real wire layout field for field, and nothing here
packs or unpacks an `Any` yet.
