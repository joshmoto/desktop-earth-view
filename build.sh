#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="$PWD/dist/Desktop Earth View.app"
mkdir -p "$app/Contents/"{MacOS,Resources}
bin="$app/Contents/MacOS/EarthView"
compile() {
    xcrun swiftc -swift-version 5 -target "$1-apple-macosx13.0" -O main.swift -o "$2"
}
if [[ "${1:-}" == --universal ]]; then
    compile arm64 dist/arm64
    compile x86_64 dist/x86_64
    xcrun lipo -create dist/arm64 dist/x86_64 -output "$bin"
    archs=$(xcrun lipo -archs "$bin")
    echo "Architectures: $archs"
    for arch in arm64 x86_64; do
        if [[ " $archs " != *" $arch "* ]]; then
            echo "Missing $arch in universal binary" >&2
            exit 1
        fi
    done
else
    compile "$(uname -m)" "$bin"
fi
cp images.json EarthTemplate.png EarthTemplate@2x.png "$app/Contents/Resources/"
cp Info.plist "$app/Contents/"
icon="$app/Contents/Resources/AppIcon.icns"
if [[ -f app-icon.png ]]; then
    icons=$(mktemp -d "$PWD/dist/icons.XXXXXX")
    trap 'rm -rf "$icons"' EXIT
    setdir="$icons/AppIcon.iconset"
    mkdir "$setdir"
    for size in 16 32 128 256 512; do
        for scale in 1 2; do
            suffix=""
            if [[ $scale == 2 ]]; then suffix="@2x"; fi
            pixels=$((size * scale))
            out="$setdir/icon_${size}x${size}${suffix}.png"
            if [[ $pixels == 1024 ]]; then
                cp app-icon.png "$out"
            else
                sips -z "$pixels" "$pixels" app-icon.png --out "$out" >/dev/null
            fi
        done
    done
    iconutil -c icns "$setdir" -o "$icon"
    test -s "$icon"
    plutil -insert CFBundleIconFile -string AppIcon.icns "$app/Contents/Info.plist"
    echo "Included AppIcon.icns"
else
    rm -f "$icon"
    echo "No app-icon.png found. Using the default application icon."
fi
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
ditto -c -k --keepParent "$app" "dist/Desktop-Earth-View.zip"
unzip -tq dist/Desktop-Earth-View.zip
echo "Built $PWD/dist/Desktop-Earth-View.zip"
