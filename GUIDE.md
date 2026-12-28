# blood-spark guide

Talk to [Apache Spark](https://spark.apache.org) from [Blood](https://blood-lang.org), entirely
in Blood. `spark/` opens a real gRPC connection straight to a Spark Connect server and
speaks the protocol itself, with no subprocess in the path. `bspark` is its command line.

## Try it in 5 minutes

[Start Spark and build bspark](README.md#try-it-in-5-minutes) if you haven't
already. Run these commands from the checkout with Spark Connect listening
on `127.0.0.1:15002`.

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

## From SQL to Blood

Build the same two columns in Blood. Spark runs the query when you call
`collect`. The result comes back as rows of `spark.Cell` values.

```blood
let rows = spark.with_client<Vec<Vec<spark.Cell>>>("127.0.0.1", 15002u16) { client =>
    spark.query("SELECT id FROM range(3)")?
        .select(["id", "id * 10 AS v"])
        .order_by([spark.col("id")])
        .collect(mut client)?
}?
```

From the root of the checkout, copy the two starter files into a new
directory beside the repository. This gives your program its own package
and lock file.

```sh
mkdir ../first_query &&
  cp examples/first_query/*.blood ../first_query/ &&
  cd ../first_query &&
  blood pkg lock &&
  blood run
```

You should see the same three rows as before.

Open [main.blood](examples/first_query/main.blood). Add
`.filter("id % 2 = 0")` immediately before `.select`, then run `blood run`
again. Only the rows for 0 and 2 remain.

## Where to go next

Return to the checkout with `cd ../blood-spark` for the CLI examples.
Stop the demo server with `docker stop bspark-demo` when you finish.

- [Setup and troubleshooting](https://com-vitthalmirji.github.io/blood-spark/guide/getting-started#troubleshooting)
- [Build a query](https://com-vitthalmirji.github.io/blood-spark/guide/queries)
- [Count words and read CSV or Parquet](https://com-vitthalmirji.github.io/blood-spark/guide/examples)
- [Reuse a session](https://com-vitthalmirji.github.io/blood-spark/guide/sessions)
- [Browse the API](https://com-vitthalmirji.github.io/blood-spark/api/)
