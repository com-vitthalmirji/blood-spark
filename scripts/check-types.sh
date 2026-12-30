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
  'spark.column<i64>("id").gt(spark.lit_i64(1))'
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
