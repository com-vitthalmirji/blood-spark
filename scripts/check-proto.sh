#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

# Blood v0.0.25 reproduces the checked-in service descriptors.
revision=427981f4d5a53da52eaa1f70b75170bd23c2de46
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
(
  cd "$work"
  git init -q
  git fetch -q --depth=1 https://github.com/anomalyco/blood.git "$revision"
  git checkout -q --detach "$revision"
  blood build bproto.main -o ./bproto
)

cd spark/schema
"$work/bproto" check --out ../src/generated --proto-path . --grpc \
  google/protobuf/*.proto spark/connect/*.proto
echo "Spark Connect sources match bproto at $revision"
