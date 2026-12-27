# Changelog

All notable changes to this project are documented here. The format follows [Keep a
Changelog](https://keepachangelog.com/en/1.1.0/).

There are no tagged releases yet, and no compatibility promise before 1.0.0 - see [What's
verified](https://com-vitthalmirji.github.io/blood-spark/guide/errors) in the guide.

## [Unreleased]

### Added

- `native/`: a pure-Blood Spark Connect client over gRPC - `connect`, `query` / `select` /
  `filter` / `limit` building a real `spark.connect.Relation` tree, `collect` over
  `ExecutePlan` with Arrow decoding, and session reuse via `connect` / `close`.
- A published guide and a generated API reference.
