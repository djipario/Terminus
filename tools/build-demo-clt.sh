#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REPO="$ROOT"
SDK="${SDK:-$(xcrun --sdk iphoneos --show-sdk-path 2>/dev/null || true)}"
BUILD="${BUILD_DIR:-$ROOT/build-clt}"
CLANG="${CLANG:-$(xcrun --find clang 2>/dev/null || true)}"
SWIFTC="${SWIFTC:-$(xcrun --find swiftc 2>/dev/null || true)}"
OUT="$ROOT/dist/Demo-iPhone16.1-27.0.1-24A446-arm64e.ipa"

[ -d "${SDK:-}" ] || { echo "Set SDK to an iPhoneOS 27.0 SDK path (xcrun --sdk iphoneos --show-sdk-path failed)" >&2; exit 1; }
[ -x "$CLANG" ] || { echo "missing clang: $CLANG" >&2; exit 1; }
[ -x "$SWIFTC" ] || { echo "missing swiftc: $SWIFTC" >&2; exit 1; }
# Include paths below are relative to the repository root.
cd "$REPO"

OBJC_SOURCES=(
    demo/app/demo_run.m
    sources/krw/krw.m
    sources/krw/hwx_layout.m
    sources/krw/krw_api.m
    sources/krw/libkrw_conformance.m
    sources/krw/transport.m
    sources/kaslr/kaslr_slide.c
    sources/kaslr/leak.c
    third_party/libgrabkernel2/src/appledb.m
    third_party/libgrabkernel2/src/grabkernel.m
    third_party/libgrabkernel2/src/utils.m
    third_party/partial/src/partial.m
    sources/krw/target_profile.m
    demo/app/remotecall/preflight.m
    demo/app/rc_compat.m
    demo/app/remotecall.m
    demo/app/remotecall/duo_milestone.m
    demo/app/remotecall/duo_worker_io.m
    demo/app/demo_target.m
    demo/app/bulk_session_lease.m
)
CFLAGS=(
    -target arm64e-apple-ios27.0
    -isysroot "$SDK"
    -std=gnu17 -fobjc-arc -fmodules
    -fmodules-cache-path="$BUILD/ModuleCache"
    -Os -DNDEBUG
    -I demo/app -I demo/app/remotecall -I src -I sources/krw -I sources/kaslr
    -I third_party/libgrabkernel2/include -I third_party/partial/include
)

echo "==> Compiling ${#OBJC_SOURCES[@]} Objective-C/C sources"
rm -rf "$BUILD"
mkdir -p "$BUILD/obj"
for source in "${OBJC_SOURCES[@]}"; do
    name="$(basename "$source")"
    echo "    $source"
    "$CLANG" "${CFLAGS[@]}" -c "$REPO/$source" \
        -o "$BUILD/obj/${name%.*}.o"
done

echo "==> Compiling Swift sources"
"$SWIFTC" -target arm64e-apple-ios27.0 -sdk "$SDK" \
    -parse-as-library -emit-object -module-name Demo \
    -import-objc-header "$REPO/demo/app/bridging_header.h" \
    -Xcc -fmodules -Xcc -fmodules-cache-path="$BUILD/ModuleCache" \
    -Xcc -I -Xcc "$REPO/demo/app" \
    -O -DNDEBUG -whole-module-optimization \
    "$REPO/demo/app/demo_app.swift" "$REPO/demo/app/content_view.swift" \
    -o "$BUILD/Demo.swift.o"

echo "==> Linking Demo"
"$SWIFTC" -target arm64e-apple-ios27.0 -sdk "$SDK" -emit-executable \
    -o "$BUILD/Demo" "$BUILD"/obj/*.o "$BUILD/Demo.swift.o" \
    -framework UIKit -framework Foundation -framework CoreGraphics \
    -framework IOKit -lcompression -lz \
    -Xlinker -rpath -Xlinker /usr/lib/swift

echo "==> Staging Demo.app"
STAGE="$BUILD/Demo.app"
rm -rf "$STAGE"
mkdir -p "$STAGE"
cp "$BUILD/Demo" "$STAGE/Demo"
cp "$REPO"/resources/*.hwx "$STAGE/"
cp "$REPO/demo/app/revealer_squircle.png" \
   "$REPO/demo/app/revealer_squircle@2x.png" "$STAGE/"
ICON="$REPO/demo/app/Assets.xcassets/AppIcon.appiconset/appicon-1024.png"
for spec in \
    "120 AppIcon60x60@2x.png" \
    "180 AppIcon60x60@3x.png" \
    "152 AppIcon76x76@2x~ipad.png" \
    "167 AppIcon83.5x83.5@2x~ipad.png"; do
    set -- $spec
    /usr/bin/sips -z "$1" "$1" "$ICON" --out "$STAGE/$2" >/dev/null
done

python3 - "$REPO/demo/app/info.plist" "$STAGE/Info.plist" <<'PY'
import plistlib
import sys

src, dst = sys.argv[1], sys.argv[2]
with open(src, "rb") as handle:
    info = plistlib.load(handle)
info.update({
    "CFBundleDevelopmentRegion": "en",
    "CFBundleExecutable": "Demo",
    "CFBundleIdentifier": "com.forcequit.demo",
    "CFBundleName": "Demo",
    "CFBundleShortVersionString": "1.0",
    "CFBundleVersion": "1",
    "MinimumOSVersion": "27.0",
    "CFBundleSupportedPlatforms": ["iPhoneOS"],
    "UIDeviceFamily": [1, 2],
    "DTPlatformName": "iphoneos",
    "DTPlatformVersion": "27.0",
    "DTSDKName": "iphoneos27.0",
    "CFBundleIcons": {
        "CFBundlePrimaryIcon": {"CFBundleIconFiles": ["AppIcon60x60"]},
    },
    "CFBundleIcons~ipad": {
        "CFBundlePrimaryIcon": {
            "CFBundleIconFiles": [
                "AppIcon60x60", "AppIcon76x76", "AppIcon83.5x83.5",
            ],
        },
    },
    # PR33's SwiftUI App supplied the scene lifecycle implicitly. This
    # build's UIKit fallback declares it explicitly; the iOS 27 SDK
    # requires UIScene adoption or the app will not launch (Apple TN3187).
    "UIApplicationSceneManifest": {
        "UIApplicationSupportsMultipleScenes": False,
        "UISceneConfigurations": {
            "UIWindowSceneSessionRoleApplication": [{
                "UISceneConfigurationName": "Default Configuration",
                "UISceneDelegateClassName": "Demo.SceneDelegate",
                "UISceneClassName": "UIWindowScene",
            }],
        },
    },
})
with open(dst, "wb") as handle:
    plistlib.dump(info, handle)
PY
plutil -lint "$STAGE/Info.plist" >/dev/null

echo "==> Ad-hoc signing"
codesign --force --sign - --timestamp=none \
    --identifier com.forcequit.demo "$STAGE"
codesign --verify --deep --strict --verbose=2 "$STAGE"

echo "==> Packaging $OUT"
mkdir -p "$BUILD/ipa/Payload" "$ROOT/dist"
rm -rf "$BUILD/ipa/Payload/Demo.app"
cp -R "$STAGE" "$BUILD/ipa/Payload/Demo.app"
rm -f "$OUT"
(cd "$BUILD/ipa" && zip -qry "$OUT" Payload)
shasum -a 256 "$OUT"
echo "==> Built $OUT"
