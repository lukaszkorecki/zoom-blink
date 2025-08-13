#!/bin/bash

# Set the installation directory
INSTALL_DIR="$HOME/.local/bin"
PLIST_DIR="$HOME/Library/LaunchAgents"
PLIST_TEMPLATE="com.user.zoomblink.plist.template"
PLIST_FILE="com.user.zoomblink.plist"

# Create the installation directory if it doesn't exist
mkdir -p "$INSTALL_DIR"

# Copy the scripts to the installation directory
cp zoom_blink.sh "$INSTALL_DIR/"
cp get_zoom_status.scpt "$INSTALL_DIR/"

# Create the plist file from the template
cat "$PLIST_TEMPLATE" | sed "s|##INSTALL_PATH##|$INSTALL_DIR|g" > "$PLIST_DIR/$PLIST_FILE"

# Load the launchd service
launchctl load "$PLIST_DIR/$PLIST_FILE"

logger -t zoom-blink "zoom-blink service installed successfully."