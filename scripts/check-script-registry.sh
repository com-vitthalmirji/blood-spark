#!/bin/sh
# Purpose: Checks script headers and the generated table against each other.
# Needs: shell.
# Run: sh scripts/check-script-registry.sh
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
cd "$ROOT"

# The generator checks each required header before printing a row.
expected=$(sh scripts/generate-script-docs.sh)
actual=$(sed -n '/^<!-- generated-table:start -->$/,/^<!-- generated-table:end -->$/p' docs/reference/scripts.md | sed '1d;$d')
if [ "$expected" != "$actual" ]; then
  echo "Script table drift detected." >&2
  echo "Expected:" >&2
  printf '%s\n' "$expected" >&2
  echo "Actual:" >&2
  printf '%s\n' "$actual" >&2
  exit 1
fi
