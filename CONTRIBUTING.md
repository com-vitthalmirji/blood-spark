# Contributing

## Before a pull request, an issue

Open an issue first: what's broken, or what you want to add, and why. That's where design
gets discussed before any code is written. A pull request references the issue it closes
(`Closes #123`).

## Making a change

You'll need [Blood](https://blood-lang.org), and for the full check, JDK 21, Maven and
Python 3 too.

```sh
git clone https://github.com/com-vitthalmirji/blood-spark.git
cd blood-spark
blood pkg fetch
sh scripts/check.sh
```

The focused checks are `sh scripts/lint.sh`, `sh scripts/test.sh`,
`sh scripts/check-types.sh`, `sh scripts/check-script-registry.sh` and
`sh scripts/integration.sh`. Run `sh scripts/check.sh` for all five. The full check lints `spark/`, `apps/bspark` and the examples, runs the tests on
both engines, and checks the whole [guide](https://blood-spark.dev/) against a real
local Spark Connect server - including the PySpark and Scala Spark Connect clients. Run
it after any change to `spark/`, `apps/bspark` or their public contract, and again before
opening a pull request. It needs JDK 21, Maven and Python 3 too. See the
[scripts reference](https://blood-spark.dev/reference/scripts) and
[contributing guide](https://blood-spark.dev/project/contributing).

Changing `docs/`? `cd docs && npm ci && npm run dev` builds the API reference from live
compiler output and serves the site locally.

## Check the Spark Connect protocol

When changing `spark/schema` or `spark/src/generated`, run this separate
check from the repository root with Git and Blood 0.0.25 installed.

```sh
sh scripts/check-proto.sh
```

The script fetches the pinned Blood commit from GitHub into a temporary
directory, builds `bproto` and checks every schema input against the generated
files and manifest. A mismatch exits with an error and leaves your files alone.

We verified that Blood v0.0.25 reproduces the current files. Keep the
per-service `SparkConnectServiceMethodDesc` until the next schema update.
Moving to the shared `proto.MethodDesc` changes the generated API and should
be reviewed with the corresponding runtime version.

To regenerate, build `bproto.main` at the commit pinned in
[`scripts/check-proto.sh`](scripts/check-proto.sh) and put the resulting
`bproto` on your PATH. From the repository root, run

```sh
(cd spark/schema && bproto generate --out ../src/generated --proto-path . --grpc \
  google/protobuf/*.proto spark/connect/*.proto)
sh scripts/check-proto.sh
git diff -- spark/src/generated
```

## What a pull request should look like

- One focused change, with its own tests, scoped to the issue it closes.
- A one-line title and a one- or two-line description: what changed, and `Closes #123`.
- `sh scripts/check.sh` passing, or the relevant script(s) if your change doesn't touch
  `spark/` or `apps/bspark`.

## Commit messages

Every commit on `main` is read by an automated tagger, so each one needs a
[Conventional Commits](https://www.conventionalcommits.org/) prefix: `feat:`, `fix:`,
`docs:`, `chore:`, `refactor:`, `perf:`, `test:`, `build:`, `ci:` or `revert:`, followed by
one line describing the change. `feat:` ships a minor release, the rest a patch; use
`feat!:`/`fix!:` only for an intentional breaking change, since that ships a major one.

## License

By contributing, you agree your contribution is licensed under this repository's
[MIT license](LICENSE).
