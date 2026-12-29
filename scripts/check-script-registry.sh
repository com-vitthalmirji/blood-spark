#!/bin/sh
# Purpose: Checks script headers and the generated table against each other.
# Needs: shell.
# Run: sh scripts/check-script-registry.sh
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
cd "$ROOT"

expected=$(sh scripts/generate-script-docs.sh)
actual=$(awk '/^<!-- generated-table:start -->$/{flag=1;next}/^<!-- generated-table:end -->$/{flag=0}flag' docs/reference/scripts.md)
if [ "$expected" != "$actual" ]; then
  echo "Script table drift detected." >&2
  echo "Expected:" >&2
  printf '%s\n' "$expected" >&2
  echo "Actual:" >&2
  printf '%s\n' "$actual" >&2
  exit 1
fi
