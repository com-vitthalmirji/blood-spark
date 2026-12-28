# Getting started

The fastest way to find out whether this works for you is to run it, not read about it. This
page is the five-minute version: install, build, run one query against a real server, see a
number come back.

## What you need

- [Blood](https://blood-lang.org).
- A Spark Connect server reachable somewhere. Don't have one? Docker gets you a real one
  in about two minutes, cold pull included:

  ```sh
  docker run -d --name spark-connect -p 15002:15002 -e SPARK_NO_DAEMONIZE=true \
    apache/spark:4.1.3-java21-python3 /opt/spark/sbin/start-connect-server.sh
  ```

## Install, build, run

```sh
curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh && sh install.sh
export PATH="$HOME/.blood/bin:$PATH"

git clone https://github.com/com-vitthalmirji/blood-spark.git
cd blood-spark
blood build bspark.main -o /tmp/bspark
```

That gives you `bspark`, a real subcommand-based CLI (`bspark --help` lists all of them).
`--host`/`--port` default to `127.0.0.1:15002`; ask for a sum:

```sh
/tmp/bspark scalar "SELECT sum(id) FROM range(10)"
```

That prints `45`.

## What just happened

`45` came back over a real gRPC connection, not a subprocess and not a different language in
the path. Here is the whole round trip `scalar` just ran, pulled straight from
`apps/bspark/main.blood` so it can never fall out of sync with what actually ships:

<<< @/../apps/bspark/main.blood#scalar{blood}

`with_client` opens one `grpc.Channel` and a fresh Spark session, runs the closure you give
it, and closes the session afterward either way - on success, on failure, even if the
closure itself fails partway through. `scalar` runs one trusted SELECT and expects exactly
one row with one integer or null column back. No caller has to remember to close what
`connect` opened; `with_client` is the one place that does.

## Using spark in your own project

Everything above runs `bspark`, this repository's own CLI. To call `spark` from a project
of your own instead:

```sh
blood new myproj && cd myproj
blood pkg add github:com-vitthalmirji/blood-spark --path spark --branch main \
  --caps Clock,Fs,Net,Process,Random,Scheduler
```

`blood pkg add` prints the `Grant` lines its transitive dependencies need - add those to
`package.blood` alongside the `Dep` it also prints, then `blood pkg lock`. Write
`main.blood` against `spark.*`, then `blood check` and `blood run`. No release tag exists
yet (pre-alpha - see the [roadmap](/project/roadmap)), so `--branch main` tracks the moving
target; pin `--rev <commit-sha>` instead once reproducibility matters.

## Reading a file and doing word count

A single scalar read doesn't show what this looks like once you're reading real data and
composing a transformation on top. Here's word count over an actual text file on disk -
one line per row, the same shape PySpark and Scala's
`col`/`explode`/`split`/`groupBy`/`count`/`orderBy` take, written in Blood - pulled from
`examples/reading_files/main.blood`, a standalone program against the `spark` library with
no CLI in the path:

<<< @/../examples/reading_files/main.blood#read-text-word-count{blood}

`spark.read_text(paths)` has the server read the file, one row per line, in a column
named `value`; `spark.col`, `spark.explode` and `spark.split` build structured expressions
- not SQL text - the same way `select_expr`/`group_by`/`order_by` build real queries.
(`spark` here is blood-spark's own namespace, not Apache Spark; Blood has no `import`/`use`
statement, so every call is spelled out in full.) `read_csv` and `read_parquet` work the
same way for those formats. See [Examples](./examples) for the Python and Scala
equivalents and what's verified against a live server.

That's the whole surface for a single scalar read, and a first look at reading a file and
composing a transformation on it. From here: [composing a real query plan](./queries) if
one number isn't enough, or [reusing one session](./sessions) if your next query depends
on this one.
