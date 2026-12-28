<div align="center">

<a href="https://com-vitthalmirji.github.io/blood-spark/">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/public/logo-dark.svg">
    <img src="docs/public/logo.svg" alt="blood-spark" width="220">
  </picture>
</a>

# blood-spark

Run SQL from your terminal with `bspark`, or build a query in
[Blood](https://blood-lang.org) with the `spark` library. Both connect directly
to [Apache Spark](https://spark.apache.org) over Spark Connect.

[![Docs](https://github.com/com-vitthalmirji/blood-spark/actions/workflows/docs.yml/badge.svg?branch=main)](https://github.com/com-vitthalmirji/blood-spark/actions/workflows/docs.yml)
[![CI](https://github.com/com-vitthalmirji/blood-spark/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/com-vitthalmirji/blood-spark/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/com-vitthalmirji/blood-spark?color=ed1525)](https://github.com/com-vitthalmirji/blood-spark/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-ed1525)](LICENSE)
[![Blood 0.0.25](https://img.shields.io/badge/Blood-0.0.25-ed1525)](https://github.com/anomalyco/blood)

**[Getting started](https://com-vitthalmirji.github.io/blood-spark/guide/getting-started) |
[API reference](https://com-vitthalmirji.github.io/blood-spark/api/)**

</div>

## Find two mistakes in a matching payout

The bank deposited 1000 cents. The approved entries add up to 1000, and so
do the received entries. Can you spot what changed?

You'll run two queries against a local Spark server. The sample data travels
with the SQL. You can start without a database, cloud account or cluster.
[Follow the walkthrough and troubleshoot setup](https://com-vitthalmirji.github.io/blood-spark/guide/getting-started).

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

Keep the same terminal open. Skip the first three lines if Blood 0.0.25
is already on your PATH. The first setup downloads the packages listed in the lock file.

```sh
curl -fsSL https://raw.githubusercontent.com/anomalyco/blood/v0.0.25/tools/install/install.sh -o install-blood.sh
sh install-blood.sh --version 0.0.25
export PATH="$HOME/.blood/bin:$PATH"

git clone --depth 1 https://github.com/com-vitthalmirji/blood-spark.git
cd blood-spark
blood pkg fetch
blood build bspark.main -o ./bspark
```

### 3. Count the differences, then see them

Run these commands from the checkout. If the connection is refused, check
`docker logs bspark-demo` for `Spark Connect server started` and retry.

```sh
./bspark scalar "$(cat fixtures/payout.sql)"
./bspark sql "$(cat fixtures/changes.sql)"
```

The first command prints `2`. The second prints the ID, approved cents and
received cents for each difference.

```text
txn_A   1200   1300
txn_B   -200   -300
```

One entry is 100 cents higher and the other is 100 lower. The errors cancel
out in the total. Try correcting the two amounts in memory and run it again.

```sh
./bspark scalar "$(sed 's/-300/-200/;s/1300/1200/' fixtures/payout.sql)"
```

You should see `0`. The original files are unchanged.

### Keep going

- **Write a Blood program.** [Copy the starter](https://com-vitthalmirji.github.io/blood-spark/guide/getting-started#your-own-report) and turn the count into a review message.
- **Explore the data.** [Read the payout rows as Arrow batches](https://com-vitthalmirji.github.io/blood-spark/guide/examples#payout-reconciliation) or [build a query with filters and groups](https://com-vitthalmirji.github.io/blood-spark/guide/queries).
- **Use another server.** Run `./bspark --host HOST --port PORT scalar 'SELECT 1'` on a trusted network. See [connection limits](https://com-vitthalmirji.github.io/blood-spark/guide/configuration).

When you're finished, run `docker stop bspark-demo` if you started the demo
container. Docker removes it automatically.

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

This builds the library, CLI, word count, file reader and payout example,
runs the library's tests on both engines, starts a local Spark Connect server on an
ephemeral port, and checks the examples from the
[Guide](https://com-vitthalmirji.github.io/blood-spark/) against it - including the
PySpark and Scala Spark Connect clients, and an interrupted connection. Needs Blood, JDK 21,
Maven and Python 3 on PATH.

---

Not affiliated with, endorsed by, or sponsored by the Apache Software Foundation or Anomaly.
Apache Spark and Blood are trademarks of their respective owners.
