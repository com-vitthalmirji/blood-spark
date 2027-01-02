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
  tagline: A pure-Blood Spark Connect client. Build typed Spark queries in Blood or run SQL with bspark, with no JVM gateway or subprocess in the path.
  actions:
    - theme: brand
      text: Try it in 5 minutes
      link: /guide/getting-started
    - theme: alt
      text: Sponsor
      link: /sponsor
    - theme: alt
      text: API reference
      link: /api/

features:
  - title: Direct from Blood
    details: Run SQL from your terminal with bspark. A single Blood process talks directly to Spark Connect over gRPC.
    link: /guide/getting-started
    linkText: Run your first query
  - title: Build a query step by step
    details: Join tables, filter rows and build typed expressions locally. Ask Spark for the schema, collect a preview or save the full result.
    link: /guide/queries
    linkText: Build a query
  - title: Let the row choose the columns
    details: Declare a Blood struct once. Filter with its typed fields, ask Spark for just those columns and check every Arrow batch before decoding.
    link: /guide/queries#let-the-row-choose-the-columns
    linkText: Try the orders example
---

## Try it in 5 minutes

What is the sum of the numbers from 0 to 9? Let Spark generate the data
and send the answer back to your terminal.

[Install bspark and start Spark locally](/guide/getting-started). If both
are ready, run

```sh
bspark scalar "SELECT sum(id) FROM range(10)"
```

You should see **45**. Now ask for two columns.

```sh
bspark sql "SELECT id, id * 10 AS v FROM range(3) ORDER BY id"
```

```text
0   0
1   10
2   20
```

Here is the same query in Blood. Build the plan locally and send it with
`collect`.

<<< @/../examples/first_query/main.blood#query{blood}

[Run the program and filter the rows](/guide/getting-started#first-query).
The standalone starter uses v0.3.0 with Blood 0.0.28. Typed rows and joins
use [the source build](/guide/installation#build-from-source) with Blood 0.0.30.
The API is pre-alpha and may change before 1.0.

## Word count, the same server, three clients

Count the same words on one Spark Connect server from Blood, Python and Scala.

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

The integration suite runs all three programs against one server and compares every row.
[Run the full word count example](/guide/examples).

<div class="sponsor-band">
  <div class="sponsor-band__copy">
    <p class="sponsor-band__eyebrow">Sponsor the work</p>
    <h2>Help make Spark Connect first-class in Blood.</h2>
    <p>Sponsorship funds real-server CI, Blood and Spark compatibility tracking, documentation and the local engine research on the roadmap.</p>
  </div>
  <div class="sponsor-band__actions">
    <a class="sponsor-band__button" href="mailto:hello@blood-spark.dev?subject=Sponsoring%20blood-spark">Become a sponsor</a>
    <a class="sponsor-band__link" href="/sponsor">See what sponsorship supports</a>
  </div>
</div>
