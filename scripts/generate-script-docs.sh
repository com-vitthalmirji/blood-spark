#!/bin/sh
# Purpose: Generates the script table in docs/reference/scripts.md.
# Needs: shell.
# Run: sh scripts/generate-script-docs.sh
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
cd "$ROOT"

# Generate the table from validated headers in a stable file order.
export LC_ALL=C
echo '| Script | What it does | Needs |'
echo '|---|---|---|'
for f in scripts/*.sh; do
  # shellcheck disable=SC2016 # Backticks format script names in Markdown.
  awk '
    /^# (Purpose|Needs|Run):/ {
      key = $2
      sub(/^# [^:]+:[[:space:]]*/, "")
      count[key]++
      value[key] = $0
    }
    function required(key) {
      if (count[key] != 1 || value[key] == "") {
        print FILENAME ": expected one nonempty # " key " header" > "/dev/stderr"
        exit 1
      }
    }
    END {
      required("Purpose:")
      required("Needs:")
      required("Run:")
      printf "| `%s` | %s | %s |\n", FILENAME, value["Purpose:"], value["Needs:"]
    }
  ' "$f"
done
