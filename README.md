# Dayline

Dayline is a native macOS menu bar planner with time blocks, focus sessions, and local reminders. It requires macOS 14 or later and supports Apple Silicon and Intel.

## Install

Open [Dayline.dmg](landing/Dayline.dmg), drag Dayline into Applications, and open it from there. Click the clock in the menu bar to open your plan. Press **⌘N** in the planner to add a block, or right-click a block to start a focus session for it.

## Build

Run the release script on a Mac with Xcode or Xcode Command Line Tools.

```sh
./scripts/build-release.sh
```

The script builds a universal app and disk image in `release/` and copies the image into `landing/`. Open `landing/index.html` in a browser to preview the site.

Local builds use an ad-hoc signature. For public distribution, set `DAYLINE_SIGN_IDENTITY` to a Developer ID Application identity and `DAYLINE_NOTARY_PROFILE` to a notarytool Keychain profile. [Apple notarization guide](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)

## Test

Run `swift test --disable-xctest` with Swift 6 or later. With Swift 6.4 Command Line Tools, load the testing macro explicitly if the compiler cannot locate it.

```sh
swift test --disable-xctest -Xswiftc -load-plugin-library \
  -Xswiftc "$(dirname "$(xcrun --find swiftc)")/../lib/swift/host/plugins/testing/libTestingMacros.dylib"
```
