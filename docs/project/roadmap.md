---
title: Roadmap
description: Open work on blood-spark, grouped by area and generated from GitHub issues.
---

# Roadmap

blood-spark is a pure Blood client for Apache Spark Connect. Everything currently lives on
`main`, and no compatibility promise is made until a release line is established.

::: info How this page is maintained
Open GitHub issues are grouped by area when the site is built, at least twice a day. Follow an issue link for
the full description, acceptance checks and discussion.
:::

## Open work

<!--@include: ./roadmap-issues.md-->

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
