#!/bin/sh
# Copy the Blood toolchain's license notices into a package.
# Usage: packaging/copy-blood-notices.sh BLOOD_BINARY DESTINATION
# BLOOD_DIST overrides the directory that holds the notices.
set -eu
blood_path=$1
dest=$2
if [ -L "$blood_path" ]; then
    link=$(readlink "$blood_path")
    case "$link" in
        /*) blood_path=$link ;;
        *) blood_path=$(dirname "$blood_path")/$link ;;
    esac
fi
blood_dir=${BLOOD_DIST:-$(cd "$(dirname "$blood_path")" && pwd -P)}
for f in LICENSE THIRD-PARTY-NOTICES.md UNICODE-LICENSE.txt; do
    if [ -f "$blood_dir/$f" ]; then
        cp "$blood_dir/$f" "$dest/BLOOD-$f"
    fi
done
