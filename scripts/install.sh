#!/usr/bin/env bash
# Deploy the release binary + launchd plist, then load the service.
# Run from the repo root (mise sets dir = config_root).
set -euo pipefail

source scripts/lib.sh

mkdir -p "$bin_dir" "$(dirname "$plist")"
deploy_binary
write_plist

launchctl bootstrap "gui/$(id -u)" "$plist" 2>/dev/null ||
  launchctl kickstart -k "gui/$(id -u)/$label"

report_accessibility_risk
report_accessibility_state
