---
title: Getting started
description: Run Spark SQL with bspark and build the same query in a standalone Blood program.
---

# Your first Spark query

Talk to [Apache Spark](https://spark.apache.org) from [Blood](https://blood-lang.org), entirely
in Blood. `spark/` is the first Spark Connect client written for Blood. It opens a real gRPC
connection straight to a Spark Connect server and speaks the protocol itself, with no
subprocess in the path. `bspark` is its command line.

## Try it in 5 minutes

You'll sum ten numbers, print three rows and build the same query in Blood.
Spark generates all the data. If you've already followed the
[README](https://github.com/com-vitthalmirji/blood-spark#try-it-in-5-minutes),
keep Spark running and [start writing Blood](#first-query).

## 1. Start a local server

Use macOS on Apple silicon or Linux on x86-64 or ARM64. You'll need Git,
curl, a C toolchain and a running Docker engine. Keep one terminal open
throughout. The first run downloads Spark and the Blood packages.

```sh
docker run -d --rm --name bspark-demo -p 127.0.0.1:15002:15002 \
  -e SPARK_NO_DAEMONIZE=true apache/spark:4.1.3-java21-python3 \
  /opt/spark/sbin/start-connect-server.sh
```

A container ID means Docker started the process. Run `docker logs bspark-demo`
and look for **Spark Connect server started** before sending a query.

::: tip Already running Spark Connect?
Skip Docker if your server listens on `127.0.0.1:15002`. For another trusted
endpoint, put `--host HOST --port PORT` before the CLI subcommand. The
starter program below takes its host and port in `spark.with_client`.
See [configuration](./configuration) for connection limits.
:::

## 2. Build bspark

If `blood --version` already reports 0.0.26, skip the installer.

```sh
curl -fsSL https://raw.githubusercontent.com/anomalyco/blood/v0.0.26/tools/install/install.sh -o install-blood.sh
sh install-blood.sh --version 0.0.26
export PATH="$HOME/.blood/bin:$PATH"
```

Build the CLI in a fresh checkout. If you have the repository already,
start at `blood pkg fetch` from its root.

```sh
git clone --depth 1 https://github.com/com-vitthalmirji/blood-spark.git
cd blood-spark
blood pkg fetch
blood build bspark.main -o ./bspark
```

## 3. Run SQL

```sh
./bspark scalar "SELECT sum(id) FROM range(10)"
```

Spark generates the integers 0 through 9. Their sum is **45**.
Use `sql` to see several rows and columns.

```sh
./bspark sql "SELECT id, id * 10 AS v FROM range(3)"
```

```text
0   0
1   10
2   20
```

The first column is the ID from `range(3)`. The second is the expression
`id * 10`, named `v`. The CLI separates columns with tabs.

## 4. Run the same query in Blood {#first-query}

From the root of the checkout, copy the two starter files into a new
directory beside the repository. This gives your program its own package
and lock file.

```sh
mkdir ../first_query &&
  cp examples/first_query/*.blood ../first_query/ &&
  cd ../first_query &&
  blood pkg lock &&
  blood run
```

You should see the same three rows as before.

Here is the complete `main.blood` you just ran.

<<< @/../examples/first_query/main.blood{blood}

`with_client` opens a session and attempts to close it even on failure.
`select` defines the columns and `order_by` sorts the rows by ID.
`collect` sends the plan to Spark and decodes the Arrow result. The loop
checks that both cells are 64-bit integers before printing them.

::: details How the starter gets its dependencies
The manifest pins the Spark library to the v0.1.0 source tag. It lists
the capabilities required by the client and its dependencies, including
the network access needed for Spark Connect. Review them before using
the starter in another project. Keep the generated `package.lock` with
your program to reuse the resolved versions.

<<< @/../examples/first_query/package.blood{blood}
:::

## 5. Keep only the even IDs

In your copy of `main.blood`, add this line between `spark.query(...)?`
and `.select(...)`.

```blood
.filter("id % 2 = 0")
```

Run `blood run` again. Spark filters the rows before returning them.

```text
0   0
2   20
```

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| `blood` is missing | Run `export PATH="$HOME/.blood/bin:$PATH"` in this terminal and check `blood --version`. |
| A dependency is missing from the cache | Run `blood pkg fetch` in the checkout, then repeat the build. |
| The container name is taken | Run `docker ps -a --filter name=bspark-demo`. Reuse your running demo if it already serves port 15002. |
| Connection refused or an HTTP/2 error during startup | Check `docker logs bspark-demo` and `docker port bspark-demo`. Retry `./bspark scalar 'SELECT 1'` from the checkout when Spark is ready. |
| Blood asks for dependency grants | Check that you copied both starter files, including `package.blood`, into a directory outside the workspace. Run `blood pkg lock` there. |

## Finish or keep exploring

Stop the demo with `docker stop bspark-demo` when you finish. The container
is removed and your files remain. Run step 1 again to restart it.

Return to the checkout with `cd ../blood-spark`. Try [grouping rows](./queries#grouping-aggregating-and-ordering),
[reading files](./examples) or [reusing a session](./sessions).
