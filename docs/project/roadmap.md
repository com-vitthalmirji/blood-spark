---
title: Roadmap
description: Open work on blood-spark, grouped by area and synced from GitHub issues.
---

# Roadmap

blood-spark is a pure Blood client for Apache Spark Connect. Everything currently lives on
`main`, and no compatibility promise is made until a release line is established.

::: info How this page is maintained
Open GitHub issues are grouped by area and refreshed twice a day. Follow an issue link for
the full description, acceptance checks and discussion.
:::

## Open work

<!-- roadmap:start -->
### Correctness and trust <Badge type="danger" text="11 issues" />

Bugs, correctness gaps and high-priority fixes.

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

### Spark client and query surface <Badge type="tip" text="44 issues" />

The Blood API, query builder, reads, writes and bspark CLI.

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
| [#199](https://github.com/com-vitthalmirji/blood-spark/issues/199) | Keep employee and manager fields distinct in a typed self join |
| [#200](https://github.com/com-vitthalmirji/blood-spark/issues/200) | Compare inferred projections of several widths with named result rows |
| [#201](https://github.com/com-vitthalmirji/blood-spark/issues/201) | Read a named Spark table directly into a query |
| [#202](https://github.com/com-vitthalmirji/blood-spark/issues/202) | Ship one Spark report in Blood for the MVP |

### Local engine and accelerator <Badge type="info" text="25 issues" />

Running queries locally in Blood and speeding up Spark with Blood operators.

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

### Build and maintenance <Badge type="info" text="1 issue" />

Build tooling, CI, documentation and project housekeeping.

| Issue | Title |
|---|---|
| [#20](https://github.com/com-vitthalmirji/blood-spark/issues/20) | Pin the Blood generator and verify spark/src/generated |
<!-- roadmap:end -->

## What exists today

The client covers sessions, scalar reads, query plans, typed expressions, local literal
rows, file reads through Spark and the `bspark` CLI. Start with
[Getting started](/guide/getting-started), [Running queries](/guide/queries),
[Examples](/guide/examples) and [Sessions](/guide/sessions).

## Scope

Spark Connect defines a larger protocol than the client implements today. Each open issue
closes one part of that gap, from a single query operation to build tooling. See
[Limits](/project/limits#spark-connect-coverage) for the current coverage.

Want to move an item faster? [Sponsor the project](/sponsor) or pick an issue to
contribute to.
