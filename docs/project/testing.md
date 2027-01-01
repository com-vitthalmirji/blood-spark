---
title: Testing
description: The unit tests, compile-time probes and live Spark Connect checks behind blood-spark.
---

# Testing

The checks separate what can be proved without a server from what needs a real Spark
Connect process. [Scripts](/reference/scripts) lists the commands and dependencies.

| Layer | Command | What it proves | Needs |
| --- | --- | --- | --- |
| Unit tests | `sh scripts/test.sh` | Query validation, Arrow decoding, result bounds, typed predicates, CSV errors and session helpers on both Blood engines. | Blood |
| Compile-time probes | `sh scripts/check-types.sh` | Invalid typed expressions fail to compile with the expected error. | Blood |
| Live server | `sh scripts/integration.sh` | CLI behavior, sessions, failure paths, examples and cross-client parity against a real Spark Connect server. | Blood, JDK 21, Maven, Python 3, network |

## Spark compatibility

The [compatibility inventory](/api/compatibility) lists the inputs checked
against the pinned server. Run `npm run api` in `docs` to regenerate it.
The site build reads the public client functions from `blood map --docs --json`
and the cases from `tests/compatibility.json`. It checks declarations and
test links. The live job runs the assertions.

For a new operation, add a case with its inputs, expected outcome and live
test, or explicitly list it as unverified. Keep distinct outcomes for
different inputs. For example, Arrow can return binary bytes even though
a checked text field rejects them. Recheck the cases when upgrading Blood
or Spark.

## Unit tests, on two engines

`spark/relation_tests.blood` and `spark/effects_tests.blood` run with
`scripts/test.sh`. They cover:

- `query` accepting every way to start a query and rejecting commands, also after `WITH`;
- `decode_cell` over every supported Arrow type and its rejection of unsupported types;
- the 100-row bound, the 1 MiB cumulative Arrow IPC bound, and exact-limit acceptance;
- row decoding preserving order and treating empty results separately from null cells;
- a failure in a later row rejecting the whole result;
- typed column comparisons preserving unresolved names and literal kinds;
- local CSV row-width and quoting errors, including the filename and record line;
- transient dial error classification and the close helper;
- time limits, including nested, zero and very large ones;
- with host services replaced in memory, a refused dial advancing virtual time and leaving
  no open socket.

The same tests run on Blood's native engine and VM engine. Host-service tests are tagged
`native` because the pinned VM rejects host services even when an in-memory layer stands in
for them; the VM lane passes `--skip-tag native`. The other tests must pass on both.
Running both lanes matters because the engines compile and execute the same Blood code
differently, and a regression has shown up in only one before.

## Compile-time rejection

`scripts/check-types.sh` copies the workspace into a temporary directory and checks that
invalid expressions fail with `type_mismatch`. The probes cover a bare column where a
predicate belongs, a literal passed to `and`, integer and string operands swapped, and
null-safe equality between mismatched column types. This layer needs no Spark server and
no runtime.

## Against a real Spark Connect server

`scripts/integration.sh` builds `bspark`, the examples and the session helper from
`tests/session.blood`, then starts Spark Connect 4.1.3 on an ephemeral local port. It
checks behavior that unit tests cannot observe:

- `bspark` subcommands, typed predicates compared with equivalent SQL including nulls, and
  refusals for non-SELECT input, malformed queries, non-scalar results, row overflow and
  oversized Arrow payloads;
- session isolation and release from the server's own session IDs and close events;
- release after a failed second read, and an interrupted query after the server process is
  killed;
- `payout` reconciliation, swapped-column rejection, `word_count` and `reading_files` over
  CSV, text and Parquet;
- the same word count from the Blood, PySpark and Scala Spark Connect clients.

The suite downloads Maven and PySpark dependencies from the network. It runs only the
pinned Spark 4.1.3 and does not exercise TLS, authentication or a remote server. Those
gaps are stated in [Limits](/project/limits), not covered by another check.
