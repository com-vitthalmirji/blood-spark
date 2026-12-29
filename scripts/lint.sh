#!/bin/sh
# Lints the library, the CLI and the workspace examples with Blood's own linter.
# Run from anywhere in the checkout. Needs Blood on PATH or in $HOME/.blood/bin.
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
cd "$ROOT"
PATH="$HOME/.blood/bin:$PATH"
export PATH

blood lint spark apps/bspark examples/word_count examples/reading_files examples/payout
