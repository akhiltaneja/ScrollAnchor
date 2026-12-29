#!/bin/sh
set -eu
cd "$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)"
if [ "$#" -ne 2 ]; then
    echo "Usage: ./scripts/package-release.sh PATH/ScrollAnchor.app NOTES.txt" >&2
    exit 2
fi
app=$1
notes=$2
test "$(basename "$app")" = ScrollAnchor.app
codesign --verify --strict "$app"
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
# An already built signer can keep its Keychain access across app rebuilds.
tool=${SCROLLANCHOR_SIGNER:-}
if [ -z "$tool" ]; then
    swift build -c release --product ScrollAnchorRelease
    tool="$(swift build -c release --show-bin-path)/ScrollAnchorRelease"
fi
mkdir -p dist/releases
stage=$(mktemp -d "$PWD/dist/releases/.stage.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
ditto -c -k --keepParent --norsrc "$app" "$stage/ScrollAnchor.zip"
"$tool" sign "$app" "$stage/ScrollAnchor.zip" "$notes" "$stage/ScrollAnchor.json"
out="$PWD/dist/releases/v$version"
if [ -e "$out" ]; then
    echo "Release already exists at $out. Move it aside before repackaging." >&2
    exit 1
fi
mv "$stage" "$out"
printf 'Ready for GitHub release v%s. Attach both files from %s\n' "$version" "$out"
