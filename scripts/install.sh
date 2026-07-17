#!/usr/bin/env bash
# Deploy the release binary + launchd plist, then load the service.
# Run from the repo root (mise sets dir = config_root).
set -euo pipefail

label=com.user.zoomblink
bin_dir="$HOME/.local/bin"
plist="$HOME/Library/LaunchAgents/$label.plist"

mkdir -p "$bin_dir" "$(dirname "$plist")"
cp .build/release/zoom-blink "$bin_dir/zoom-blink"
sed -e "s|##INSTALL_PATH##|$bin_dir|g" -e "s|##HOME##|$HOME|g" \
  com.user.zoomblink.plist.template >"$plist"

launchctl bootstrap "gui/$(id -u)" "$plist" 2>/dev/null \
  || launchctl kickstart -k "gui/$(id -u)/$label"

echo "Installed $bin_dir/zoom-blink and loaded the service."
echo "Grant Accessibility to $bin_dir/zoom-blink in"
echo "System Settings > Privacy & Security > Accessibility, then: mise run restart"
