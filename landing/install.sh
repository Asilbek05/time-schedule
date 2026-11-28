#!/bin/bash
# Dayline installer.
# Downloads Dayline.dmg from the site that serves this script, checks its SHA-256
# checksum, and copies Dayline into /Applications.
#
# Usage: curl -fsSL https://<site>/install.sh | bash -s https://<site>
set -euo pipefail

base="${1:-${DAYLINE_URL:-}}"
if [[ -z "$base" ]]; then
    echo "Pass the Dayline site address, for example:" >&2
    echo "  curl -fsSL https://<site>/install.sh | bash -s https://<site>" >&2
    exit 1
fi
base="${base%/}"

if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "Dayline runs on macOS only." >&2
    exit 1
fi
major="$(sw_vers -productVersion | cut -d. -f1)"
if (( major < 14 )); then
    echo "Dayline needs macOS 14 Sonoma or later. This Mac runs $(sw_vers -productVersion)." >&2
    exit 1
fi

work="$(mktemp -d -t dayline)"
mount="$work/volume"
cleanup() {
    hdiutil detach "$mount" -quiet >/dev/null 2>&1 || true
    if [[ -n "$work" && -d "$work" ]]; then rm -rf "$work"; fi
}
trap cleanup EXIT

echo "→ Downloading Dayline…"
curl -fL --progress-bar "$base/Dayline.dmg" -o "$work/Dayline.dmg"
curl -fsSL "$base/Dayline.dmg.sha256" -o "$work/Dayline.dmg.sha256"

echo "→ Checking the download…"
expected="$(awk '{print $1}' "$work/Dayline.dmg.sha256")"
actual="$(shasum -a 256 "$work/Dayline.dmg" | awk '{print $1}')"
if [[ -z "$expected" || "$expected" != "$actual" ]]; then
    echo "The download doesn't match its checksum. Nothing was installed." >&2
    exit 1
fi

echo "→ Installing into Applications…"
mkdir "$mount"
hdiutil attach "$work/Dayline.dmg" -nobrowse -readonly -mountpoint "$mount" -quiet
if [[ ! -d "$mount/Dayline.app" ]]; then
    echo "Dayline.app wasn't found in the disk image." >&2
    exit 1
fi

osascript -e 'tell application id "uz.vaqt.desktop" to quit' >/dev/null 2>&1 || true
sleep 1

as_admin() {
    if [[ -w /Applications ]]; then "$@"; else sudo "$@"; fi
}
if [[ ! -w /Applications ]]; then
    echo "  Your password is needed to write to /Applications."
fi
as_admin rm -rf /Applications/Dayline.app
as_admin ditto "$mount/Dayline.app" /Applications/Dayline.app

open /Applications/Dayline.app
echo "✓ Dayline is installed. Look for the sun on the horizon in your menu bar."
