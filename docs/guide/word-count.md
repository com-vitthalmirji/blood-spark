---
title: Word count, RDD vs DataFrame
description: Why the classic RDD word count has no Blood equivalent, and the DataFrame/SQL word count that does, verified against a real Spark Connect server.
---

# Word count: RDD vs DataFrame

Word count is the example everyone already knows, which makes it the fastest way to see
exactly where blood-spark fits and where it structurally can't.

## The RDD way doesn't exist here - for anyone

The classic word count is built on RDDs:

```python
from pyspark import SparkContext

sc = SparkContext("local[2]", "wordcount")
lines = sc.parallelize([
    "the quick brown fox",
    "the lazy dog",
    "the fox jumps over the lazy dog",
])
counts = (
    lines.flatMap(lambda line: line.split(" "))
         .map(lambda word: (word, 1))
         .reduceByKey(lambda a, b: a + b)
)
for word, n in sorted(counts.collect(), key=lambda kv: (-kv[1], kv[0])):
    print(word, n)
```

```scala
import org.apache.spark.{SparkConf, SparkContext}

val sc = new SparkContext(new SparkConf().setAppName("wordcount").setMaster("local[2]"))
val lines = sc.parallelize(Seq(
  "the quick brown fox",
  "the lazy dog",
  "the fox jumps over the lazy dog",
))
val counts = lines.flatMap(_.split(" ")).map((_, 1)).reduceByKey(_ + _)
counts.sortBy { case (word, n) => (-n, word) }.collect().foreach {
  case (word, n) => println(s"$word\t$n")
}
```

Neither program has a blood-spark equivalent, and it isn't a gap in this client: Spark
Connect - the protocol blood-spark speaks - doesn't expose `SparkContext` or `RDD` at all.
[Spark's own documentation says so directly](https://spark.apache.org/docs/latest/spark-connect-overview.html):
the Connect API is built entirely on the DataFrame API's logical plans, and RDDs are
specifically excluded. That's true of every Spark Connect client, not just this one - the
PySpark Connect client and the Scala Spark Connect client can't run the programs above
either, because `SparkContext` needs to run inside the driver JVM, which is exactly the
process Spark Connect (and blood-spark) doesn't put you in.

## The DataFrame way works everywhere, including here

The same word count, expressed as a `GROUP BY` instead of `reduceByKey`, runs over Spark
Connect from any client. Same input, same server, three clients:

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
