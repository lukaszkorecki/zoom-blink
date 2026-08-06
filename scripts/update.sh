#!/usr/bin/env bash
# Push the freshly built binary to the running service.
# Run from the repo root (mise sets dir = config_root).
set -euo pipefail

source scripts/lib.sh

deploy_binary

if ((binary_changed == 0)); then
  echo "Nothing to push; leaving the running service alone."
  exit 0
fi

launchctl kickstart -k "gui/$(id -u)/$label"
echo "Restarted the service on the new build."

report_accessibility_risk
report_accessibility_state
