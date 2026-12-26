#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="$PWD/dist/Earth View.app"
mkdir -p "$app/Contents/"{MacOS,Resources}
bin="$app/Contents/MacOS/EarthView"
compile() {
    xcrun swiftc -swift-version 5 -target "$1-apple-macosx13.0" -O main.swift -o "$2"
}
if [[ "${1:-}" == --universal ]]; then
    compile arm64 dist/arm64
    compile x86_64 dist/x86_64
    xcrun lipo -create dist/arm64 dist/x86_64 -output "$bin"
    xcrun lipo "$bin" -verify_arch arm64 x86_64
else
    compile "$(uname -m)" "$bin"
fi
cp images.json EarthTemplate.png EarthTemplate@2x.png "$app/Contents/Resources/"
cp Info.plist "$app/Contents/"
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "Built $app"
ditto -c -k --keepParent "$app" "dist/Earth-View.zip"
