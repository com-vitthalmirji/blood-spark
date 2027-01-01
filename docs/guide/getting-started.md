---
title: Try it in 5 minutes
description: Start Spark Connect, run SQL with bspark and build the same query in Blood.
---

# Try it in 5 minutes

Go from a clean checkout to a real Spark Connect query, then build the same query in a
standalone Blood program. Spark generates all the data. You need Docker, Git, curl and a
working C toolchain. The first run downloads Spark and the Blood packages.

## 1. Start Spark

Use macOS on Apple silicon or Linux on x86-64 or ARM64. Keep one terminal open through
the walkthrough.

```sh
docker run -d --rm --name bspark-demo -p 127.0.0.1:15002:15002 \
  -e SPARK_NO_DAEMONIZE=true apache/spark:4.1.3-java21-python3 \
  /opt/spark/sbin/start-connect-server.sh
```

A container ID means Docker started the process. Run `docker logs bspark-demo` and look
for **Spark Connect server started** before sending a query.

::: tip Already running Spark Connect?
Skip Docker if your server listens on `127.0.0.1:15002`. For another trusted endpoint,
put `--host HOST --port PORT` before the CLI subcommand. The starter program below takes
its host and port in `spark.with_client`. See [configuration](./configuration) for
connection limits.
:::

## 2. Get bspark

::: tip Prefer a package?
Homebrew and Linux release packages install `bspark` without a local build; see
[Installation](./installation). This guide still uses the checkout in step 4 for the
standalone Blood example.
:::

If `blood --version` already reports 0.0.30, skip the installer.

```sh
curl -fsSL https://raw.githubusercontent.com/anomalyco/blood/v0.0.30/tools/install/install.sh -o install-blood.sh
sh install-blood.sh --version 0.0.30
export PATH="$HOME/.blood/bin:$PATH"
```

Build the CLI in a fresh checkout. If you already have the repository, start at
`blood pkg fetch` from its root.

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

The first column is the ID from `range(3)`. The second is the expression `id * 10`, named
`v`. The CLI separates columns with tabs.

## 4. Run the same query in Blood {#first-query}

Use the starter from the `main` checkout in step 2. It pins the Spark library to
v0.3.0. That tag uses an Arrow function renamed in Blood 0.0.29. Install
0.0.28 alongside 0.0.30 and select it only for the starter. The starter bundled
inside the v0.3.0 source archive still points to v0.1.0 and uses an older manifest format.

From the checkout root, copy both files into a new directory beside the
repository. This gives your program its own package and lock file.

```sh
mkdir ../first_query &&
  cp examples/first_query/*.blood ../first_query/ &&
  cd ../first_query &&
  blood toolchain install 0.0.28 &&
  BLOOD_TOOLCHAIN=0.0.28 blood pkg lock &&
  BLOOD_TOOLCHAIN=0.0.28 blood run
```

You should see the same three rows as before.

Here is the complete `main.blood` you just ran.

<<< @/../examples/first_query/main.blood{blood}

`with_client` opens a session and attempts to close it even on failure. `select` defines
the columns and `order_by` sorts the rows by ID. `collect` sends the plan to Spark and
decodes the Arrow result. The loop checks that both cells are 64-bit integers before
printing them.

::: details How the starter gets its dependencies
The manifest pins the Spark library to the v0.3.0 source tag and Blood to 0.0.28. It lists the capabilities
required by the client and its dependencies, including the network access needed for Spark
Connect. Review them before using the starter in another project. Keep the generated
`package.lock` with your program to reuse the resolved versions.

<<< @/../examples/first_query/package.blood{blood}
:::

## 5. Keep only the even IDs

In your copy of `main.blood`, add this line between `spark.query(...)?` and
`.select(...)`.

```blood
.filter("id % 2 = 0")
```

Run `BLOOD_TOOLCHAIN=0.0.28 blood run` again. Spark filters the rows before returning them.

```text
0   0
2   20
```

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| `bspark: decode:` after `scalar` | Spark returned a result that the command could not read. For example, `SELECT id FROM range(2)` returns two rows. Use `./bspark sql "SELECT id FROM range(2)"` to see both. |
| `bspark: query:` with `UNRESOLVED_COLUMN` | Spark could not resolve a name. The column in `range(2)` is `id`. Try `./bspark scalar "SELECT sum(id) FROM range(2)"` to get 1. |
| `bspark: limit:` | The result exceeded 100 rows or 1 MiB of Arrow data. To count all rows, try `./bspark scalar "SELECT count(*) FROM range(101)"`. For a preview, order the rows and add `LIMIT 2`. |
| `blood` is missing | Run `export PATH="$HOME/.blood/bin:$PATH"` in this terminal and check `blood --version`. |
| A dependency is missing from the cache | Run `blood pkg fetch` in the checkout, then repeat the build. |
| The container name is taken | Run `docker ps -a --filter name=bspark-demo`. Reuse your running demo if it already serves port 15002. |
| Connection refused or an HTTP/2 error during startup | Check `docker logs bspark-demo` and `docker port bspark-demo`. Retry `./bspark scalar 'SELECT 1'` from the checkout when Spark is ready. |
| Blood asks for dependency grants | Check that you copied both starter files, including `package.blood`, into a directory outside the workspace. Run `BLOOD_TOOLCHAIN=0.0.28 blood pkg lock` there. |

## Finish or keep exploring

Return to the checkout with `cd ../blood-spark`. Try
[ranking failed jobs from a CSV](./examples#which-two-jobs-failed-most-often).
Change one argument to rank successful runs instead.

You can also explore [grouping rows](./queries#grouping-aggregating-and-ordering),
[reading files](./examples#reading-csv-and-parquet) or [reusing a session](./sessions).

Stop the demo with `docker stop bspark-demo` when you finish. The container is removed and
your files remain. Run step 1 again to restart it.
