#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
release="$root/release"
mkdir -p "$release"
work="$(mktemp -d "$release/.build.XXXXXXXX")"
trap 'rm -rf "$work"' EXIT

app="$work/Vaqt.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$work/AppIcon.iconset" "$work/module-cache"
export CLANG_MODULE_CACHE_PATH="$work/module-cache"

if [[ -n "${VAQT_NOTARY_PROFILE:-}" && -z "${VAQT_SIGN_IDENTITY:-}" ]]; then
    echo "VAQT_NOTARY_PROFILE requires VAQT_SIGN_IDENTITY." >&2
    exit 1
fi

cp "$root/macOS/Info.plist" "$app/Contents/Info.plist"
plutil -lint "$app/Contents/Info.plist"
sdk="$(xcrun --sdk macosx --show-sdk-path)"
for arch in arm64 x86_64; do
    xcrun swiftc -sdk "$sdk" -target "$arch-apple-macos14.0" -swift-version 5 -O -whole-module-optimization \
        -module-name Vaqt -parse-as-library "$root"/Sources/Vaqt/*.swift -o "$work/Vaqt-$arch"
done
xcrun lipo -create "$work/Vaqt-arm64" "$work/Vaqt-x86_64" -output "$app/Contents/MacOS/Vaqt"

xcrun swift "$root/scripts/draw-icon.swift" "$work/icon.png"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "$work/icon.png" --out "$work/AppIcon.iconset/icon_${size}x${size}.png" >/dev/null
    retina=$((size * 2))
    sips -z "$retina" "$retina" "$work/icon.png" --out "$work/AppIcon.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$work/AppIcon.iconset" -o "$app/Contents/Resources/AppIcon.icns"

if [[ -n "${VAQT_SIGN_IDENTITY:-}" ]]; then
    codesign --force --options runtime --timestamp --sign "$VAQT_SIGN_IDENTITY" "$app"
else
    codesign --force --sign - "$app"
fi
codesign --verify --strict "$app"

mkdir "$work/disk"
ditto "$app" "$work/disk/Vaqt.app"
ln -s /Applications "$work/disk/Applications"
hdiutil create -volname Vaqt -srcfolder "$work/disk" -fs HFS+ -format UDZO "$work/Vaqt.dmg"

if [[ -n "${VAQT_SIGN_IDENTITY:-}" ]]; then
    codesign --timestamp --sign "$VAQT_SIGN_IDENTITY" "$work/Vaqt.dmg"
fi
if [[ -n "${VAQT_NOTARY_PROFILE:-}" ]]; then
    xcrun notarytool submit "$work/Vaqt.dmg" --keychain-profile "$VAQT_NOTARY_PROFILE" --wait
    xcrun stapler staple "$work/Vaqt.dmg"
    xcrun stapler validate "$work/Vaqt.dmg"
fi

rm -rf "$release/Vaqt.app"
mv "$app" "$release/Vaqt.app"
mv -f "$work/Vaqt.dmg" "$release/Vaqt.dmg"
cp "$release/Vaqt.dmg" "$root/landing/Vaqt.dmg"
printf 'DMG: %s\n' "$release/Vaqt.dmg"
