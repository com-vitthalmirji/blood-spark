---
title: Architecture
description: How blood-spark separates planning from I/O, where its packages live, and what happens to a query between Blood and Spark Connect.
---

# Architecture

`spark/` speaks Spark Connect directly from a Blood process. A program builds a query
plan locally, then one session sends that plan over gRPC and reads Arrow IPC batches back.
No JVM gateway, Python worker or subprocess sits between them.

```mermaid
flowchart LR
    subgraph client["Your side (Blood process)"]
        q["Query intent<br/>SQL or DataFrame-style API"]
        sdk["🩸 blood-spark client<br/>(API / SDK in Blood)"]
    end
    subgraph server["Apache Spark server"]
        sc["Spark Connect endpoint<br/>(protocol boundary)"]
        eng["Spark engine<br/>(plans, optimizes, runs)"]
    end

    q --> sdk
    sdk <-->|"Spark Connect over gRPC<br/>plan out, Arrow back"| sc
    sc <--> eng
```

The query is expressed in Blood, either as SQL text or as DataFrame-style steps.
blood-spark builds the Spark Connect plan and speaks the protocol; Spark plans, optimizes
and runs it.

The split is intentional: planning is a calculation, and everything that touches a
socket, a file or a session is an action at the edge. Most of the client stays testable
without a server, and failures stay concentrated in a small surface.

## Packages and public names

Use the `spark` library for the whole Connect workflow. Keep one session open
with `spark.with_client`, build a plan with `spark.query` or `spark.table`, and
pass the client to the action that needs it. Applications also declare the
Blood packages they use directly, such as `http` for `http.DnsLookup` in the
[starter](/guide/getting-started).

| Owner | Responsibility |
|---|---|
| `spark.Client`, `spark.connect`, `spark.with_client` | Own the channel and session lifetime. A query never stores a client. |
| `spark.Query`, `spark.GroupedQuery`, `spark.Expr`, `spark.TypedExpr`, `spark.Predicate` | Build plans and expressions locally. Methods live with their receiver type. |
| `spark.Row`, `spark.Cell`, `spark.SchemaField` | Describe the expected and returned data. Deriving a row needs no connection. |
| `spark.Writer` | Describe a write. Only `save` submits it. Inspect the destination after an unknown outcome. |
| `bspark` | Parse arguments, format output and choose exit codes using the public library. |

Keep these common names at the root. Moving them under `spark.sql` would change
existing programs and derive paths without reducing the dependencies of a
Connect application. Splitting planning and execution into installable packages
would also require a new boundary for the generated plan types. We keep one
representation and one owner for each operation.

### Where new features belong

These are placement rules for contributors. See [Limits](/project/limits) for
what is implemented today.

- Add joins, windows, scalar types and expressions to the existing query and
  result vocabulary. Use `spark.sql.catalog` for catalog operations and
  `spark.sql.streaming` for streaming handles. Both borrow the root client.
  A streaming handle owns its own stop and status operations.
- Keep future Connect ML and pipeline APIs under `spark.ml` and
  `spark.pipelines` in the same library. Spark resolves storage providers.
  Provider checks belong in integration tests.
- Keep credential acquisition, local execution and server acceleration outside
  the required client dependencies. Each has a separate owner for permissions,
  memory or deployment. No client feature requires a local execution engine.

### What callers can rely on

The guide uses Spark-owned types for ordinary reads and writes. Raw Arrow
batches, unresolved calls through `spark.call` and the current generated config
response are low-level interfaces. Use the pinned Blood version for raw Arrow
access and recheck consumers when upgrading. The API reference lists signatures.
It does not promise that every input works on every Spark version.

The function `spark.connect` opens a client. Types below `spark.connect.*` and
`spark.google_protobuf.*` describe the wire format and can change on regeneration.
Keep them out of new application-facing signatures.

## What lives where

