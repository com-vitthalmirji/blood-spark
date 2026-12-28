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

`collect` caps the result at 100 rows regardless of `limit`, and fails the whole call
rather than hand back a partial grid. Supported cell types are integers, floats, booleans
and strings, with null.

## Grouping, aggregating and ordering

`group_by`/`agg` are the same kind of query builder:
`query(sql)?.group_by(["word"]).agg(["count(*) AS n"])` groups and aggregates, grouping
keys included in the output automatically. `order_by` sorts the same way.

There's also a typed column API - `col`, `explode`, `split`, `.alias`, `.desc`/`.asc` -
alongside the SQL-expression-string one, for building expressions without strings:
`select_expr([explode(split(col("line"), " ")).alias("word")])`. See
[Examples](./examples) for the full example, verified against a live server.
