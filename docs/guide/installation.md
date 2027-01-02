---
title: Installation
description: Install bspark with Homebrew, a Linux release package or a source build.
---

# Installation

Choose the path that fits what you want to run.

| Goal | Start here | Blood compiler |
| --- | --- | --- |
| Run SQL in a terminal | [Homebrew](#homebrew) or [Linux archive](#linux-without-homebrew) | None |
| Write a standalone Blood program | [Released starter](./getting-started#first-query) with v0.3.0 | 0.0.28 |
| Use typed rows, joins or `union_by_name` | [Build from source](#build-from-source) | 0.0.30 |

Each path needs a Spark Connect server. The [quick start](./getting-started)
runs one locally with Docker.

## Homebrew

Use Homebrew on Apple silicon with macOS 15 or later, or Linux x86-64.

```sh
brew tap com-vitthalmirji/blood-spark https://github.com/com-vitthalmirji/blood-spark.git
brew install com-vitthalmirji/blood-spark/bspark
```

This installs `bspark`. Continue with [your first query](./getting-started#run-sql) if Spark is running.

## Linux without Homebrew

Download and verify the release package in a fresh directory. The installer uses
`~/.local` by default.

```sh
base=https://github.com/com-vitthalmirji/blood-spark/releases/latest/download
file=bspark-linux-x86_64.tar.gz
curl -fLO "$base/$file" &&
  curl -fLO "$base/$file.sha256" &&
  sha256sum -c "$file.sha256" &&
  tar -xzf "$file" &&
  ./bspark-linux-x86_64/install.sh
export PATH="$HOME/.local/bin:$PATH"
```

For a custom installation, set `PREFIX` and add its `bin` directory to your PATH.

```sh
PREFIX="$HOME/tools" ./bspark-linux-x86_64/install.sh
export PATH="$HOME/tools/bin:$PATH"
```

To uninstall, run the command below. If you set `PREFIX`, use the same value again.

```sh
./bspark-linux-x86_64/install.sh --remove
```

The installer checks the package checksums, refuses to overwrite a `bspark` it did not
install, and places the license beside the binary under the prefix.

## Build from source

You need Git and a C toolchain. On Linux arm64 use Clang 18 or newer.
On macOS arm64 use Apple Clang 17 or newer, or upstream Clang 18 or newer.

If you already use the Blood launcher, run `blood toolchain install 0.0.30`.
Otherwise install [Blood 0.0.30](https://github.com/anomalyco/blood/releases/tag/v0.0.30)
and add `$HOME/.blood/bin` to your PATH.

Clone the repository and build the CLI. Keep this terminal open for the examples.

```sh
git clone https://github.com/com-vitthalmirji/blood-spark.git
cd blood-spark
blood pkg fetch
mkdir -p build
blood build bspark.main --release -o build/bspark
export PATH="$PWD/build:$PATH"
```

`blood pkg fetch` downloads the packages pinned in `package.lock`. Build the example
programs from the checkout root. For example, run `blood run orders.main`
with the [demo server](./getting-started) running.

## Next

Run `bspark --help` for the command list, then continue with the
[5-minute guide](./getting-started) to start Spark, run a query and build the same query
in Blood. For the Blood library in your own project, see the
[starter manifest](./getting-started#first-query).
