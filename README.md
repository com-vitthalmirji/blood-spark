<div align="center">

<a href="https://blood-spark.dev/">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/public/logo-dark.svg">
    <img src="docs/public/logo.svg" alt="blood-spark" width="220">
  </picture>
</a>

# blood-spark

Talk to [Apache Spark](https://spark.apache.org) from [Blood](https://blood-lang.org), entirely
in Blood. `spark/` is the first Spark Connect client written for Blood. It opens a real gRPC
connection straight to a Spark Connect server and speaks the protocol itself, with no
subprocess in the path. `bspark` is its command line.

[![Docs](https://github.com/com-vitthalmirji/blood-spark/actions/workflows/docs.yml/badge.svg?branch=main)](https://github.com/com-vitthalmirji/blood-spark/actions/workflows/docs.yml)
[![CI](https://github.com/com-vitthalmirji/blood-spark/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/com-vitthalmirji/blood-spark/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/com-vitthalmirji/blood-spark?color=ed1525)](https://github.com/com-vitthalmirji/blood-spark/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-ed1525)](LICENSE)
[![Blood 0.0.28](https://img.shields.io/badge/Blood-0.0.28-ed1525)](https://github.com/anomalyco/blood)
[![HOL Blood scan](https://img.shields.io/endpoint?url=https%3A%2F%2Fhol.org%2Fapi%2Fregistry%2Fbadges%2Fblood%2Fawesome-blood-spark)](https://hol.org/registry/blood-lang/awesome-blood-spark/trust?utm_source=hol_marketplace&utm_medium=blood_badge&utm_campaign=blood&utm_content=awesome-blood-spark&utm_term=awesome_blood)
[![Listed on blood.so](https://blood.so/badges/com-vitthalmirji--blood-spark.svg)](https://blood.so/project/com-vitthalmirji--blood-spark/?utm_source=github&utm_medium=badge)
[![BloodPkg](https://bloodpkg.org/badge/com-vitthalmirji/blood-spark.svg)](https://bloodpkg.org/pkg/com-vitthalmirji/blood-spark/)

**[Try it in 5 minutes](https://blood-spark.dev/guide/getting-started) |
[API reference](https://blood-spark.dev/api/) |
[Sponsor](https://blood-spark.dev/sponsor)**

</div>

## Install

### Homebrew

Use this repository as the tap on **Apple silicon with macOS 15 or later** or
**Linux x86_64**:

```sh
brew tap com-vitthalmirji/blood-spark https://github.com/com-vitthalmirji/blood-spark.git
brew install com-vitthalmirji/blood-spark/bspark
```

This installs `bspark` and leaves any existing Blood installation in place.

### Linux without Homebrew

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

Set `PREFIX` to change the install directory. Run
`./bspark-linux-x86_64/install.sh --remove` to uninstall a matching release.

### Build from source

Install [Blood 0.0.28](https://github.com/anomalyco/blood/releases/tag/v0.0.28). Keep
it on your `PATH` or in `$HOME/.blood/bin`.

```sh
git clone https://github.com/com-vitthalmirji/blood-spark.git
cd blood-spark
blood pkg fetch
mkdir -p build
blood build bspark.main --release -o build/bspark
export PATH="$PWD/build:$PATH"
```

## Try it in 5 minutes

Spark can generate the data for your first query. If you already have
`bspark` and a running Spark Connect server, [skip to the queries](#run-sql).

### 1. Start Spark

Use a terminal on macOS with Apple silicon or Linux on x86-64 or ARM64.
You'll need Docker, Git, curl and a working C toolchain. Skip the Docker
command if you already have Spark Connect at `127.0.0.1:15002`.

```sh
docker run -d --rm --name bspark-demo -p 127.0.0.1:15002:15002 \
  -e SPARK_NO_DAEMONIZE=true apache/spark:4.1.3-java21-python3 \
  /opt/spark/sbin/start-connect-server.sh
```

### 2. Build bspark

If you installed `bspark` with Homebrew or a release package above, skip to
[Run SQL](#run-sql). Otherwise keep the same terminal open. Skip the first three
lines if Blood 0.0.28 is already on your PATH. The first setup downloads the
packages listed in the lock file.

```sh
curl -fsSL https://raw.githubusercontent.com/anomalyco/blood/v0.0.28/tools/install/install.sh -o install-blood.sh
sh install-blood.sh --version 0.0.28
export PATH="$HOME/.blood/bin:$PATH"

git clone --depth 1 https://github.com/com-vitthalmirji/blood-spark.git
cd blood-spark
blood pkg fetch
mkdir -p build
blood build bspark.main -o build/bspark
export PATH="$PWD/build:$PATH"
```

### Run SQL

Wait for `Spark Connect server started` in `docker logs bspark-demo` if
you used Docker.

```sh
bspark scalar "SELECT sum(id) FROM range(10)"
```

Spark generates the integers 0 through 9. Their sum is **45**.
Use `sql` to see several rows and columns.

```sh
bspark sql "SELECT id, id * 10 AS v FROM range(3)"
```

```text
0   0
1   10
2   20
```

### Run the same query in Blood

Build the same two columns in Blood. Spark runs the query when you call
`collect`. The result comes back as rows of `spark.Cell` values.

```blood
let rows = spark.with_client<Vec<Vec<spark.Cell>>>("127.0.0.1", 15002u16) { client =>
    spark.query("SELECT id FROM range(3)")?
        .select(["id", "id * 10 AS v"])
        .order_by([spark.col("id")])
        .collect(mut client)?
}?
```

[Run the complete program](https://blood-spark.dev/guide/getting-started#first-query)
or [open the source](examples/first_query/main.blood). Keep the demo server running.

### Let the row choose the columns

From a checkout of `main` with the demo server running, try an order whose
payload alone exceeds the 1 MiB read limit. Ask Spark for just two fields.

```blood
@derive(spark.Row)
priv struct Order { id: i64, cents: i64 }

// Inside a client session
let rows = orders.filter_expr(Order.columns().cents.gt_value(100i64))
    .collect_projected<Order>(mut client)?
```

```sh
blood run orders.main
```

```text
Order 2: 200 cents
Order 3: 300 cents
```

[Try changing the threshold](examples/orders/main.blood). The example needs
Blood 0.0.28 and is newer than v0.3.0. Use `collect_into` when you want extra
or reordered columns to fail the read.

When you are done, run `docker stop bspark-demo`.

## Architecture

blood-spark is the client side. Apache Spark is the engine that does the actual work.

```mermaid
flowchart LR
    subgraph client["Your side (Blood process)"]
        q["Query intent<br/>SQL or DataFrame-style API"]
        sdk["🩸 blood-spark client<br/>(API / SDK in Blood)"]
    end
    subgraph server["Apache Spark server"]
        sc["Spark Connect endpoint<br/>(protocol boundary)"]
        eng["Spark engine<br/>(plans, optimizes, runs)"]
    end

    q --> sdk
    sdk <-->|"Spark Connect over gRPC<br/>plan out, Arrow back"| sc
    sc <--> eng
```

The query is expressed in Blood, either as SQL text or as DataFrame-style steps like
`select`, `filter` and `group_by`. blood-spark turns that intent into a Spark Connect plan
and sends it over gRPC. The Spark Connect endpoint is the boundary on the Spark side;
behind it sits the Spark engine that plans, optimizes and runs the work. Results come back
as Apache Arrow batches, which blood-spark decodes into Blood values.

Everything inside `spark/` and `apps/bspark` is Blood: `pkg/grpc` for HTTP/2 and gRPC
framing, `pkg/proto` and `apps/bproto` for Protobuf code generated straight from Spark
Connect's real schema, and `pkg/arrow` for decoding the Arrow batches Spark sends back.

## Repository layout

| Path | What it is |
|---|---|
| `spark/` | The `spark` library: `relation.blood`, generated protocol code under `src/generated/`, Spark Connect's `.proto` schema and colocated `*_tests.blood` tests |
| `apps/bspark/` | The `bspark` command line over the `spark` library |
| `examples/` | Standalone Blood programs including [batch](examples/batch/main.blood), `first_query`, `job_counts`, `orders`, `payout`, `reading_files` and `word_count` |
| `fixtures/` | SQL, CSV and text inputs for the integration suite |
| `tests/` | Integration harness assets: Scala and Python reference clients, the session helper and Maven poms |
| `scripts/` | Focused checks: lint, unit tests on both engines, type-rejection probes and the live-server suite |
| `packaging/` | Release archive, standalone installer and Homebrew formula update scripts |
| `Formula/` | Homebrew formula updated with each release |
| `docs/` | The VitePress site. `docs/api/` is generated and not checked in |
| `.github/` | CI workflows, the Blood setup action and the Dependabot config |

See [Architecture](https://blood-spark.dev/project/architecture),
[Testing](https://blood-spark.dev/project/testing),
[Limits](https://blood-spark.dev/project/limits) and
[Scripts](https://blood-spark.dev/reference/scripts) for the details.

## API reference

The published [API reference](https://blood-spark.dev/api/) is
generated straight from the same doc comments on every push, so it never drifts from the
code. The public API is the `spark` library (`spark/relation.blood`) and the `bspark` CLI
(`apps/bspark/main.blood`); everything under `spark/src/generated/` is generated and not
meant to be read directly. Working from a local checkout, Blood's own convention is to
query live docs instead of hand-maintaining a copy, so do the same here:

```sh
blood map spark/relation.blood apps/bspark/main.blood --docs
blood show --docs spark.Query.collect
```

The [Guide](https://blood-spark.dev/guide/getting-started) walks you through your first
query, from the command line to a standalone Blood program.

## Sponsor blood-spark

blood-spark is an independent, MIT-licensed project. Sponsorship funds real Spark Connect
CI, Blood and Spark compatibility checks, documentation and the open work on the
[roadmap](https://blood-spark.dev/project/roadmap).

See [Sponsor blood-spark](https://blood-spark.dev/sponsor), or email
hello@blood-spark.dev with the subject `Sponsoring blood-spark`.

## Run the checks

```sh
sh scripts/lint.sh          # Blood linter
sh scripts/test.sh          # unit tests on native and VM
sh scripts/check-types.sh   # compile-time type-rejection probes
sh scripts/check-packaging.sh  # release archives and installer
sh scripts/check.sh         # all of the above plus the live Spark Connect suite
```

`scripts/check.sh` builds the library, CLI and workspace examples, runs the library's
tests on both engines, starts a local Spark Connect server on an ephemeral port, and
checks the examples from the [Guide](https://blood-spark.dev/) against it - including the
PySpark and Scala Spark Connect clients, and an interrupted connection. Needs Blood, JDK 21,
Maven and Python 3 on PATH. See [Scripts](https://blood-spark.dev/reference/scripts) for
each command. `tests/run.sh` is a compatibility alias that calls `scripts/check.sh`.

---

Questions that don't fit a GitHub issue or discussion: hello@blood-spark.dev.

Not affiliated with, endorsed by, or sponsored by the Apache Software Foundation or Anomaly.
Apache Spark and Blood are trademarks of their respective owners.
