# Contributing

## Start with an issue

Open an issue first: what is broken, or what you want to add, and why. That is where design
gets discussed before code is written. A pull request references the issue it closes
(`Closes #123`).

## Make a change

You need [Blood](https://blood-lang.org), and for the full check, JDK 21, Maven and
Python 3 too.

```sh
git clone https://github.com/com-vitthalmirji/blood-spark.git
cd blood-spark
blood pkg fetch
blood build bspark.main -o ./bspark
```

Run the focused check for your change, or the full suite before opening a pull request:

```sh
sh scripts/check.sh
```

The full check lints the workspace, runs tests on both Blood engines, checks type
rejection, verifies the script table and runs the guide against a live Spark Connect
server. It is required when touching `spark/`, `apps/bspark` or their public contract.
The [contributing guide](https://blood-spark.dev/project/contributing) explains each
script, CI, and docs preview.

Changing `docs/`? `cd docs && npm ci && npm run dev` builds the API reference and serves
the site locally. Run `npm run build` before pushing.

## Pull requests

- One focused change, with its own tests, scoped to the issue it closes.
- A one-line title and a one- or two-line description: what changed, and `Closes #123`.
- The relevant check passing, or all of `sh scripts/check.sh` when the change touches code
  or its public contract.

## Commit messages

Prefix every commit with a [Conventional Commits](https://www.conventionalcommits.org/)
type: `feat:`, `fix:`, `docs:`, `chore:`, `refactor:`, `perf:`, `test:`, `build:`, `ci:`
or `revert:`, followed by one line describing the change. `feat:` ships a minor release,
the rest a patch; use `feat!:`/`fix!:` only for an intentional breaking change.

## Other ways to help

Pick an item from the [roadmap](https://blood-spark.dev/project/roadmap), report unclear
docs, or [sponsor the project](https://blood-spark.dev/sponsor).

## License

By contributing, you agree your contribution is licensed under this repository's
[MIT license](LICENSE).
