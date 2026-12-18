#!/bin/sh
# Packs the mod into an installable Factorio zip: <name>_<version>.zip.
# Factorio wants the mod files inside a folder within the zip (the zip's root
# may not contain info.json directly), so stage them in a temp folder first.
set -eu

cd "$(dirname "$0")"
repo=$(pwd)

command -v zip >/dev/null 2>&1 || { echo "error: 'zip' is not installed" >&2; exit 1; }

name=$(sed -n 's/^[[:space:]]*"name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' info.json)
version=$(sed -n 's/^[[:space:]]*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' info.json)

if [ -z "$name" ] || [ -z "$version" ]; then
  echo "error: could not parse name/version from info.json" >&2
  exit 1
fi

out="${name}_${version}.zip"
rm -f "$out"

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT

mkdir -p "$stage/$name"
for entry in * .[!.]*; do
  [ -e "$entry" ] || continue
  case "$entry" in
    docs|.git|pack.sh|*.md|*.MD|.gitignore"$out") continue ;;
  esac
  cp -a "$entry" "$stage/$name/"
done

(cd "$stage" && zip -q -r "$repo/$out" "$name")

echo "packed $out"

dest="/home/drew/.factorio/mods"

cp "$out" "$dest"
echo "copy to $dest"
