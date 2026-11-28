# Dayline

Dayline is a native macOS menu bar app with a weekly planner, focus sessions, and local reminders. It requires macOS 14 or later and supports Apple Silicon and Intel.

## Install

Open [Dayline.dmg](landing/Dayline.dmg) in Finder, drag Dayline into Applications, and open it from there. If macOS blocks the first launch, open **System Settings → Privacy & Security** and click **Open Anyway**. You can also install from Terminal with `curl -fsSL https://<site>/install.sh | bash -s https://<site>`. The [script](landing/install.sh) checks the download against `Dayline.dmg.sha256` before it copies Dayline into Applications. Click the Dayline icon — a sun over a horizon line — in the menu bar. Press **⌘N** to add a task or **⌥⌘S** to capture an area as a task. In the editor, set a title, description, schedule, and status, and capture, paste, drop, or choose an image. Open **Modules** to toggle Planner, Focus, and Reminders or pause Dayline.

Dayline requests Screen Recording access when you choose **Capture Area**. You can also copy a portion of the screen with **⌃⇧⌘4** and click **Paste** in the editor. Task attachments stay on your Mac.

For local development, open the copy in `release/Dayline.app` after building. Gatekeeper may block the current ad-hoc build when it arrives through a browser download.

## Build

Run the release script on a Mac with Xcode or Xcode Command Line Tools and the macOS 26 SDK or later.

```sh
./scripts/build-release.sh
```

The script builds a universal app and disk image in `release/` and copies the image and its SHA-256 checksum into `landing/`. Run `python3 scripts/serve-landing.py` and open `http://127.0.0.1:8727/` to preview the site and download the disk image over HTTP.

Local builds use an ad-hoc signature. For public distribution, set `DAYLINE_SIGN_IDENTITY` to a Developer ID Application identity and `DAYLINE_NOTARY_PROFILE` to a notarytool Keychain profile. [Apple notarization guide](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)

## Deploy the landing

Import this repository into Vercel and set the **Root Directory** to `landing`. The Vercel configuration serves the static page and sends `Dayline.dmg` as a download. Build and notarize the DMG on a Mac before committing the installer you want visitors to download.

## Test

Run `swift test --disable-xctest` with Swift 6 or later. With Swift 6.4 Command Line Tools, load the testing macro explicitly if the compiler cannot locate it.

```sh
swift test --disable-xctest -Xswiftc -load-plugin-library \
  -Xswiftc "$(dirname "$(xcrun --find swiftc)")/../lib/swift/host/plugins/testing/libTestingMacros.dylib"
```
