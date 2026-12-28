---
title: Examples
description: Word count and reading CSV/Parquet over a Spark Connect server, in Python, Scala and Blood - verified by tests/run.sh against a live server.
---

# Examples

## Word count

Word count is the example everyone already knows. Here it is over the same Spark Connect
server, from three clients - the same request and response either way, whichever client
sends it:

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

And from Blood - `values_str`, `col`, `explode`, `split`, `group_by`, `count`, `order_by` -
no SQL string anywhere, not even to seed the three input lines. (Every call below is
written as `spark.col(...)`, not bare `col(...)`: Blood has no `import`/`use` statement and
no namespace aliasing, so `spark` - blood-spark's own namespace, not Apache Spark itself -
has to be spelled out in full every time.)

<<< @/../examples/word_count/main.blood#word-count-chain{blood}

That's the whole transformation from `examples/word_count/main.blood`, a standalone
program against the `spark` library with no `bspark` CLI in the path - the shape a
caller's own project looks like after depending on `spark` directly. `with_client` opens
the session, runs the closure, and closes it either way:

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

Sorted descending by count, ties broken by word. All three are real: `tests/run.sh` builds
and runs this program, the PySpark client and the Scala Spark Connect client against one
live Spark Connect server on every change, and checks that every one's output matches.

The same `group_by`/`agg`/`order_by` calls are also wired into `bspark`'s `groupby`
subcommand, for when a CLI invocation is more convenient than a standalone program:

```sh
bspark groupby --by word --agg "count(*) AS n" "$(cat fixtures/wordcount_base.sql)"
```

And `query` still takes trusted SQL text directly for anything without a typed builder yet
(joins and window functions - see the [roadmap](/project/roadmap)):

```sh
bspark sql "$(cat fixtures/wordcount.sql)"
```

Same eight rows, same values, because it's the same server running the same kind of query
regardless of which path built it. `bspark sql --limit 5 SQL` composes a typed `limit` on
top of that SQL-sourced aggregate - `tests/run.sh` checks that combination too.

RDD-based word count (`SparkContext`, `reduceByKey`) has no equivalent here or in any Spark
Connect client - Spark Connect doesn't expose RDDs at all.

## Reading CSV and Parquet

`read_csv` and `read_parquet` start a query from a file or directory, the same way
`DataFrameReader.csv(path)` / `.parquet(path)` do in PySpark and Scala - the server reads
the path, not this client:

<<< @/../examples/reading_files/main.blood#read-csv{blood}

CSV options are the same case-insensitive key/value pairs `DataFrameReader.option(...)`
takes - `header`, `inferSchema`, `delimiter`, and so on. Parquet carries its own schema, so
`read_parquet` takes no options by default:

<<< @/../examples/reading_files/main.blood#read-parquet{blood}

Both return an ordinary query, so `select`, `filter`, `limit`, `group_by` and `order_by`
all compose on top exactly as they do over `query(sql)` or `values`. `read_text` reads a
plain text file one row per line (see [Getting started](./getting-started) for word count
over a real file); `read("json", [path], [])` and `read("orc", [path], [])` reach any other
format Spark supports the same way.

```sh
blood build reading_files.main -o /tmp/reading_files
/tmp/reading_files 127.0.0.1 15002 fixtures/people.csv fixtures/lines.txt
```

```
alice	30
bob	40
the	4
dog	2
fox	2
lazy	2
brown	1
jumps	1
over	1
quick	1
alice	30
bob	40
```

The fifth argument is an optional Parquet path, skipped above since it needs a file
written at test time rather than one already committed to the repo - `tests/run.sh` writes
it with PySpark over the same live server, then reads it, the committed
`fixtures/people.csv` and `fixtures/lines.txt` back through
`read_csv`/`read_text`/`read_parquet`, checking the rows match.

## Reading a local CSV file without the server

`read_csv` has the server read the file. `values_csv` is different: it reads and parses
the CSV on this machine, then sends the rows as a `LocalRelation` - for when the file is
local to the caller rather than wherever Spark itself runs. Every column comes back as
`str` (no `inferSchema`-style type guessing):

<<< @/../examples/reading_files/main.blood#values-csv{blood}

Use `read_csv` instead whenever the file is reachable from the Spark cluster - it's
simpler, and gets real schema inference for free.

## Payout reconciliation

The deposit is 1000 cents. Two amounts moved by 100 cents in opposite
directions. Run the example against a local Spark Connect server from
the repository root to see which entries changed.

```sh
blood run payout.main -- 127.0.0.1 15002 fixtures/changes.sql
```

| Transaction | Expected cents | Actual cents |
| --- | ---: | ---: |
| txn_A | 1200 | 1300 |
| txn_B | -200 | -300 |

The SQL groups by transaction ID and orders the discrepancies. Blood checks
the column names and types of each returned batch before printing results.
A missing side prints as NULL. The input fixture assumes non-null cents.
A duplicate ID is flagged by the SQL and its amounts are summed. An empty
result carries no transaction details and does not verify the bank deposit.

<<< @/../examples/payout/main.blood{blood}
