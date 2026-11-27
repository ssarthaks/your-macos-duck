#!/usr/bin/env bash
# Builds MyDuck.app (universal: Apple silicon + Intel) into ./build and packages .zip and .dmg for release.
#   VERSION=1.0.8 scripts/build-app.sh
set -euo pipefail

cd "$(dirname "$0")/.."
VERSION="${VERSION:-1.0.8}"
BUILD="${BUILD:-$(date +%Y%m%d%H%M)}"
OUT="build"
APP="$OUT/MyDuck.app"
ARCHS=(${ARCHS:-arm64 x86_64})

binaries=()
first_bin_path=""
for arch in "${ARCHS[@]}"; do
  echo "==> Building MyDuck for $arch"
  scratch=".build/release-$arch"
  swift build -c release --product MyDuck --triple "$arch-apple-macosx14.0" --scratch-path "$scratch"
  bin_path="$(swift build -c release --product MyDuck --triple "$arch-apple-macosx14.0" --scratch-path "$scratch" --show-bin-path)"
  if [ -z "$first_bin_path" ]; then
    first_bin_path="$bin_path"
  fi
  binaries+=("$bin_path/MyDuck")
done

echo "==> Rendering app icon"
swift build -c release --product duck-snapshot
"$(swift build -c release --product duck-snapshot --show-bin-path)/duck-snapshot" icon "$OUT/AppIcon.iconset" Support/AppIconSource.png > /dev/null

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create "${binaries[@]}" -output "$APP/Contents/MacOS/MyDuck"
sed -e "s/__VERSION__/$VERSION/" -e "s/__BUILD__/$BUILD/" Support/Info.plist > "$APP/Contents/Info.plist"
iconutil -c icns "$OUT/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"

# Copy bundled duck assets directly to Resources and include the SwiftPM resource bundle.
cp Sources/MyDuck/Resources/shuba-duck.gif "$APP/Contents/Resources/shuba-duck.gif"
if [ -d "$first_bin_path/MyDuck_MyDuck.bundle" ]; then
  cp -R "$first_bin_path/MyDuck_MyDuck.bundle" "$APP/Contents/Resources/"
fi

echo "==> Signing (ad-hoc)"
codesign --force --sign - --timestamp=none "$APP"
codesign --verify --strict "$APP"

echo "==> Packaging ZIP and DMG"
rm -f "$OUT/MyDuck-$VERSION.zip" "$OUT/MyDuck-$VERSION.dmg"
ditto -c -k --keepParent "$APP" "$OUT/MyDuck-$VERSION.zip"

DMG_STAGE="$OUT/dmg-stage"
rm -rf "$DMG_STAGE"
mkdir -p "$DMG_STAGE"
cp -R "$APP" "$DMG_STAGE/MyDuck.app"
ln -s /Applications "$DMG_STAGE/Applications"
hdiutil create -volname "MyDuck" -srcfolder "$DMG_STAGE" -ov -format UDZO "$OUT/MyDuck-$VERSION.dmg" > /dev/null
rm -rf "$DMG_STAGE"

shasum -a 256 "$OUT/MyDuck-$VERSION.zip" "$OUT/MyDuck-$VERSION.dmg"
lipo -info "$APP/Contents/MacOS/MyDuck"
