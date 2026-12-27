# Command-line Demo build

This branch exists to reproduce the iPhone16,1 Demo IPA on a Mac that has
Apple Command Line Tools but not a full Xcode installation.

It is a build-environment branch, not part of the upstream-facing
`iphone16-1-24a446` branch. The kernel, KRW, RemoteCall, target-profile and
overlay-animation code is the same. Only the Demo screen differs:

- The upstream Demo uses SwiftUI. SwiftUI macros ship with Xcode, not with
  Command Line Tools, so that screen cannot compile with `swiftc` alone.
- This branch uses an equivalent UIKit screen with a `SceneDelegate`.
  The UIKit lifecycle is explicitly declared in the generated `Info.plist`.
  Apps built with the iOS 27 SDK must adopt the scene lifecycle or they do not
  launch (Apple TN3187).

The on-device results depend on the device and build, not on this UI change.
The supported pair remains iPhone 15 Pro (`iPhone16,1`), iOS 27.0.1,
build `24A446`.

## Requirements

- macOS Command Line Tools with `clang`, `swiftc` and `codesign`.
- An iPhoneOS 27.0 SDK. Set `SDK` to its path.
- Python 3, `zip`, `sips` and `plutil`.

## Build

```sh
SDK=/path/to/iPhoneOS27.0.sdk ./tools/build-demo-clt.sh
```

`SDK` can also be left unset when `xcrun --sdk iphoneos --show-sdk-path`
returns an iOS SDK. Optional overrides: `CLANG`, `SWIFTC`, `BUILD_DIR`.

The output is:

```text
dist/Demo-iPhone16.1-27.0.1-24A446-arm64e.ipa
```

The script builds for `arm64e`, ad-hoc signs the app, and packages the IPA.
An ad-hoc signature must be replaced by the installer or a development team
before installing on a non-jailbroken device.

## Scope

The original-motion change is described in the `iphone16-1-24a446` branch.
Its validation status is recorded in the fork's release notes and pull request
description; do not treat a successful build as hardware validation.
