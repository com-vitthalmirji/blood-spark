---
title: Contributing
description: How to set up blood-spark, run the checks, open an issue and send a pull request.
---

# Contributing

## Before a pull request, an issue

Open an issue first: what is broken, or what you want to add, and why. That is where
design gets discussed before any code is written. A pull request references the issue it
closes (`Closes #123`).

## Setting up

You need [Blood](https://blood-lang.org) 0.0.26 on your `PATH` or in
`$HOME/.blood/bin`. The full check also needs JDK 21, Maven and Python 3.

```sh
git clone https://github.com/com-vitthalmirji/blood-spark.git
cd blood-spark
blood pkg fetch
```

The workspace pins its toolchain in `workspace.blood` and its packages in
`package.lock`. To build the CLI and the examples:

```sh
blood build bspark.main -o ./bspark
blood build word_count.main -o ./word_count
blood build reading_files.main -o ./reading_files
```

## Running the checks

Run the smallest check that covers your change, then the full check before opening a
pull request:

```sh
sh scripts/lint.sh          # Blood linter
sh scripts/test.sh native   # unit tests, native engine
sh scripts/test.sh vm       # unit tests, VM engine
sh scripts/check-types.sh   # compile-time type-rejection probes
sh scripts/check-script-registry.sh  # script headers and reference table
sh scripts/integration.sh   # live Spark Connect suite
sh scripts/check.sh         # all of the above
```

[Scripts](/reference/scripts) describes what each command does and what it needs.
[Testing](/project/testing) describes what each layer proves.
`tests/run.sh` is kept as an alias for `scripts/check.sh`.

The integration suite starts a local Spark Connect server on an ephemeral port and needs
network access to download its Maven and PySpark dependencies. It requires JDK 21,
Maven and Python 3; see [Getting started](/guide/getting-started) for a Docker Spark
Connect server of your own.

## Changing the docs

`docs/` is a VitePress site. Its API reference is generated from live compiler output by
`docs/scripts/build-api.mjs`, so it is not checked in:

```sh
cd docs
npm ci
npm run dev
```

Run `npm run build` before pushing doc changes. The Docs workflow builds the site and
checks that the build leaves no unignored files in the checkout.

## What a pull request should look like

- One focused change, with its own tests, scoped to the issue it closes.
- A one-line title and a one- or two-line description: what changed, and `Closes #123`.
- The relevant check passing, or all of `sh scripts/check.sh` when the change touches
  `spark/`, `apps/bspark` or their public contract.
- Public API changes stay idiomatic Blood and document their failure behavior and limits.

## Commit messages

Every commit on `main` is read by an automated tagger, so each one needs a
[Conventional Commits](https://www.conventionalcommits.org/) prefix: `feat:`, `fix:`,
`docs:`, `chore:`, `refactor:`, `perf:`, `test:`, `build:`, `ci:` or `revert:`,
followed by one line describing the change. `feat:` ships a minor release, the rest a
patch; use `feat!:` or `fix!:` only for an intentional breaking change, since that
ships a major one.

## CI

The workflows install the Blood version pinned in `workspace.blood` through
`.github/actions/setup-blood`; `blood-compat.yml` passes `latest` to the same action.
For the pinned version the action verifies the installer and the host archive against
the sums in `.github/actions/setup/blood-toolchain.sha256` on Linux, macOS, and
Windows. The daily `latest` check does not use the committed checksums.

- `ci.yml` checks the script registry on every run. For code changes it runs lint,
  both test engines, type checks and the live-server suite on the pinned version.
  CI compares the whole branch push or the PR merge result against its base.
  Changes limited to `docs/`, Markdown or `.gitignore` skip those jobs. Changes
  under `tests/` count because the live suite uses the fixtures and reference clients.
  A PR can reuse its own passing result when all tracked inputs outside those
  exclusions are unchanged. Run CI manually to bypass the cache.
- PRs changing setup actions or `workspace.blood` also check the installation
  on Windows. This check runs independently of the test cache.
- `blood-compat.yml` runs the same checks against Blood's latest release daily and
  flags a break in one tracking issue without blocking merges.
- `docs.yml` builds the VitePress site and deploys it to GitHub Pages from `main`.
- `auto-tag.yml` creates semantic version tags from Conventional Commits.
- `release.yml` builds `bspark` and the example binaries from source for a tag.
- Dependabot proposes grouped weekly updates for GitHub Actions and the docs npm
  dependencies.

## License

By contributing, you agree your contribution is licensed under this repository's
[MIT license](https://github.com/com-vitthalmirji/blood-spark/blob/main/LICENSE).
