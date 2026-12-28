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

A session (`connect` / `close`, or `with_client` for both at once, now retrying a transient
dial failure with backoff and jitter via `pkg/schedule` rather than failing on the first
connection refused), a scalar read, and a real query plan: `query` / `values` / `select` /
`filter` / `limit` / `group_by` / `agg` / `order_by` building a `spark.connect.Relation`
tree, run through `ExecutePlan` and decoded from Arrow - a typed `Expr` builder (`col`,
`explode`, `split`, `.alias`, `.desc`/`.asc`) alongside the SQL-expression-string path,
`values` sending literal multi-column, multi-type rows as a real `LocalRelation` (this
package's own Arrow IPC encoder, not SQL text, with `values_str` now a one-column wrapper
over it), `read` / `read_csv` / `read_parquet` / `read_text` over `Relation.Read.DataSource`
(the server reads the file, not this client) and `values_csv` for a CSV local to the
caller instead, and `bspark`, a real subcommand CLI over all of it (`bspark --help`), not a
positional-argument dispatcher. Each piece has its own
guide page - [Getting started](/guide/getting-started), [Running queries](/guide/queries),
[Examples](/guide/examples), [Sessions](/guide/sessions)
- and [issue history](https://github.com/com-vitthalmirji/blood-spark/issues?q=is%3Aissue)
going back to the first proof that a pure Blood client could reach Spark Connect at all.

## Open

- [#20](https://github.com/com-vitthalmirji/blood-spark/issues/20) - `spark/src/generated/`
  was produced from an ad hoc Blood checkout rather than a pinned, documented commit; two
  people regenerating it a month apart can get different code with no way to notice. Pinning
  and verifying that commit is open work.
- [#7](https://github.com/com-vitthalmirji/blood-spark/issues/7) - open, and reads like it's
  asking for what [#8](https://github.com/com-vitthalmirji/blood-spark/issues/8) already
  shipped (session reuse across a dependent scalar read, covered in
  [Sessions](/guide/sessions)). Worth closing or re-scoping rather than acting on as-is.

## Schema without behavior

`spark/schema/` carries Spark Connect's real `.proto` files - joins, window functions,
reads, writes, catalog operations, streaming control. `Config`, the
`select` / `filter` / `limit` / `group_by` / `agg` / `order_by` slice of `relations.proto`,
and the `UnresolvedAttribute` / `UnresolvedFunction` / `Alias` / `SortOrder` / `Literal`
slice of `expressions.proto` are wired to real behavior; the rest sits there as schema, not
a capability. Closing that gap - one relation, operation or expression kind at a time, each
with the same real-server test treatment the rest of this client gets - is where the
project's open-ended work actually is, more than in any single tracked issue.

## What's next, in dependency order

1. **Relation execution core.** Build a `Relation`, call `ExecutePlan`, decode the Arrow IPC
   batches that come back - proven for every relation `select` / `filter` / `limit` /
   `group_by` / `agg` / `order_by` builds. Every later item is "build a different
   `Relation`, call this same core," so hardening it (arbitrary schemas, not just the
   current fixed `Cell` set) is the one piece everything else depends on.
2. **Column and expression builder.** Shipped as `Expr` (`col`, `explode`, `split`,
   `.alias`, `.desc`/`.asc`), wrapping `expressions.proto`'s real `UnresolvedAttribute` /
   `UnresolvedFunction` / `Alias` / `SortOrder` messages, alongside - not replacing - the
   SQL-expression-string path `select` / `filter` / `group_by` / `agg` also take. Function
   calls are covered by the generic `UnresolvedFunction` builder; a named wrapper exists for
   each function actually used (`explode`, `split`) rather than the whole Spark function
   catalog at once.
3. **The rest of core DataFrame operations.** `join` and window functions, now that (2)
   gives them real expressions to work with, over the same `Relation` tree. `order_by` /
   `Sort` shipped with (2) rather than waiting, since `Expr.desc` / `Expr.asc` made it a
   small addition once `Expr` existed.
4. **Write path.** A `DataFrameWriter` equivalent (format, mode, save) through
   `commands.proto`'s write relation. A new trust boundary, to document explicitly rather
   than inherit quietly from the read path.
5. **Local Parquet ingestion.** `values_csv` reads a local CSV through `pkg/csv` into a
   `LocalRelation`; the same thing for a local Parquet file needs a general row/column
   materialization API in `pkg/parquet` first - today it only has metadata/sum/stats, not a
   way to get the actual rows out. Filed upstream as
   [anomalyco/blood#10198](https://github.com/anomalyco/blood/issues/10198) - a
   `pkg/parquet` project, not a `spark/` one, until that lands. JDBC likely needs its own
   `Read` relation variant - worth checking once (3) lands.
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
