#!/usr/bin/env bash
# Builds DuckBar.app (universal: Apple silicon + Intel) into ./build and packages .zip and .dmg for release.
#   VERSION=1.0.0 scripts/build-app.sh
set -euo pipefail

cd "$(dirname "$0")/.."
VERSION="${VERSION:-1.0.0}"
BUILD="${BUILD:-$(date +%Y%m%d%H%M)}"
OUT="build"
APP="$OUT/DuckBar.app"
ARCHS=(${ARCHS:-arm64 x86_64})

binaries=()
first_bin_path=""
for arch in "${ARCHS[@]}"; do
  echo "==> Building DuckBar for $arch"
  scratch=".build/release-$arch"
  swift build -c release --product DuckBar --triple "$arch-apple-macosx14.0" --scratch-path "$scratch"
  bin_path="$(swift build -c release --product DuckBar --triple "$arch-apple-macosx14.0" --scratch-path "$scratch" --show-bin-path)"
  if [ -z "$first_bin_path" ]; then
    first_bin_path="$bin_path"
  fi
  binaries+=("$bin_path/DuckBar")
done

echo "==> Rendering app icon"
swift build -c release --product duck-snapshot
"$(swift build -c release --product duck-snapshot --show-bin-path)/duck-snapshot" icon "$OUT/AppIcon.iconset" Support/AppIconSource.png > /dev/null

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create "${binaries[@]}" -output "$APP/Contents/MacOS/DuckBar"
sed -e "s/__VERSION__/$VERSION/" -e "s/__BUILD__/$BUILD/" Support/Info.plist > "$APP/Contents/Info.plist"
iconutil -c icns "$OUT/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"

# Copy bundled duck assets directly to Resources and include the SwiftPM resource bundle.
cp Sources/DuckBar/Resources/shuba-duck.gif "$APP/Contents/Resources/shuba-duck.gif"
if [ -d "$first_bin_path/DuckBar_DuckBar.bundle" ]; then
  cp -R "$first_bin_path/DuckBar_DuckBar.bundle" "$APP/Contents/Resources/"
fi

echo "==> Signing (ad-hoc)"
codesign --force --sign - --timestamp=none "$APP"
codesign --verify --strict "$APP"

echo "==> Packaging ZIP and DMG"
rm -f "$OUT/DuckBar-$VERSION.zip" "$OUT/DuckBar-$VERSION.dmg"
ditto -c -k --keepParent "$APP" "$OUT/DuckBar-$VERSION.zip"

DMG_STAGE="$OUT/dmg-stage"
rm -rf "$DMG_STAGE"
mkdir -p "$DMG_STAGE"
cp -R "$APP" "$DMG_STAGE/DuckBar.app"
ln -s /Applications "$DMG_STAGE/Applications"
hdiutil create -volname "DuckBar" -srcfolder "$DMG_STAGE" -ov -format UDZO "$OUT/DuckBar-$VERSION.dmg" > /dev/null
rm -rf "$DMG_STAGE"

shasum -a 256 "$OUT/DuckBar-$VERSION.zip" "$OUT/DuckBar-$VERSION.dmg"
lipo -info "$APP/Contents/MacOS/DuckBar"
