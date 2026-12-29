---
title: Scripts
description: What each shell script in blood-spark runs, what it needs, and how to choose the smallest check for a change.
---

# Scripts

The checks live in `scripts/` as small POSIX shell scripts. Each one changes to the
repository root before running. The scripts that call Blood add `$HOME/.blood/bin`
to `PATH`.

| Script | Needs | Runs |
|---|---|---|
| [`lint.sh`](#lint) | Blood | Blood's linter over `spark`, `apps/bspark` and the workspace examples |
| [`test.sh`](#test) | Blood | Pure Blood tests in `spark/` on native and/or VM |
| [`check-types.sh`](#check-types) | Blood | Compile-time rejection probes in a temporary workspace copy |
| [`integration.sh`](#integration) | Blood, JDK 21, Maven, Python 3, network | The guide and examples against a local Spark Connect 4.1.3 server |
| [`check.sh`](#check) | All of the above | Every check in sequence |

[Testing](/project/testing) explains what each layer proves and what remains untested.
The workflows install Blood through [`.github/actions/setup-blood`](https://github.com/com-vitthalmirji/blood-spark/blob/main/.github/actions/setup-blood/action.yml), which reads the version from `workspace.blood` unless `version: latest` is passed.

## `lint.sh` {#lint}

```sh
sh scripts/lint.sh
```

Runs `blood lint spark apps/bspark examples/word_count examples/reading_files
examples/payout`. To suppress advice on generated protobuf types, `blood-lint.json` disables
`unmarked_copy` across the workspace. Other advice is informational. Warnings fail the check. No network access.

## `test.sh` {#test}

```sh
sh scripts/test.sh          # both engines
sh scripts/test.sh native   # native only
sh scripts/test.sh vm       # VM only
```

Runs `blood test spark --engine <engine>` with the verdict cache disabled, so a changed
test cannot be skipped because of a stale cached result. The VM lane adds
`--skip-tag native` to omit host-service tests. No network access.

## `check-types.sh` {#check-types}

```sh
sh scripts/check-types.sh
```

Works in a `mktemp -d` copy of `workspace.blood`, `package.lock`, `apps`, `examples` and
`spark` so the checkout is never modified. For each invalid condition it writes a small
`apps/bspark/invalid.blood`, runs `blood check`, and requires a `type_mismatch` naming
`bspark.invalid_filter`. The script exits non-zero on the first condition that compiles
or fails for the wrong reason. The temporary directory is removed on exit.

## `integration.sh` {#integration}

```sh
sh scripts/integration.sh
```

Builds the binaries and the session helper in a temporary directory, copies the fixture
files and reference clients, fetches Maven and PySpark dependencies, and starts Spark
Connect 4.1.3 on an ephemeral local port. The server and its process are cleaned up on
exit, including after a failed check. It is the only script that needs a JVM, Maven,
Python and network access. Run it after changing `spark/`, `apps/bspark`, the examples
that the guide quotes, or the test harness in `tests/`.

## `check.sh` {#check}

```sh
sh scripts/check.sh
```

Runs `lint.sh`, `test.sh`, `check-types.sh` and `integration.sh` in that order and stops
at the first failure. CI splits the same checks across jobs on the pinned version.
The daily compatibility job runs the full command against Blood's latest release.
