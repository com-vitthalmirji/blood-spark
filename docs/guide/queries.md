# Running queries

## The problem with just sending SQL text

A scalar read is one SQL string in, one value out. That stops working the moment you want
to reshape a result - add a filter, drop some columns, cap the row count - without handing
Spark a brand-new, hand-assembled SQL string each time. The obvious way to do that is string
concatenation: wrap the previous SQL in a subquery and tack a `WHERE` or `LIMIT` onto the
outside. It's fragile the moment any piece of it is programmatic rather than literal, and it
gives you no structural guarantee that what you're building still starts with `SELECT` - the
one rule this client enforces before anything reaches the network.

## A real relation tree instead

`spark.query(sql)?` wraps one trusted SELECT in a real `spark.connect.Relation` - the same
recursive, boxed structure Spark's own planner works with, not a string. `select` and
`filter` wrap that relation in real `Project` and `Filter` relations (each boxes its input,
since a relation nests arbitrarily deep); `limit` wraps it in a real `Limit`. None of the
three can fail, since they only assemble data in memory; `collect` is the only step that
touches the network.

Here is a full example, taken directly from the same handler the `relation` subcommand runs:

<<< @/../apps/bspark/main.blood#relation{blood}

`collect` sends the whole tree in one `ExecutePlanRequest`, a server-streaming RPC, reads
responses until `ResultComplete`, and decodes each returned Arrow IPC batch with
`arrow.read_stream`, returning `Vec<Vec<spark.Cell>>` in column order. `select` replaces the
column list each time it's called, matching `selectExpr` semantics rather than adding to it.
There's no `order_by` yet; sort inside the SQL that supplies the base relation, or treat row
order as unspecified.

Bounds are unconditional: `collect` caps the result at 100 rows regardless of `limit`, and
fails the whole call rather than hand back a partial grid. Cell decoding covers `Int64`,
`Int32`, `Int16`, `Int8`, `Float64`, `Float32`, `Boolean` and `Utf8` columns; anything else
fails closed with an unsupported-column error instead of guessing at a representation.

## What this proves

```sh
/tmp/bspark relation fixtures/frame.sql
```

Reading a fixture that hides a 1200-to-1300-cent and a -200-to--300-cent change prints both
rows with a derived double and boolean column added - every supported cell type exercised
through the real tree, not a stand-in for it, in one test run.

## Grouping, aggregating and ordering

`group_by`/`agg` are the same kind of typed, in-memory relation builder:
`query(sql)?.group_by(["word"]).agg(["count(*) AS n"])` builds a real
`spark.connect.Aggregate` relation, grouping keys included in the output automatically.
`order_by` builds a real `Sort` relation the same way.

There's also a typed column API - `col`, `explode`, `split`, `.alias`, `.desc`/`.asc` -
alongside the SQL-expression-string one, for building real `UnresolvedAttribute` /
`UnresolvedFunction` / `SortOrder` expressions instead of strings:
`select_expr([explode(split(col("line"), " ")).alias("word")])`. See [Word count across
Python, Scala and Blood](./word-count) for the full example, verified against a live
server.
