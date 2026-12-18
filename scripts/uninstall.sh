#!/bin/sh
# Stops PrtopBar and removes it, its login agent and its saved state.
set -eu
label=io.github.tomycesaille.PrtopBar
launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
pkill -x PrtopBar 2>/dev/null || true
rm -f "$HOME/Library/LaunchAgents/$label.plist"
rm -rf "$HOME/Applications/PrtopBar.app" "$HOME/Library/Application Support/PrtopBar"
defaults delete "$label" 2>/dev/null || true
echo "removed PrtopBar"
