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
    details: One client process, one gRPC connection. The spark library speaks Spark Connect itself; point bspark at a server and run SQL.
    link: /guide/getting-started
    linkText: Run your first query
  - title: Queries you build, not paste
    details: Join tables, filter rows and build typed expressions locally. Ask Spark for the schema, collect a preview or save the full result.
    link: /guide/queries
    linkText: Build a query
  - title: Let the row choose the columns
    details: Declare a Blood struct once. Filter with its typed fields, ask Spark for just those columns and check every Arrow batch before decoding.
    link: /guide/queries#let-the-row-choose-the-columns
    linkText: Try the orders example
---

::: warning Pre-alpha
Written against Blood 0.0.28, with no compatibility promise before 1.0.0. See the [roadmap](/project/roadmap) for what is covered and what comes next.
:::

## Try it in 5 minutes

### 1. Start Spark

```sh
docker run -d --rm --name bspark-demo -p 127.0.0.1:15002:15002 \
  -e SPARK_NO_DAEMONIZE=true apache/spark:4.1.3-java21-python3 \
  /opt/spark/sbin/start-connect-server.sh
```

Wait for `Spark Connect server started` in `docker logs bspark-demo`.

### 2. Install Blood and build bspark

Already have `bspark` from a package? [Install it with Homebrew or a release archive](/guide/installation) and skip to step 3.

```sh
curl -fsSL https://raw.githubusercontent.com/anomalyco/blood/v0.0.28/tools/install/install.sh -o install-blood.sh
sh install-blood.sh --version 0.0.28
export PATH="$HOME/.blood/bin:$PATH"

git clone --depth 1 https://github.com/com-vitthalmirji/blood-spark.git
cd blood-spark
blood pkg fetch
blood build bspark.main -o ./bspark
```

### 3. Run a query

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

One query, one Spark Connect server, built in Blood, Python and Scala:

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
