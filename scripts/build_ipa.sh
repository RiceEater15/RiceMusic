#!/bin/bash
# Builds MusicCore.xcframework, generates the Xcode project, compiles an unsigned
# Release .app for physical devices, and packages it into an unsigned IPA.
#
# Requirements: macOS, Xcode 15+, JDK 17+, xcodegen (`brew install xcodegen`).
set -euo pipefail
cd "$(dirname "$0")/.."

echo "[1/5] Building MusicCore XCFramework (first run downloads Gradle + JitPack deps)..."
./gradlew :musiccore:assembleMusicCoreXCFramework

XC="$(find musiccore/build/XCFrameworks -name 'MusicCore.xcframework' -type d | head -n 1)"
if [ -z "$XC" ]; then
    echo "ERROR: MusicCore.xcframework not found under musiccore/build/XCFrameworks"
    exit 1
fi
mkdir -p iosApp/Frameworks
rm -rf iosApp/Frameworks/MusicCore.xcframework
cp -R "$XC" iosApp/Frameworks/
echo "    embedded: iosApp/Frameworks/MusicCore.xcframework"

echo "[2/5] Generating Xcode project..."
cd iosApp
if ! command -v xcodegen >/dev/null 2>&1; then
    echo "ERROR: xcodegen not installed. Run: brew install xcodegen"
    exit 1
fi
xcodegen

echo "[3/5] Building unsigned Release app for device..."
xcodebuild -project MusicApp.xcodeproj -scheme MusicApp -configuration Release -sdk iphoneos \
    -derivedDataPath build \
    CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO \
    build

APP="$(find build/Build/Products/Release-iphoneos -maxdepth 1 -name '*.app' -type d | head -n 1)"
if [ -z "$APP" ]; then
    echo "ERROR: .app not found in build products"
    exit 1
fi

echo "[4/5] Packaging unsigned IPA..."
rm -rf build/ipa
mkdir -p build/ipa/Payload
cp -R "$APP" build/ipa/Payload/
cd build/ipa
zip -qr ../../MusicApp-unsigned.ipa Payload
cd ../..
rm -rf build/ipa

echo "[5/5] Done: $(pwd)/MusicApp-unsigned.ipa"
echo
echo "Install options for unsigned IPAs:"
echo "  - TrollStore (permanent, no re-signing) if your device supports it"
echo "  - SideStore / AltStore: sideload the IPA and let it sign on-device with your Apple ID"
