#!/bin/zsh
# Installs hyperxd as ~/Applications/HyperXMac.app plus a LaunchAgent
# (starts at login, restarts if it dies). It enables the FN layer and the Alt⇄Win swap.
#   ./scripts/install.sh            build + install + start
#   ./scripts/install.sh uninstall  stop + remove (also clears the key mapping)
set -euo pipefail

LABEL="local.hyperxmac.hyperxd"
APP="$HOME/Applications/HyperXMac.app"
BIN="$APP/Contents/MacOS/hyperxd"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG="$HOME/Library/Logs/hyperxd.log"
DOMAIN="gui/$(id -u)"
ROOT="${0:A:h:h}"

if [[ "${1:-}" == "uninstall" ]]; then
  launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
  rm -f "$PLIST"
  rm -rf "$APP"
  hidutil property --matching '{"VendorID":0x0951,"ProductID":0x16D2}' --set '{"UserKeyMapping":[]}' >/dev/null
  echo "hyperxd uninstalled and key mapping cleared."
  exit 0
fi

echo "Building…"
(cd "$ROOT" && swift build -c release --product hyperxd 2>&1 | tail -1)

launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
mkdir -p "$APP/Contents/MacOS" "$HOME/Library/LaunchAgents"
cp "$ROOT/.build/release/hyperxd" "$BIN"

cat > "$APP/Contents/Info.plist" <<PLISTEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>$LABEL</string>
  <key>CFBundleName</key><string>HyperXMac</string>
  <key>CFBundleExecutable</key><string>hyperxd</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
PLISTEOF
codesign --force --sign - --identifier "$LABEL" "$APP" >/dev/null 2>&1

cat > "$PLIST" <<PLISTEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key><array><string>$BIN</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ProcessType</key><string>Interactive</string>
  <key>StandardErrorPath</key><string>$LOG</string>
</dict>
</plist>
PLISTEOF

launchctl bootstrap "$DOMAIN" "$PLIST"
echo "HyperXMac installed at: $APP"
echo "Log: $LOG"
