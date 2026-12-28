# Running queries

`spark.query(sql)?` wraps one trusted SELECT in a query. `select` and `filter` add to it;
`limit` caps it. `collect` runs the whole thing and returns `Vec<Vec<spark.Cell>>` in
column order - `select` replaces the column list each time it's called, matching
`selectExpr` semantics rather than adding to it.

Here is a full example, taken directly from the same handler the `relation` subcommand runs:

<<< @/../apps/bspark/main.blood#relation{blood}

```sh
/tmp/bspark relation fixtures/frame.sql
```

## Keep Arrow batches or read cells

Use `collect(mut client)` to read integer, float, boolean, string and null cells.
Use `collect_batches(mut client)` to retain the schema and typed columns in
`Vec<arrow.RecordBatch>`. Declare `Dep { name: "arrow", source: .Blood }` alongside
the Spark dependency when referring to Arrow types in your package.

Both calls accept at most 100 rows and 1 MiB of cumulative Arrow IPC payload.
They fail the whole call on overflow. A server limit of 101 lets the client
detect an extra row. A smaller explicit `limit` still applies. Each payload
also has 1 MiB limits for Arrow metadata and decompression. These checks happen
after gRPC receives a message. They do not cap process memory or server work.

The [payout example](./examples#payout-reconciliation) uses column names and
types to tell two signed amounts apart even when their sum stays the same.

## Grouping, aggregating and ordering

`group_by`/`agg` are the same kind of query builder:
`query(sql)?.group_by(["word"]).agg(["count(*) AS n"])` groups and aggregates, grouping
keys included in the output automatically. `order_by` sorts the same way.

There's also a typed column API - `col`, `explode`, `split`, `.alias`, `.desc`/`.asc` -
alongside the SQL-expression-string one, for building expressions without strings:
`select_expr([explode(split(col("line"), " ")).alias("word")])`. See
[Examples](./examples) for the full example, verified against a live server.
