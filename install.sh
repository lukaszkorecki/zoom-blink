#!/bin/bash

# Set the installation directory
INSTALL_DIR="$HOME/.local/bin"
PLIST_DIR="$HOME/Library/LaunchAgents"
PLIST_FILE="com.user.zoomblink.plist"

# Create the installation directory if it doesn't exist
mkdir -p "$INSTALL_DIR"

# Copy the scripts to the installation directory
cp zoom_blink.sh "$INSTALL_DIR/"
cp get_zoom_status.scpt "$INSTALL_DIR/"

# Replace the placeholder in the plist file with the actual installation path
sed -i '' "s|##INSTALL_PATH##|$INSTALL_DIR|g" "$PLIST_FILE"

# Copy the plist file to the LaunchAgents directory
cp "$PLIST_FILE" "$PLIST_DIR/"

# Load the launchd service
launchctl load "$PLIST_DIR/$PLIST_FILE"

logger "zoom-blink service installed successfully."
