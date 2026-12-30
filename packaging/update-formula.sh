#!/bin/sh
# Update Formula/bspark.rb for a release tag from packaged archives.
# Usage: packaging/update-formula.sh TAG DIST_DIRECTORY
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
tag=$1
dist=$2
version=${tag#v}
formula=$root/Formula/bspark.rb

sha() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    else
        shasum -a 256 "$1" | awk '{print $1}'
    fi
}

mac=$(sha "$dist/bspark-macos-arm64.tar.gz")
linux=$(sha "$dist/bspark-linux-x86_64.tar.gz")

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
awk -v version="$version" -v mac="$mac" -v linux="$linux" '
    /version "/ && !seen_version {
        sub(/version "[^"]*"/, "version \"" version "\"")
        seen_version = 1
    }
    /on_macos do/ { section = "mac" }
    /on_linux do/ { section = "linux" }
    section == "mac" && /sha256 "[0-9a-f]+"/ {
        sub(/sha256 "[0-9a-f]+"/, "sha256 \"" mac "\"")
        seen_mac = 1
    }
    section == "linux" && /sha256 "[0-9a-f]+"/ {
        sub(/sha256 "[0-9a-f]+"/, "sha256 \"" linux "\"")
        seen_linux = 1
    }
    { print }
    END {
        if (!seen_version || !seen_mac || !seen_linux) exit 1
    }
' "$formula" > "$tmp"
mv "$tmp" "$formula"
