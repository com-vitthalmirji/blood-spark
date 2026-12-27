---
title: Word count across Python, Scala and Blood
description: The same word count, over the same Spark Connect server, from Python, Scala and Blood's own typed col/explode/split/groupBy/orderBy - all verified by tests/run.sh against a live server.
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

And from Blood - `col`, `explode`, `split`, `group_by`, `count`, `order_by` building real
`UnresolvedAttribute`, `UnresolvedFunction`, `Aggregate` and `Sort` relations, the same
structured expression tree the Python and Scala clients send, not a SQL string:

<<< @/../examples/word_count/main.blood#word-count-chain{blood}

That's the whole transformation from `examples/word_count/main.blood`, a standalone
program against the `spark` library with no `bspark` CLI in the path - the shape a
caller's own project looks like after depending on `spark` directly:

```sh
blood build word_count.main -o /tmp/word_count
/tmp/word_count 127.0.0.1 15002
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

Sorted descending by count, ties broken by word - `order_by([col("count").desc(), col("word")])`
- the same as the Python and Scala output above. All three are real: `tests/run.sh` builds
and runs this program, the PySpark client and the Scala Spark Connect client against one
live Spark Connect server on every change, and checks that every one's output matches.

## The building blocks

`Expr` wraps a real `spark.connect.Expression`. `col` builds an `UnresolvedAttribute`;
`explode` and `split` build `UnresolvedFunction` calls; `.alias` builds an `Alias`; `.desc`
and `.asc` build a `SortOrder` for `order_by`. None of this is SQL text:

<<< @/../spark/relation.blood#expr{blood}

`group_by`/`agg` are the same kind of typed call, building a real `spark.connect.Aggregate`
relation - `GroupedQuery.count()` is a shorthand for `agg(["count(*) AS count"])`, named
`count` the same way Spark's own `.groupBy(...).count()` names it:

<<< @/../spark/relation.blood#groupby{blood}

`select_expr` takes `Vec<Expr>` where `select` takes `Vec<str>` - Blood has no overloading
by parameter type, so the typed and the SQL-expression-string paths get different names
rather than one name doing two things depending on what you pass it.

## Also available: the CLI, and SQL text

The same `group_by`/`agg`/`order_by` calls are wired into `bspark`'s `groupby` subcommand
too, for when a CLI invocation is more convenient than a standalone program:

<<< @/../apps/bspark/main.blood#groupby-cli{blood}

```sh
bspark groupby --by word --agg "count(*) AS n" "$(cat fixtures/wordcount_base.sql)"
```

And `query` still takes trusted SQL text directly for anything without a typed builder yet
(joins and window functions - see the [roadmap](/project/roadmap)) - `query` doesn't care
whether that text has a `GROUP BY` in it, since collecting it is the same `ExecutePlan`/Arrow
round trip either way:

<<< @/../fixtures/wordcount.sql

```sh
bspark sql "$(cat fixtures/wordcount.sql)"
```

Same eight rows, same values, because it's the same server running the same kind of
relation tree regardless of which path built it. `bspark sql --limit 5 SQL` composes a
typed `Query.limit` on top of that SQL-sourced aggregate - `tests/run.sh` checks that
combination too.

RDD-based word count (`SparkContext`, `reduceByKey`) has no equivalent here or in any Spark
Connect client - Spark Connect doesn't expose RDDs at all.
