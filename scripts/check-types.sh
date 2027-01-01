#!/bin/sh
# Purpose: Checks that the typed expression API rejects mismatched operands at compile time.
# Needs: Blood on PATH or in $HOME/.blood/bin.
# Run: sh scripts/check-types.sh
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
PATH="$HOME/.blood/bin:$PATH"
export PATH

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

cd "$ROOT"
mkdir "$work/probe"
cp -R workspace.blood package.lock apps examples spark "$work/probe/"
cd "$work/probe"

for condition in \
  'spark.col("id")' \
  'spark.col("id").gt(spark.lit_i64(0)).and(spark.lit_i64(1))' \
  'spark.column<bool>("active").equal_to(spark.lit(1i64))' \
  'spark.column<f64>("score").gt_value(1i64)' \
  'spark.column<i64>("id").gt(spark.lit("2"))' \
  'spark.column<str>("name").equal_to(spark.lit(2i64))' \
  'spark.column<i64>("id").eq_null_safe(spark.column<str>("name"))' \
  'spark.column<i64>("id").gt(spark.lit_i64(1))' \
  'spark.column<i64>("id").lt(spark.lit("2"))' \
  'spark.column<str>("name").le(spark.lit(2))' \
  'spark.column<i64>("id").ge(spark.column<str>("name"))' \
  'spark.column<i64>("id").not_equal_to(spark.lit("2"))'
do
  cat >apps/bspark/invalid.blood <<EOF
namespace bspark
pub fn invalid_filter(move q: spark.Query) -> spark.Query {
    q.filter_expr($condition)
}
EOF
  if blood check apps/bspark/invalid.blood >log 2>&1; then
    echo "Unexpectedly accepted $condition" >&2
    exit 1
  fi
  grep -q 'type_mismatch.*bspark.invalid_filter' log || { cat log; exit 1; }
done

for expression in \
  'Item.columns().quanity' \
  'Item.columns().quantity.gt_value("2")' \
  'Item.columns().name.sum()' \
  'spark.table("items").limit(2147483648u32)' \
  'spark.bound("SELECT ?", [spark.col("name")])?'
do
  cat >apps/bspark/invalid.blood <<EOF2
namespace bspark
@derive(spark.Row)
priv struct Item { name: str, quantity: i64 }
pub fn invalid_batch() fails { spark.Failure } {
    let _ = $expression
}
EOF2
  if blood check apps/bspark/invalid.blood >log 2>&1; then
    echo "Unexpectedly accepted $expression" >&2
    exit 1
  fi
  grep -q 'bspark.invalid_batch' log || { cat log; exit 1; }
done

cat >apps/bspark/invalid.blood <<'EOF2'
namespace bspark
pub fn missing_network(mut client: spark.Client) -> Vec<Vec<spark.Cell>>
    needs { std.sys.Poll, std.sys.Clock } fails { spark.Failure } {
    spark.table("items").collect(mut client)?
}
EOF2
if blood check apps/bspark/invalid.blood >log 2>&1; then
  echo "Collection unexpectedly compiled without Net" >&2
  exit 1
fi
grep -q 'service_wiring.*std.sys.Net.*bspark.missing_network' log || { cat log; exit 1; }

# A caller's existing method must never be silently replaced by the derive.
cat >apps/bspark/invalid.blood <<'EOF2'
namespace bspark
@derive(spark.Row)
priv struct Item { id: i64 }
pub fn Item.columns() -> i64 { 1i64 }
EOF2
if blood check apps/bspark/invalid.blood >log 2>&1; then
  echo "Unexpectedly replaced Item.columns" >&2
  exit 1
fi
grep -q 'duplicate_definition.*bspark.Item.columns' log || { cat log; exit 1; }

# A decimal contract needs exact metadata before any session can open.
for fields in 'amount: spark.Decimal' '@spark.Row(precision: 39, scale: 2) amount: spark.Decimal' '@spark.Row(precision: 2, scale: 3) amount: Option<spark.Decimal>'; do
  cat >apps/bspark/invalid.blood <<EOF2
namespace bspark
@derive(spark.Row)
priv struct Price { $fields }
EOF2
  if blood check apps/bspark/invalid.blood >log 2>&1; then
    echo "Unexpectedly accepted $fields" >&2
    exit 1
  fi
  grep -q 'derive_attr.*amount: declare precision' log || { cat log; exit 1; }
done

