#!/bin/bash

# Set the installation directory
INSTALL_DIR="$HOME/.local/bin"
PLIST_DIR="$HOME/Library/LaunchAgents"
PLIST_TEMPLATE="com.user.zoomblink.plist.template"
PLIST_FILE="com.user.zoomblink.plist"
SCRIPT_NAME="zoom_blink.sh"
SCRIPT_PATH="$INSTALL_DIR/$SCRIPT_NAME"
STATUS_SCRIPT_NAME="get_zoom_status.scpt"
STATUS_SCRIPT_PATH="$INSTALL_DIR/$STATUS_SCRIPT_NAME"

# Function to check for required commands
check_dependencies() {
  logger -s -t zoom-blink "Checking for dependencies..."
  if ! command -v jq &>/dev/null; then
    logger -s -t zoom-blink "Error: jq is not installed. Please install it and try again."
    exit 1
  fi
  if ! command -v blink1-tool &>/dev/null; then
    logger -s -t zoom-blink "Error: blink1-tool is not installed. Please install it and try again."
    exit 1
  fi
  logger -s -t zoom-blink "All dependencies are satisfied."
}

# Function to install the service
install() {
  check_dependencies
  logger -s -t zoom-blink "Installing zoom-blink service..."
  # Create the installation directory if it doesn't exist
  mkdir -p "$INSTALL_DIR"

  # Copy the scripts to the installation directory
  cp "$SCRIPT_NAME" "$SCRIPT_PATH"
  cp "$STATUS_SCRIPT_NAME" "$STATUS_SCRIPT_PATH"

  # Create the plist file from the template
  cat "$PLIST_TEMPLATE" | sed "s|##INSTALL_PATH##|$INSTALL_DIR|g" | sed "s|##HOME##|$HOME|g" >"$PLIST_DIR/$PLIST_FILE"

  # Load the launchd service
  launchctl load "$PLIST_DIR/$PLIST_FILE"

  logger -s -t zoom-blink "zoom-blink service installed successfully."
}

# Function to uninstall the service
uninstall() {
  logger -s -t zoom-blink "Uninstalling zoom-blink service..."
  # Unload the launchd service
  launchctl unload "$PLIST_DIR/$PLIST_FILE"

  # Remove the files
  rm -f "$PLIST_DIR/$PLIST_FILE"
  rm -f "$SCRIPT_PATH"
  rm -f "$STATUS_SCRIPT_PATH"

  logger -s -t zoom-blink "zoom-blink service uninstalled successfully."
}

# Function to update the scripts
update() {
  logger -s -t zoom-blink "Updating scripts and restarting service..."
  restart
}

# Function to restart the service
restart() {
  logger -s -t zoom-blink "Restarting zoom-blink service..."
  uninstall
  install
  logger -s -t zoom-blink "zoom-blink service restarted successfully."
}

# Function to check the status of the service
check() {
  logger -s -t zoom-blink "Checking zoom-blink service status..."
  if [ -f "$PLIST_DIR/$PLIST_FILE" ]; then
    logger -s -t zoom-blink "Service plist file found: $PLIST_DIR/$PLIST_FILE"
    if launchctl list | grep -q com.user.zoomblink; then
      logger -s -t zoom-blink "Service is loaded."
    else
      logger -s -t zoom-blink "Service is not loaded."
    fi
  else
    logger -s -t zoom-blink "Service is not installed."
  fi
}

# Function to view logs
view-logs() {
  logger -s -t zoom-blink "Tailing zoom-blink service logs (press Ctrl+C to exit)..."
  echo "=== Following zoom-blink logs in real-time ==="
  log stream --predicate 'process == "logger" AND eventMessage CONTAINS "zoom-blink"' --level debug
}

# Main script logic
case "$1" in
  install)
    install
    ;;
  uninstall)
    uninstall
    ;;
  update)
    update
    ;;
  restart)
    restart
    ;;
  check)
    check
    ;;
  view-logs)
    view-logs
    ;;
  *)
    echo "Usage: $0 {install|uninstall|update|restart|check|view-logs}"
    exit 1
    ;;
esac

exit 0
