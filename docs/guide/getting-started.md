---
title: Try it in 5 minutes
description: Get 45 from a real Spark Connect server, filter three rows and run the same query in Blood.
---

# Try it in 5 minutes

Add ten numbers, then build a small table and filter it. Spark generates
the data, so you can start without a file or a cloud account.

You need Docker and a terminal. The prebuilt CLI runs without a Blood
compiler or local JVM. The first image download can take longer than five minutes.

## 1. Install bspark

Use Homebrew on Apple silicon with macOS 15 or later, or Linux x86-64.

```sh
brew tap com-vitthalmirji/blood-spark https://github.com/com-vitthalmirji/blood-spark.git
brew install com-vitthalmirji/blood-spark/bspark
```

Already have `bspark` and Spark Connect? [Run the first query](#run-sql). For [Linux without Homebrew](/guide/installation#linux-without-homebrew)
or a [source build](/guide/installation#build-from-source), follow the installation guide and come back here.

## 2. Start Spark

Skip this step if you already have Spark Connect at `127.0.0.1:15002`.

```sh
docker run -d --rm --name bspark-demo -p 127.0.0.1:15002:15002 \
  -e SPARK_NO_DAEMONIZE=true apache/spark:4.1.3-java21-python3 \
  /opt/spark/sbin/start-connect-server.sh
```

Check `docker logs bspark-demo` for `Spark Connect server started`. The client
uses plaintext, so keep the demo on localhost.

## 3. Get your first result {#run-sql}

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

## 4. Make it yours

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

## Run the same query in Blood {#first-query}

Keep Spark running on port 15002. This optional step builds a standalone
program with the released Spark library. You need `curl` and a C toolchain.

### Get the starter

In a fresh directory outside any Blood workspace, download the two files
from [the current starter](https://github.com/com-vitthalmirji/blood-spark/tree/main/examples/first_query).
It pins **blood-spark v0.3.0** and **Blood 0.0.28**. The starter bundled in
the older source archive points to a different tag.

```sh
mkdir first_query && cd first_query &&
base=https://raw.githubusercontent.com/com-vitthalmirji/blood-spark/main/examples/first_query &&
curl -fsSLO "$base/main.blood" && curl -fsSLO "$base/package.blood"
```

::: details New to Blood? Install the compiler first
If you already have the Blood launcher, skip this install. Otherwise, run
the [Blood installer](https://github.com/anomalyco/blood/releases/tag/v0.0.28)
in the same terminal.

```sh
curl -fsSL https://raw.githubusercontent.com/anomalyco/blood/v0.0.28/tools/install/install.sh -o install-blood.sh &&
  sh install-blood.sh --version 0.0.28
export PATH="$HOME/.blood/bin:$PATH"
```
:::

### Run the program

```sh
blood toolchain install 0.0.28 &&
  BLOOD_TOOLCHAIN=0.0.28 blood pkg lock &&
  BLOOD_TOOLCHAIN=0.0.28 blood run
```

Expect the original three rows. Here is the query in `main.blood`.

<<< @/../examples/first_query/main.blood#query{blood}

`with_client` opens a session and handles cleanup. `select` defines the columns,
`order_by` sorts by ID and `collect` sends the plan to Spark.

### Make the same change

Add one line between `spark.query(...)?` and `.select(...)` in `main.blood`.

```blood
.filter("id % 2 = 0")
```

Run `BLOOD_TOOLCHAIN=0.0.28 blood run` again. You should see just IDs 0 and 2.
Stop the demo with `docker stop bspark-demo` when you finish.

::: details How the starter gets its dependencies
The manifest grants the client and its dependencies access to services
such as the network. Keep the generated `package.lock` with your program
to reuse the resolved versions.

<<< @/../examples/first_query/package.blood{blood}
:::

## Troubleshooting

| What happened | What to try |
| --- | --- |
| `bspark: command not found` | Check `command -v bspark`. Follow [installation](./installation) in the same terminal. |
| Docker says the name is taken | Run `docker ps -a --filter name=bspark-demo`. Reuse the demo if it is running. |
| Connection refused or HTTP/2 error | Check `docker logs bspark-demo` and `docker port bspark-demo`. When Spark is ready, run `bspark scalar "SELECT 1"`. |
| `bspark: decode:` from `scalar` | Use `bspark sql "SELECT id FROM range(2)"` for several rows. |
| `UNRESOLVED_COLUMN` | The column in `range` is `id`. Try `bspark scalar "SELECT sum(id) FROM range(2)"` and expect 1. |
| `bspark: limit:` | Reads allow 100 rows and 1 MiB of Arrow IPC data. Use `ORDER BY id LIMIT 2` for a preview or `bspark scalar "SELECT count(*) FROM range(101)"` for the total. |
| Blood reports a missing grant or package | Check that both starter files are together outside the checkout. Run `BLOOD_TOOLCHAIN=0.0.28 blood pkg lock` there. |
| Blood cannot find `union_by_name` or `collect_projected` | Those examples use [the source checkout](./installation#build-from-source) with Blood 0.0.30. |

## Keep exploring

Try [word count in three languages](/#word-count-the-same-server-three-clients),
[rank failed jobs from a CSV](./examples#which-two-jobs-failed-most-often)
or [reuse one session for two queries](./sessions).
