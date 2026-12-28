#!/bin/bash
# Build the Mac app for download, have Apple notarize it and publish it as a GitHub release.
# Reads ASC_KEY_ID, ASC_KEY_PATH and ASC_ISSUER_ID from ../.env.release, which stays out of git.
# Signing uses the developer account in Xcode. Pass --export to stop before publishing.
# Apple usually answers in minutes, but it can take hours. If the wait ends first, --resume
# continues with the same build and publishes it.
set -euo pipefail
cd "$(dirname "$0")"
mode="${1:-}"
out="$PWD/../lab/release.noindex"
app="$out/export/UsageRelay.app"
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
tag="v$version"
notes="$PWD/../docs/releases/$version.md"
if [ "$mode" = --resume ]; then
  [ -f "$out/submission" ] || { echo "Nothing is waiting for Apple."; exit 1; }
  read -r commit id <"$out/submission"
  built=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
  [ "$built" = "$version" ] || { echo "The waiting build is $built, not $version."; exit 1; }
fi
if [ "$mode" != --export ]; then
  [ -f "$notes" ] || { echo "Write the release notes in docs/releases/$version.md first."; exit 1; }
  git fetch -q origin main --tags
  if [ "$mode" != --resume ]; then
    [ -z "$(git status --porcelain)" ] || { echo "Commit or remove local changes first."; exit 1; }
    [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || { echo "Push main first."; exit 1; }
  fi
  if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
    echo "$tag is already released. Raise the version in Info.plist."; exit 1
  fi
fi
set -a
. ../.env.release
set +a
key=(--key "$ASC_KEY_PATH" --key-id "$ASC_KEY_ID" --issuer "$ASC_ISSUER_ID")
if [ "$mode" != --resume ]; then
  commit=$(git rev-parse HEAD)
  mkdir -p "$out"
  rm -rf "${out:?}/UsageRelay.xcarchive" "${out:?}/export" "${out:?}/submission"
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
  codesign --verify --strict "$app"
  # Apple checks a zip, but the ticket is attached to the app, so the final zip is made afterwards.
  ditto -c -k --keepParent "$app" "$out/notarize.zip"
  id=$(xcrun notarytool submit "$out/notarize.zip" "${key[@]}" --output-format json \
    | plutil -extract id raw -)
  rm -f "$out/notarize.zip"
  echo "$commit $id" >"$out/submission"
fi
xcrun notarytool wait "$id" "${key[@]}" --timeout 30m >"$out/notarize.log" 2>&1 || true
status=$(xcrun notarytool info "$id" "${key[@]}" --output-format json | plutil -extract status raw -)
case "$status" in
  Accepted) ;;
  "In Progress") echo "Apple is still checking. Run release.sh --resume later."; exit 1 ;;
  *) echo "Apple answered: $status"; xcrun notarytool log "$id" "${key[@]}"; exit 1 ;;
esac
xcrun stapler staple -q "$app"
spctl --assess --type execute "$app"
zip="$out/UsageRelay-$version.zip"
rm -f "$zip"
ditto -c -k --keepParent "$app" "$zip"
echo "Notarized $zip"
[ "$mode" = --export ] && exit 0
gh release create "$tag" "$zip" --target "$commit" \
  --title "UsageRelay $version" --notes-file "$notes"
rm -f "$out/submission"
