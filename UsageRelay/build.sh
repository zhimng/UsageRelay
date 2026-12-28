#!/bin/bash
# Build and sign the helper with the developer account in Xcode.
# The .noindex folder keeps the build out of Spotlight.
set -euo pipefail
cd "$(dirname "$0")"
out="$PWD/../lab/build.noindex"
mkdir -p "$out"
xcodebuild -project UsageRelay.xcodeproj -scheme UsageRelay -configuration Release \
  -destination "platform=macOS" -derivedDataPath "$out/DerivedData" \
  -allowProvisioningUpdates build >"$out/build.log" 2>&1 || { tail -40 "$out/build.log"; exit 1; }
rm -rf "${out:?}/UsageRelay.app"
ditto "$out/DerivedData/Build/Products/Release/UsageRelay.app" "$out/UsageRelay.app"
rm -rf "${out:?}/DerivedData/Build/Products/Release/UsageRelay.app"
codesign --verify --strict "$out/UsageRelay.app"
