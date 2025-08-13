#!/bin/bash

# Set the installation directory
INSTALL_DIR="$HOME/.local/bin"
PLIST_DIR="$HOME/Library/LaunchAgents"
PLIST_FILE="com.user.zoomblink.plist"

# Unload the launchd service
launchctl unload "$PLIST_DIR/$PLIST_FILE"

# Remove the files
rm "$PLIST_DIR/$PLIST_FILE"
rm "$INSTALL_DIR/zoom_blink.sh"
rm "$INSTALL_DIR/get_zoom_status.scpt"

logger -t zoom-blink "zoom-blink service uninstalled successfully."
