#!/bin/sh
# The full local check: lint, tests on both engines, type-rejection probes, and the
# live Spark Connect integration suite.
#
# Needs Blood on PATH or in $HOME/.blood/bin, JDK 21, Maven and Python 3.
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
cd "$ROOT"

sh scripts/lint.sh
sh scripts/test.sh
sh scripts/check-types.sh
sh scripts/integration.sh
