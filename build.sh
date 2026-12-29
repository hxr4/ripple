#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
out="$PWD/build/Ripple.app"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
app="$tmp/Ripple.app"
mkdir -p "$app/Contents/"{MacOS,Resources} "$tmp/Ripple.iconset" build
plutil -lint Resources/Info.plist
cp Resources/Info.plist "$app/Contents/"
cp LICENSE "$app/Contents/Resources/LICENSE"
cp PRIVACY.md "$app/Contents/Resources/PRIVACY.txt"
swift scripts/Icon.swift "$tmp/Ripple.iconset"
iconutil -c icns "$tmp/Ripple.iconset" -o "$app/Contents/Resources/Ripple.icns"
swift build -c release --arch arm64
bin="$(swift build -c release --arch arm64 --show-bin-path)"
cp "$bin/Ripple" "$app/Contents/MacOS/"
codesign --force --options runtime --sign - --identifier local.hari.RippleClipboard "$app"
codesign --verify --strict "$app"
rm -rf "$out"
ditto "$app" "$out"
echo "Built $out"
