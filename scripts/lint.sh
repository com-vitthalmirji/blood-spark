#!/bin/sh
# Purpose: Lints the library, the CLI and the workspace examples.
# Needs: Blood on PATH or in $HOME/.blood/bin.
# Run: sh scripts/lint.sh
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
cd "$ROOT"
PATH="$HOME/.blood/bin:$PATH"
export PATH

blood lint spark apps/bspark examples/word_count examples/reading_files examples/payout examples/job_counts examples/batch examples/orders
