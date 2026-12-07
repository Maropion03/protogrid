#!/bin/bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST_DIR="$REPO_ROOT/dist"
APP_NAME="PROTOGRID"
APP_BUNDLE="$DIST_DIR/${APP_NAME}.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RES_DIR="$CONTENTS/Resources"
HUB_DEST="$RES_DIR/hub"
ICONSET_DIR="$REPO_ROOT/macos/AppIcon.iconset"
ICON_SVG="$REPO_ROOT/macos/protogrid-icon.svg"
MASTER_PNG="$REPO_ROOT/macos/protogrid-icon-1024.png"

echo "[1/5] Preparing standalone bundle at: $APP_BUNDLE"
rm -rf "$APP_BUNDLE" "$ICONSET_DIR"
mkdir -p "$MACOS_DIR" "$RES_DIR" "$HUB_DEST/public" "$ICONSET_DIR"

echo "[2/5] Rasterizing protogrid-icon.svg -> 1024px master & macOS .icns"
CHROME_BIN=""
for c in \
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
  "/Applications/Chromium.app/Contents/MacOS/Chromium" \
  "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge"; do
  if [ -x "$c" ]; then CHROME_BIN="$c"; break; fi
done

if [ -n "$CHROME_BIN" ]; then
  "$CHROME_BIN" \
    --headless=new --disable-gpu \
    --window-size=512,512 --force-device-scale-factor=2 \
    --default-background-color=00000000 \
    --screenshot="$MASTER_PNG" \
    "file://${ICON_SVG// /%20}" 2>/dev/null
elif command -v rsvg-convert >/dev/null 2>&1; then
  rsvg-convert -w 1024 -h 1024 "$ICON_SVG" -o "$MASTER_PNG"
else
  echo "Error: Google Chrome or rsvg-convert is required to rasterize SVG icon." >&2
  exit 1
fi

for s in 16 32 64 128 256 512; do
  s2=$((s * 2))
  sips -z "$s" "$s" "$MASTER_PNG" --out "$ICONSET_DIR/icon_${s}x${s}.png" >/dev/null
  sips -z "$s2" "$s2" "$MASTER_PNG" --out "$ICONSET_DIR/icon_${s}x${s}@2x.png" >/dev/null
done

iconutil -c icns "$ICONSET_DIR" -o "$RES_DIR/AppIcon.icns"
rm -rf "$ICONSET_DIR" "$MASTER_PNG"

echo "[3/5] Embedding zero-dependency Node server & frontend"
cp "$REPO_ROOT/server.mjs" "$HUB_DEST/server.mjs"
cp "$REPO_ROOT/public/index.html" "$HUB_DEST/public/index.html"

echo "[4/5] Writing Info.plist"
cat > "$CONTENTS/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>zh_CN</string>
  <key>CFBundleExecutable</key>
  <string>PROTOGRID</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>io.protogrid.local</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>${APP_NAME}</string>
  <key>CFBundleDisplayName</key>
  <string>${APP_NAME}</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.2.0</string>
  <key>CFBundleVersion</key>
  <string>3</string>
  <key>LSMinimumSystemVersion</key>
  <string>12.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSAppTransportSecurity</key>
  <dict>
    <key>NSAllowsLocalNetworking</key>
    <true/>
  </dict>
</dict>
</plist>
EOF

echo "[5/5] Compiling Swift native AppKit + WKWebView binary"
swiftc -O -framework Cocoa -framework WebKit \
  "$REPO_ROOT/macos/main.swift" \
  -o "$MACOS_DIR/PROTOGRID"

chmod +x "$MACOS_DIR/PROTOGRID" "$HUB_DEST/server.mjs"
codesign --force --deep --sign - "$APP_BUNDLE" 2>/dev/null || true

ARCH="$(uname -m)"
PKG_DIR="$DIST_DIR/PROTOGRID-macOS-${ARCH}"
rm -rf "$PKG_DIR" "$DIST_DIR/PROTOGRID-macOS-${ARCH}.zip"
mkdir -p "$PKG_DIR"
ditto "$APP_BUNDLE" "$PKG_DIR/PROTOGRID.app"
cat > "$PKG_DIR/INSTALL.txt" <<'TXT'
PROTOGRID — Local HTML Prototype Workbench (macOS)
==================================================

1. Drag PROTOGRID.app into /Applications (or place it inside any project folder containing .html files).
2. Double-click PROTOGRID.app (requires Node.js 18+ installed locally).

First launch Gatekeeper tip (ad-hoc signed):
- Right-click PROTOGRID.app -> Open, or run:
  xattr -cr /Applications/PROTOGRID.app

Workspace rules:
- In /Applications: hosts ~/Documents/PROTOGRID by default and accepts drag-and-drop .html files anywhere in the window.
- Inside a project folder: automatically scans all .html prototypes in that folder.
TXT

ditto -c -k --sequesterRsrc --keepParent "$PKG_DIR" "$DIST_DIR/PROTOGRID-macOS-${ARCH}.zip"

echo "BUILD_OK: $APP_BUNDLE"
echo "ZIP_OK:   $DIST_DIR/PROTOGRID-macOS-${ARCH}.zip"
ls -lh "$MACOS_DIR/PROTOGRID" "$RES_DIR/AppIcon.icns" "$DIST_DIR/PROTOGRID-macOS-${ARCH}.zip"
