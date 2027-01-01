---
title: Installation
description: Install bspark with Homebrew, a Linux release package or a source build.
---

# Installation

`bspark` is the command line for running SQL against a Spark Connect server. Start a
server with Docker in the [5-minute guide](./getting-started), or point `bspark` at an
existing one with `--host` and `--port`.

## Homebrew

For Apple silicon on macOS 15 or later, or Linux x86_64:

```sh
brew tap com-vitthalmirji/blood-spark https://github.com/com-vitthalmirji/blood-spark.git
brew install com-vitthalmirji/blood-spark/bspark
```

This installs `bspark`. An existing Blood installation stays in place.

## Linux without Homebrew

Download and verify the release package in a fresh directory. The installer uses
`~/.local` by default.

```sh
base=https://github.com/com-vitthalmirji/blood-spark/releases/latest/download
file=bspark-linux-x86_64.tar.gz
curl -fLO "$base/$file"
curl -fLO "$base/$file.sha256"
sha256sum -c "$file.sha256" &&
  tar -xzf "$file" &&
  ./bspark-linux-x86_64/install.sh
export PATH="$HOME/.local/bin:$PATH"
```

Set `PREFIX` to install somewhere else:

```sh
PREFIX="$HOME/bin" ./bspark-linux-x86_64/install.sh
```

Run the same installer with `--remove` to uninstall it:

```sh
./bspark-linux-x86_64/install.sh --remove
```

The installer checks the package checksums, refuses to overwrite a `bspark` it did not
install, and places the license beside the binary under the prefix.

## Build from source

Install [Blood 0.0.30](https://github.com/anomalyco/blood/releases/tag/v0.0.30) and put
it on your `PATH` or in `$HOME/.blood/bin`. On Linux arm64 use Clang 18 or newer.
On macOS arm64 use Apple Clang 17 or newer, or upstream Clang 18 or newer.

Clone the repository and build the CLI:

```sh
git clone https://github.com/com-vitthalmirji/blood-spark.git
cd blood-spark
blood pkg fetch
mkdir -p build
blood build bspark.main --release -o build/bspark
export PATH="$PWD/build:$PATH"
```

`blood pkg fetch` downloads the packages pinned in `package.lock`. Build the example
programs the same way, for example
`blood build word_count.main --release -o build/word_count`.

## Next

Run `bspark --help` for the command list, then continue with the
[5-minute guide](./getting-started) to start Spark, run a query and build the same query
in Blood. For the Blood library in your own project, see the
[starter manifest](./getting-started#first-query).
