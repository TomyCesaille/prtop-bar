#!/bin/sh
# Installs PrtopBar in ~/Applications and starts it at every login, restarted
# by launchd if it ever crashes. Quitting it from its menu keeps it quit until
# the next login.
set -eu
cd "$(dirname "$0")/.."

label=io.github.tomycesaille.PrtopBar
target="$HOME/Applications/PrtopBar.app"
agent="$HOME/Library/LaunchAgents/$label.plist"

scripts/build-app.sh
launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
pkill -x PrtopBar 2>/dev/null || true
mkdir -p "$HOME/Applications" "$HOME/Library/LaunchAgents"
rm -rf "$target"
cp -R dist/PrtopBar.app "$target"

cat > "$agent" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>$label</string>
    <key>ProgramArguments</key>
    <array>
        <string>$target/Contents/MacOS/PrtopBar</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <dict>
        <key>SuccessfulExit</key>
        <false/>
    </dict>
    <key>ProcessType</key>
    <string>Interactive</string>
    <key>LimitLoadToSessionType</key>
    <string>Aqua</string>
</dict>
</plist>
PLIST

launchctl bootstrap "gui/$(id -u)" "$agent"
echo "installed $target, started at login by $agent"
