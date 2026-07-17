#!/usr/bin/env bash
# Push the freshly built binary to the running service.
# Run from the repo root (mise sets dir = config_root).
set -euo pipefail

label=com.user.zoomblink
cp .build/release/zoom-blink "$HOME/.local/bin/zoom-blink"
launchctl kickstart -k "gui/$(id -u)/$label"

echo "Updated the running service to the new build."
