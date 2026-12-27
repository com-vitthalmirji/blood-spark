# Errors and scope

## The problem with one error type per cause

A client that talks to both a local pre-flight check and a remote server has at least two
places a query can go wrong: rejected before it leaves the process, or rejected by Spark
itself. The obvious shape for that is one error type per cause - a local validation error
distinct from a parse error distinct from an analysis error - which means every caller has
to match on all of them to handle "this query failed" as one case.

## One failure, wherever it comes from

Every failure here surfaces as `spark.Failure.Query(message)`, whichever side rejected the
request. A query that doesn't start with `SELECT` is rejected before it ever reaches Spark;
a query Spark itself rejects comes back with Spark's own analysis or parse error as the
message, not a generic wrapper, because it propagates straight through the gRPC status. The
two look the same from a caller's side: one `Failure.Query` to match on.

An interrupted connection, such as the server disappearing mid-query, fails the same way
rather than hanging. `tests/run.sh` checks this directly: it kills the test server while a
long query is running and asserts the client fails within the test's own timeout, not
because of any special handling on the client's part.

## What this proves

A caller never needs to ask which side rejected a query to decide whether it failed - there
is exactly one case to match. What it does need to do itself is read `message`, since that's
where the distinction between "not a SELECT" and "Spark's own parse error" actually lives.

## Trust model

Queries are trusted; nothing here sanitizes SQL beyond requiring it to start with `SELECT`.
Enforce permissions at the server. The examples in this repository run over local plaintext
without authentication, using the cleartext channel config described in
[Configuration](./configuration); reaching an authenticated or TLS-terminated cluster means
changing `connect` to use `ChannelConfig.tls`, which this repository doesn't exercise yet.

## What's built and what's schema

`spark/schema/` holds Spark Connect's real `.proto` files, which already describe joins,
window functions, reads, writes, catalog operations and streaming control. `Config`, the
`select`/`filter`/`limit`/`group_by`/`agg`/`order_by`/`LocalRelation` slice of
`relations.proto`, and the typed `Expr` slice of `expressions.proto` this guide covers, and
nothing else, are wired up to real behavior today; the rest is schema sitting there, not a
capability yet. See `spark/schema/google/protobuf/` for the two hand-written,
wire-compatible stand-ins for the well-known types the code generator doesn't bundle;
neither packs nor unpacks an `Any`.

## What's verified

This was checked against [Spark Connect 4.1.3](https://spark.apache.org/docs/4.1.3/spark-connect-overview.html),
whose server runs on grpc-java over Netty, a different HTTP/2 and gRPC implementation than
Blood's own. That's a real, checked claim, not an assumption: `tests/run.sh` runs the whole
guide above against a live server on every change, and whether the two implementations
agree on the wire for cases beyond what it exercises is unverified.
