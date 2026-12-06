
#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

echo "[1/5] Building MusicCore XCFramework..."

if [ -x "./gradlew" ]; then
    GRADLE="./gradlew"
elif command -v gradle >/dev/null 2>&1; then
    GRADLE="gradle"
else
    echo "ERROR: Gradle is not installed."
    exit 1
fi

$GRADLE :musiccore:assembleMusicCoreXCFramework

XC="$(find musiccore/build/XCFrameworks -name 'MusicCore.xcframework' -type d | head -n 1)"

if [ -z "$XC" ]; then
    echo "ERROR: MusicCore.xcframework not found."
    exit 1
fi

mkdir -p iosApp/Frameworks
rm -rf iosApp/Frameworks/MusicCore.xcframework
cp -R "$XC" iosApp/Frameworks/

echo "[2/5] Generating Xcode project..."

cd iosApp
xcodegen

echo "[3/5] Building unsigned iOS application..."

xcodebuild \
    -project MusicApp.xcodeproj \
    -scheme MusicApp \
    -configuration Release \
    -sdk iphoneos \
    -derivedDataPath build \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGN_IDENTITY="" \
    CODE_SIGNING_REQUIRED=NO \
    build

APP="$(find build/Build/Products/Release-iphoneos -maxdepth 1 -name '*.app' -type d | head -n 1)"

if [ -z "$APP" ]; then
    echo "ERROR: Application build not found."
    exit 1
fi

echo "[4/5] Packaging IPA..."

rm -rf build/ipa
mkdir -p build/ipa/Payload
cp -R "$APP" build/ipa/Payload/

cd build/ipa
zip -qr ../../MusicApp-unsigned.ipa Payload
cd ../..

rm -rf build/ipa

echo "[5/5] Build completed!"
echo "IPA: $(pwd)/MusicApp-unsigned.ipa"
