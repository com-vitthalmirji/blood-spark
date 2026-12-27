---
title: Word count across Python, Scala and Blood
description: The same word count, over the same Spark Connect server, from Python, Scala and Blood - verified against a real server.
---

# Word count across Python, Scala and Blood

Word count is the example everyone already knows. Here it is over the same Spark Connect
server, from three clients:

```python
from pyspark.sql import SparkSession
from pyspark.sql.functions import col, explode, split

spark = SparkSession.builder.remote("sc://127.0.0.1:15002").getOrCreate()
lines = spark.createDataFrame(
    [("the quick brown fox",), ("the lazy dog",), ("the fox jumps over the lazy dog",)],
    ["line"],
)
counts = (
    lines.select(explode(split(col("line"), " ")).alias("word"))
         .groupBy("word")
         .count()
         .orderBy(col("count").desc(), col("word"))
)
counts.show()
```

```scala
import org.apache.spark.sql.SparkSession
import org.apache.spark.sql.functions.{col, explode, split}

val spark = SparkSession.builder.remote("sc://127.0.0.1:15002").getOrCreate()
val lines = Seq(
  "the quick brown fox",
  "the lazy dog",
  "the fox jumps over the lazy dog",
).toDF("line")
val counts = lines
  .select(explode(split(col("line"), " ")).as("word"))
  .groupBy("word")
  .count()
  .orderBy(col("count").desc, col("word"))
counts.show()
```

And from Blood. `groupBy`/`agg` aren't built into `native/relation.blood`'s typed `Query` API
yet (see the [roadmap](/project/roadmap)), so the grouping lives in trusted SQL text the
same way every example in this guide does - `query` doesn't care whether that text has a
`GROUP BY` in it, since collecting it is the same `ExecutePlan` round trip either way:

<<< @/../fixtures/wordcount.sql

```sh
/tmp/native 127.0.0.1 15002 --sql "$(cat fixtures/wordcount.sql)"
```

```
the	4
dog	2
fox	2
lazy	2
brown	1
jumps	1
over	1
quick	1
```

That output is real: `tests/run.sh` runs this exact fixture against a live Spark Connect
server on every change, the same way it checks everything else in this guide. The Python
and Scala snippets above follow Spark's own documented Spark Connect client API
(`SparkSession.builder.remote(...)`) but aren't part of this repository's test suite, which
only builds and tests the Blood client.

RDD-based word count (`SparkContext`, `reduceByKey`) has no equivalent here or in any Spark
Connect client - Spark Connect doesn't expose RDDs at all.
