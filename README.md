# blood-spark

Talk to [Apache Spark](https://spark.apache.org) from [Blood](https://blood-lang.org), entirely
in Blood. `native/` opens a real gRPC connection straight to a Spark Connect server and
speaks the protocol itself, with no subprocess in the path.

**[Guide](https://com-vitthalmirji.github.io/blood-spark/) ·
[API reference](https://com-vitthalmirji.github.io/blood-spark/api/)**

## Try it in 5 minutes

You need [Blood](https://blood-lang.org) and a Spark Connect server already running
somewhere reachable (`127.0.0.1:15002` below). If you don't have one handy, `sh tests/run.sh`
(see [Run the full check](#run-the-full-check)) starts a throwaway one for you, at the cost
of needing JDK and Maven too.

```sh
curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh && sh install.sh
export PATH="$HOME/.blood/bin:$PATH"

git clone https://github.com/com-vitthalmirji/blood-spark.git
cd blood-spark
blood build native.main -o /tmp/native
/tmp/native 127.0.0.1 15002 --scalar "SELECT sum(id) FROM range(10)"
```

That prints `45`. You just ran a real Spark query from pure Blood.

```sh
/tmp/native 127.0.0.1 15002 --sql "SELECT id, id * 10 AS v FROM range(3)"
```

That prints a small table. Read on in the [Guide](https://com-vitthalmirji.github.io/blood-spark/)
for the rest: a persistent session for a dependent query, composing `select`/`filter`/`limit`
into a real query plan, and what happens when something goes wrong.

## Architecture

```mermaid
flowchart LR
    subgraph app["Your Blood code"]
        api["native.query / select / filter / limit / collect"]
    end
    subgraph nat["native/ (pure Blood)"]
        rel["spark.connect.Relation tree"]
        grpc["pkg/grpc over HTTP/2"]
        arrow["pkg/arrow IPC decode"]
    end
    spark[("Spark Connect server")]

    api --> rel --> grpc
    grpc <-->|"ExecutePlan, Config, ReleaseSession"| spark
    spark -->|"Arrow IPC batches"| arrow --> api
```

Everything inside `native/` is Blood: `pkg/grpc` for HTTP/2 and gRPC framing, `pkg/proto`
and `apps/bproto` for Protobuf code generated straight from Spark Connect's real schema,
and `pkg/arrow` for decoding the Arrow batches Spark sends back.

## API reference

The published [API reference](https://com-vitthalmirji.github.io/blood-spark/api/) is
generated straight from the same doc comments on every push, so it never drifts from the
code. The public API is `native/main.blood` and `native/relation.blood`; everything else
under `native/src/generated/` is generated and not meant to be read directly. Working from
a local checkout, Blood's own convention is to query live docs instead of hand-maintaining
a copy, so do the same here:

```sh
blood map native/relation.blood native/main.blood --docs
blood show --docs native.Query.collect
```

The [Guide](https://com-vitthalmirji.github.io/blood-spark/) is the narrative walkthrough:
what each function does, why the bounds and failure modes are what they are, and a worked
example using a payout reconciliation whose total hides two changes.

## Run the full check

```sh
sh tests/run.sh
```

This builds `native/`, runs its tests on both engines, starts a local Spark Connect
server on an ephemeral port, and checks everything in the
[Guide](https://com-vitthalmirji.github.io/blood-spark/) against it, including an
interrupted connection. Needs Blood, JDK 21 and Maven on PATH.
