#!/usr/bin/env bash
# Unload the service and remove the deployed files.
set -uo pipefail

label=com.user.zoomblink
plist="$HOME/Library/LaunchAgents/$label.plist"

launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
rm -f "$HOME/.local/bin/zoom-blink" "$plist"

echo "Uninstalled."
