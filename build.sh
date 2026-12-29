#!/bin/bash
set -euo pipefail

source_dir="$(cd "$(dirname "$0")" && pwd)"
app_path="${1:-$source_dir/Atelier.app}"
contents="$app_path/Contents"
build_temp="$(mktemp -d "${TMPDIR:-/tmp}/atelier-build.XXXXXX")"
trap 'rm -r "$build_temp"' EXIT

target="$(uname -m)-apple-macos15.0"
xcrun swiftc -swift-version 5 -target "$target" -module-cache-path "$build_temp/SwiftCache" \
    "$source_dir/Studio.swift" "$source_dir/Views.swift" -o "$build_temp/Atelier"
mkdir -p "$contents/MacOS" "$contents/Resources"
cp "$build_temp/Atelier" "$contents/MacOS/Atelier"
cp "$source_dir/Info.plist" "$contents/"
cp "$source_dir/atelier.py" "$source_dir/inventory.json" "$contents/Resources/"
xattr -cr "$app_path"
codesign --force --sign - "$app_path"
