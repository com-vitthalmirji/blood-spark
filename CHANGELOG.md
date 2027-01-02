# Changelog

All notable changes to this project are documented here. The format follows [Keep a
Changelog](https://keepachangelog.com/en/1.1.0/).

See [published releases](https://github.com/com-vitthalmirji/blood-spark/releases)
for downloads and release notes. The changes below are on `main`.
The API may change before 1.0.0.

## [Unreleased]

### Changed

- Blood 0.0.30 is required. Client signatures are unchanged: connections are cleartext,
  so `spark` supplies Blood's fail-closed `tls.Disabled` layer itself.
- Reads and writes no longer fail after 30 seconds. They run until Spark finishes, and the
  client continues the same operation when a stream ends early.
- `query`, `bound` and `bspark sql` accept queries that start with `WITH`, `VALUES`, `TABLE`,
  a parenthesis or a comment. An `INSERT` after `WITH` is still refused.
- `Failure.Query` carries a `QueryError` instead of text. Use `reason.message` where you read
  the text before, or `Failure.message`, which is unchanged.
- `WriteFailure.Refused` says that Spark refused a write before changing the destination.
  `Unknown` and `Cleanup` now carry their reason.
- Typed rows read text from servers that set `spark.sql.execution.arrow.useLargeVarTypes`.

### Added

- `nulls_first` and `nulls_last` choose where a sort puts nulls.
- Text functions for `str` columns: `trim`, `lower`, `upper`, `substring`, `length`,
  `regexp_replace`, `concat` and `concat_ws`.
- `Query.join_on` joins on columns with different names, using the names given with
  `Query.alias`. `JoinKind` has `Right` and `Full`, and `Query.cross_join` pairs all rows.
- `Query.count` and `Query.is_empty`, which are not limited to 100 rows.
- `QueryError` with Spark's error class and SQLSTATE, and `QueryError.kind` for common errors.
- `Client.within`, a time limit for everything in a block. The session stays usable after it.
- `spark/`: a pure-Blood Spark Connect client over gRPC - `connect`, `query` / `select` /
  `filter` / `limit` / `group_by` / `agg` / `order_by` building a real
  `spark.connect.Relation` tree, `collect` over `ExecutePlan` with Arrow decoding, and
  session reuse via `connect` / `close`.
- A typed `Expr` column API (`col`, `explode`, `split`, `.alias`, `.desc`/`.asc`) building
  real `UnresolvedAttribute` / `UnresolvedFunction` / `Alias` / `SortOrder` expressions,
  alongside the existing SQL-expression-string path.
- `values_str`, sending literal in-memory rows as a real `LocalRelation` - an Arrow IPC
  stream this package encodes itself with a new `pkg/arrow` write path - with no SQL text
  anywhere, not even a `VALUES` clause.
- `with_client`, opening a session, running a closure, and closing the session either way,
  so a caller no longer hand-writes connect/try/close on every exit path.
- `bspark`, a real subcommand CLI (`scalar`, `sql`, `dependent`, `groupby`, `relation`,
  `config`), replacing the original positional-argument `native` binary.
- `examples/word_count`, a standalone program against the `spark` library with no CLI in
  the path, showing the typed `Expr` API end to end with no SQL text at all.
- A published guide and a generated API reference.
- `connect` retries a transient dial failure (gRPC `Unavailable`/`DeadlineExceeded`) with
  exponential backoff and full jitter via `pkg/schedule`, bounded so a genuinely dead host
  still fails in a few seconds.
- `values(columns)`: a general multi-column, multi-type `LocalRelation` encoder inferring
  each column's Arrow type from its own `Cell` values, with `values_str` now a one-column
  wrapper over it.
- `read` / `read_csv` / `read_parquet` / `read_text`, building a real
  `Relation.Read.DataSource` query - the server reads the path, not the client - plus
  `values_csv` for a CSV file local to the caller instead, read through `pkg/csv`.
- `examples/reading_files`, a standalone program demonstrating `read_csv`, `read_parquet`,
  `read_text` and `values_csv` against a live server.
- CI (`ci.yml`: lint, both test engines, and the real-server suite), Conventional
  Commits-driven tagging (`auto-tag.yml`), a release workflow building `bspark` and the
  example programs from source for a tagged commit (`release.yml`), and a daily guard
  checking blood-spark against Blood's latest release (`blood-compat.yml`).

### Changed

- Split the single `native` package into a library (`spark/`) and a CLI
  (`apps/bspark/`), matching Blood's own `apps/<name>` convention and moving the `Failure`
  error type into the library it belongs to.
- `spark` is now usable as an external project's dependency (`blood pkg add`) - the
  `google.protobuf` well-known-type stand-ins it ships for Spark Connect's schema moved
  under `spark`'s own namespace, since Blood refuses an externally fetched package
  declaring into a namespace it doesn't own.
- The guide now covers only end-user API usage; `word-count.md` became `examples.md`,
  covering word count and reading CSV/Parquet/text files together.
- `workspace.blood` pins `toolchain: "0.0.30"`, which the CI setup action reads.
