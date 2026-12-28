#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
./scripts/test.sh
./build.sh
app="build/Ripple.app"
version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
base="Ripple-$version-arm64"
mkdir -p dist
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/root"
ditto "$app" "$tmp/root/Ripple.app"
pkgbuild --analyze --root "$tmp/root" "$tmp/components.plist"
plutil -replace 0.BundleIsRelocatable -bool NO "$tmp/components.plist"
pkgbuild --root "$tmp/root" --component-plist "$tmp/components.plist" \
  --identifier local.hari.RippleClipboard.pkg --version "$version" \
  --install-location /Applications "$tmp/$base.pkg"
pkgutil --expand-full "$tmp/$base.pkg" "$tmp/expanded"
diff -qr "$app" "$tmp/expanded/Payload/Ripple.app"
codesign --verify --strict "$tmp/expanded/Payload/Ripple.app"
ditto -c -k --keepParent "$app" "$tmp/$base.zip"
ditto -x -k "$tmp/$base.zip" "$tmp/check"
diff -qr "$app" "$tmp/check/Ripple.app"
mv "$tmp/$base.pkg" "$tmp/$base.zip" dist/
cd dist
shasum -a 256 "$base.pkg" "$base.zip" > SHA256SUMS
shasum -a 256 -c SHA256SUMS