| Path | What it owns |
|---|---|
| `spark/relation.blood` | Query construction, typed expressions, predicates and local input conversion |
| `spark/transform.blood` | Table reads, joins, set operations and typed column transformations |
| `spark/text.blood` | Typed clean-up functions for text columns |
| `spark/errors.blood` | The error class and SQLSTATE Spark sends with a failure |
| `spark/statement.blood` | Telling a SQL query from a command |
| `spark/analysis.blood` | Positional SQL values and schema inspection |
| `spark/rows.blood` | Derived columns and checked result contracts |
| `spark/session.blood` | Channel setup, session identity, configuration and cleanup |
| `spark/execution.blood` | `ExecutePlan`, batch limits, offsets and operation release |
| `spark/replies.blood` | Waiting for replies, continuing an operation, stream completion and time limits |
| `spark/results.blood` | Cell decoding, bounded collection and scalar checks |
| `spark/write.blood` | Write plans, save modes and outcome reporting |
| `spark/effects_tests.blood` | Host-layer tests for local CSV errors and virtual-time dial failure |
| `spark/relation_tests.blood` | Tests for validation, decoding, bounds, typed predicates and session helpers |
| `spark/src/generated/` | Protobuf and gRPC types generated from `spark/schema/`. Generated, not hand-edited |
| `spark/schema/` | Spark Connect's `.proto` schema, checked in so the generated types are reproducible |
| `apps/bspark/` | The `bspark` CLI, a thin driver over the `spark` library |
| `examples/` | Runnable programs and the snippets embedded in this site |
| `fixtures/` | SQL, CSV and text inputs used by the live-server checks |
| `tests/` | The Scala and Python reference clients, session helper, and Maven poms for the live-server checks |
| `scripts/` | The checks contributors and CI run. See [Scripts](/reference/scripts) |
| `docs/` | This VitePress site. `docs/api/` is generated and ignored by Git |
| `.github/` | CI workflows, the composite Blood setup action in `.github/actions/`, and the Dependabot config. |

Blood's own `pkg/grpc` carries HTTP/2 and gRPC framing, `pkg/arrow` reads Arrow IPC,
`pkg/schedule` backs off transient dial failures and `pkg/csv` parses local CSV input.
Those packages belong to Blood, not to this repository; the `spark` library is the policy
and vocabulary layered on top.

## Data, calculations, actions

The client's moving parts fall into three roles, and the boundaries between them are
where the testability comes from.

- **Data**: `spark.Query`, `spark.GroupedQuery`, `spark.Expr`, `spark.Predicate`,
  `spark.Cell` and the generated `spark.connect.Relation` tree. They describe what to ask
  or what came back, without performing I/O.
- **Calculations**: `query` checks that the text is a query; builder methods wrap a
  relation in another relation; typed comparison constructors produce expressions;
  `decode_cell` turns one Arrow cell into a `Cell`; `parse_csv_values` reads local CSV
  text. Given the same inputs they produce the same outputs and need no session.
- **Actions**: `connect` opens a channel and starts a session, `collect` and
  `collect_batches` send `ExecutePlan` and read the response stream, `values_csv` reads a
  file, and `with_client` releases the session while the session identity remains valid.

Keeping plan construction free of I/O is what lets the unit tests assert on emitted
expressions without a Spark server. The live-server checks then cover the actions:
protocol framing, Arrow payloads, session release and failure after a partial exchange.

## The path of a query

1. `spark.query(sql)?` rejects text that is clearly a command and stores a
   single `spark.connect.Relation`.
2. `select`, `filter`, `limit`, `group_by`, `agg`, `order_by` and the typed `Expr` and
   `Predicate` builders add relation and expression nodes. Nothing leaves the process.
3. `connect(host, port)` starts a session. `with_client` runs a closure with that client
   and attempts to release the session when the closure succeeds or fails.
4. Collection sends one reattachable `ExecutePlanRequest` with a fresh operation ID.
   The client rejects results above 100 rows or 1 MiB of cumulative Arrow IPC data.
   Success requires both `ResultComplete` and a successful final gRPC status. If a stream
   ends sooner, `ReattachExecute` continues the same operation after the last accepted reply.
5. The client closes the stream and attempts `ReleaseExecute` while the session identity remains valid.
   A failed read returns no rows. See [session failures](/guide/sessions#handling-failures).
6. `collect_batches` returns the Arrow batches with their schemas. `collect` converts
   them to cells and `collect_as` applies the caller's row decoder.

A write uses the same operation lifecycle with a command and no collection limit.
Schema inspection uses a separate AnalyzePlan request. Window functions, catalog
administration, streaming, ML and pipelines have schema in
`spark/schema/` but no client surface yet. See [Limits](/project/limits) for the exact
coverage and [Roadmap](/project/roadmap) for the order of work.

## Session and failure boundaries

A `spark.Client` is one connection and one Spark session. Reusing it across calls keeps
that session open; a fresh `connect` starts an independent one. Multiple queries in the
same session do not promise a consistent snapshot, because Spark owns execution and
isolation on the server.

Only a transient dial failure is retried, before a request is sent. A response that is
lost mid-flight leaves the server outcome unknown, so the client never replays a query or
a release. `with_client` tries to release once and closes the channel even if release
fails; if the body also failed, the body's error wins. `Client.close_quiet` exists for
callers that deliberately want cleanup errors discarded.
