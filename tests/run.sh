#!/bin/sh
# Compatibility alias for the canonical check entry point.
ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
exec sh "$ROOT/scripts/check.sh" "$@"
