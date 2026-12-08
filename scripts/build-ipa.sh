#!/usr/bin/env bash
set -euo pipefail
# usage: bash scripts/build-ipa.sh <project.xcodeproj> <output-name>
PROJ="$1"; OUT="$2"
ROOT="$(pwd)"
DD="$ROOT/build/dd-$OUT"
rm -rf "$DD"
mkdir -p "$ROOT/dist" "$ROOT/build"
xcodebuild -project "$PROJ" -scheme AntigravityRemote -configuration Release -sdk iphoneos \
  -derivedDataPath "$DD" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  clean build
APP="$(find "$DD/Build/Products/Release-iphoneos" -maxdepth 1 -name '*.app' -type d | head -1)"
test -n "$APP"
PAYLOAD="$ROOT/build/payload-$OUT"
rm -rf "$PAYLOAD"; mkdir -p "$PAYLOAD/Payload"
cp -R "$APP" "$PAYLOAD/Payload/"
(cd "$PAYLOAD" && zip -qr "$ROOT/dist/$OUT.ipa" Payload)
echo "Built dist/$OUT.ipa"
ls -lh "$ROOT/dist/$OUT.ipa"
