#!/bin/sh
# Runs the pure Blood tests in spark/ on the native engine and the VM.
#
#     scripts/test.sh          # both engines
#     scripts/test.sh native   # native only
#     scripts/test.sh vm       # VM only
#
# Tests that need host services are tagged `native` and skipped on the VM.
# Needs Blood on PATH or in $HOME/.blood/bin.
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
cd "$ROOT"
PATH="$HOME/.blood/bin:$PATH"
export PATH

engine=${1:-both}
case $engine in
  native)
    BLOOD_NO_VERDICT_CACHE=1 blood test spark --engine native
    ;;
  vm)
    BLOOD_NO_VERDICT_CACHE=1 blood test spark --engine vm --skip-tag native
    ;;
  both)
    BLOOD_NO_VERDICT_CACHE=1 blood test spark --engine native
    BLOOD_NO_VERDICT_CACHE=1 blood test spark --engine vm --skip-tag native
    ;;
  *)
    echo "usage: scripts/test.sh [native|vm]" >&2
    exit 2
    ;;
esac
