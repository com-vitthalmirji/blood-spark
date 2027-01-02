---
title: Limits
description: What blood-spark does not do yet, the result bounds it enforces, and its transport and security boundaries.
---

# Limits

::: warning Pre-alpha
blood-spark is written against Blood 0.0.30, with no compatibility promise before 1.0.0.
This page lists the boundaries that matter when deciding whether to rely on it.
:::

## What is supported

| Area | Today |
| --- | --- |
| Sessions | `connect`, `close`, `with_client`, and `Config` get/release. |
| Queries | `ExecutePlan` for the `select`, `filter`, `limit`, `group_by`, `agg` and `order_by` slice of `relations.proto`. |
| Local data | Literals and `LocalRelation` through `values`, `values_str` and `values_csv`. |
| File reads | `Relation.Read.DataSource` through `read`, `read_csv`, `read_parquet` and `read_text`. Spark opens the path. |
| Expressions | Typed `Expr` for `col`, `explode`, `split`, `.alias`, `.desc`, `.asc`, plus typed comparisons that build a `Predicate`. |
| Batch | [Tables, positional and name-based union, distinct, inner, left, right, full and cross joins, integer arithmetic, null checks and path writes](/guide/queries#save-a-batch-and-preview-two-rows). |
| Contracts | Positional parameters, schema analysis and checked BIGINT, STRING, BOOLEAN, DOUBLE, [DECIMAL](/guide/queries#read-an-exact-decimal) and [temporal fields](/guide/queries#read-dates-and-timestamps). |

Still pending are window functions, catalog administration, streaming, ML, pipelines
and extensions. `spark/schema/` carries their protocol definitions so the generated types
are ready, but carrying the schema is not the same as supporting the operation. Use
`spark.call` for unresolved function calls; Spark checks the name and arguments during
analysis.

## Local CSV input

`values_csv` reads one regular UTF-8 file on the client. Keep the file stable
until the call finishes. The following limits apply together, before Spark runs.

| Per file | Maximum |
| --- | ---: |
| Bytes including the header and line endings | 1 MiB (1,048,576 bytes) |
| Columns | 1,024 |
| Data cells, including empty fields | 131,072 |

For example, two columns allow 65,536 data rows. The header uses bytes but
does not count toward the data cells. A quoted comma stays inside one cell.
An oversized input returns `Failure.Limit` without a partial query. Invalid
UTF-8, a width mismatch or a detected length change returns `Failure.Input`.
The length check cannot detect every concurrent edit.

These limits apply to `values_csv` alone. Memory also depends on the shape
of the file and Arrow encoding. Combining several accepted inputs can exceed
the gRPC send limit. For larger inputs, put the file where Spark can read it
and use [a server-side CSV read](/guide/queries#check-csv-headers-before-using-the-rows).
The client never switches to a server path automatically.

## Result bounds

`collect`, `collect_as`, `collect_checked`, `collect_projected`, `collect_into` and `collect_batches` share the same limits:

| Bound | Limit |
| --- | --- |
| Rows per call | 100 |
| Cumulative Arrow IPC payload | 1 MiB |
| One Arrow message | 1 MiB |
| Decompressed Arrow data | 1 MiB |

The client asks Spark for at most 101 rows so it can tell a complete answer from an
oversized one. Exceeding the row or cumulative byte limit fails the call with
`Failure.Limit`; invalid or oversized batches report `Failure.Decode`. Neither failure
returns partial rows. These checks run after gRPC receives a message, so they do not cap
process memory or Spark's own work.

`collect` decodes a fixed set of scalar types: 8, 16, 32 and 64-bit signed integers
widened to `i64`, 32 and 64-bit floats widened to `f64`, booleans, UTF-8 strings,
Decimal128 (precision 1 through 38, scale 0 through precision), Date32,
microsecond timestamps and nulls. Date64 and other timestamp units fail
even for empty batches. Temporal support covers reads only. Unsupported non-null values can produce `Failure.Decode`. Use `collect_batches` for
the schema and raw Arrow columns when you need more.

## Transport and security

- **Plaintext connection.** `connect` uses a plaintext connection. TLS-terminated
  endpoints and message-size configuration are not exposed through `connect` today.
- **No job time limit.** Reads and writes run until Spark finishes unless you
  [set a limit](/guide/sessions#long-jobs-and-time-limits). A server that stops answering
  is noticed after about a minute.
- **Local or cluster-internal only.** Do not point `connect` at a public endpoint without
  a protected transport in front of it.
- **SQL is not sanitized.** The check for commands is input validation for the CLI and
  `query`, not a SQL sanitizer, authorization layer or read-only guarantee. Enforce
  permissions on the server. Do not interpolate untrusted values into SQL; use the typed
  expression API where the shape is known.
- **No request replay.** Only transient dial failures are retried with backoff and jitter.
  A plan is never submitted twice, and a failed release is not retried. A long job
  continues its original operation instead.
- **Local versus server reads.** `values_csv` reads a local file through Blood's `pkg/csv`;
  `read`, `read_csv`, `read_parquet` and `read_text` make Spark open the path instead.

## Toolchain

Blood 0.0.x is moving quickly and has no backward-compatibility promise before 1.0.0.
This repository pins Blood `0.0.30` in `workspace.blood`; the CI setup action reads that
pin, and `package.lock` pins the dependencies. A daily compatibility workflow checks the
latest Blood release with a fresh lock in a temporary checkout. Pull requests and releases
keep the committed lock.
