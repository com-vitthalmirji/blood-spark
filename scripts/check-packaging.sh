#!/bin/sh
# Purpose: Checks packaging script syntax, installer behavior and Homebrew formula updates.
# Needs: shell, tar, gzip, awk and Ruby.
# Run: sh scripts/check-packaging.sh
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
cd "$ROOT"

# sh -n reads only its first operand, so check one file at a time.
for f in packaging/*.sh; do
    sh -n "$f"
done
ruby -c Formula/bspark.rb >/dev/null

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

sha() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    else
        shasum -a 256 "$1" | awk '{print $1}'
    fi
}

# Formula updates must replace the previous release and stay repeatable.
mkdir -p "$tmp/formula/packaging" "$tmp/formula/Formula" "$tmp/formula/dist"
cp packaging/update-formula.sh "$tmp/formula/packaging/"
cp Formula/bspark.rb "$tmp/formula/Formula/"
printf 'mac one' > "$tmp/formula/dist/bspark-macos-arm64.tar.gz"
printf 'linux one' > "$tmp/formula/dist/bspark-linux-x86_64.tar.gz"
sh "$tmp/formula/packaging/update-formula.sh" v0.1.0 "$tmp/formula/dist"
mac=$(sha "$tmp/formula/dist/bspark-macos-arm64.tar.gz")
linux=$(sha "$tmp/formula/dist/bspark-linux-x86_64.tar.gz")
grep -q 'version "0.1.0"' "$tmp/formula/Formula/bspark.rb"
grep -q "$mac" "$tmp/formula/Formula/bspark.rb"
grep -q "$linux" "$tmp/formula/Formula/bspark.rb"

printf 'mac two' > "$tmp/formula/dist/bspark-macos-arm64.tar.gz"
printf 'linux two' > "$tmp/formula/dist/bspark-linux-x86_64.tar.gz"
sh "$tmp/formula/packaging/update-formula.sh" v0.2.0 "$tmp/formula/dist"
mac=$(sha "$tmp/formula/dist/bspark-macos-arm64.tar.gz")
linux=$(sha "$tmp/formula/dist/bspark-linux-x86_64.tar.gz")
grep -q 'version "0.2.0"' "$tmp/formula/Formula/bspark.rb"
grep -q "$mac" "$tmp/formula/Formula/bspark.rb"
grep -q "$linux" "$tmp/formula/Formula/bspark.rb"
if grep -q '0000000000000000000000000000000000000000000000000000000000000000' "$tmp/formula/Formula/bspark.rb"; then
    echo "Homebrew formula still contains a placeholder checksum" >&2
    exit 1
fi

# The installer must verify, install and remove a matching package on this host.
package="$tmp/bspark-test/package"
mkdir -p "$package"
printf '%s %s' "$(uname -s)" "$(uname -m)" > "$package/PLATFORM"
printf '#!/bin/sh\necho "A command-line Spark Connect client"\n' > "$package/bspark"
printf 'license\n' > "$package/LICENSE"
printf 'notice\n' > "$package/BLOOD-LICENSE"
cp packaging/install.sh "$package/install.sh"
chmod 755 "$package/bspark" "$package/install.sh"
(cd "$package" && sha256sum * > SHA256SUMS 2>/dev/null || shasum -a 256 * > SHA256SUMS)

prefix="$tmp/prefix"
PREFIX="$prefix" "$package/install.sh" >/dev/null
test -x "$prefix/bin/bspark"
test -f "$prefix/share/doc/bspark/LICENSE"
"$prefix/bin/bspark" | grep -q 'command-line Spark Connect client'
PREFIX="$prefix" "$package/install.sh" --remove >/dev/null
test ! -e "$prefix/bin/bspark"
test ! -e "$prefix/share/doc/bspark"

# A pre-existing bspark without the installed license must not be overwritten.
other="$tmp/other"
mkdir -p "$other/bin"
printf 'keep\n' > "$other/bin/bspark"
if PREFIX="$other" "$package/install.sh" >/dev/null 2>&1; then
    echo "installer overwrote an existing bspark" >&2
    exit 1
fi
grep -q 'keep' "$other/bin/bspark"

# Blood notices are found beside the binary, through a symlink or in BLOOD_DIST.
notices="$tmp/notices"
mkdir -p "$notices/toolchain" "$notices/bin" "$notices/override"
printf 'toolchain\n' > "$notices/toolchain/LICENSE"
printf 'override\n' > "$notices/override/UNICODE-LICENSE.txt"
: > "$notices/toolchain/blood"
ln -s "$notices/toolchain/blood" "$notices/bin/absolute"
ln -s ../toolchain/blood "$notices/bin/relative"
for blood in toolchain/blood bin/absolute bin/relative; do
    rm -rf "$notices/out"
    mkdir "$notices/out"
    BLOOD_DIST='' sh packaging/copy-blood-notices.sh "$notices/$blood" "$notices/out"
    grep -q toolchain "$notices/out/BLOOD-LICENSE"
    test "$(ls "$notices/out")" = BLOOD-LICENSE
done
rm -rf "$notices/out"
mkdir "$notices/out"
BLOOD_DIST="$notices/override" sh packaging/copy-blood-notices.sh "$notices/toolchain/blood" "$notices/out"
test "$(ls "$notices/out")" = BLOOD-UNICODE-LICENSE.txt
