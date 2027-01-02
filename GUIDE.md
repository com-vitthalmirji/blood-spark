# blood-spark guide

Talk to [Apache Spark](https://spark.apache.org) from [Blood](https://blood-lang.org), entirely
in Blood. `spark/` opens a real gRPC connection straight to a Spark Connect server and
speaks the protocol itself, with no subprocess in the path. `bspark` is its command line.

## Try it in 5 minutes

[Install bspark and start the demo](README.md#try-it-in-5-minutes). With Spark
Connect running at `127.0.0.1:15002`, ask for a single number.

```sh
bspark scalar "SELECT sum(id) FROM range(10)"
```

Expect **45**. Now run a query that returns three rows.

```sh
bspark sql "SELECT id, id * 10 AS v FROM range(3) ORDER BY id"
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

[Run the complete starter](https://blood-spark.dev/guide/getting-started#first-query)
with blood-spark v0.3.0 and Blood 0.0.28. Add `.filter("id % 2 = 0")`
before `.select` to keep just IDs 0 and 2. If you started the demo,
run `docker stop bspark-demo` when you finish.

## Where to go next

The workspace examples and API reference follow
[the source checkout](https://blood-spark.dev/guide/installation#build-from-source)
with Blood 0.0.30.

- [Setup and troubleshooting](https://blood-spark.dev/guide/getting-started#troubleshooting)
- [Build a query](https://blood-spark.dev/guide/queries)
- [Count words and read CSV or Parquet](https://blood-spark.dev/guide/examples)
- [Reuse a session](https://blood-spark.dev/guide/sessions)
- [Browse the API](https://blood-spark.dev/api/)
- [Sponsor blood-spark](https://blood-spark.dev/sponsor)
