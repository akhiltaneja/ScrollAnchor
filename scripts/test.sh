#!/bin/sh
set -eu

cd "$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)"

# Recent Command Line Tools ship the Testing plugin in a nested directory.
# Swift Build needs its path explicitly when it is laid out this way.
swiftc=$(xcrun --find swiftc)
testing_macro="$(dirname "$swiftc")/../lib/swift/host/plugins/testing/libTestingMacros.dylib"
if [ -f "$testing_macro" ]; then
    set -- -Xswiftc -load-plugin-library -Xswiftc "$testing_macro" "$@"
fi
exec swift test --disable-xctest "$@"
