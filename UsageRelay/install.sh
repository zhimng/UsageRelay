#!/bin/bash
# Build, replace the installed app in place and start it. Settings and the folder permission stay.
set -euo pipefail
cd "$(dirname "$0")"
bash build.sh
target=/Applications/UsageRelay.app
if [ -e "$target" ]; then
  id=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$target/Contents/Info.plist")
  [ "$id" = com.bee.UsageRelay ] || { echo "Another app is installed at $target."; exit 1; }
fi
pkill -f "^$target/Contents/MacOS/UsageRelay" || true
rm -rf /Applications/UsageRelay.app
ditto ../lab/build.noindex/UsageRelay.app "$target"
codesign --verify --strict "$target"
open "$target"
