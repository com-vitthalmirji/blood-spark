---
title: Contributing
description: How to set up blood-spark, run the checks, open an issue and send a pull request.
---

# Contributing

## Open an issue first

Open an issue for what is broken or what you want to add, and explain why. That is where
design gets discussed before code is written. A pull request references the issue it
closes (`Closes #123`).

## Setting up

You need [Blood](https://blood-lang.org) 0.0.30 on your `PATH` or in `$HOME/.blood/bin`.
The full check also needs JDK 21, Maven and Python 3.

```sh
git clone https://github.com/com-vitthalmirji/blood-spark.git
cd blood-spark
blood pkg fetch
```

The workspace pins its toolchain in `workspace.blood` and its packages in `package.lock`.
To build the CLI and examples:

```sh
blood build bspark.main -o ./bspark
blood build word_count.main -o ./word_count
blood build reading_files.main -o ./reading_files
```

## Running the checks

Run the smallest check that covers your change, then the full check before opening a pull
request:

```sh
sh scripts/lint.sh                         # Blood linter
sh scripts/test.sh native                  # unit tests, native engine
sh scripts/test.sh vm                      # unit tests, VM engine
sh scripts/check-types.sh                  # compile-time type-rejection probes
sh scripts/check-script-registry.sh        # script headers and reference table
sh scripts/check-packaging.sh              # formula and installer behavior
sh scripts/integration.sh                  # live Spark Connect suite
sh scripts/check.sh                        # all of the above
```

[Scripts](/reference/scripts) describes each command and what it needs.
[Testing](/project/testing) describes what each layer proves. `tests/run.sh` remains as an
alias for `scripts/check.sh`.

The integration suite starts a local Spark Connect server on an ephemeral port and needs
network access for its Maven and PySpark dependencies. It requires JDK 21, Maven and
Python 3. See [Getting started](/guide/getting-started) for a Docker Spark Connect server
of your own.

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
- Public API changes stay idiomatic Blood and document failure behavior and limits.

## Commit messages

Every commit on `main` is read by an automated tagger, so each needs a
[Conventional Commits](https://www.conventionalcommits.org/) prefix: `feat:`, `fix:`,
`docs:`, `chore:`, `refactor:`, `perf:`, `test:`, `build:`, `ci:` or `revert:`, followed
by one line describing the change. `feat:` ships a minor release, the rest a patch; use
`feat!:`/`fix!:` only for an intentional breaking change, since that ships a major one.

## CI

The workflows install the Blood version pinned in `workspace.blood` through
`.github/actions/setup-blood`; `blood-compat.yml` passes `latest` to the same action.
For the pinned version the action verifies the installer and host archive against the
sums in `.github/actions/setup/blood-toolchain.sha256` on Linux, macOS and Windows. The
daily `latest` check does not use the committed checksums.

- `ci.yml` checks the script registry and packaging on every run. For code changes it
  runs lint, both test engines, type checks and the live-server suite on the pinned
  version. Changes under `tests/` count because the live suite uses the fixtures
  and reference clients.
- Changes limited to `docs/`, Markdown or `.gitignore` skip the expensive steps.
  A PR can also reuse its own passing result for identical code inputs. Both
  required test names still appear. Open either job to see whether it ran
  Blood or reported unchanged inputs. Only a successful live run can save
  a new cache marker.
- PRs changing setup actions or `workspace.blood` also check the installation on Windows.
- `blood-compat.yml` refreshes the package lock in a temporary checkout and runs the same
  checks against the latest Blood release daily. A failure opens a tracking issue
  without blocking merges.
- `docs.yml` builds the VitePress site and deploys it to GitHub Pages from `main`.
- `auto-tag.yml` creates semantic version tags from Conventional Commits.
- `release.yml` builds `bspark` packages and example binaries from source for a tag, then
  pushes a `release/homebrew-<tag>` branch with the new formula checksums. Open the pull
  request from the link in the run summary and merge it; Homebrew serves the previous
  release until then.
- Dependabot proposes grouped weekly updates for GitHub Actions and the docs npm
  dependencies.

## Other ways to help

Pick an item from the [roadmap](/project/roadmap), report what was unclear in the guide,
or [sponsor the project](/sponsor) to fund CI and roadmap work.

## License

By contributing, you agree your contribution is licensed under this repository's
[MIT license](https://github.com/com-vitthalmirji/blood-spark/blob/main/LICENSE).
