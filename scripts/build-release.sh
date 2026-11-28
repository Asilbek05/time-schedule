#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
release="$root/release"
mkdir -p "$release"
work="$(mktemp -d "$release/.build.XXXXXXXX")"
trap 'rm -rf "$work"' EXIT

app="$work/Dayline.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$work/AppIcon.iconset" "$work/module-cache"
export CLANG_MODULE_CACHE_PATH="$work/module-cache"

if [[ -n "${DAYLINE_NOTARY_PROFILE:-}" && -z "${DAYLINE_SIGN_IDENTITY:-}" ]]; then
    echo "DAYLINE_NOTARY_PROFILE requires DAYLINE_SIGN_IDENTITY." >&2
    exit 1
fi

cp "$root/macOS/Info.plist" "$app/Contents/Info.plist"
plutil -lint "$app/Contents/Info.plist"
sdk="$(xcrun --sdk macosx --show-sdk-path)"
for arch in arm64 x86_64; do
    xcrun swiftc -sdk "$sdk" -target "$arch-apple-macos14.0" -swift-version 5 -O -whole-module-optimization \
        -module-name Dayline -parse-as-library "$root"/Sources/Dayline/*.swift -o "$work/Dayline-$arch"
done
xcrun lipo -create "$work/Dayline-arm64" "$work/Dayline-x86_64" -output "$app/Contents/MacOS/Dayline"

xcrun swift "$root/scripts/draw-icon.swift" "$work/icon.png"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "$work/icon.png" --out "$work/AppIcon.iconset/icon_${size}x${size}.png" >/dev/null
    retina=$((size * 2))
    sips -z "$retina" "$retina" "$work/icon.png" --out "$work/AppIcon.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$work/AppIcon.iconset" -o "$app/Contents/Resources/AppIcon.icns"

if [[ -n "${DAYLINE_SIGN_IDENTITY:-}" ]]; then
    codesign --force --options runtime --timestamp --sign "$DAYLINE_SIGN_IDENTITY" "$app"
else
    codesign --force --sign - "$app"
fi
codesign --verify --strict "$app"

mkdir "$work/disk"
ditto "$app" "$work/disk/Dayline.app"
ln -s /Applications "$work/disk/Applications"
hdiutil create -volname Dayline -srcfolder "$work/disk" -fs HFS+ -format UDZO "$work/Dayline.dmg"

if [[ -n "${DAYLINE_SIGN_IDENTITY:-}" ]]; then
    codesign --timestamp --sign "$DAYLINE_SIGN_IDENTITY" "$work/Dayline.dmg"
fi
if [[ -n "${DAYLINE_NOTARY_PROFILE:-}" ]]; then
    xcrun notarytool submit "$work/Dayline.dmg" --keychain-profile "$DAYLINE_NOTARY_PROFILE" --wait
    xcrun stapler staple "$work/Dayline.dmg"
    xcrun stapler validate "$work/Dayline.dmg"
fi

rm -rf "$release/Dayline.app"
mv "$app" "$release/Dayline.app"
mv -f "$work/Dayline.dmg" "$release/Dayline.dmg"
cp "$release/Dayline.dmg" "$root/landing/Dayline.dmg"
(cd "$root/landing" && shasum -a 256 Dayline.dmg > Dayline.dmg.sha256)
cp "$work/AppIcon.iconset/icon_256x256@2x.png" "$root/landing/assets/icon.png"
printf 'DMG: %s\n' "$release/Dayline.dmg"
