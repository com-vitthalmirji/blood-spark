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
  tagline: Run SQL from your terminal or build a query in Blood. Start by finding two transactions that a matching total hides.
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
  - title: Start with one number
    details: Run a payout check against local Spark. The sample data comes with the query.
    link: /guide/getting-started
    linkText: Run the check
  - title: See which rows changed
    details: Inspect the transaction IDs and signed amounts in typed Arrow columns.
    link: /guide/examples#payout-reconciliation
    linkText: Read the rows
  - title: Write your own report
    details: Copy a working Blood project, change the output and run it against the same server.
    link: /guide/getting-started#your-own-report
    linkText: Try the starter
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
let counts = spark.read_text(["lines.txt"])
    .select_expr([spark.explode(spark.split(spark.col("value"), " ")).alias("word")])
    .group_by(["word"]).count()
    .order_by([spark.col("count").desc(), spark.col("word")])
```

:::

All three are real: `tests/run.sh` builds and runs standalone Blood programs
(`examples/word_count`, `examples/reading_files`) alongside the PySpark client and the
Scala Spark Connect client, against one live Spark Connect server, and checks that every
one's output matches. See [Examples](/guide/examples) for the full programs, the CLI
equivalent, and where SQL text is still the answer (joins, window functions - see the
[roadmap](/project/roadmap)).
