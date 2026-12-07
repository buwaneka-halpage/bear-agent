#!/bin/zsh
# Builds BearAgent.app (release), bundles the bear-notes skill, signs ad-hoc and installs to ~/Applications.
set -euo pipefail
ROOT="${0:A:h:h}"
PKG="$ROOT/BearAgent"
OUT="$ROOT/build"
APP="$OUT/Bear Agent.app"
DEST="$HOME/Applications/Bear Agent.app"

cd "$PKG"
swift build -c release
BIN="$(swift build -c release --show-bin-path)/BearAgent"

rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/skills"
cp "$BIN" "$APP/Contents/MacOS/BearAgent"
cp -R "$ROOT/skills/bear-notes" "$APP/Contents/Resources/skills/"

# Icon
ICONSET="$OUT/AppIcon.iconset"; rm -rf "$ICONSET"; mkdir -p "$ICONSET"
swift "$PKG/Support/make-icon.swift" "$OUT/icon_1024.png"
for s in 16 32 128 256 512; do
  sips -z $s $s "$OUT/icon_1024.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) "$OUT/icon_1024.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Bear Agent</string>
  <key>CFBundleDisplayName</key><string>Bear Agent</string>
  <key>CFBundleIdentifier</key><string>local.bearagent.panel</string>
  <key>CFBundleExecutable</key><string>BearAgent</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>LSMinimumSystemVersion</key><string>26.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>Bear Agent opens notes in Bear.</string>
  <key>CFBundleURLTypes</key><array><dict>
    <key>CFBundleURLName</key><string>local.bearagent.panel</string>
    <key>CFBundleURLSchemes</key><array><string>bearagent</string></array>
  </dict></array>
</dict></plist>
PLIST

codesign --force --deep --sign - "$APP"
mkdir -p "$HOME/Applications"
pkill -x BearAgent 2>/dev/null && sleep 0.5 || true
rm -rf "$DEST"; cp -R "$APP" "$DEST"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DEST"
echo "✓ Installed $DEST"
[[ "${1:-}" == "--open" ]] && open "$DEST"
exit 0
