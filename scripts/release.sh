#!/bin/sh
# Archive Unpaged and upload it to App Store Connect (TestFlight).
# Raise CURRENT_PROJECT_VERSION in project.yml first: App Store Connect refuses a build number it has seen.
set -eu
cd "$(dirname "$0")/.."

xcodegen generate
xcodebuild -project Unpaged.xcodeproj -scheme Unpaged -configuration Release \
  -destination 'generic/platform=macOS' -archivePath build/Unpaged.xcarchive \
  -allowProvisioningUpdates archive
xcodebuild -exportArchive -archivePath build/Unpaged.xcarchive \
  -exportOptionsPlist ExportOptions.plist -exportPath build/export -allowProvisioningUpdates
