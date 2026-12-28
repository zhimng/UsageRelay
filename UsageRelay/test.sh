#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=../lab/build.noindex/UsageRelay.app/Contents/MacOS/UsageRelay
for mode in --seed --restore --replace --again; do
  "$app" "$mode"
done
