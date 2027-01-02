<div align="center">

<a href="https://blood-spark.dev/">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/public/logo-dark.svg">
    <img src="docs/public/logo.svg" alt="blood-spark" width="220">
  </picture>
</a>

# blood-spark

Talk to [Apache Spark](https://spark.apache.org) from [Blood](https://blood-lang.org), entirely
in Blood. `spark/` opens a real gRPC connection straight to a Spark Connect server
and speaks the protocol itself, with no subprocess in the path. `bspark` is its command line.

[![Docs](https://github.com/com-vitthalmirji/blood-spark/actions/workflows/docs.yml/badge.svg?branch=main)](https://github.com/com-vitthalmirji/blood-spark/actions/workflows/docs.yml)
[![CI](https://github.com/com-vitthalmirji/blood-spark/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/com-vitthalmirji/blood-spark/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/com-vitthalmirji/blood-spark?color=ed1525)](https://github.com/com-vitthalmirji/blood-spark/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-ed1525)](LICENSE)
[![Blood on main 0.0.30](https://img.shields.io/badge/Blood_on_main-0.0.30-ed1525)](https://github.com/anomalyco/blood)
[![HOL Blood scan](https://img.shields.io/endpoint?url=https%3A%2F%2Fhol.org%2Fapi%2Fregistry%2Fbadges%2Fblood%2Fawesome-blood-spark)](https://hol.org/registry/blood-lang/awesome-blood-spark/trust?utm_source=hol_marketplace&utm_medium=blood_badge&utm_campaign=blood&utm_content=awesome-blood-spark&utm_term=awesome_blood)
[![Listed on blood.so](https://blood.so/badges/com-vitthalmirji--blood-spark.svg)](https://blood.so/project/com-vitthalmirji--blood-spark/?utm_source=github&utm_medium=badge)

**[Try it in 5 minutes](https://blood-spark.dev/guide/getting-started) |
[API reference](https://blood-spark.dev/api/) |
[Sponsor](https://blood-spark.dev/sponsor)**

</div>

## Try it in 5 minutes

Add ten numbers, then build a small table and filter it. Spark generates
the data, so you can start without a file or a cloud account.

You need Docker and a terminal. The prebuilt CLI runs without a Blood
compiler or local JVM. The first image download can take longer than five minutes.

### 1. Install bspark

Use Homebrew on Apple silicon with macOS 15 or later, or Linux x86-64.

```sh
brew tap com-vitthalmirji/blood-spark https://github.com/com-vitthalmirji/blood-spark.git
brew install com-vitthalmirji/blood-spark/bspark
```

Already have `bspark` and Spark Connect? [Run the first query](#3-get-your-first-result). For [Linux without Homebrew](https://blood-spark.dev/guide/installation#linux-without-homebrew)
or a [source build](https://blood-spark.dev/guide/installation#build-from-source), follow the installation guide and come back here.

### 2. Start Spark

Skip this step if you already have Spark Connect at `127.0.0.1:15002`.

```sh
docker run -d --rm --name bspark-demo -p 127.0.0.1:15002:15002 \
  -e SPARK_NO_DAEMONIZE=true apache/spark:4.1.3-java21-python3 \
  /opt/spark/sbin/start-connect-server.sh
```

Check `docker logs bspark-demo` for `Spark Connect server started`. The client
uses plaintext, so keep the demo on localhost.

### 3. Get your first result

```sh
bspark scalar "SELECT sum(id) FROM range(10)"
```

Expect **45**. Spark adds 0 through 9. Use `scalar` for one integer or null.
Switch to `sql` for rows.

```sh
bspark sql "SELECT id, id * 10 AS v FROM range(3) ORDER BY id"
```

```text
0   0
1   10
2   20
```

### 4. Make it yours

Which row disappears if you keep only the even IDs?

```sh
bspark sql "SELECT id, id * 10 AS v FROM range(3) WHERE id % 2 = 0 ORDER BY id"
```

```text
0   0
2   20
```

You just ran a filter, a calculation and a sort on Spark. If you started the
demo, run `docker stop bspark-demo` to remove it, or leave it running for Blood.

## Run the same query in Blood

Build the plan locally. Only `collect` sends this query to Spark.

```blood
let rows = spark.with_client<Vec<Vec<spark.Cell>>>("127.0.0.1", 15002u16) { client =>
    spark.query("SELECT id FROM range(3)")?
        .select(["id", "id * 10 AS v"])
        .order_by([spark.col("id")])
        .collect(mut client)?
}?
```

[Run the complete program](https://blood-spark.dev/guide/getting-started#first-query)
and add the filter with one line. The [starter](examples/first_query) uses
**blood-spark v0.3.0 and Blood 0.0.28**.

## Where next?

- [Count words in Blood, Python and Scala](https://blood-spark.dev/#word-count-the-same-server-three-clients) on one Spark Connect server.
- [Rank failed jobs](https://blood-spark.dev/guide/examples#which-two-jobs-failed-most-often) from a CSV.
- [Try typed rows](https://blood-spark.dev/guide/queries#let-the-row-choose-the-columns) to read two fields from an order with a large payload.

The [API reference](https://blood-spark.dev/api/) and workspace examples follow
`main` (Blood 0.0.30). Features such as `collect_projected` and `union_by_name`
need a [source checkout](https://blood-spark.dev/guide/installation#build-from-source).
The project is pre-alpha. Check [limits](https://blood-spark.dev/project/limits)
before choosing a workload.

## How it works

The Blood client sends a query plan over gRPC. Spark runs it and returns
Arrow batches. Reads stop with an error above 100 rows or 1 MiB of Arrow IPC
data. For larger results, [save the full batch on Spark](https://blood-spark.dev/guide/queries#save-a-batch-and-preview-two-rows)
and collect a small preview.

[Architecture](https://blood-spark.dev/project/architecture) |
[Contributing](https://blood-spark.dev/project/contributing) |
[Testing](https://blood-spark.dev/project/testing)

## Sponsor blood-spark

blood-spark is an independent, MIT-licensed project. Sponsorship funds real Spark Connect
CI, Blood and Spark compatibility checks, documentation and the open work on the
[roadmap](https://blood-spark.dev/project/roadmap).

See [Sponsor blood-spark](https://blood-spark.dev/sponsor), or email
hello@blood-spark.dev with the subject `Sponsoring blood-spark`.

## Run the checks

From a source checkout with Blood 0.0.30 on your PATH, run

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
