# Errors and scope

Every failure surfaces as `native.Failure.Query(message)`, whichever side rejected the
request. A query that doesn't start with `SELECT` is rejected before it ever reaches
Spark; a query Spark itself rejects comes back with Spark's own analysis or parse error as
the message, not a generic wrapper, because it propagates straight through the gRPC
status. The two look the same from a caller's side: one `Failure.Query` to match on.

An interrupted connection, such as the server disappearing mid-query, fails the same way
rather than hanging. `tests/run.sh` checks this directly: it kills the test server while a
long query is running and asserts the client fails within the test's own timeout, not
because of any special handling on the client's part.

## Trust model

Queries are trusted; nothing here sanitizes SQL beyond requiring it to start with
`SELECT`. Enforce permissions at the server. The examples in this repository run over
local plaintext without authentication; `grpc.ChannelConfig` separately supports `use_ssl`
and a bearer token for a remote cluster, neither of which is exercised yet.

## What's built and what's schema

`native/schema/` holds Spark Connect's real `.proto` files, which already describe joins,
aggregates, window functions, reads, writes, catalog operations and streaming control. Only
`Config` and the `select`/`filter`/`limit` slice of `relations.proto` this guide covers are
wired up to real behavior today; the rest is schema sitting there, not a capability yet. See
`native/schema/google/protobuf/` for the two hand-written, wire-compatible stand-ins for the
well-known types the code generator doesn't bundle; neither packs nor unpacks an `Any`.

## What's verified

This was checked against [Spark Connect 4.1.3](https://spark.apache.org/docs/4.1.3/spark-connect-overview.html),
whose server runs on grpc-java over Netty, a different HTTP/2 and gRPC implementation than
Blood's own. That's a real, checked claim, not an assumption: `tests/run.sh` runs the whole
guide above against a live server on every change, and whether the two implementations
agree on the wire for cases beyond what it exercises is unverified.
