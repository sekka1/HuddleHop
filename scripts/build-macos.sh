#!/usr/bin/env bash
# Builds build/HuddleHop-macOS.zip: "Huddle Hop.app", a double-clickable Mac
# app (Intel and Apple Silicon). Run it on a Mac; it needs the macOS tools
# plutil, codesign and ditto. The release workflow runs it on a macOS runner.
#
# It uses the official LÖVE 11.5 macOS app, downloaded once into build/cache
# and checked against a pinned SHA-256, puts the game inside it, renames it,
# and signs it ad hoc. The app isn't signed with an Apple Developer ID or
# notarized, so macOS asks for confirmation the first time it's opened.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD="$ROOT/build"
CACHE="$BUILD/cache"
LOVE_VERSION="11.5"
LOVE_ZIP_URL="https://github.com/love2d/love/releases/download/${LOVE_VERSION}/love-${LOVE_VERSION}-macos.zip"
LOVE_ZIP_SHA256="6795bb3a1656af6a2fdfe741e150787b481886d3a280327a261a3fdded586913"
APP_NAME="Huddle Hop"
BUNDLE_ID="io.github.sekka1.huddlehop"

for tool in plutil codesign ditto zip curl shasum; do
  command -v "$tool" >/dev/null || { echo "build-macos.sh needs $tool (run it on a Mac)" >&2; exit 1; }
done

mkdir -p "$BUILD" "$CACHE"

# 1. The game itself: a zip of the Lua files with main.lua at the top.
LOVE_FILE="$BUILD/HuddleHop.love"
rm -f "$LOVE_FILE"
(cd "$ROOT/src" && zip -9 -q -X -r "$LOVE_FILE" . -i '*.lua')

# 2. The LÖVE runtime for macOS.
LOVE_ZIP="$CACHE/love-${LOVE_VERSION}-macos.zip"
if [ ! -f "$LOVE_ZIP" ]; then
  echo "Downloading LÖVE ${LOVE_VERSION} for macOS..."
  curl -fsSL -o "$LOVE_ZIP.part" "$LOVE_ZIP_URL"
  mv "$LOVE_ZIP.part" "$LOVE_ZIP"
fi
echo "$LOVE_ZIP_SHA256  $LOVE_ZIP" | shasum -a 256 -c --quiet - || {
  echo "The LÖVE download doesn't match the expected checksum; delete $LOVE_ZIP and try again." >&2
  exit 1
}

STAGE="$BUILD/stage-macos"
rm -rf "$STAGE"
mkdir -p "$STAGE"
ditto -x -k "$LOVE_ZIP" "$STAGE"
APP="$STAGE/$APP_NAME.app"
mv "$STAGE/love.app" "$APP"

# 3. Put the game inside the app; LÖVE runs a .love found in Resources.
cp "$LOVE_FILE" "$APP/Contents/Resources/HuddleHop.love"

# 4. Give the app its own name and id, and stop it claiming .love files.
PLIST="$APP/Contents/Info.plist"
plutil -replace CFBundleName -string "$APP_NAME" "$PLIST"
plutil -replace CFBundleIdentifier -string "$BUNDLE_ID" "$PLIST"
plutil -remove UTExportedTypeDeclarations "$PLIST" 2>/dev/null || true
plutil -remove CFBundleDocumentTypes "$PLIST" 2>/dev/null || true
plutil -lint "$PLIST"

# 5. Sign ad hoc so the changed bundle has a valid signature (Apple Silicon
#    Macs won't run an app whose signature doesn't match its contents).
xattr -cr "$APP"
codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict --verbose=1 "$APP"

# 6. Zip it the Mac way, keeping the framework symlinks intact.
OUT="$BUILD/HuddleHop-macOS.zip"
rm -f "$OUT"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$OUT"
echo "Built build/HuddleHop-macOS.zip"
