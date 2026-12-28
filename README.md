<div align="center">

<a href="https://com-vitthalmirji.github.io/blood-spark/">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/public/logo-dark.svg">
    <img src="docs/public/logo.svg" alt="blood-spark" width="220">
  </picture>
</a>

# blood-spark

Talk to [Apache Spark](https://spark.apache.org) from [Blood](https://blood-lang.org), entirely
in Blood. `spark/` opens a real gRPC connection straight to a Spark Connect server and
speaks the protocol itself, with no subprocess in the path. `bspark` is its command line.

[![Docs](https://github.com/com-vitthalmirji/blood-spark/actions/workflows/docs.yml/badge.svg?branch=main)](https://github.com/com-vitthalmirji/blood-spark/actions/workflows/docs.yml)
[![CI](https://github.com/com-vitthalmirji/blood-spark/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/com-vitthalmirji/blood-spark/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/com-vitthalmirji/blood-spark?color=ed1525)](https://github.com/com-vitthalmirji/blood-spark/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-ed1525)](LICENSE)
[![Blood 0.0.25](https://img.shields.io/badge/Blood-0.0.25-ed1525)](https://github.com/anomalyco/blood)

**[Guide](https://com-vitthalmirji.github.io/blood-spark/) ·
[API reference](https://com-vitthalmirji.github.io/blood-spark/api/)**

</div>

## Try it in 5 minutes

Don't have a Spark Connect server reachable? Start a real one with Docker - about two
minutes on a cold pull, the same Spark version `tests/run.sh` itself tests against:

```sh
docker run -d --name spark-connect -p 15002:15002 -e SPARK_NO_DAEMONIZE=true \
  apache/spark:4.1.3-java21-python3 /opt/spark/sbin/start-connect-server.sh
```

Then download a prebuilt `bspark` for macOS (arm64) or Linux (x86_64) from the
[latest release](https://github.com/com-vitthalmirji/blood-spark/releases/latest) - no
Blood install needed:

```sh
host=$(uname -sm | tr ' ' '-' | tr '[:upper:]' '[:lower:]' | sed 's/darwin/macos/;s/x86_64\|amd64/x86_64/')
curl -fsSL "https://github.com/com-vitthalmirji/blood-spark/releases/latest/download/bspark-$host" -o bspark
chmod +x bspark
./bspark scalar "SELECT sum(id) FROM range(10)"
```

That prints `45` - a real Spark query from pure Blood, against a real server you just
started. (`docker rm -f spark-connect` tears it down.)

Building from source works the same way on any platform Blood itself supports:

```sh
curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh && sh install.sh
export PATH="$HOME/.blood/bin:$PATH"

git clone https://github.com/com-vitthalmirji/blood-spark.git
cd blood-spark
blood build bspark.main -o /tmp/bspark
/tmp/bspark scalar "SELECT sum(id) FROM range(10)"
```

That prints `45`. You just ran a real Spark query from pure Blood. (`--host`/`--port`
default to `127.0.0.1:15002`; pass them when your server is elsewhere.)

```sh
/tmp/bspark sql "SELECT id, id * 10 AS v FROM range(3)"
```

That prints a small table. `/tmp/bspark groupby --by word --agg "count(*) AS n" SQL` runs the
same typed DataFrame-style `group_by`/`agg` API shown in
[Examples](https://com-vitthalmirji.github.io/blood-spark/guide/examples).

Reading real files is just as direct - `read_csv`/`read_text` have the server read the path,
no SQL text:

```sh
blood build reading_files.main -o /tmp/reading_files
/tmp/reading_files 127.0.0.1 15002 fixtures/people.csv fixtures/lines.txt
```

Read on in the [Guide](https://com-vitthalmirji.github.io/blood-spark/) for the rest: a
persistent session for a dependent query, composing `select`/`filter`/`limit` into a real
query plan, and what happens when something goes wrong.

## Add spark to your own project

`bspark` above is this repository's own CLI. To call `spark` from a project of your own:

```sh
blood new myproj && cd myproj
blood pkg add github:com-vitthalmirji/blood-spark --path spark --branch main \
  --caps Clock,Fs,Net,Process,Random,Scheduler
```

`blood pkg add` prints the `Grant` lines its transitive dependencies (`grpc`, `http`,
`schedule`, `tls`, `tls.io`) need - add those to `package.blood` alongside the `Dep` it
also prints, then:

```sh
blood pkg lock
```

Write `main.blood` against `spark.*` (`spark.with_client`, `spark.query`, `spark.read_csv`,
...), then:

```sh
blood check
blood run
```

No release tag exists yet (pre-alpha, see the [roadmap](https://com-vitthalmirji.github.io/blood-spark/project/roadmap))
- `--branch main` tracks the moving target; pin `--rev <commit-sha>` instead once you need
reproducibility.

## Architecture

```mermaid
flowchart LR
    subgraph app["bspark, or your own Blood code"]
        api["spark.query / select / filter / limit / group_by / agg / collect"]
    end
    subgraph nat["spark/ (pure Blood library)"]
        rel["spark.connect.Relation tree"]
        grpc["pkg/grpc over HTTP/2"]
        arrow["pkg/arrow IPC decode"]
    end
    conn[("Spark Connect server")]

    api --> rel --> grpc
    grpc <-->|"ExecutePlan, Config, ReleaseSession"| conn
    conn -->|"Arrow IPC batches"| arrow --> api
```

Everything inside `spark/` and `apps/bspark` is Blood: `pkg/grpc` for HTTP/2 and gRPC
framing, `pkg/proto` and `apps/bproto` for Protobuf code generated straight from Spark
Connect's real schema, and `pkg/arrow` for decoding the Arrow batches Spark sends back.

## API reference

The published [API reference](https://com-vitthalmirji.github.io/blood-spark/api/) is
generated straight from the same doc comments on every push, so it never drifts from the
code. The public API is the `spark` library (`spark/relation.blood`) and the `bspark` CLI
(`apps/bspark/main.blood`); everything under `spark/src/generated/` is generated and not
meant to be read directly. Working from a local checkout, Blood's own convention is to
query live docs instead of hand-maintaining a copy, so do the same here:

```sh
blood map spark/relation.blood apps/bspark/main.blood --docs
blood show --docs spark.Query.collect
```

The [Guide](https://com-vitthalmirji.github.io/blood-spark/) is the narrative walkthrough:
what each function does, why the bounds and failure modes are what they are, and a worked
example using a payout reconciliation whose total hides two changes.

## Run the full check

```sh
sh tests/run.sh
```

This builds `spark/`, `apps/bspark` and the standalone programs in `examples/`,
runs the library's tests on both engines, starts a local Spark Connect server on an
ephemeral port, and checks everything in the
[Guide](https://com-vitthalmirji.github.io/blood-spark/) against it - including the
PySpark and Scala Spark Connect clients, and an interrupted connection. Needs Blood, JDK 21,
Maven and Python 3 on PATH.

---

Not affiliated with, endorsed by, or sponsored by the Apache Software Foundation or Anomaly.
Apache Spark and Blood are trademarks of their respective owners.
