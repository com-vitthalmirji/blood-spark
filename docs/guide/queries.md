# Running queries

`native.query(sql)?` wraps one trusted SELECT in a real `spark.connect.Relation`, the same
recursive, boxed structure Spark's own planner works with. Nothing runs on Spark until you
call `collect`. `select` and `filter` wrap that relation in real `Project` and `Filter`
relations (each boxes its input, since a relation nests arbitrarily deep); `limit` wraps it
in a real `Limit`. None of the three can fail, since they only assemble data; `collect` is
the only step that touches the network.

Here is a full example, taken directly from the same handler the `--relation` flag runs:

<<< @/../native/main.blood#relation{blood}

`collect` sends the whole tree in one `ExecutePlanRequest`, a server-streaming RPC, reads
responses until `ResultComplete`, and decodes each returned Arrow IPC batch with
`arrow.read_stream`, returning `Vec<Vec<native.Cell>>` in column order. `select` replaces
the column list each time it's called, matching `selectExpr` semantics rather than adding
to it. There's no `order_by` yet; sort inside the SQL that supplies the base relation, or
treat row order as unspecified.

Bounds are unconditional: `collect` caps the result at 100 rows regardless of `limit`, and
fails the whole call rather than hand back a partial grid. Cell decoding covers `Int64`,
`Int32`, `Int16`, `Int8`, `Float64`, `Float32`, `Boolean` and `Utf8` columns; anything else
fails closed with an unsupported-column error instead of guessing at a representation.

```sh
/tmp/native 127.0.0.1 15002 --relation fixtures/frame.sql
```

Reading a fixture that hides a 1200-to-1300-cent and a -200-to--300-cent change prints both
rows with a derived double and boolean column added, to exercise every type end to end.
