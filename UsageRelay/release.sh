#!/bin/bash
# Build the Mac app for download, have Apple notarize it and publish it as a GitHub release.
# Reads ASC_KEY_ID, ASC_KEY_PATH and ASC_ISSUER_ID from ../.env.release, which stays out of git.
# Signing uses the developer account in Xcode. Pass --export to stop before publishing.
set -euo pipefail
cd "$(dirname "$0")"
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
tag="v$version"
notes="$PWD/../docs/releases/$version.md"
if [ "${1:-}" != --export ]; then
  [ -f "$notes" ] || { echo "Write the release notes in docs/releases/$version.md first."; exit 1; }
  [ -z "$(git status --porcelain)" ] || { echo "Commit or remove local changes first."; exit 1; }
  git fetch -q origin main --tags
  [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || { echo "Push main first."; exit 1; }
  if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
    echo "$tag is already released. Raise the version in Info.plist."; exit 1
  fi
fi
set -a
. ../.env.release
set +a
out="$PWD/../lab/release.noindex"
mkdir -p "$out"
rm -rf "${out:?}/UsageRelay.xcarchive" "${out:?}/export"
xcodebuild archive -project UsageRelay.xcodeproj -scheme UsageRelay -configuration Release \
  -destination "generic/platform=macOS" -archivePath "$out/UsageRelay.xcarchive" \
  -derivedDataPath "$out/DerivedData" -allowProvisioningUpdates \
  >"$out/archive.log" 2>&1 || { tail -40 "$out/archive.log"; exit 1; }
cat >"$out/export.plist" <<'P'
<plist version="1.0"><dict>
<key>method</key><string>developer-id</string>
<key>teamID</key><string>JUZ2RRLB2H</string>
<key>signingStyle</key><string>automatic</string>
<key>iCloudContainerEnvironment</key><string>Production</string>
</dict></plist>
P
xcodebuild -exportArchive -archivePath "$out/UsageRelay.xcarchive" -exportPath "$out/export" \
  -exportOptionsPlist "$out/export.plist" -allowProvisioningUpdates >"$out/export.log" 2>&1 \
  || { tail -40 "$out/export.log"; exit 1; }
app="$out/export/UsageRelay.app"
codesign --verify --strict "$app"
# Apple checks a zip, but the ticket is attached to the app, so the final zip is made afterwards.
ditto -c -k --keepParent "$app" "$out/notarize.zip"
xcrun notarytool submit "$out/notarize.zip" --wait --timeout 30m \
  --key "$ASC_KEY_PATH" --key-id "$ASC_KEY_ID" --issuer "$ASC_ISSUER_ID" >"$out/notarize.log" 2>&1 || true
rm -f "$out/notarize.zip"
grep -q "status: Accepted" "$out/notarize.log" || { cat "$out/notarize.log"; exit 1; }
xcrun stapler staple -q "$app"
spctl --assess --type execute "$app"
zip="$out/UsageRelay-$version.zip"
rm -f "$zip"
ditto -c -k --keepParent "$app" "$zip"
echo "Notarized $zip"
[ "${1:-}" = --export ] && exit 0
gh release create "$tag" "$zip" --target "$(git rev-parse HEAD)" \
  --title "UsageRelay $version" --notes-file "$notes"
