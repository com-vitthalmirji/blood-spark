---
title: Scripts
description: What each shell script in blood-spark runs, what it needs, and how to choose the smallest check for a change.
---

# Scripts

The checks live in `scripts/` as small POSIX shell scripts. Each one changes to the
repository root before running. Scripts that call Blood add `$HOME/.blood/bin` to `PATH`.

Give each script one `# Purpose:`, `# Needs:` and `# Run:` header. Run
`sh scripts/generate-script-docs.sh` and replace the table between the markers
below with its output. Run `sh scripts/check-script-registry.sh` to verify it.
CI checks this table even on documentation-only changes.

`tests/run.sh` is a compatibility alias that calls `scripts/check.sh`.

<!-- generated-table:start -->
| Script | What it does | Needs |
|---|---|---|
| `scripts/check-packaging.sh` | Checks packaging script syntax, installer behavior and Homebrew formula publishing. | shell, git, tar, gzip, awk and Ruby. |
| `scripts/check-script-registry.sh` | Checks script headers and the generated table against each other. | shell. |
| `scripts/check-types.sh` | Checks that the typed expression API rejects mismatched operands at compile time. | Blood on PATH or in $HOME/.blood/bin. |
| `scripts/check.sh` | Runs lint, both test engines, type checks, the script registry, packaging and the live Spark Connect suite. | Blood on PATH or in $HOME/.blood/bin, JDK 21, Maven and Python 3. |
| `scripts/generate-script-docs.sh` | Generates the script table in docs/reference/scripts.md. | shell. |
| `scripts/integration.sh` | Builds bspark, the library examples and the test helper programs, then runs the whole guide against a live local Spark Connect server on an ephemeral port. | Blood on PATH or in $HOME/.blood/bin, JDK 21, Maven and Python 3. |
| `scripts/lint.sh` | Lints the library, the CLI and the workspace examples. | Blood on PATH or in $HOME/.blood/bin. |
| `scripts/test.sh` | Runs the pure Blood tests in spark/ on the native engine and the VM. | Blood on PATH or in $HOME/.blood/bin. |
<!-- generated-table:end -->

[Testing](/project/testing) explains what each layer proves and what remains untested.
The workflows install Blood through [`.github/actions/setup-blood`](https://github.com/com-vitthalmirji/blood-spark/blob/main/.github/actions/setup-blood/action.yml), which reads the version from `workspace.blood` unless `version: latest` is passed.

For the pinned version the action verifies the installer and the host archive against
the sums in `.github/actions/setup/blood-toolchain.sha256` before running the installer.
Supported runners are Linux x64 and ARM64, macOS ARM64 and Windows x64.
Windows uses `install.ps1`. The action checks the installed binary's version
with `BLOOD_TOOLCHAIN=local`. The `latest` path skips the committed checksums.

## `lint.sh` {#lint}

```sh
sh scripts/lint.sh
```

Lints the Spark library, the CLI and the checkout examples listed in `scripts/lint.sh`.
To suppress advice on generated protobuf types, `blood-lint.json` disables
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
`spark`. Each probe writes an invalid caller in `apps/bspark/invalid.blood` and runs
`blood check`. The script checks the diagnostic for each case, including mixed
operand types, missing network access and invalid decimal declarations.
For example, comparing an instant with a local timestamp must produce
`type_mismatch` in `bspark.invalid_time`. A failure about argument ownership
would leave the type check untested. The temporary directory is removed on exit.

## `integration.sh` {#integration}

```sh
sh scripts/integration.sh
```

Builds the binaries and the session helper in a temporary directory, copies the fixture
files and reference clients, fetches Maven and PySpark dependencies, and starts Spark
Connect 4.1.3 on an ephemeral local port. The server and its process are cleaned up on
exit, including after a failed check. The live suite needs a JVM, Maven,
Python and network access. Run it after changing `spark/`, `apps/bspark`, the examples
that the guide quotes, or the test harness in `tests/`.

## `check.sh` {#check}

```sh
sh scripts/check.sh
```

Runs `lint.sh`, `test.sh`, `check-types.sh`, `check-script-registry.sh`,
`check-packaging.sh` and `integration.sh` in that order and stops at the first failure.
CI splits the same checks across jobs on the pinned version. Both engine
jobs report unchanged inputs on a documentation-only change or a cache hit.
Run `sh scripts/check.sh` locally to force a fresh run of the full suite.
See [CI](../project/contributing#ci) for the cache rules.
The daily compatibility job runs the full command against Blood's latest release.

## `check-packaging.sh` {#check-packaging}

```sh
sh scripts/check-packaging.sh
```

Checks the packaging shell scripts and the Homebrew formula syntax. It updates a temporary
formula twice from dummy archives to confirm that release checksums replace the previous
ones, then runs the installer and remover against a fake package for this host and checks
that an unrelated `bspark` is not overwritten. It also checks where Blood license notices
are copied from, and publishes the formula to a local origin that refuses pushes to `main`.

## `check-script-registry.sh` {#check-script-registry}

```sh
sh scripts/check-script-registry.sh
```

Compares the table between the `generated-table` markers in this page with the table
that `scripts/generate-script-docs.sh` produces from the script headers. It fails if a
script is missing from the documentation, if a row names a script that does not exist,
or if a script in `scripts/` lacks the `Purpose:`, `Needs:` or `Run:` header.

## `generate-script-docs.sh` {#generate-script-docs}

```sh
sh scripts/generate-script-docs.sh
```

Writes the script table from the `Purpose:`, `Needs:` and `Run:` headers of every script
in `scripts/`. The table in this page is generated by this command; the check above keeps
it in sync.
