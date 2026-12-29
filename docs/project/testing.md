---
title: Testing
description: The unit tests, compile-time probes and live Spark Connect checks behind blood-spark, and what each layer can and cannot prove.
---

# Testing

The checks separate what can be proved without a server from what needs a real Spark
Connect process. Unit tests sit beside the library, compile-time probes run in a scratch
copy, and the live-server suite drives the examples and both reference clients against
one local server. [Scripts](/reference/scripts) lists the commands and their
dependencies.

The split is deliberate. A pure unit test belongs with the code it constrains, so it
changes with that code. Host-service tests are tagged `native` because the VM engine
rejects host services, which keeps the VM lane free of network and host setup. The
live-server checks are separate because they need a server, external toolchain and
network access; no other check pretends to cover them.

## Unit tests, on two engines

`spark/relation_tests.blood` and `spark/effects_tests.blood` run with
`scripts/test.sh`. They cover:

- `query` accepting a case-insensitive trusted `SELECT` and rejecting anything else;
- `decode_cell` over every supported Arrow type and its rejection of unsupported types;
- the 100-row bound, the 1 MiB cumulative Arrow IPC bound, and exact-limit acceptance;
- row decoding preserving order and treating empty results separately from null cells;
- a failure in a later row rejecting the whole result;
- typed column comparisons preserving unresolved names and the integer or string literal
  kind;
- local CSV row-width and quoting errors, including the filename and record line;
- transient dial error classification and the close helper;
- with host services replaced in memory, a refused dial advancing virtual time and
  leaving no open socket.

The same tests run on Blood's native engine and VM engine. Host-service tests are tagged
`native` because the pinned VM rejects host services even when an in-memory layer stands
in for them; the VM lane passes `--skip-tag native`. The other tests must pass on both.
Running both lanes matters because the engines compile and execute the same Blood code
differently, and a regression has shown up in only one before.

## Compile-time rejection

`scripts/check-types.sh` copies the workspace into a temporary directory and checks that
invalid expressions fail to compile with `type_mismatch`. The probes cover a bare column
where a predicate belongs, a literal passed to `and`, integer and string operands swapped,
and null-safe equality between mismatched column types. This is a calculation-level check:
it needs no Spark server and no runtime.

## Against a real Spark Connect server

`scripts/integration.sh` builds `bspark`, the examples and the session helper from
`tests/session.blood`, then starts Spark Connect 4.1.3 on an ephemeral local port. It
checks behavior that unit tests cannot observe:

- `bspark` subcommands, typed predicates compared with equivalent SQL including nulls,
  and refusals for non-SELECT input, malformed queries, non-scalar results, row overflow
  and oversized Arrow payloads;
- session isolation and release from the server's own session IDs and close events;
- release after a failed second read, and an interrupted query after the server process
  is killed;
- `payout` reconciliation, swapped-column rejection, `word_count` and `reading_files`
  over CSV, text and Parquet;
- the same word count from the Blood, PySpark and Scala Spark Connect clients.

The suite downloads Maven and PySpark dependencies from the network. It runs only the
pinned Spark 4.1.3 and does not exercise TLS, authentication or a remote server. Those
gaps are stated in [Limits](/project/limits), not covered by another check.
