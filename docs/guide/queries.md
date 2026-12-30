---
title: Running queries
description: Build typed Spark queries in Blood, collect rows or Arrow batches, and understand result limits.
---

# Running queries

A query starts with `spark.query(sql)?`, which wraps one trusted `SELECT` and builds a
`spark.connect.Relation` locally. Nothing leaves Blood until you run the plan.

| Step | Calls |
| --- | --- |
| Start | `query`, `values`, `values_str`, `values_csv`, `read`, `read_csv`, `read_parquet`, `read_text` |
| Shape | `select`, `filter`, `filter_expr`, `limit`, `group_by`, `agg`, `order_by` |
| Expressions | `col`, `explode`, `split`, `.alias`, `.desc`, `.asc`, `lit`, `lit_i64`, `lit_str` |
| Run | `collect`, `collect_batches`, `collect_as`, `scalar` |

## Build a filter in Blood

Keep IDs greater than two and exclude ID five. Blood checks the comparisons while
building the program; the query stays local until collection.

```blood
let above_two = spark.column<i64>("id").gt(spark.lit(2i64))
let five = spark.column<i64>("id").equal_to(spark.lit(5i64))
let plan = spark.query("SELECT id FROM range(7)")?
    .filter_expr(above_two.and(five.not()))
```

Running `plan.collect(mut client)?` returns IDs 3, 4 and 6. Comparisons produce a
`Predicate`; Blood rejects a bare column in `filter_expr` or as an argument to `and` or
`or`.

### Check comparison operands

Use `column<i64>` for integers and `column<str>` for text. The type of `lit` comes from
its value. Both operands of `gt`, `equal_to` and `eq_null_safe` must have the same type.
Replacing `2i64` above with `"2"` produces a compile error. Text values stay literal,
including quotes.

```blood
let name = spark.column<str>("name").equal_to(spark.lit("O'Brien"))
```

A column annotation states what you expect. It adds no cast or schema request. Spark
still resolves names and applies its own type coercion rules to the actual data. For
dynamic expressions, keep using `spark.col` with `lit_i64` or `lit_str`. For trusted SQL,
`filter("id > 2 AND id <> 5")` remains available.

### Comparing nullable columns

`equal_to` returns unknown when either operand is null. Negating unknown leaves it
unknown, and a filter keeps only true rows. Use `eq_null_safe` to treat two nulls as
equal and one null as a mismatch.

The `relation` command uses this rule when comparing two columns.

<<< @/../apps/bspark/main.blood#relation{blood}

```sh
./bspark relation fixtures/frame.sql
```

## Keep Arrow batches or read cells

- **`collect(mut client)`** returns `Vec<Vec<spark.Cell>>` for integers, floats,
  booleans, strings and nulls.
- **`collect_batches(mut client)`** keeps the schema and typed columns in
  `Vec<arrow.RecordBatch>`. Declare `Dep { name: "arrow", source: .Blood }` alongside the
  Spark dependency when referring to Arrow types in your package.

Both calls enforce the [result limits](/project/limits#result-bounds): at most 100 rows
and 1 MiB of cumulative Arrow IPC payload, with no partial rows returned. The client asks
Spark for at most 101 rows so it can tell a complete answer from an oversized one. A
smaller explicit `limit` still applies.

The [first query](./getting-started#first-query) uses `collect` and matches each cell
against `.I64` before printing its value.

## Collect into your own type

Use `collect_as<T>(mut client, decoder)` when the expected row shape is known. The
[word count example](./examples#typed-word-counts-in-blood) uses
`collect_as<WordCount>(mut client, word_count_row)`.

The client first runs `collect` with the same row and byte limits, then passes each row to
the decoder in order. The cells and decoded values can both be in memory during this step.
If a decoder fails, its original error reaches the caller and no partial vector is
returned. Keep printing and writes outside the decoder so a later failure leaves no
partial output.

Spark determines the schema at runtime. The decoder sees cells by position and never runs
for an empty result. Use `collect_batches` to inspect column names and Arrow types when
order alone is insufficient.

## Grouping, aggregating and ordering

`group_by`/`agg` build the same kind of query plan:
`query(sql)?.group_by(["word"]).agg(["count(*) AS n"])` groups and aggregates, with the
grouping keys included in the output automatically.

`order_by` follows Spark SQL's default null ordering for each key.
A bare column or `.asc()` puts nulls first. Use `.desc()` for descending
order with nulls last.

The typed column API (`col`, `explode`, `split`, `.alias`, `.desc`/`.asc`) builds
expressions without SQL strings, for example
`select_expr([explode(split(col("line"), " ")).alias("word")])`. See
[Examples](./examples) for the full example, verified against a live server.

## Read one integer from a plan

Inside `with_client`, use `scalar` when you expect exactly one cell.

```blood
let id = spark.column<i64>("id")
let answer = spark.query("SELECT id FROM range(3)")?
    .filter_expr(id.gt(spark.lit(1i64)))
    .scalar(mut client)?
```

This returns `.Some(2)`. A single SQL null returns `.None`. Zero rows, extra rows or
columns, and non-integer values fail with `Failure.Decode` within the usual
[result limits](./sessions#handling-failures). The SQL helper `spark.scalar(sql, mut client)?`
uses the same action.
