---
title: Getting started
description: Find two payout errors with Spark Connect, correct them and run the same check in a standalone Blood program.
---

# Your first Spark report

The bank deposited **1000 cents**. A quick check of the total says everything
matches. Two transactions are wrong. You'll find them from the terminal,
fix the sample, then turn the check into a Blood program you can edit.

Already ran the [README](https://github.com/com-vitthalmirji/blood-spark#find-two-mistakes-in-a-matching-payout)?
Keep Spark running and [start your own report](#your-own-report).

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

If `blood --version` already reports 0.0.25, skip the installer.

```sh
curl -fsSL https://raw.githubusercontent.com/anomalyco/blood/v0.0.25/tools/install/install.sh -o install-blood.sh
sh install-blood.sh --version 0.0.25
export PATH="$HOME/.blood/bin:$PATH"
```

Build the CLI in a fresh checkout. If you have the repository already,
start at `blood pkg fetch` from its root.

```sh
git clone --depth 1 https://github.com/com-vitthalmirji/blood-spark.git
cd blood-spark
blood pkg fetch
blood build bspark.main -o ./bspark
./bspark scalar 'SELECT 1'
```

You should see `1`. The client and Spark can now talk to each other.
If you hit a problem, [check the setup](#troubleshooting).

## 3. Find the two entries

The two SQL files include their own sample rows. Your shell reads each file
and sends the SQL to Spark. You don't need to copy data into Docker.

```sh
./bspark scalar "$(cat fixtures/payout.sql)"
```

You should see `2`. The query counts bad transaction IDs and adds one if
the deposit differs. To see the individual amounts, switch from `scalar`
(one integer or null) to `sql` (rows).

```sh
./bspark sql "$(cat fixtures/changes.sql)"
```

| Transaction | Approved cents | Received cents | Difference |
| --- | ---: | ---: | ---: |
| txn_A | 1200 | 1300 | +100 |
| txn_B | -200 | -300 | -100 |
| **Total** | **1000** | **1000** | **0** |

The command prints the first three columns. The last column explains why
checking the total missed both errors.

## 4. Correct the sample

Change the received amounts to match the approved amounts. Save a separate
copy so you can run both cases again.

```sh
sed 's/-300/-200/;s/1300/1200/' fixtures/payout.sql > corrected.sql
./bspark scalar "$(cat corrected.sql)"
```

You should see `0`. Only the local SQL file changed. The query writes
nothing to Spark.

**Working mostly in SQL?** Try [filtering and grouping rows](./queries)
or [reading CSV and Parquet](./examples#reading-csv-and-parquet). A path passed to `read_csv` must
exist on the server. For a CSV on your laptop use `values_csv`.

## 5. Make it your own Blood program {#your-own-report}

Start in the repository root with Spark still running. Copy the two starter
files into a **new sibling directory** so the project runs independently
of this repository's workspace. The commands stop if the folder exists.

```sh
mkdir ../first_report &&
  cp examples/first_report/*.blood fixtures/payout.sql ../first_report/ &&
  cd ../first_report &&
  blood pkg lock &&
  blood run
```

You should see **Review 2 discrepancies**. Run the same program on the
corrected data you made in step 4, or create it here if you came from the README.

```sh
sed 's/-300/-200/;s/1300/1200/' payout.sql > corrected.sql
blood run -- corrected.sql
```

You should see **All entries match**. Now open `main.blood`, change the
review message, and run `blood run` again to see your edit.

<<< @/../examples/first_report/main.blood{blood}

`with_client` opens a session and attempts to close it even on failure.
The query returns an optional integer. A missing count means the program
cannot decide whether everything matched. Only a real zero gives the
success message.

::: details How the starter gets its dependencies
The manifest pins the Spark library to the v0.1.0 source tag. It lists
the capabilities required by the client and its dependencies, including
the network access needed for Spark Connect. Review them before using
the starter in another project. Keep the generated `package.lock` with
your program to reuse the resolved versions.

<<< @/../examples/first_report/package.blood{blood}
:::

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| `blood` is missing | Run `export PATH="$HOME/.blood/bin:$PATH"` in this terminal and check `blood --version`. |
| A dependency is missing from the cache | Run `blood pkg fetch` in the checkout, then repeat the build. |
| The container name is taken | Run `docker ps -a --filter name=bspark-demo`. Reuse your running demo if it already serves port 15002. |
| Connection refused or an HTTP/2 error during startup | Check `docker logs bspark-demo` and `docker port bspark-demo`. Retry `./bspark scalar 'SELECT 1'` from the checkout when Spark is ready. |
| A SQL file is missing | Run `pwd`. The CLI uses `fixtures/payout.sql` from the checkout. The standalone project uses its own `payout.sql`. |
| Blood asks for dependency grants | Check that you copied both starter files, including `package.blood`, into a directory outside the workspace. Run `blood pkg lock` there. |

## Finish or keep exploring

Stop the demo with `docker stop bspark-demo` when you finish. The container
is removed and your files remain. Run step 1 again to restart it.

To build on the report, [read the typed payout rows](./examples#payout-reconciliation)
or [run a second query using the first result](./sessions).
