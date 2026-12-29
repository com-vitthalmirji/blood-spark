#!/bin/sh
# Checks that the typed expression API rejects mismatched operands at compile time.
# Works in a temporary copy so the checkout stays usable.
# Needs Blood on PATH or in $HOME/.blood/bin.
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
