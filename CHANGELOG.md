# Changelog

All notable changes to this project are documented here. The format follows [Keep a
Changelog](https://keepachangelog.com/en/1.1.0/).

There are no tagged releases yet, and no compatibility promise before 1.0.0 - see [What's
verified](https://com-vitthalmirji.github.io/blood-spark/guide/errors) in the guide.

## [Unreleased]

### Added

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

### Changed

- Split the single `native` package into a library (`spark/`) and a CLI
  (`apps/bspark/`), matching Blood's own `apps/<name>` convention and moving the `Failure`
  error type into the library it belongs to.
