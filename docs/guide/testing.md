---
title: Testing
description: How tests/run.sh checks spark/ and apps/bspark against a real Spark Connect server, and what that means for code built on top of it.
---

# Testing

## The problem with mocking the transport

A gRPC client is an easy thing to mock: stub the responses, assert on what got sent, skip
the network entirely. That buys fast tests, but it only proves the client agrees with its
own stub. Blood's gRPC/H2 stack and Spark's server (grpc-java over Netty) are two different
implementations of the same protocol; a mock can't catch the two of them quietly
disagreeing on the wire, which is exactly the failure mode that matters here.

## A real server instead

There's no fake Spark Connect layer in this repository, and no mocked gRPC transport.
`tests/run.sh` checks `spark/` and `apps/bspark` by building the real `bspark` binary and
running it against a real `SparkConnectServer`, started as a Scala subprocess for the
duration of the test and torn down at the end:

```sh
sh tests/run.sh
```

A few things that script asserts, directly against the server's own log, not just against
what the client prints:

- **One fresh session per call.** `tests/run.sh` greps the server log for
  `SessionHolder:` lines before and after each invocation of `bspark`, and requires exactly
  one new session ID to appear - confirming `connect` opened independent sessions rather
  than reusing or leaking one.
- **Clean release.** For every one of those sessions, the log must also show
  `SessionHolder: Closing session` for that same ID, which is `Client.close`'s
  `ReleaseSession` call landing before the channel closes.
- **The same answer from PySpark and the Scala Spark Connect client.** `tests/run.sh`
  installs a pinned PySpark client and resolves the Scala Spark Connect client jar
  separately (it bundles shaded classes that conflict with the classic server jars on one
  classpath), runs the same word count through both, and checks their output against
  `bspark`'s.
- **A lost connection fails, it doesn't hang.** One case starts a long-running query, waits
  for the server to actually begin a task, then kills the server outright. The client is
  asserted to fail within the test's own timeout, which is what [Errors and
  scope](./errors) means by failing the same way rather than hanging.

## What this proves, and what it means for your own code

This is a wire-compatibility claim, not a simulated one: every guide page's example ran
against a real server before this sentence was written. The same approach applies if you're
building on top of `spark/` - point your tests at a real, local Spark Connect server
(`tests/run.sh` shows how to start a throwaway one) rather than assuming a mock exists to
stand in for one. There is currently no lighter-weight alternative.

`blood lint spark apps/bspark` and `blood test spark --engine native` / `--engine vm` run
first and check the Blood source itself, independent of a live server; the server-backed
checks above are what `tests/run.sh` adds on top.
