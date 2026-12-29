#!/bin/sh
set -eu

cd "$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)"
swift build -c release --product ScrollAnchor
bin_dir=$(swift build -c release --show-bin-path)

output="${SCROLLANCHOR_OUTPUT:-$PWD/dist}"
mkdir -p "$output"
stage=$(mktemp -d "$output/.build.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT

app="$stage/ScrollAnchor.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin_dir/ScrollAnchor" "$app/Contents/MacOS/ScrollAnchor"
cp scripts/Info.plist "$app/Contents/Info.plist"
cp LICENSE NOTICES.md "$app/Contents/Resources/"
swift scripts/make-icons.swift "$stage/ScrollAnchor.iconset"
iconutil -c icns "$stage/ScrollAnchor.iconset" -o "$app/Contents/Resources/ScrollAnchor.icns"

plutil -lint "$app/Contents/Info.plist"
if [ -n "${SCROLLANCHOR_IDENTITY:-}" ]; then
    codesign --force --options runtime --timestamp --sign "$SCROLLANCHOR_IDENTITY" "$app"
else
    codesign --force --sign - "$app"
fi
codesign --verify --strict "$app"

destination="$output/ScrollAnchor.app"
# Replace the previous bundle as a whole, so stale files cannot survive a rebuild.
if [ -e "$destination" ]; then
    mv -- "$destination" "$stage/previous.app"
fi
if ! mv -- "$app" "$destination"; then
    if [ -e "$stage/previous.app" ]; then
        mv -- "$stage/previous.app" "$destination"
    fi
    exit 1
fi
printf 'Built %s\n' "$destination"
