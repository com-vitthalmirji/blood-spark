---
title: Roadmap
description: What blood-spark does today, what is tracked as open work, what is schema without behavior yet, and the dependency order of what comes next.
---

# Roadmap

There's no release line or version scheme yet - everything here lives on `main`, and
[nothing is promised to keep compiling](/) before that changes. This page is a snapshot:
what the client does today, what's tracked as open work, and the gap between the Spark
Connect schema this repository carries and what it actually runs.

## What's here today

A session (`connect` / `close`), a scalar read, and a real query plan: `query` / `select` /
`filter` / `limit` building a `spark.connect.Relation` tree, run through `ExecutePlan` and
decoded from Arrow. Each piece has its own guide page - [Getting started](/guide/getting-started),
[Running queries](/guide/queries), [Sessions](/guide/sessions) - and [issue
history](https://github.com/com-vitthalmirji/blood-spark/issues?q=is%3Aissue) going back to
the first proof that a pure Blood client could reach Spark Connect at all.

## Open

- [#20](https://github.com/com-vitthalmirji/blood-spark/issues/20) - `native/src/generated/`
  was produced from an ad hoc Blood checkout rather than a pinned, documented commit; two
  people regenerating it a month apart can get different code with no way to notice. Pinning
  and verifying that commit is open work.
- [#7](https://github.com/com-vitthalmirji/blood-spark/issues/7) - open, and reads like it's
  asking for what [#8](https://github.com/com-vitthalmirji/blood-spark/issues/8) already
  shipped (session reuse across a dependent scalar read, covered in
  [Sessions](/guide/sessions)). Worth closing or re-scoping rather than acting on as-is.

## Schema without behavior

`native/schema/` carries Spark Connect's real `.proto` files - joins, aggregates, window
functions, reads, writes, catalog operations, streaming control. Only `Config` and the
`select` / `filter` / `limit` slice of `relations.proto` are wired to real behavior; the
rest sits there as schema, not a capability. Closing that gap - one relation or operation at
a time, each with the same real-server test treatment the rest of this client gets - is
where the project's open-ended work actually is, more than in any single tracked issue.

## What's next, in dependency order

1. **Relation execution core.** Build a `Relation`, call `ExecutePlan`, decode the Arrow IPC
   batches that come back - already proven for `select` / `filter` / `limit`. Every later
   item is "build a different `Relation`, call this same core," so hardening it (arbitrary
   schemas, not just the current fixed `Cell` set) is the one piece everything else depends
   on.
2. **Column and expression builder.** A small `Expr` type wrapping `expressions.proto`'s
   `Expression` oneof - literals, column references, function calls - since joins, filters
   and aggregates all need real expressions, not raw SQL strings.
3. **Core DataFrame operations.** `select` / `filter` / `limit` rebuilt on `Expr` instead of
   strings, then `join`, `groupBy` / `agg`, `sort` and window functions, all over the same
   `Relation` tree.
4. **Write path.** A `DataFrameWriter` equivalent (format, mode, save) through
   `commands.proto`'s write relation. A new trust boundary, to document explicitly rather
   than inherit quietly from the read path.
5. **Data sources.** Parquet, CSV and JSON through the Read relation's `DataSource` message.
   JDBC likely needs its own relation variant - worth checking once (3) lands.
6. **Catalog.** `relations.proto` has dedicated catalog relation variants (list tables,
   databases, functions); wire a few through the same execution core as (3).
7. **Streaming control.** `commands.proto`'s `StreamingQueryCommand` and
   `WriteStreamOperationStart` are unary commands, not a different transport. A
   `Trigger.Once` micro-batch is the realistic first slice.
8. **Security.** Session config get/set is already proven via `Config`; `pkg/grpc`'s
   metadata support still needs wiring for a bearer-token header. TLS rides on Blood's own
   pre-alpha `pkg/tls` - flagged honestly here rather than assumed solid.
9. **Iceberg / Delta catalogs.** Needs `tests/run.sh` to launch the test Spark Connect
   server with the relevant JARs and `spark.sql.catalog.*` / `spark.sql.extensions` set - a
   test-harness change, not client code. Once that lands, reads go through (3) / (5) with no
   new client code at all.
