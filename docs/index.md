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

## Word count in Blood, Python and Scala

Send three lines of text to Spark. Count each word and sort by frequency,
breaking ties alphabetically. All three clients use the same Spark Connect server.

::: code-group

```blood [Blood]
let lines: Vec<str> = ["the quick brown fox", "the lazy dog", "the fox jumps over the lazy dog"]
let rows = spark.with_client<Vec<Vec<spark.Cell>>>("127.0.0.1", 15002u16) { client =>
    let words = spark.split(spark.col("line"), " ")
    spark.values_str("line", lines)?
        .select_expr([spark.explode(words).alias("word")])
        .group_by(["word"])
        .count()
        .order_by([spark.col("count").desc(), spark.col("word")])
        .collect(mut client)?
}?
```

```python [Python]
from pyspark.sql import SparkSession
from pyspark.sql.functions import col, explode, split

spark = SparkSession.builder.remote("sc://127.0.0.1:15002").getOrCreate()
lines = spark.createDataFrame(
    [("the quick brown fox",), ("the lazy dog",), ("the fox jumps over the lazy dog",)],
    ["line"],
)
rows = (
    lines.select(explode(split(col("line"), " ")).alias("word"))
         .groupBy("word")
         .count()
         .orderBy(col("count").desc(), col("word"))
         .collect()
)
spark.stop()
```

```scala [Scala]
import org.apache.spark.sql.SparkSession
import org.apache.spark.sql.functions.{col, explode, split}

val spark = SparkSession.builder.remote("sc://127.0.0.1:15002").getOrCreate()
import spark.implicits._
val lines = Seq("the quick brown fox", "the lazy dog", "the fox jumps over the lazy dog")
  .toDF("line")
val rows = lines
  .select(explode(split(col("line"), " ")).as("word"))
  .groupBy("word")
  .count()
  .orderBy(col("count").desc, col("word"))
  .collect()
spark.stop()
```

:::

The first four rows show how the tie is resolved.

```text
the    4
dog    2
fox    2
lazy   2
```

[Run the full word count example](/guide/examples). The integration suite
runs the Blood, Python and Scala programs against one server and compares
every row.
