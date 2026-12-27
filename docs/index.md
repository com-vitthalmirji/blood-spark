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
  tagline: spark/ opens a real gRPC connection to a Spark Connect server and speaks the protocol itself. No subprocess, no other language in the path.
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
    details: Most Spark clients reach Spark through a JVM gateway (py4j) or by shelling out to another process. spark/ speaks Spark Connect's real gRPC protocol directly from Blood - one binary, one process, nothing else to install or watch crash.
  - title: A query plan you build, not a string you hope is right
    details: Concatenating SQL strings to compose a query is fragile and gives no structural guarantee. select/filter/limit build an actual spark.connect.Relation tree, the same structure Spark's own planner works with - only collect touches the network.
  - title: One failure to handle, a result you can trust
    details: Rejected locally, rejected by Spark's analyzer, or a dropped connection - every failure surfaces as one Failure.Query(message), and every read is capped at 100 rows, failing closed instead of handing back a silent partial result.
---

> [!WARNING]
> Pre-alpha, written against Blood 0.0.25, with no compatibility promise until 1.0.0. See the [roadmap](/project/roadmap).

## Word count, the same server, three clients

The same word count, against the same Spark Connect server, from Python, Scala and Blood:

::: code-group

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

```blood [Blood]
let counts = lines
    .select_expr([explode(split(col("line"), " ")).alias("word")])
    .group_by(["word"]).count()
    .order_by([col("count").desc(), col("word")])
```

:::

All three are real: `tests/run.sh` builds and runs a standalone Blood program
(`examples/word_count`) alongside the PySpark client and the Scala Spark Connect client,
against one live Spark Connect server, and checks that every one's output matches. See
[Word count across Python, Scala and Blood](/guide/word-count) for the full programs, the
CLI equivalent, and where SQL text is still the answer (joins, window functions - see the
[roadmap](/project/roadmap)).
