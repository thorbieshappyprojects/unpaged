#!/bin/sh
# Generate the project, build, run the unit tests, and confirm the app has no network entitlement.
set -eu
cd "$(dirname "$0")/.."

xcodegen generate
xcodebuild -project Unpaged.xcodeproj -scheme Unpaged -destination 'platform=macOS' \
  -derivedDataPath build/DerivedData test

app=build/DerivedData/Build/Products/Debug/Unpaged.app
if codesign -d --entitlements - "$app" 2>/dev/null | grep -q "network"; then
  echo "error: Unpaged must not have a network entitlement" >&2
  exit 1
fi
echo "Checks passed."
