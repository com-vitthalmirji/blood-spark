---
layout: home
title: blood-spark
titleTemplate: A pure Blood client for Apache Spark

hero:
  name: blood-spark
  text: Apache Spark, straight from Blood
  image:
    light: /logo.svg
    dark: /logo-dark.svg
    alt: blood-spark
  tagline: A pure Blood client that speaks Spark Connect directly over gRPC. Run SQL with bspark or build DataFrame queries with the spark library.
  actions:
    - theme: brand
      text: Get started
      link: /guide/getting-started
    - theme: alt
      text: API reference
      link: /api/
    - theme: alt
      text: Source
      link: https://github.com/com-vitthalmirji/blood-spark

features:
  - title: No JVM gateway, no subprocess to babysit
    details: One binary, one client process. The spark library speaks Spark Connect directly over gRPC from Blood. Point bspark at a running Spark Connect server and run SQL.
    link: /guide/getting-started
    linkText: Run your first query
  - title: A query plan you build in Blood
    details: Chain select, filter and limit without stitching SQL strings together. Each step builds the plan locally. Call collect or collect_batches to send it to Spark.
    link: /guide/queries
    linkText: Build a query
  - title: One failure to handle, a result you can trust
    details: Local query errors, Spark rejections and dropped connections surface as Failure.Query(message). If collection exceeds 100 rows or 1 MiB of Arrow IPC data, the whole call fails. You never get a truncated result.
    link: /guide/queries#keep-arrow-batches-or-read-cells
    linkText: Explore result limits
---

> [!WARNING]
> Pre-alpha, written against Blood 0.0.25, with no compatibility promise until 1.0.0. See the [roadmap](/project/roadmap).

## Try it in 5 minutes

[Start Spark and build bspark](/guide/getting-started), then run two queries.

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

Build the same two columns in Blood.

<<< @/../examples/first_query/main.blood#query{blood}

[Run the complete Blood program](/guide/getting-started#first-query).

## Word count, the same server, three clients

The same word count, against the same Spark Connect server, from Python, Scala and Blood:

::: code-group

```blood [Blood]
let counts = spark.read_text(["lines.txt"])
    .select_expr([spark.explode(spark.split(spark.col("value"), " ")).alias("word")])
    .group_by(["word"]).count()
    .order_by([spark.col("count").desc(), spark.col("word")])
```

```python [Python]
spark = SparkSession.builder.remote("sc://127.0.0.1:15002").getOrCreate()
counts = (
    lines.select(explode(split(col("line"), " ")).alias("word"))
         .groupBy("word").count().orderBy(col("count").desc(), col("word"))
)
```

```scala [Scala]
val spark = SparkSession.builder.remote("sc://127.0.0.1:15002").getOrCreate()
val counts = lines
  .select(explode(split(col("line"), " ")).as("word"))
  .groupBy("word").count().orderBy(col("count").desc, col("word"))
```

:::

All three are real: `tests/run.sh` builds and runs standalone Blood programs
(`examples/word_count`, `examples/reading_files`) alongside the PySpark client and the
Scala Spark Connect client, against one live Spark Connect server, and checks that every
one's output matches. See [Examples](/guide/examples) for the full programs, the CLI
equivalent, and where SQL text is still the answer (joins, window functions - see the
[roadmap](/project/roadmap)).
