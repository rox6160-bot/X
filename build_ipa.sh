#!/bin/bash
set -e

DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$DIR"

echo "▶ Kasa-iOS.ipa derleniyor..."
rm -rf build Kasa-iOS.ipa
mkdir -p build/Payload

xcodebuild \
  -project Kasa.xcodeproj \
  -scheme Kasa \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath build/DerivedData \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=NO \
  build

cp -R build/DerivedData/Build/Products/Release-iphoneos/Kasa.app build/Payload/Kasa.app
cd build
zip -qr ../Kasa-iOS.ipa Payload
cd ..

echo "✅ Hazır: $DIR/Kasa-iOS.ipa"
ls -lh "$DIR/Kasa-iOS.ipa"
