---
title: Word count across Python, Scala and Blood
description: The same word count, over the same Spark Connect server, from Python, Scala and Blood - all three verified by tests/run.sh against a live server.
---

# Word count across Python, Scala and Blood

Word count is the example everyone already knows. Here it is over the same Spark Connect
server, from three clients - the same `ExecutePlan` request and Arrow-encoded response
either way, whichever client sends it:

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

And from Blood:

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

All three are real: `tests/run.sh` runs the PySpark client, the Scala Spark Connect
client, and this exact Blood invocation against one live Spark Connect server on every
change, and checks that every client's output matches.

## Where the grouping lives, and Blood's own DataFrame API

`groupBy`/`agg` aren't built into `native/relation.blood`'s typed `Query` API yet (see the
[roadmap](/project/roadmap)), so the grouping above goes through `query` as trusted SQL
text, the same way every example in this guide does - `query` doesn't care whether that
text has a `GROUP BY` in it, since collecting it is the same `ExecutePlan`/Arrow round trip
either way:

<<< @/../fixtures/wordcount.sql

That doesn't mean Blood only has SQL. `select`, `filter` and `limit` are real, typed
`Relation`-building calls - a DataFrame-style API, demonstrated in [Running
queries](/guide/queries) - and they compose on *any* base relation, including one sourced
from a `GROUP BY` query. `--sql-limit` is exactly that: a SQL-sourced aggregate with a
typed `.limit(n)` layered on top, not more SQL text:

<<< @/../native/main.blood#sql-limit{blood}

```sh
/tmp/native 127.0.0.1 15002 --sql-limit "$(cat fixtures/wordcount.sql)" 5
```

```
the	4
dog	2
fox	2
lazy	2
brown	1
```

Same aggregate, the same eight rows truncated to five by a typed call, not by editing the
SQL. `tests/run.sh` checks this exact command too.

RDD-based word count (`SparkContext`, `reduceByKey`) has no equivalent here or in any Spark
Connect client - Spark Connect doesn't expose RDDs at all.
