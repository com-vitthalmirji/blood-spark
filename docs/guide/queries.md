# Running queries

`spark.query(sql)?` wraps one trusted SELECT in a query. `select` and `filter` add to it;
`limit` caps it. `collect` runs the whole thing and returns `Vec<Vec<spark.Cell>>` in
column order - `select` replaces the column list each time it's called, matching
`selectExpr` semantics rather than adding to it.

## Build a filter in Blood

Keep IDs greater than two and exclude ID five. This builds a plan locally.

```blood
let above_two = spark.col("id").gt(spark.lit_i64(2))
let five = spark.col("id").equal_to(spark.lit_i64(5))
let plan = spark.query("SELECT id FROM range(7)")?
    .filter_expr(above_two.and(five.not()))
```

Running `plan.collect(mut client)?` returns IDs 3, 4 and 6.
Comparisons produce a `Predicate`. Blood rejects a bare `spark.col("id")`
in `filter_expr` or as an argument to `and` or `or`. Spark still checks
column names and operand types against the actual data.

Use `lit_str` for text values, including those with quotes. The client
sends the value as a literal. For trusted SQL, `filter("id > 2 AND id <> 5")`
remains available.

### Comparing nullable columns

`equal_to` returns unknown when either operand is null. Negating unknown
leaves it unknown, and a filter keeps only true rows. Use `eq_null_safe`
to treat two nulls as equal and one null as a mismatch.

The `relation` command uses this rule when comparing two columns.

<<< @/../apps/bspark/main.blood#relation{blood}

```sh
./bspark relation fixtures/frame.sql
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

The [first query](./getting-started#first-query) uses `collect` and matches
each cell against `.I64` before printing its value.

## Collect into your own type

Use `collect_as<T>(mut client, decoder)` when the expected row shape is known.
The [word count example](./examples#typed-word-counts-in-blood) uses
`collect_as<WordCount>(mut client, word_count_row)`.

The client first runs `collect` with the same row and byte limits. It then
passes each row to the decoder in order. The cells and the decoded values
can both be in memory during this step. If a decoder fails, its original
error reaches the caller and no partial vector is returned. Keep printing
and writes outside the decoder so a later failure leaves no partial output.

Spark determines the schema at runtime. The decoder sees cells by position.
It never runs for an empty result. Use `collect_batches` to inspect column
names and Arrow types when order alone is insufficient.

## Grouping, aggregating and ordering

`group_by`/`agg` are the same kind of query builder:
`query(sql)?.group_by(["word"]).agg(["count(*) AS n"])` groups and aggregates, grouping
keys included in the output automatically. `order_by` sorts the same way.

There's also a typed column API - `col`, `explode`, `split`, `.alias`, `.desc`/`.asc` -
alongside the SQL-expression-string one, for building expressions without strings:
`select_expr([explode(split(col("line"), " ")).alias("word")])`. See
[Examples](./examples) for the full example, verified against a live server.
