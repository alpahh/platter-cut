#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")/.."

version="${1:-0.1.0}"
work=.build/dmg
rm -rf "$work"

xcodebuild -project Cutout.xcodeproj -scheme Cutout -configuration Release \
  -derivedDataPath "$work/derived" \
  ONLY_ACTIVE_ARCH=NO ARCHS="arm64 x86_64" \
  MARKETING_VERSION="$version" \
  build -quiet

app="$work/derived/Build/Products/Release/Cutout.app"
codesign --force --deep --sign - "$app"

stage="$work/stage"
mkdir -p "$stage"
cp -R "$app" "$stage/"
ln -s /Applications "$stage/Applications"

hdiutil create -quiet -volname "Cutout $version" -srcfolder "$stage" -ov -format UDZO "$work/Cutout.dmg"
echo "$work/Cutout.dmg"
