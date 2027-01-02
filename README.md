<div align="center">

<a href="https://blood-spark.dev/">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/public/logo-dark.svg">
    <img src="docs/public/logo.svg" alt="blood-spark" width="220">
  </picture>
</a>

# blood-spark

An [Apache Spark](https://spark.apache.org) client written entirely in [Blood](https://blood-lang.org).

[![CI](https://github.com/com-vitthalmirji/blood-spark/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/com-vitthalmirji/blood-spark/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/com-vitthalmirji/blood-spark?color=ed1525)](https://github.com/com-vitthalmirji/blood-spark/releases/latest)
[![Blood on main 0.0.30](https://img.shields.io/badge/Blood_on_main-0.0.30-ed1525)](https://github.com/anomalyco/blood)
[![License: MIT](https://img.shields.io/badge/license-MIT-ed1525)](LICENSE)

**[Try it in 5 minutes](https://blood-spark.dev/guide/getting-started) |
[Guide](https://blood-spark.dev/guide/queries) |
[API reference](https://blood-spark.dev/api/)**

</div>

```blood
@derive(spark.Row)
priv struct Order { id: i64, cents: i64 }

let order = Order.columns()
let rows = spark.with_client<Vec<Order>>("127.0.0.1", 15002u16) { client =>
    spark.query("SELECT id, id * 100L AS cents FROM range(4)")?
        .filter_expr(order.cents.gt_value(100i64))
        .order_by([order.id.asc()])
        .collect_projected<Order>(mut client)?
}?
```

```text
Order 2: 200 cents
Order 3: 300 cents
```

- **Typed.** Misspell `cents`, or compare it with text, and the program does not compile.
- **Direct.** Blood talks to Spark over gRPC, with no JVM or other process in between.
- **Tested for real.** CI runs the examples against a live Spark 4.1.3 server.

blood-spark is pre-alpha, and so is Blood. Use it to explore, not in production.
See the [limits](https://blood-spark.dev/project/limits).

## Try it in 5 minutes

You need Docker. You do not need Blood for this part.

**1. Install the `bspark` command** on Apple silicon (macOS 15 or later) or Linux x86-64.

```sh
brew tap com-vitthalmirji/blood-spark https://github.com/com-vitthalmirji/blood-spark.git
brew install com-vitthalmirji/blood-spark/bspark
```

No Homebrew? See [other ways to install](https://blood-spark.dev/guide/installation).

**2. Start Spark** on your machine.

```sh
docker run -d --rm --name bspark-demo -p 127.0.0.1:15002:15002 \
  -e SPARK_NO_DAEMONIZE=true apache/spark:4.1.3-java21-python3 \
  /opt/spark/sbin/start-connect-server.sh
```

It is ready when `docker logs bspark-demo` shows `Spark Connect server started`.

**3. Run a query.**

```sh
bspark sql "SELECT id, id * 10 AS v FROM range(3) ORDER BY id"
```

```text
0   0
1   10
2   20
```

Run `docker stop bspark-demo` when you are done.

## Use it from Blood

| I want to | Start here |
| --- | --- |
| Write my first program | [A small starter](https://blood-spark.dev/guide/getting-started#first-query) for the v0.3.0 release |
| Run the typed example above | [Build from source](https://blood-spark.dev/guide/installation#build-from-source), then `blood run orders.main` |
| Compare with Python and Scala | [Word count in three languages](https://blood-spark.dev/#word-count-the-same-server-three-clients) |
| Join, total and save data | [Guide](https://blood-spark.dev/guide/queries) |

## How it works

You build a query in Blood, and nothing runs until you collect or save. Then the client sends
the plan to Spark, Spark does the work, and the rows come back as Arrow data.

One read returns at most 100 rows or 1 MiB, and fails if there is more. For a large result,
[let Spark save it](https://blood-spark.dev/guide/queries#save-a-batch-and-preview-two-rows)
and read a small preview. The [architecture page](https://blood-spark.dev/project/architecture) has the details.

## Help out

- Found a problem or missing something? [Open an issue](https://github.com/com-vitthalmirji/blood-spark/issues).
- Want to change the code? Start with [contributing](https://blood-spark.dev/project/contributing).
- Want to support the work? [Sponsor blood-spark](https://blood-spark.dev/sponsor).
- Anything else? Write to hello@blood-spark.dev.

[![Listed on blood.so](https://blood.so/badges/com-vitthalmirji--blood-spark.svg)](https://blood.so/project/com-vitthalmirji--blood-spark/?utm_source=github&utm_medium=badge)
[![HOL Blood scan](https://img.shields.io/endpoint?url=https%3A%2F%2Fhol.org%2Fapi%2Fregistry%2Fbadges%2Fblood%2Fawesome-blood-spark)](https://hol.org/registry/blood-lang/awesome-blood-spark/trust?utm_source=hol_marketplace&utm_medium=blood_badge&utm_campaign=blood&utm_content=awesome-blood-spark&utm_term=awesome_blood)

Not affiliated with, endorsed by, or sponsored by the Apache Software Foundation or Anomaly.
Apache Spark and Blood are trademarks of their respective owners.
