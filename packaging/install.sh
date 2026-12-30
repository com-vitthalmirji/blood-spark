#!/bin/sh
# Install bspark for one user into PREFIX (default: $HOME/.local).
set -eu
here=$(cd "$(dirname "$0")" && pwd)
prefix=${PREFIX:-$HOME/.local}
bin=$prefix/bin
doc=$prefix/share/doc/bspark

usage() {
  echo "usage: install.sh [--remove]" >&2
  exit 2
}

[ "$#" -le 1 ] || usage
case ${1:-} in
--remove)
    [ -f "$doc/LICENSE" ] || { echo "no bspark installation in $prefix" >&2; exit 1; }
    rm -f "$bin/bspark" "$doc/LICENSE"
    for f in "$doc"/BLOOD-*; do
        if [ -f "$f" ]; then rm -f "$f"; fi
    done
    rmdir "$doc" "$prefix/share/doc" "$prefix/share" "$bin" 2>/dev/null || true
    echo "removed bspark from $prefix"
    exit 0 ;;
'') ;;
*) usage ;;
esac

host="$(uname -s) $(uname -m)"
[ "$(cat "$here/PLATFORM")" = "$host" ] || { echo "wrong package for $host" >&2; exit 1; }
case "$host" in
    "Linux x86_64")
        (cd "$here" && sha256sum -c SHA256SUMS >/dev/null) ;;
    "Darwin arm64")
        (cd "$here" && shasum -a 256 -c SHA256SUMS >/dev/null) ;;
    *)
        echo "unsupported package platform: $host" >&2
        exit 1 ;;
esac

"$here/bspark" --help >/dev/null

if [ -L "$bin/bspark" ] || { [ -e "$bin/bspark" ] && [ ! -f "$doc/LICENSE" ]; }; then
    echo "$bin/bspark already exists. Nothing installed." >&2
    exit 1
fi

mkdir -p "$bin" "$doc"
tmp=$(mktemp -d "$bin/.bspark.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
install -m 755 "$here/bspark" "$tmp/bspark"
mv -f "$tmp/bspark" "$bin/bspark"
install -m 644 "$here/LICENSE" "$doc/LICENSE"
for f in "$here"/BLOOD-*; do
    if [ -f "$f" ]; then install -m 644 "$f" "$doc/$(basename "$f")"; fi
done

echo "Installed $bin/bspark"
case ":$PATH:" in
    *":$bin:"*) ;;
    *) echo "Add $bin to your PATH." ;;
esac
