---
title: Examples
description: Job counts, word count and reading CSV or Parquet with Blood, Python and Scala against a live Spark Connect server.
---

# Examples

Run these examples from the root of a [source checkout](./installation#build-from-source)
with Blood 0.0.30. Keep the [demo server](./getting-started) running.
The integration suite checks the results against Spark Connect.

## Which two jobs failed most often?

Each row in [jobs.csv](https://github.com/com-vitthalmirji/blood-spark/blob/main/fixtures/jobs.csv)
represents one run. From the checkout, keep the [demo server](./getting-started)
running and put the file where Spark can read it.

```sh
docker cp fixtures/jobs.csv bspark-demo:/tmp/jobs.csv
blood build job_counts.main -o /tmp/job_counts
/tmp/job_counts failed /tmp/jobs.csv
```

```text
alpha: 2
beta: 1
```

Beta and gamma each failed once. Sorting by job name breaks the tie.
Change just the status to count successful runs.

```sh
/tmp/job_counts ok /tmp/jobs.csv
```

```text
gamma: 2
beta: 1
```

Try `paused` for an empty result. No matching rows means a successful run
with no output. A missing file gives an error and a nonzero exit code.

If Spark runs directly on your machine, skip the Docker copy and pass
`"$PWD/fixtures/jobs.csv"` as the second argument. The optional third
argument is the local Spark Connect port, which defaults to 15002.

To see why the second sort key matters, change `spark.col("job").asc()` to
`spark.col("job").desc()` in `examples/job_counts/main.blood`. Rebuild and run
the failed report again. Alpha still comes first with two failures. Gamma now
wins the tie with beta for second place.

### How the report works

Build the plan without opening a connection. Spark filters the rows and
counts the runs, so at most two rows come back.

<<< @/../examples/job_counts/main.blood#report{blood}

`with_client` opens the session. `collect_as` runs the plan once and checks
each row with `report_line`. The [complete program](https://github.com/com-vitthalmirji/blood-spark/blob/main/examples/job_counts/main.blood)
prints the lines after the session closes.

<<< @/../examples/job_counts/main.blood#run{blood}

## Word count

Use the same [Spark Connect server](./getting-started) for all three clients.
The Blood example below runs from the checkout. The other examples assume
a standalone PySpark or Scala Spark Connect client. When launching the Scala
client directly with Java 21, pass `--add-opens=java.base/java.nio=ALL-UNNAMED`
to `java` so Arrow can access its buffers.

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
spark.stop()
```

```scala
import org.apache.spark.sql.SparkSession
import org.apache.spark.sql.functions.{col, explode, split}

val spark = SparkSession.builder.remote("sc://127.0.0.1:15002").getOrCreate()
import spark.implicits._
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
spark.stop()
```

### Typed word counts in Blood

The result has two columns: a word and its count. Check them once in a decoder so the rest
of the program can use `row.word` and `row.count`.

<<< @/../examples/word_count/main.blood#word-count-decoder{blood}

Build the query and collect it as `Vec<WordCount>`.

<<< @/../examples/word_count/main.blood#word-count-chain{blood}

The [complete program](https://github.com/com-vitthalmirji/blood-spark/blob/main/examples/word_count/main.blood)
handles `InvalidWordCount` separately from `spark.Failure`. It prints only after all rows
pass and `with_client` has attempted to close the session.

```sh
blood build word_count.main -o /tmp/word_count
/tmp/word_count 127.0.0.1 15002
```

```text
the	4
dog	2
fox	2
lazy	2
brown	1
jumps	1
over	1
quick	1
```

Sorted descending by count, ties broken by word. The integration suite runs this program,
the PySpark client and the Scala Spark Connect client against one live server and checks
that every row matches.

Try adding a second `fox` to the end of the first line in `LINES` in
`examples/word_count/main.blood`. Rebuild and run the program again.
`fox` moves into second place with three occurrences. The plan is built
locally until `collect_as` sends it to Spark.

From the checkout, `bspark groupby` returns the same counts in unspecified order.

```sh
bspark groupby --by word --agg "count(*) AS n" "$(cat fixtures/wordcount_base.sql)"
```

For the same ordering as the Blood program, run the SQL fixture with its explicit `ORDER BY`.

```sh
bspark sql "$(cat fixtures/wordcount.sql)"
```

`bspark sql --limit 5 SQL` composes a typed limit on top of SQL-sourced output, and the
integration suite checks that combination. RDD-based word count (`SparkContext`,
`reduceByKey`) has no equivalent here or in any Spark Connect client; Spark Connect does
not expose RDDs.

## Reading CSV and Parquet

A CSV can live on your laptop or somewhere Spark can reach. The call decides who opens it.

| Where is the file? | Call | Who opens it? |
| --- | --- | --- |
| On your laptop | `values_csv` | Blood parses the CSV locally and sends text columns to Spark. |
| In storage Spark can reach | `read_csv` or `read_text` | Spark reads the path. CSV can infer types. |
| A Parquet file Spark can reach | `read_parquet` | Spark reads the schema from the file. |

### Run the file example in Docker

Start the [demo container](./getting-started) if it is not running. Run these commands
from the **blood-spark checkout**.

Copy the sample files into Spark's working directory. The shell reads them on your
laptop; the commands in quotes write them inside Docker.

```sh
docker exec bspark-demo mkdir -p fixtures
docker exec -i bspark-demo sh -c 'cat > fixtures/people.csv' < fixtures/people.csv
docker exec -i bspark-demo sh -c 'cat > fixtures/lines.txt' < fixtures/lines.txt
```

Wait for `Spark Connect server started` in `docker logs bspark-demo`, then build and run:

```sh
blood build reading_files.main -o ./reading_files
./reading_files 127.0.0.1 15002 fixtures/people.csv fixtures/lines.txt
```

The program prints three reports: Spark reads the CSV, Spark counts words in the text
file, then Blood reads its local CSV and sends rows to Spark for sorting. That is why
Alice and Bob appear twice.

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

Only the first report includes `carol   25`; the last still has two people. Repeat the
copy step to reset the data. Run `docker stop bspark-demo` when done.

::: tip Spark reports PATH_NOT_FOUND
Run `docker exec bspark-demo ls fixtures`. If the file exists only on your laptop,
repeat the copy step or use `values_csv` in your own program.
:::

### How the program reads each file

Spark uses the CSV header for column names and infers the types.

<<< @/../examples/reading_files/main.blood#read-csv{blood}

Each line arrives in a column named `value`. Split the words, count them and order ties
alphabetically.

<<< @/../examples/reading_files/main.blood#read-text-word-count{blood}

For a [small local CSV](/project/limits#local-csv-input), Blood builds a local relation.
Every record must have the same number of fields as the header. A mismatch reports the starting line and
both counts. A Spark connection is still required to run the query.

<<< @/../examples/reading_files/main.blood#values-csv{blood}

For Parquet, pass an optional fifth argument with a server-visible path containing a `name`
column. The integration suite creates this file with PySpark; the two sample files above
are enough for the first run.

<<< @/../examples/reading_files/main.blood#read-parquet{blood}
