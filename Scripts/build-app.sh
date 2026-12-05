#!/bin/bash
# Build SpaceZero.app as a self-contained, ad-hoc-signed macOS bundle.
#
# Packaging deliberately happens in a temporary directory outside the project:
# this folder is iCloud-synced, and FileProvider re-adds com.apple.FinderInfo to
# an .app bundle after signing, which makes strict codesign verification fail.
# The clean bundle is therefore sealed inside a DMG and a ZIP; those are the
# deliverables in dist/. Original brand assets at the project root are untouched.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

APP_NAME="SpaceZero"
DIST="$ROOT/dist"
ENTITLEMENTS="$ROOT/Scripts/SpaceZero.entitlements"
STAGE="$(mktemp -d "${TMPDIR:-/tmp}/spacezero-build.XXXXXX")"
APP="$STAGE/$APP_NAME.app"
CONTENTS="$APP/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"
ICONSET="$STAGE/AppIcon.iconset"
PADDED="$STAGE/AppIcon-1024.png"
DMG_STAGE="$STAGE/dmg"
MOUNT="$STAGE/mount"
ZIP_STAGE="$STAGE/zip"
MOUNTED=0

cleanup() {
    if [ "$MOUNTED" -eq 1 ]; then
        hdiutil detach "$MOUNT" >/dev/null 2>&1 || true
    fi
    rm -rf "$STAGE"
}
trap cleanup EXIT

echo "▸ Building release binary"
swift build -c release --product "$APP_NAME"
BIN_PATH="$ROOT/.build/release"
if [ ! -x "$BIN_PATH/$APP_NAME" ]; then
    echo "error: release executable not found at $BIN_PATH/$APP_NAME" >&2
    exit 1
fi

echo "▸ Assembling bundle in staging"
mkdir -p "$MACOS" "$RESOURCES"

cp "$BIN_PATH/$APP_NAME" "$MACOS/$APP_NAME"
chmod +x "$MACOS/$APP_NAME"

if [ -d "$BIN_PATH/SpaceZero_SpaceZeroKit.bundle" ]; then
    cp -R "$BIN_PATH/SpaceZero_SpaceZeroKit.bundle" "$RESOURCES/"
else
    echo "error: SwiftPM resource bundle not found" >&2
    exit 1
fi

echo "▸ Generating AppIcon.icns from logo.png"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
# macOS icon grid: pad the supplied mark to ~80% of the canvas, preserving alpha.
swift "$ROOT/Scripts/pad-icon.swift" "$ROOT/logo.png" "$PADDED"
for size in 16 32 128 256 512; do
    sips -z $size $size "$PADDED" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z $double $double "$PADDED" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$RESOURCES/AppIcon.icns"

cat > "$CONTENTS/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>SpaceZero</string>
    <key>CFBundleExecutable</key>
    <string>SpaceZero</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.spacezero.command</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>SpaceZero</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.education</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>SpaceZero · Phase 0 · Local-first space intelligence</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
PLIST

echo "▸ Signing (ad hoc, sandboxed, hardened runtime)"
# SwiftPM copies provenance xattrs; codesign rejects them as detritus.
xattr -cr "$APP"
if [ ! -f "$ENTITLEMENTS" ]; then
    echo "error: entitlements file not found at $ENTITLEMENTS" >&2
    exit 1
fi
if ! codesign --force --deep --options runtime --entitlements "$ENTITLEMENTS" --sign - "$APP" >/dev/null 2>&1; then
    echo "error: ad-hoc signing failed" >&2
    exit 1
fi
if ! codesign -d --entitlements :- "$APP" 2>/dev/null | grep -q "com.apple.security.app-sandbox"; then
    echo "error: sandbox entitlement was not applied" >&2
    exit 1
fi
if ! codesign --verify --deep --strict "$APP"; then
    echo "error: staged bundle failed strict signature verification" >&2
    exit 1
fi

echo "▸ Packaging DMG"
rm -rf "$DIST/$APP_NAME.app" "$DIST/$APP_NAME.dmg" "$DIST/$APP_NAME.zip"
mkdir -p "$DIST" "$DMG_STAGE"
ditto --norsrc --noextattr "$APP" "$DMG_STAGE/$APP_NAME.app"
ln -s /Applications "$DMG_STAGE/Applications"
hdiutil create \
    -volname "$APP_NAME" \
    -srcfolder "$DMG_STAGE" \
    -fs HFS+ \
    -format UDZO \
    -ov \
    "$DIST/$APP_NAME.dmg" >/dev/null
hdiutil verify "$DIST/$APP_NAME.dmg" >/dev/null

echo "▸ Packaging ZIP"
ditto -c -k --keepParent --norsrc --noextattr "$APP" "$DIST/$APP_NAME.zip"

echo "▸ Verifying delivered artifacts"
mkdir -p "$MOUNT"
hdiutil attach -readonly -nobrowse -mountpoint "$MOUNT" "$DIST/$APP_NAME.dmg" >/dev/null
MOUNTED=1
if ! codesign --verify --deep --strict "$MOUNT/$APP_NAME.app"; then
    echo "error: bundle inside DMG failed strict signature verification" >&2
    exit 1
fi
hdiutil detach "$MOUNT" >/dev/null
MOUNTED=0

mkdir -p "$ZIP_STAGE"
ditto -x -k "$DIST/$APP_NAME.zip" "$ZIP_STAGE"
if ! codesign --verify --deep --strict "$ZIP_STAGE/$APP_NAME.app"; then
    echo "error: bundle inside ZIP failed strict signature verification" >&2
    exit 1
fi

echo "✓ $DIST/$APP_NAME.dmg"
echo "✓ $DIST/$APP_NAME.zip"
echo "  Both contain a strict-verified $APP_NAME.app."
echo "  Open the DMG and drag $APP_NAME to Applications."
