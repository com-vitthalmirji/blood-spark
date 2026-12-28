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

You have a CSV on your laptop. Can Spark see it? That depends on which
machine opens the file. Try reading it both ways in the same program.

| Where is the file? | Call | Who opens it? |
| --- | --- | --- |
| On your laptop | `values_csv` | Blood parses the CSV locally and sends text columns to Spark. |
| In storage Spark can reach | `read_csv` or `read_text` | Spark reads the path. CSV can infer types. |
| A Parquet file Spark can reach | `read_parquet` | Spark reads the schema from the file. |

### Run the file example in Docker

Start the [demo container](./getting-started) if you stopped it. Run the
following from the **blood-spark checkout**, even if you just built the
standalone report in `first_report`. Run `cd ../blood-spark` first if needed.

Copy the two sample files into Spark's working directory. The shell reads
the files on your laptop. The commands in quotes write them inside Docker.

```sh
docker exec bspark-demo mkdir -p fixtures
docker exec -i bspark-demo sh -c 'cat > fixtures/people.csv' < fixtures/people.csv
docker exec -i bspark-demo sh -c 'cat > fixtures/lines.txt' < fixtures/lines.txt
```

Wait for `Spark Connect server started` in `docker logs bspark-demo`, then build and run the example.

```sh
blood build reading_files.main -o ./reading_files
./reading_files 127.0.0.1 15002 fixtures/people.csv fixtures/lines.txt
```

The program prints three reports in order. Spark reads the CSV, Spark counts
words in the text file, then Blood reads its local CSV and sends the rows
to Spark for sorting. That's why Alice and Bob appear twice.

```text
alice   30
bob     40
the     4
dog     2
fox     2
lazy    2
brown   1
jumps   1
over    1
quick   1
alice   30
bob     40
```

### Change just the server copy

Add Carol inside the container and run the same program again.

```sh
docker exec bspark-demo sh -c 'printf "carol,25\n" >> fixtures/people.csv'
./reading_files 127.0.0.1 15002 fixtures/people.csv fixtures/lines.txt
```

Only the first report includes `carol   25`. The last one still has two
people. You can repeat the copy step to reset the data. Run
`docker stop bspark-demo` when done. A new container needs fresh copies.

::: tip Spark reports PATH_NOT_FOUND
Run `docker exec bspark-demo ls fixtures`. If the file exists only on your
laptop, repeat the copy step or use `values_csv` in your own program.
:::

### How the program reads each file

Spark uses the CSV header for the column names and infers the types.

<<< @/../examples/reading_files/main.blood#read-csv{blood}

Each line of text arrives in a column named `value`. Split the words,
count them and order ties alphabetically.

<<< @/../examples/reading_files/main.blood#read-text-word-count{blood}

For a small local CSV, Blood reads the file and builds a local relation.
A Spark connection is still required to execute the query.

<<< @/../examples/reading_files/main.blood#values-csv{blood}

For Parquet, pass an optional fifth argument with a server-visible path
containing a `name` column. The integration suite creates this file with
PySpark. The two sample files above are sufficient for the first run.

<<< @/../examples/reading_files/main.blood#read-parquet{blood}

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
