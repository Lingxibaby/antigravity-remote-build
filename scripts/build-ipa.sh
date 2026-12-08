#!/usr/bin/env bash
set -uo pipefail
# usage: bash scripts/build-ipa.sh <project.xcodeproj> <output-name>
PROJ="$1"; OUT="$2"
ROOT="$(pwd)"
DD="$ROOT/build/dd-$OUT"
rm -rf "$DD"
mkdir -p "$ROOT/dist" "$ROOT/build"
LOG="$ROOT/build/$OUT.log"
# Note: ASSETCATALOG_COMPILER_APPICON_NAME= (empty) skips compiling the
# projects' empty AppIcon set, which otherwise makes actool fail the build.
xcodebuild -project "$PROJ" -scheme AntigravityRemote -configuration Release -sdk iphoneos \
  -derivedDataPath "$DD" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  ASSETCATALOG_COMPILER_APPICON_NAME= \
  clean build >"$LOG" 2>&1
STATUS=$?
tail -n 60 "$LOG" || true
if [ $STATUS -ne 0 ]; then
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    {
      echo "## $OUT build failed (xcodebuild exit $STATUS)"
      echo '```'
      grep -E "error:" "$LOG" | head -n 60
      echo '```'
    } >> "$GITHUB_STEP_SUMMARY"
  fi
  exit $STATUS
fi
APP="$(find "$DD/Build/Products/Release-iphoneos" -maxdepth 1 -name '*.app' -type d | head -1)"
test -n "$APP"
PAYLOAD="$ROOT/build/payload-$OUT"
rm -rf "$PAYLOAD"; mkdir -p "$PAYLOAD/Payload"
cp -R "$APP" "$PAYLOAD/Payload/"
(cd "$PAYLOAD" && zip -qr "$ROOT/dist/$OUT.ipa" Payload)
echo "Built dist/$OUT.ipa"
ls -lh "$ROOT/dist/$OUT.ipa"
