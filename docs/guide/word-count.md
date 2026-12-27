---
title: Word count across Python, Scala and Blood
description: The same word count, over the same Spark Connect server, from Python, Scala and Blood's typed group_by/agg - all verified by tests/run.sh against a live server.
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

And from Blood, over `select`/`filter`/`limit`'s cousin for grouping, `group_by`/`agg` -
a typed call that builds a real `spark.connect.Aggregate` relation, not SQL text:

<<< @/../spark/relation.blood#groupby{blood}

Wired into `bspark`'s own `groupby` subcommand the same way every other verb in this guide
is - open a session, build the relation, collect, close:

<<< @/../apps/bspark/main.blood#groupby-cli{blood}

```sh
/tmp/bspark groupby --by word --agg "count(*) AS n" "$(cat fixtures/wordcount_base.sql)"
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

`fixtures/wordcount_base.sql` is just the exploded, ungrouped rows - no `GROUP BY` anywhere
in that SQL text. The grouping and the count happen through `group_by(["word"])` and
`agg(["count(*) AS n"])`, and `word` appears in the output without being restated, the same
way `select` never needs you to repeat a column it didn't touch.

All four are real: `tests/run.sh` runs the PySpark client, the Scala Spark Connect client,
this `groupby` invocation, and the SQL-text version below, against one live Spark Connect
server on every change, and checks that every one's output matches.

## Where SQL text is still the answer

`group_by`/`agg` cover grouping and aggregation; joins, window functions and sort don't have
a typed builder yet (see the [roadmap](/project/roadmap)). For those, `query` still takes
trusted SQL text directly, and `query` doesn't care whether that text has a `GROUP BY` in
it either - collecting it is the same `ExecutePlan`/Arrow round trip regardless:

<<< @/../fixtures/wordcount.sql

```sh
/tmp/bspark sql "$(cat fixtures/wordcount.sql)"
```

Same eight rows, same values, because it's the same server running the same kind of
relation tree either way. `bspark sql --limit 5 SQL` composes a typed `Query.limit` on top
of that SQL-sourced aggregate, the same composability `select`/`filter`/`limit` already
have over a plain table - `tests/run.sh` checks that combination too.

RDD-based word count (`SparkContext`, `reduceByKey`) has no equivalent here or in any Spark
Connect client - Spark Connect doesn't expose RDDs at all.
