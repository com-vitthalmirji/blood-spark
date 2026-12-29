---
title: Limits
description: What blood-spark does not do yet, the result bounds it enforces, and the transport and security boundaries of this pre-alpha client.
---

# Limits

blood-spark is pre-alpha, written against Blood 0.0.26, with no compatibility promise
before 1.0.0. This page lists the boundaries that matter when you decide whether to rely
on it.

## Spark Connect coverage

`spark/schema/` carries Spark Connect's real `.proto` files, including joins, window
functions, writes, catalog operations and streaming control. Carrying the schema is not
the same as supporting the operation.

What is wired today:

- session `Config` get and release;
- `ExecutePlan` for the `select`, `filter`, `limit`, `group_by`, `agg` and `order_by`
  slice of `relations.proto`;
- literals and `LocalRelation` through `values`, `values_str` and `values_csv`;
- reads through `Relation.Read.DataSource` (`read`, `read_csv`, `read_parquet`,
  `read_text`);
- typed `Expr` for `col`, `explode`, `split`, `.alias`, `.desc` and `.asc`, plus typed
  comparisons that produce a `Predicate`.

Not wired yet: joins, window functions, the write path, catalogs, streaming, ML,
pipelines and extensions. Use `spark.call` for unresolved function calls. Spark checks
the function name and arguments during analysis.

## Result bounds

`collect`, `collect_as` and `collect_batches` all observe the same limits:

- at most 100 rows per call;
- at most 1 MiB of cumulative Arrow IPC payload across the response stream;
- at most 1 MiB per Arrow message and 1 MiB of decompressed Arrow data.

The client asks Spark for at most 101 rows so it can tell a complete answer from an
oversized one. Exceeding the row or cumulative byte limit fails the call with
`Failure.Limit`. The Arrow reader reports invalid or oversized batches as
`Failure.Decode`. Neither failure returns partial rows. These checks run after gRPC receives a message,
so they do not cap process memory or Spark's own work.

`collect` decodes a fixed set of scalar cell types: 8, 16, 32 and 64-bit signed integers
widened to `i64`, 32 and 64-bit floats widened to `f64`, booleans, UTF-8 strings and
nulls. Unsupported non-null values can produce `Failure.Decode`. Use `collect_batches` for
the schema and raw Arrow columns when you need more.

## Transport and security

- `connect` uses a plaintext connection and a 30-second deadline on calls. A
  TLS-terminated endpoint, custom timeouts and message-size configuration are not
  exposed through `connect` today.
- The assumption is a local or cluster-internal Spark Connect server. Do not point it
  at a public endpoint without a protected transport in front of it.
- The trusted `SELECT` check is input validation for the CLI and `query`, not a SQL
  sanitizer, authorization layer or read-only guarantee. Enforce permissions on the
  server. Do not interpolate untrusted values into SQL; use the typed expression API
  where the shape is known.
- Only transient dial failures are retried with backoff and jitter. A request is never
  replayed after it was sent, and a failed release is not retried.
- `values_csv` reads a local file through Blood's `pkg/csv`; the server-side read helpers
  (`read`, `read_csv`, `read_parquet`, `read_text`) make Spark open the path instead.

## Toolchain

Blood 0.0.x is moving quickly and has no backward-compatibility promise before 1.0.0.
This repository pins Blood `0.0.26` in `workspace.blood`; the CI setup action reads
that pin, and `package.lock` pins the dependencies. A daily compatibility workflow checks the latest
Blood release separately so a break there is visible without making pull-request checks
flaky.