# A local clock reading needs an explicit zone before it can denote an instant.
cat >apps/bspark/invalid.blood <<'EOF2'
namespace bspark
@derive(spark.Row)
priv struct Event { observed: spark.Timestamp, local: std.time.DateTime }
pub fn invalid_time() -> spark.Predicate from {} {
    let local = Event.columns().local
    Event.columns().observed.equal_to(move local)
}
EOF2
if blood check apps/bspark/invalid.blood >log 2>&1; then
  echo "Unexpectedly compared a local timestamp with an instant" >&2
  exit 1
fi
grep -q 'type_mismatch.*bspark.invalid_time' log || { cat log; exit 1; }

# Exercise the guide's real caller, changing just one argument at a time.
mv apps/bspark/invalid.blood "$work/invalid.blood"
example=examples/orders/totals.blood
cp "$example" "$work/totals"
refuse_totals() {
  sed "$1" "$work/totals" >"$example"
  if blood test examples/orders --engine "$engine" >log 2>&1; then
    echo "Unexpectedly accepted $1 on $engine" >&2
    exit 1
  fi
  grep -Fq "$2" log || { cat log; exit 1; }
}
for engine in native vm; do
  cp "$work/totals" "$example"
  BLOOD_NO_VERDICT_CACHE=1 blood test examples/orders --engine "$engine"
  refuse_totals '/let _ = shop_totals/s/CustomerId/OrderId/' \
    'type_mismatch: expected `orders.totals.CustomerId`, found `orders.totals.OrderId`'
  refuse_totals 's/gt_value(0i64)/gt_value("0")/' \
    'type_mismatch: expected `i64`, found `str`'
  refuse_totals 's/qty.sum()/spark.column<str>("shop").sum()/' \
    'type_mismatch: expected `spark.TypedExpr<i64>`, found `spark.TypedExpr<str>`'
done

# A predicate can be projected or filtered. Naming it makes it a projection.
cat >"$work/filter" <<'BLOOD'
namespace bspark
test "filter needs a predicate" {
    let _ = spark.table("items").filter_expr(spark.column<i64>("qty").is_null())
}
BLOOD
caller=apps/bspark/filter_tests.blood
for engine in native vm; do
  cp "$work/filter" "$caller"
  BLOOD_NO_VERDICT_CACHE=1 blood test "$caller" --engine "$engine"
  for actual in bool spark.Expr; do
    case "$actual" in
      bool) sed 's/spark.column<i64>("qty").is_null()/true/' "$work/filter" >"$caller" ;;
      spark.Expr) sed 's/is_null()/is_null().alias("missing")/' "$work/filter" >"$caller" ;;
    esac
    if BLOOD_NO_VERDICT_CACHE=1 blood test "$caller" --engine "$engine" >log 2>&1; then
      echo "Unexpectedly accepted $actual in filter_expr on $engine" >&2
      exit 1
    fi
    grep -Fq "type_mismatch: expected \`spark.Predicate\`, found \`$actual\`" log || { cat log; exit 1; }
  done
done
rm "$caller"

# Change one operand in the same pure plans used by the live tests.
cp "$ROOT/tests/semantics.blood" spark/
caller=apps/bspark/plan_tests.blood
check_plan() {
  source_file="$ROOT/tests/$1.blood"
  cp "$source_file" "$caller"
  BLOOD_NO_VERDICT_CACHE=1 blood test "$caller" --engine "$engine"
}
refuse_plan() {
  sed "$1" "$source_file" >"$caller"
  if BLOOD_NO_VERDICT_CACHE=1 blood test "$caller" --engine "$engine" >log 2>&1; then
    echo "Unexpectedly accepted $1 on $engine" >&2
    exit 1
  fi
  grep -Fq "${3:-type_mismatch: expected} $2" log || { cat log; exit 1; }
}
for engine in native vm; do
  check_plan aggregates
  for operand in returned price; do
    refuse_plan "s/column<i64>(\"$operand\")/column<str>(\"$operand\")/" \
      '`spark.TypedExpr<i64>`, found `spark.TypedExpr<str>` (bspark.net_sales)'
  done
  refuse_plan 's/spark.lit(1i64)/spark.lit("1")/' '`i64`, found `str` (bspark.net_sales)'
  check_plan checked_csv
  refuse_plan 's/read_csv_checked<Payment>/read_csv_checked<str>/' 'no impl of `spark.Row` for `str` (bspark.payments)' 'trait_impl:'
  check_plan ingestion
  refuse_plan 's/gt_value(5i64)/gt_value("5")/' '`i64`, found `str` (bspark.both_paths)'
  check_plan edges
  refuse_plan 's/"id", kind/"id", "left"/' '`spark.JoinKind`, found `str` (bspark.adjusted)'
  refuse_plan 's/price.expression()/move price/' '`spark.Expr`, found `spark.TypedExpr<i64>` (bspark.adjusted)'
done
