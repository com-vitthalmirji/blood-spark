---
title: Running queries
description: Build typed Spark queries in Blood, collect rows or Arrow batches, and understand result limits.
---

# Running queries

Use `spark.query(sql)?` for trusted SQL or start from a table or file. Build
the plan locally, then ask Spark for its schema, collect rows or save the result.

::: tip Which version?
This page follows [the source checkout](./installation#build-from-source)
with Blood 0.0.30. For the v0.3.0 library, start with the
[standalone program](./getting-started#first-query).
:::

SQL can start with `SELECT`, `WITH`, `VALUES`, `TABLE` or a parenthesis, after any
comments. Commands are refused, including an `INSERT` after `WITH`, because Spark would run
it again each time you collect. `FROM` at the start is refused for the same reason. Write
`SELECT * FROM` instead.

| Step | Calls |
| --- | --- |
| Start | `table`, `bound`, `query`, `values`, `values_str`, `values_csv`, `read`, `read_csv`, `read_csv_checked`, `read_parquet`, `read_text` |
| Shape | `alias`, `join`, `join_on`, `cross_join`, `union`, `union_by_name`, `distinct`, `with_column`, `select`, `filter`, `filter_expr`, `limit`, `group_by`, `agg_expr`, `agg`, `order_by` |
| Expressions | `column`, `literal_column`, `col`, `explode`, `split`, `.equal_to`, `.not_equal_to`, `.lt`, `.le`, `.gt`, `.ge`, `.alias`, `.desc`, `.asc`, `.nulls_first`, `.nulls_last`, `lit`, `lit_i64`, `lit_str` |
| Text | `.trim`, `.lower`, `.upper`, `.substring`, `.length`, `.regexp_replace`, `concat`, `concat_ws` |
| Run | `schema`, `write(...).save`, `collect_projected`, `collect_into`, `collect_checked`, `collect`, `collect_batches`, `collect_as`, `scalar`, `count`, `is_empty` |

See [Save a batch](#save-a-batch-and-preview-two-rows) for a complete pipeline.

## Let the row choose the columns

An order has a large payload. Your report needs two numbers. Declare them once
and reuse the fields for a typed filter, a sort key and the returned rows.

<<< @/../examples/orders/main.blood#order{blood}

Spark generates four orders. Each payload alone exceeds the 1 MiB read limit.
The source puts cents before id. The struct asks for id first.

<<< @/../examples/orders/main.blood#read{blood}

With the [demo server](./getting-started) running, use Blood 0.0.30 from the
root of a checkout of `main`. This example is newer than v0.3.0.

```sh
blood pkg fetch
blood run orders.main
```

```text
Order 2: 200 cents
Order 3: 300 cents
```

Change `100i64` to `200i64` in `examples/orders/main.blood` and run again.
Only order 3 remains. Try `"200"` to see Blood reject a text threshold at
compile time. Use `blood run orders.main -- 15003` for another local port.

| What you need | Call |
| --- | --- |
| Ask Spark for exactly the declared columns in order | `collect_projected<Order>(mut client)?` |
| Reject any unexpected field or order in the existing result | `collect_into<Order>(mut client)?` |

Both paths check every returned Arrow schema before decoding, including empty
results. The projected read adds a final selection to the existing plan. It
preserves filters and aliases. A field dropped by an earlier selection stays
unavailable. The client sends one execution request with no preliminary schema
lookup. Normal result limits and operation cleanup still apply.

For a literal top-level column named `order.id`, map a field like this.

```blood
@derive(spark.Row)
priv struct Key {
    @spark.Row(column: "order.id")
    id: i64,
}
```

The generated handle and the projection use the same literal name, even for
dots and backticks. Use an explicit selection and alias for a nested path.
Spark resolves names and computes the result. A smaller reply does not guarantee
a smaller storage scan. The server may still need other columns for filtering
or sorting. Enforce access permissions on the server.

## A dot in a header or a path?

A CSV header can contain `a.b`. A struct called `a` can also have a field
called `b`. Use `literal_column` for the whole header and `column` for the path.

<<< @/../tests/ingestion.blood#literal-column{blood}

With `7` in the header field and `99` in the struct, the filter checks `7`
and the result is `flat = 7` and `nested = 99`. If the header field is missing,
Spark rejects the query. A literal `*` selects just that field. Pass the original
name, including any backticks. Spark still controls case sensitivity.

`values_csv` reads a [bounded local file](/project/limits#local-csv-input)
and sends text columns as Arrow when you run the plan.
`read_csv` builds a plan for files the server can see. Pass `[("header", "true")]`
to use the first row as names. Keep codes like `007` as text by leaving type
inference off. The type on a column checks your Blood comparisons and does
not convert the input.

## Check CSV headers before using the rows

If `customer` and `amount` trade places, both can still look like valid integers.
Use `read_csv_checked` when the file has a header and you know its order.
For example, save this as `payments.csv` where Spark can read it.

```csv
customer,amount,"bank,code"
99,7,007
```

Declare every column in file order. The same row supplies the input schema,
typed column handles and result decoder.

<<< @/../tests/checked_csv.blood#checked-csv{blood}

With an open client `c`, collect the rows in a function that can fail with
`spark.Failure`.

```blood
let rows = payments(["payments.csv"])?.collect_into<Payment>(mut c)?
```

The row contains customer `99`, amount `7` and text `"007"`. An empty amount
decodes as `.None`. Use `Option<i64>` and `Option<str>`. Other declarations
and empty or blank paths fail locally with `Failure.Input`.

**Choose paths carefully.** Pass individual files to restrict the read.
Directories include nested files. A folder like `customer=81` cannot supply
a missing CSV column. Use `read_csv` for Spark partition discovery, other
formats of CSV or custom options.

Spark checks each scanned header by position using the session's case rules.
It rejects reversed or missing fields even if you select only the bank code.
Checking the whole header can cost extra parsing on wide files. If a scan
fails, collection returns a failure without partial rows. The client hides
remote error text because it can contain the offending record.

A preview cannot certify the dataset. A zero limit can skip a bad file.
Spark rejects a malformed integer when it converts the value, but selecting
just the code can skip that conversion. A correct header cannot reveal values
swapped within a row.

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

Use `column<i64>` for integers, `column<str>` for text, `column<bool>` for flags
and `column<f64>` for doubles. The type of `lit` comes from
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

Use `is_null()` to include items with a missing quantity alongside positive quantities.

<<< @/../tests/predicates.blood#positive-or-missing{blood}

This keeps IDs 1 and 2. For a missing quantity, `qty > 0 OR NOT (qty > 0)`
is still unknown. That filter would keep IDs 2 and 3 instead.

Use `is_not_null()` to keep present values. To see true, false and null for
each row, replace `.filter_expr(move keep)` with
`.select_expr([spark.col("id"), keep.alias("included")])`. The alias turns
the predicate into a column expression. Only a predicate can go into `filter_expr`.

The `relation` command compares two columns using null-safe equality.

<<< @/../apps/bspark/main.blood#relation{blood}

```sh
bspark relation fixtures/frame.sql
```

## Keep Arrow batches or read cells

- **`collect(mut client)`** returns `Vec<Vec<spark.Cell>>` for integers, floats,
  booleans, strings, exact decimals, dates, timestamps and nulls.
- **`collect_batches(mut client)`** keeps the schema and typed columns in
  `Vec<arrow.RecordBatch>`. Declare `Dep { name: "arrow", source: .Blood }` alongside the
  Spark dependency when referring to Arrow types in your package.

For a Spark `BINARY` column, use `collect_batches` to keep the original bytes.
Row collection and `bspark sql` report `unsupported BINARY column` even for
nulls and empty results. To display the bytes as text, ask Spark for
`SELECT hex(payload) FROM events`.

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
order with nulls last. To move them, add `.nulls_first()` or `.nulls_last()` after the
direction. `spark.col("shipped_at").desc().nulls_first()` lists orders that have not shipped
before the newest ones.

### Count orders or sum their amounts

Suppose each order has a one-unit fee. Subtract the returned items before
multiplying by the unit price, then add the fee once per order.

<<< @/../tests/aggregates.blood#net-sales{blood}

`net_sales(orders)` builds a plan without contacting Spark. A missing price
makes the whole amount null. `sum` skips that amount and returns null for
a shop with no known amounts. To count every order, including unpriced
ones, use `orders.group_by(["shop"]).count()`. Empty input produces no
groups in either query.

`orders.union(late)` pairs columns by position and keeps duplicate rows.

When two files contain the same columns in different orders, use
`orders.union_by_name(late)`. Swapping two BIGINT columns such as
`order_id` and `customer_id` can otherwise change the meaning of a row
without a type error. Spark resolves names using the session settings
and rejects missing columns during analysis.

If a missing column really means an unknown value, use
`orders.union_by_name(late, .FillNull)`. Spark keeps the left column order,
appends names found only on the right and fills missing values on either
side with null. Use optional fields for those values in a typed result.

Both forms keep duplicates. Use `.distinct()` only when identical rows represent the same order. Two
separate orders can have the same shop, quantity, returns and price.

### Replacing a column and handling overflow

`with_column("price", price.expression())` replaces the existing `price`
in place when the name already exists. The expression reads the original
row. After a left join, adding a missing fee makes the new price null.

Spark controls integer overflow. For example, adding one to the largest
BIGINT raises `ARITHMETIC_OVERFLOW` with ANSI mode enabled and wraps to
the smallest BIGINT with ANSI mode disabled. Blood checks the operand
types while you build the plan. Spark checks the values when it runs.
See the [tested combinations](/api/compatibility).

### Clean up text

Email addresses arrive with spaces and mixed case. Clean them once and use the result like any
other text column:

```blood
let email = spark.column<str>("email").trim().lower()
let people = spark.table("signups").select_expr([
    spark.concat_ws(" ", [spark.column<str>("first_name"), spark.column<str>("last_name")]).alias("name"),
    spark.column<str>("phone").regexp_replace("[^0-9]", "").alias("phone"),
    email.clone().alias("email"),
    email.length().alias("email_length"),
])
```

Calling these on an `i64` column does not compile. A few results can surprise you:

- `trim` removes spaces only. Use `regexp_replace` for tabs and line breaks.
- `substring(1, 3)` takes the first three characters, because Spark counts from 1.
  `substring(-4, 4)` takes the last four.
- In a `regexp_replace` replacement, write `"$$1"` for the first group. Blood uses a single
  `$` to insert a variable.
- `concat` is null if any part is null. `concat_ws` skips nulls and needs a separator.

Use `spark.call` with a name for every other Spark function.

### Split text into words

The expression API (`col`, `explode`, `split`, `.alias`, `.desc`/`.asc`) builds
expressions without SQL strings, for example
`select_expr([explode(split(col("line"), " ")).alias("word")])`. See
[Examples](./examples) for the full example, verified against a live server.

`split` takes a regular expression. For the input `b.a`, `"[.]"` gives the
words `b` and `a`. The pattern `"."` matches every character, so the same
word count gives four empty words, including the trailing one. An empty
string gives one empty word. A null line produces no words.

Building the expression makes no request. With `spark.col`, Spark checks
the column and its type during analysis and evaluates the pattern on the server.

### Which shops sold the most units to customer 7?

Order 7 belongs to customer 8. Both IDs are integers, so filtering on the
wrong one could produce a convincing report. Give each ID its own type in
the application and unwrap the customer ID only when building the literal.

::: code-group

<<< @/../examples/orders/totals.blood#totals{blood} [Blood]

<<< @/../tests/ShopTotals.scala#totals{scala} [Scala]

:::

Run the eight-row sample from the root of a `main` checkout with Spark Connect
on port 15002. The v0.3.0 source archive and the standalone starter do not
include `orders.totals.main`.

```sh
blood run orders.totals.main
```

```text
C   8
A   5
B   5
```

Only positive quantities count. Spark drops null, zero and negative quantities
at the filter. Shop B has two orders for 2 and 3 units. The second sort key
puts A before B when both have 5 units.

Try replacing `CustomerId { value: 7 }` with `OrderId { value: 7 }` in
`main` in `examples/orders/totals.blood`. Blood rejects the argument before
opening a session. Changing just the customer number to 8 returns A with 99 units.

The filter consumes its expression, so the example clones the quantity handle
for reuse in the sum. Use `qty.gt(other_qty)` for another typed column.
The other comparisons are `lt`, `le`, `ge`, `equal_to` and `not_equal_to`. Wrap
a plain value in `spark.lit`, as in `qty.ge(spark.lit(10))`. Blood takes the
number's type from the column. A null on either side never passes the filter.
Blood checks the operand types and restricts this sum to `i64`. Spark resolves
the actual column names and types when the plan runs. A misspelled column
or a valid ID assigned to the wrong field still needs a data check.

## Count rows

Inside `with_client`, ask for the number of rows, or only whether there are any:

```blood
let late = spark.table("orders").filter("shipped_at > due_at")
if !late.is_empty(mut client)? {
    let total = late.count(mut client)?
    std.sys.Stdio.eprintln("$total late orders")
}
```

Both leave the query usable, and the 100-row limit of `collect` does not apply. Each call
runs the query again, so the data can change between two calls. `count` reads everything the
query needs. `is_empty` can stop at the first row, but a sort, a join or a total before that
still has to run.

`group_by(["shop"]).count()` is different. It adds a count for every group to the plan and
runs nothing.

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

## Join on one shared key

```blood
let customers = spark.table("default.customers")
let sales = orders.join(customers, "customer_id", .Left)
```

Spark keeps one copy of the key. If two orders match two customer records,
the join produces four rows. Check the right side for duplicate keys before
summing order amounts.

| Left keys | Right keys | Join | Result keys, ignoring order |
| --- | --- | --- | --- |
| 1, 1, 2, null | 1, 1, null | `.Inner` | 1, 1, 1, 1 |
| 1, 1, 2, null | 1, 1, null | `.Left` | 1, 1, 1, 1, 2, null |

Null keys never match. A left join keeps unmatched rows with nulls on the
right. `.Right` keeps the unmatched rows of the right side, and `.Full` keeps those of both. Use `Option<T>` for those fields. To distinguish an unmatched row from
a matched row with a missing value, keep a right-side field that is always
present on a match.

The join builds a local plan. Spark resolves the shared name on both sides
at execution. Rename overlapping non-key fields first so a checked read can
identify each field. An application can [keep customer and order IDs distinct](#which-shops-sold-the-most-units-to-customer-7)
when filtering. The join key itself is a name, so verify that both sides
identify the same entity.

## Join on columns with different names

Orders have a `customer_id` and customers have an `id`. Give each side a short name, and use
it to say which column you mean:

```blood
let on = spark.column<i64>("o.customer_id").equal_to(spark.column<i64>("c.id"))
let sales = spark.table("orders").alias("o")
    .join_on(spark.table("customers").alias("c"), on, .Left)
    .select(["o.id AS order_id", "c.id AS customer_id", "c.name"])
```

All columns of both sides stay in the result, also both keys. If both sides have an `id`, a
bare `id` fails with `AMBIGUOUS_REFERENCE`, so select the columns you need and name them. The
short names work until you select or group, because those steps make a new result.

Comparing an `i64` column with a `str` column does not compile. The types are the ones you
declare, so Spark still checks the real columns. Use `.and` for a second key. A query can also
join itself, with a different name on each side.

Blood does not check that the condition uses both sides. If it compares two columns of the
same side, each matching row is paired with every row of the other.

`cross_join` pairs every row with every row and takes no condition. Two sides of 1,000 rows
give 1,000,000.

## Save a batch and preview two rows

Two Parquet deliveries overlap. Count each order once, drop invalid quantities and
missing prices, then total sales by country. Each order has a unique `order_id`
and repeated deliveries contain identical rows. Conflicting versions of one order
need an explicit business rule before you can use this example.

<<< @/../examples/batch/main.blood#totals{blood}

`union_by_name` matches the late file by name even if its ID columns switch
positions. `distinct` compares the whole row. The [inner join](#join-on-one-shared-key)
keeps only orders with matching customers. `with_column` replaces an existing
column of the same name.

<<< @/../examples/batch/main.blood#save{blood}

Run this from a `main` checkout newer than v0.3.0 against a local Spark Connect server. Use an absolute
directory visible to Spark with `orders` and `late` Parquet directories matching
the `Order` field names and types. Column order can differ between files. The server needs a `default.customers` table with
one BIGINT `customer_id` per customer and a STRING `country`. Grant the server
read access to the inputs and write access to the parent directory.

```sh
blood build batch.main -o ./batch
./batch /absolute/path/to/deliveries 15002
```

For a self-contained run, `sh scripts/integration.sh` starts an isolated server,
creates both inputs and the table, and checks all 150 totals using PySpark.

Spark writes the full aggregation to `totals`. The two-row limit applies only to
the preview. Save defaults to `.ErrorIfExists`. Choose `.mode(.Append)` or
`.mode(.Overwrite)` explicitly. Overwriting can destroy data. Spark and the
storage provider determine commit and permission semantics.

| `WriteFailure` | What it means for the destination | What it carries |
| --- | --- | --- |
| `Invalid` | Unchanged. The client sent nothing. | What to fix |
| `Refused` | Unchanged. Spark found the problem before writing. | A [`QueryError`](./sessions#acting-on-a-spark-error) |
| `Unknown` | It may have changed. Check it before retrying, especially for appends. | The `Failure` behind it |
| `Cleanup` | The write finished, but Spark did not confirm the cleanup. | What went wrong |

`Refused` covers a missing column, table or input path, a syntax error and a destination that
already exists. Every other error is `Unknown`, even if Spark probably wrote nothing.
`message()` includes Spark's name for the error, such as `PATH_ALREADY_EXISTS`. It leaves out
the full text, which can contain paths and values. Read that from the `message` inside.

A later preview or session close can also fail after a successful save.

## Check a result contract

`@derive(spark.Row)` generates column handles, the ordered field contract and
a decoder. A misspelling like `Order.columns().quanity` or a text argument to
`qty.gt_value` fails at compile time. Handles describe expected types. Spark
still resolves names and applies its own coercion and overflow rules.

`collect_into<T>` checks every Arrow schema before decoding, including an empty
result. It rejects missing, extra, repeated or reordered fields. Use `Option<T>` whenever Spark can return null,
even if today's values are all present. For a custom decoder pass the contract
and decoder to `collect_checked`. Both reads share the usual collection limits.

### Catch a swapped pair of numbers

When both amounts are BIGINT, a positional decoder can subtract in the
wrong direction. Inside a session with client `c`, declare the order first.

<<< @/../tests/batch.blood#difference{blood}

This returns a single difference of 3. Swap the two SELECT expressions
and the read fails at position 0, even with `WHERE false`. A compatible
empty schema returns an empty vector. A response without a schema fails.

`collect_checked` runs the plan once and checks all returned schemas before
the first decoder call. It preserves the decoder's error type and returns
no partial vector. Keep side effects outside the decoder. A later failure
cannot undo them. Use `collect_as` when you only need positions.

### Supported field types

| Spark SQL | Required | Nullable |
| --- | --- | --- |
| BIGINT | `i64` | `Option<i64>` |
| STRING | `str` | `Option<str>` |
| BOOLEAN | `bool` | `Option<bool>` |
| DOUBLE | `f64` | `Option<f64>` |
| DECIMAL(p,s) | `spark.Decimal` | `Option<spark.Decimal>` |
| DATE | `std.time.Date` | `Option<std.time.Date>` |
| TIMESTAMP (LTZ) | `spark.Timestamp` | `Option<spark.Timestamp>` |
| TIMESTAMP_NTZ | `std.time.DateTime` | `Option<std.time.DateTime>` |

For example, declare a flag and a measurement once, then use their types
in a filter and a checked read. This example requires a checkout of
`main` newer than v0.3.0.

```blood
@derive(spark.Row)
priv struct Reading { active: bool, score: f64 }

// Inside a client session
let columns = Reading.columns()
let readings = spark.query("SELECT false AS active, 1.5D AS score")?
    .filter_expr(columns.active.equal_to(spark.lit(false)).and(columns.score.gt_value(1.25f64)))
    .collect_into<Reading>(mut client)?
```

This returns one reading with `active = false` and `score = 1.5`.
An optional field preserves `false` and zero as present values. Only SQL
null becomes `.None`. A checked `f64` field rejects Spark FLOAT even for
zero rows. Use `CAST(score AS DOUBLE) AS score` to widen it explicitly.

## Read an exact decimal

Use the [source build](./installation#build-from-source) of `bspark` for this example. Try a price with a trailing zero.

```sh
bspark sql "SELECT CAST('-123.40' AS DECIMAL(20,2)) AS amount"
```

The result is `-123.40`. In Blood, declare both the precision and the scale.
A cast from text can produce a nullable field, so this example uses `Option`.

```blood
@derive(spark.Row)
priv struct Price {
    @spark.Row(precision: 20, scale: 2)
    amount: Option<spark.Decimal>,
}

// Inside a client session
let prices = spark.query("SELECT CAST('-123.40' AS DECIMAL(20,2)) AS amount")?
    .collect_into<Price>(mut client)?
```

For the present value, `value.unscaled.to_str()` gives `"-12340"` and
`value.to_str()` gives `"-123.40"`. Both checked reads require the exact
precision and scale even when there are no rows. Use precision 1 through 38
and scale 0 through precision. SQL null stays absent.

When upgrading exhaustive matches, add `.Decimal(value) => value.to_str()`
to a cell renderer. For an explicit contract use
`spark.RowType.Decimal { precision: 20, scale: 2 }`. Keep arithmetic in
Spark. Local `values` input and typed literals do not accept decimals.
The `scalar` command still expects an integer or null.

## Read dates and timestamps

With the [source build](./installation#build-from-source), try the microsecond before
the Unix epoch alongside the same clock reading without a zone.

```sh
bspark sql "SELECT DATE '1969-12-31', timestamp_micros(-1), TIMESTAMP_NTZ '1969-12-31 23:59:59.999999'"
```

```text
1969-12-31    1969-12-31T23:59:59.999999Z    1969-12-31T23:59:59.999999
```

Only the instant has a `Z`. The client renders instants in UTC and leaves
local clock readings unchanged, regardless of the workstation time zone.

```blood
@derive(spark.Row)
priv struct Event {
    day: std.time.Date,
    observed: spark.Timestamp,
    local: std.time.DateTime,
}

// Inside a client session
let events = spark.query("SELECT DATE '1969-12-31' AS day, timestamp_micros(-1) AS observed, TIMESTAMP_NTZ '1969-12-31 23:59:59.999999' AS local")?
    .collect_into<Event>(mut client)?
```

Use `std.time.days_from_civil(event.day)` for epoch days.
`event.observed.micros` is the signed count of microseconds since the UTC
epoch. `event.observed.timezone` retains Spark's Arrow zone annotation.
The microsecond count also covers dates outside the nanosecond range of
`std.time.Timestamp`.

### Resolve a local time explicitly

A local value has no offset. If your application uses Blood's optional
`time` package, supply a `time.TimeZone` and call
`zone.resolve_civil(event.local)`. Keep the original fractional second.
The result describes the offsets available at that clock reading.

| Result | Meaning in America/Los_Angeles |
| --- | --- |
| `.Unique(info)` | 2024-11-03 03:30 has one offset. |
| `.Ambiguous { earlier, later }` | 2024-11-03 01:30 occurs at both 08:30 and 09:30 UTC. |
| `.Gap { before, after, gap_secs }` | 2024-03-10 02:30 never occurs. |

Choose a policy in the application before converting to an instant. Loading a
system zone requires filesystem access. Reading Spark rows does not load it.

When upgrading exhaustive `Cell` matches, handle `.Date(day)`,
`.Timestamp(instant)` and `.TimestampNtz(local)`. For rendering, use
`std.time.format_date(day)`, `instant.to_str()` and `"$local"` respectively.
The corresponding `RowType` variants have the same names without payloads.

## Bind values and inspect a plan

```blood
let q = spark.bound("SELECT ? AS name, ? AS id", [.Text("O'Brien"), .Long(2147483648i64)])?
let fields = q.schema(mut client)?
let rows = q.collect(mut client)?
```

Keep SQL text trusted. Markers bind positional STRING and BIGINT values only.
Spark parses markers and identifiers. The client suppresses server error text
on bound requests. Server logs and the plaintext transport can still expose values.
`schema` makes a separate analysis request and returns ordered names, top-level
types and nullability. It leaves the plan intact. The source can change between
analysis and collection.

For literal limits use `.limit(10)`. If you previously passed a runtime `u32`,
migrate to `.try_limit(n)?`. Values above 2147483647 fail locally.
