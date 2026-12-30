#!/bin/sh
# Purpose: Runs lint, both test engines, type checks, the script registry, packaging and the live Spark Connect suite.
# Needs: Blood on PATH or in $HOME/.blood/bin, JDK 21, Maven and Python 3.
# Run: sh scripts/check.sh
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
cd "$ROOT"

sh scripts/lint.sh
sh scripts/test.sh
sh scripts/check-types.sh
sh scripts/check-script-registry.sh
sh scripts/check-packaging.sh
sh scripts/integration.sh
