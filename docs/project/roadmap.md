---
title: Roadmap
description: What blood-spark does today, what is tracked as open work, and what is schema without behavior yet.
---

# Roadmap

There's no release line or version scheme yet - everything here lives on `main`, and
[nothing is promised to keep compiling](/) before that changes. This page is a snapshot:
what the client does today, what's tracked as open work, and the gap between the Spark
Connect schema this repository carries and what it actually runs.

## What's here today

A session (`connect` / `close`), a scalar read, and a real query plan: `query` / `select` /
`filter` / `limit` building a `spark.connect.Relation` tree, run through `ExecutePlan` and
decoded from Arrow. Each piece has its own guide page - [Getting started](/guide/getting-started),
[Running queries](/guide/queries), [Sessions](/guide/sessions) - and [issue
history](https://github.com/com-vitthalmirji/blood-spark/issues?q=is%3Aissue) going back to
the first proof that a pure Blood client could reach Spark Connect at all.

## Open

- [#20](https://github.com/com-vitthalmirji/blood-spark/issues/20) - `native/src/generated/`
  was produced from an ad hoc Blood checkout rather than a pinned, documented commit; two
  people regenerating it a month apart can get different code with no way to notice. Pinning
  and verifying that commit is open work.
- [#7](https://github.com/com-vitthalmirji/blood-spark/issues/7) - open, and reads like it's
  asking for what [#8](https://github.com/com-vitthalmirji/blood-spark/issues/8) already
  shipped (session reuse across a dependent scalar read, covered in
  [Sessions](/guide/sessions)). Worth closing or re-scoping rather than acting on as-is.

## Schema without behavior

`native/schema/` carries Spark Connect's real `.proto` files - joins, aggregates, window
functions, reads, writes, catalog operations, streaming control. Only `Config` and the
`select` / `filter` / `limit` slice of `relations.proto` are wired to real behavior; the
rest sits there as schema, not a capability. Closing that gap - one relation or operation at
a time, each with the same real-server test treatment the rest of this client gets - is
where the project's open-ended work actually is, more than in any single tracked issue.
