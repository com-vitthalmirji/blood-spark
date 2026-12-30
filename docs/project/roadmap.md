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

## Open work

The grid below is generated from the repository's open GitHub issues. Labels decide the
group: `bug` or `priority: high` lands under correctness, `engine` under the local engine
track, `spark` / `bspark` / `architecture` / `docs` under the client, and the rest under
build and maintenance. It is refreshed twice a day by the
[`roadmap-sync` workflow](https://github.com/com-vitthalmirji/blood-spark/blob/main/.github/workflows/roadmap-sync.yml).

<!-- roadmap:start -->
### Correctness and trust

| Issue | Title |
|---|---|
| [#107](https://github.com/com-vitthalmirji/blood-spark/issues/107) | Check Spark response row counts and offsets before returning Arrow results |
| [#120](https://github.com/com-vitthalmirji/blood-spark/issues/120) | Report binary columns accurately when decoding Spark rows |
| [#130](https://github.com/com-vitthalmirji/blood-spark/issues/130) | Ask Spark for reattachable execution and require a completion marker |
| [#131](https://github.com/com-vitthalmirji/blood-spark/issues/131) | Keep the error class and SQLSTATE Spark already sends |
| [#132](https://github.com/com-vitthalmirji/blood-spark/issues/132) | Resume a broken Spark result stream instead of losing it |
| [#133](https://github.com/com-vitthalmirji/blood-spark/issues/133) | Model the result stream and prove a success means a complete answer |
| [#134](https://github.com/com-vitthalmirji/blood-spark/issues/134) | Inject transport faults into a result stream without a server |
| [#135](https://github.com/com-vitthalmirji/blood-spark/issues/135) | Check a Blood query plan against its SQL equivalent on the server |
| [#148](https://github.com/com-vitthalmirji/blood-spark/issues/148) | Reject limits that turn negative in Spark Connect |
| [#153](https://github.com/com-vitthalmirji/blood-spark/issues/153) | Match Spark SQL when sorting nullable columns in ascending order |
| [#154](https://github.com/com-vitthalmirji/blood-spark/issues/154) | Reject Spark responses from a different session or operation |

### Spark client and query surface

| Issue | Title |
|---|---|
| [#108](https://github.com/com-vitthalmirji/blood-spark/issues/108) | Check field names and types before decoding typed rows |
| [#109](https://github.com/com-vitthalmirji/blood-spark/issues/109) | Join two query plans by a shared key in Blood |
| [#110](https://github.com/com-vitthalmirji/blood-spark/issues/110) | Let callers inspect a Spark query schema without collecting rows |
| [#111](https://github.com/com-vitthalmirji/blood-spark/issues/111) | Measure when a bounded Arrow fold would help Blood callers |
| [#113](https://github.com/com-vitthalmirji/blood-spark/issues/113) | Bind text and integer values to positional markers in a Spark SELECT |
| [#114](https://github.com/com-vitthalmirji/blood-spark/issues/114) | Check whether Blood can derive a Spark result from one struct |
| [#115](https://github.com/com-vitthalmirji/blood-spark/issues/115) | Check what happens to a Spark operation when the caller stops waiting |
| [#116](https://github.com/com-vitthalmirji/blood-spark/issues/116) | Check a small set of Spark Connect reads across server versions |
| [#117](https://github.com/com-vitthalmirji/blood-spark/issues/117) | Give bspark sql an optional output format for scripts |
| [#118](https://github.com/com-vitthalmirji/blood-spark/issues/118) | Read Spark decimals without rounding them to floating point |
| [#119](https://github.com/com-vitthalmirji/blood-spark/issues/119) | Keep dates, instants and local timestamps distinct in Spark results |
| [#121](https://github.com/com-vitthalmirji/blood-spark/issues/121) | Define the checks a remote Spark connection needs before adding credentials |
| [#122](https://github.com/com-vitthalmirji/blood-spark/issues/122) | Make typed filters and grouped totals read like a Spark query |
| [#123](https://github.com/com-vitthalmirji/blood-spark/issues/123) | Let a word count read from left to right in Blood |
| [#124](https://github.com/com-vitthalmirji/blood-spark/issues/124) | Check how quickly a new Spark developer can run and change a Blood query |
| [#125](https://github.com/com-vitthalmirji/blood-spark/issues/125) | Keep SQL values out of default bspark query errors |
| [#126](https://github.com/com-vitthalmirji/blood-spark/issues/126) | Show how to keep customer and order IDs distinct in Spark filters |
| [#127](https://github.com/com-vitthalmirji/blood-spark/issues/127) | Compose reusable Spark plans with Blood functions before opening a session |
| [#128](https://github.com/com-vitthalmirji/blood-spark/issues/128) | Check which Spark expressions can be used as sort keys and projected values |
| [#129](https://github.com/com-vitthalmirji/blood-spark/issues/129) | Verify that Spark reads preserve decoder errors and service requirements |
| [#136](https://github.com/com-vitthalmirji/blood-spark/issues/136) | Derive the column contract for a result from one struct |
| [#137](https://github.com/com-vitthalmirji/blood-spark/issues/137) | Build the projection from the derived result contract |
| [#138](https://github.com/com-vitthalmirji/blood-spark/issues/138) | Record a support level for every operation we expose |
| [#139](https://github.com/com-vitthalmirji/blood-spark/issues/139) | Report the Spark server version from the connection |
| [#140](https://github.com/com-vitthalmirji/blood-spark/issues/140) | Decide the result size bound deliberately |
| [#141](https://github.com/com-vitthalmirji/blood-spark/issues/141) | Emit spans for connect, execute and decode through std.Log |
| [#149](https://github.com/com-vitthalmirji/blood-spark/issues/149) | Let callers choose a literal column name or a nested field |
| [#150](https://github.com/com-vitthalmirji/blood-spark/issues/150) | Filter rows with a typed array predicate built in Blood |
| [#155](https://github.com/com-vitthalmirji/blood-spark/issues/155) | Build typed when expressions with an explicit choice for unmatched rows |
| [#166](https://github.com/com-vitthalmirji/blood-spark/issues/166) | Derive nullability from each field in a Spark result row |
| [#186](https://github.com/com-vitthalmirji/blood-spark/issues/186) | Make missing values explicit in typed filters and projections |
| [#187](https://github.com/com-vitthalmirji/blood-spark/issues/187) | Derive typed column handles from a Spark row declaration |
| [#188](https://github.com/com-vitthalmirji/blood-spark/issues/188) | Reject stale column references after projections and joins |
| [#189](https://github.com/com-vitthalmirji/blood-spark/issues/189) | Show when a filter can change results despite a valid output schema |
| [#191](https://github.com/com-vitthalmirji/blood-spark/issues/191) | Add window functions to the Blood query builder |
| [#192](https://github.com/com-vitthalmirji/blood-spark/issues/192) | Add a first streaming control slice |
| [#193](https://github.com/com-vitthalmirji/blood-spark/issues/193) | Add a DataFrameWriter-style write path |
| [#194](https://github.com/com-vitthalmirji/blood-spark/issues/194) | Add Iceberg and Delta catalog integration checks |
| [#195](https://github.com/com-vitthalmirji/blood-spark/issues/195) | Wire catalog operations through the execution core |
| [#198](https://github.com/com-vitthalmirji/blood-spark/issues/198) | Infer selected field types and keep missing left join matches distinct from nulls |

### Local engine and accelerator

| Issue | Title |
|---|---|
| [#158](https://github.com/com-vitthalmirji/blood-spark/issues/158) | Build a small Blood query engine for local Arrow and Parquet checks |
| [#159](https://github.com/com-vitthalmirji/blood-spark/issues/159) | Test whether a Blood operator can speed up a Spark SQL query |
| [#161](https://github.com/com-vitthalmirji/blood-spark/issues/161) | Validate local Arrow and Parquet exports before returning results |
| [#162](https://github.com/com-vitthalmirji/blood-spark/issues/162) | Return matching local rows as Arrow record batches |
| [#163](https://github.com/com-vitthalmirji/blood-spark/issues/163) | Bound memory and support cancellation for local Arrow scans |
| [#167](https://github.com/com-vitthalmirji/blood-spark/issues/167) | Compare local query results with Spark SQL and DataFusion on shared fixtures |
| [#168](https://github.com/com-vitthalmirji/blood-spark/issues/168) | Bind local columns once and reject unsafe type conversions |
| [#169](https://github.com/com-vitthalmirji/blood-spark/issues/169) | Test a typed local plan against the two existing query shapes |
| [#170](https://github.com/com-vitthalmirji/blood-spark/issues/170) | Verify partial aggregates across partitions and retries |
| [#171](https://github.com/com-vitthalmirji/blood-spark/issues/171) | Choose a local execution path for filtered rows and totals |
| [#172](https://github.com/com-vitthalmirji/blood-spark/issues/172) | Read selected Parquet columns into Arrow batches for local queries |
| [#173](https://github.com/com-vitthalmirji/blood-spark/issues/173) | Prove when a local Parquet scan can skip columns and row groups |
| [#174](https://github.com/com-vitthalmirji/blood-spark/issues/174) | Check one local optimizer rule for correctness and measurable savings |
| [#175](https://github.com/com-vitthalmirji/blood-spark/issues/175) | Schedule local partitions within one shared memory budget |
| [#176](https://github.com/com-vitthalmirji/blood-spark/issues/176) | Find when local scans should pause, refuse work or spill to disk |
| [#177](https://github.com/com-vitthalmirji/blood-spark/issues/177) | Try a readable Blood DataFrame API for local checks |
| [#178](https://github.com/com-vitthalmirji/blood-spark/issues/178) | Decide whether a local SQL frontend earns its cost |
| [#179](https://github.com/com-vitthalmirji/blood-spark/issues/179) | Decide which Spark operators can safely run in Blood |
| [#180](https://github.com/com-vitthalmirji/blood-spark/issues/180) | Pass one resolved Spark filter to Blood with a versioned descriptor |
| [#181](https://github.com/com-vitthalmirji/blood-spark/issues/181) | Run one Spark SQL filter in Blood and prove the physical plan used it |
| [#182](https://github.com/com-vitthalmirji/blood-spark/issues/182) | Release native Spark task resources on failure, retry and cancellation |
| [#183](https://github.com/com-vitthalmirji/blood-spark/issues/183) | Verify the Spark extension on a separate executor |
| [#184](https://github.com/com-vitthalmirji/blood-spark/issues/184) | Compare the full Spark query with Blood, stock Spark and Comet |
| [#185](https://github.com/com-vitthalmirji/blood-spark/issues/185) | Test borrowed Arrow buffers only if copying limits Spark performance |
| [#190](https://github.com/com-vitthalmirji/blood-spark/issues/190) | Read a local Parquet file into a LocalRelation |

### Build and maintenance

| Issue | Title |
|---|---|
| [#20](https://github.com/com-vitthalmirji/blood-spark/issues/20) | Pin the Blood generator and verify spark/src/generated |
| [#196](https://github.com/com-vitthalmirji/blood-spark/issues/196) | Present the roadmap as a synced issue grid |
<!-- roadmap:end -->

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
   `group_by` / `agg` / `order_by` builds. Hardening it (arbitrary schemas, not just the
   current fixed `Cell` set) is the one piece everything else depends on. See
   [#107](https://github.com/com-vitthalmirji/blood-spark/issues/107),
   [#130](https://github.com/com-vitthalmirji/blood-spark/issues/130) and
   [#133](https://github.com/com-vitthalmirji/blood-spark/issues/133).
2. **Column and expression builder.** Shipped as `Expr` (`col`, `explode`, `split`,
   `.alias`, `.desc`/`.asc`), wrapping `expressions.proto`'s real `UnresolvedAttribute` /
   `UnresolvedFunction` / `Alias` / `SortOrder` messages, alongside - not replacing - the
   SQL-expression-string path. Follow-up work: 
   [#122](https://github.com/com-vitthalmirji/blood-spark/issues/122),
   [#123](https://github.com/com-vitthalmirji/blood-spark/issues/123),
   [#149](https://github.com/com-vitthalmirji/blood-spark/issues/149),
   [#150](https://github.com/com-vitthalmirji/blood-spark/issues/150) and
   [#155](https://github.com/com-vitthalmirji/blood-spark/issues/155).
3. **The rest of core DataFrame operations.** Joins and window functions over the same
   `Relation` tree. See
   [#109](https://github.com/com-vitthalmirji/blood-spark/issues/109) and
   [#191](https://github.com/com-vitthalmirji/blood-spark/issues/191).
4. **Write path.** A `DataFrameWriter` equivalent (format, mode, save) through
   `commands.proto`'s write relation, with the new trust boundary documented explicitly.
   See [#193](https://github.com/com-vitthalmirji/blood-spark/issues/193).
5. **Local Parquet ingestion.** `values_csv` reads a local CSV through `pkg/csv` into a
   `LocalRelation`; the same for a local Parquet file needs a general row/column
   materialization API in `pkg/parquet` first. See
   [#190](https://github.com/com-vitthalmirji/blood-spark/issues/190).
6. **Catalog.** Wire a few catalog relation variants (list tables, databases, functions)
   through the same execution core. See
   [#195](https://github.com/com-vitthalmirji/blood-spark/issues/195).
7. **Streaming control.** A `Trigger.Once` micro-batch is the realistic first slice. See
   [#192](https://github.com/com-vitthalmirji/blood-spark/issues/192).
8. **Security.** Session config get/set is already proven via `Config`; bearer-token
   metadata and TLS limits are tracked in
   [#121](https://github.com/com-vitthalmirji/blood-spark/issues/121).
9. **Iceberg / Delta catalogs.** Needs a test-harness change to launch Spark Connect with
   the relevant JARs and catalog configuration. See
   [#194](https://github.com/com-vitthalmirji/blood-spark/issues/194).
