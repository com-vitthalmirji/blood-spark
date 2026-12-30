#!/bin/sh
# Build one release archive for this host. Usage: packaging/pack.sh OUTPUT_DIRECTORY
set -eu
PATH="$HOME/.blood/bin:$PATH"
export PATH
root=$(cd "$(dirname "$0")/.." && pwd)
out=$(mkdir -p "$1" && cd "$1" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

platform="$(uname -s) $(uname -m)"
case "$platform" in
    "Linux x86_64")
        name=bspark-linux-x86_64
        checksum() { sha256sum "$@"; } ;;
    "Darwin arm64")
        name=bspark-macos-arm64
        checksum() { shasum -a 256 "$@"; } ;;
    *)
        echo "unsupported release platform: $platform" >&2
        exit 1 ;;
esac

dest=$work/$name
mkdir "$dest"
echo "$platform" > "$dest/PLATFORM"
(cd "$root" && blood build bspark.main -o "$dest/bspark" --release)
"$dest/bspark" --help >/dev/null

cp "$root/LICENSE" "$root/packaging/install.sh" "$dest/"
blood_path=$(command -v blood)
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

chmod 755 "$dest/bspark" "$dest/install.sh"
(cd "$dest" && checksum * > SHA256SUMS)
if [ "$platform" = "Linux x86_64" ]; then
    tar -C "$work" --sort=name --owner=0 --group=0 --numeric-owner --mtime=@0 -cf "$work/pack.tar" "$name"
else
    COPYFILE_DISABLE=1 tar -C "$work" --no-xattrs --uid 0 --gid 0 -cf "$work/pack.tar" "$name"
fi
gzip -n -9 < "$work/pack.tar" > "$out/$name.tar.gz"
(cd "$out" && checksum "$name.tar.gz" > "$name.tar.gz.sha256" && cat "$name.tar.gz.sha256")
