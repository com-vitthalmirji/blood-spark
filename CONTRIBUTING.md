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
sh tests/run.sh
```

`tests/run.sh` builds `spark/` and `apps/bspark`, lints both, runs the library's tests on
both engines, starts a real local Spark Connect server, and checks the whole
[guide](https://com-vitthalmirji.github.io/blood-spark/) against it - including the PySpark
and Scala Spark Connect clients. Run it after any change to `spark/`, `apps/bspark` or
their public contract, and again before opening a pull request. Needs JDK 21, Maven and
Python 3 too.

Changing `docs/`? `cd docs && npm ci && npm run dev` builds the API reference from live
compiler output and serves the site locally.

## What a pull request should look like

- One focused change, with its own tests, scoped to the issue it closes.
- A one-line title and a one- or two-line description: what changed, and `Closes #123`.
- `sh tests/run.sh` passing, or the relevant part of it if your change doesn't touch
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
