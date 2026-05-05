#!/bin/bash

# Path to the AppleScript
SCRIPT_PATH="$(dirname "$0")/get_zoom_status.scpt"

# Color Definitions
DIM_GREY="20,20,20"
BRIGHT_YELLOW="255,255,0"
GREEN="0,255,0"
BRIGHT_GREEN="128,255,128"
RED="255,0,0"

# State Definitions
STATE_NOT_RUNNING="off"
STATE_NO_MEETING=$DIM_GREY
STATE_MEETING_VIDEO_OFF=$BRIGHT_YELLOW
STATE_MEETING_VIDEO_ON=$GREEN
STATE_MEETING_UNMUTED_VIDEO_ON=$BRIGHT_GREEN
STATE_ERROR=$RED

# Function to set blink1 color
set_blink_color() {
  if [ "$1" = "off" ]; then
    /opt/homebrew/bin/blink1-tool --off
  else
    /opt/homebrew/bin/blink1-tool --rgb "$1"
  fi
}

# Function to turn off the light on exit
turn_off_light() {
  /opt/homebrew/bin/blink1-tool --off
}

trap turn_off_light EXIT

while true; do
  # Execute the AppleScript and get the JSON output
  if ! JSON_OUTPUT=$(osascript "$SCRIPT_PATH" 2>&1); then
    # Set blink1 to red for error
    logger -s -t zoom-blink "ERROR: AppleScript failed with output: $JSON_OUTPUT"
    set_blink_color "$STATE_ERROR"
    sleep 5
    continue
  fi

  # Parse the JSON output
  if ! RUNNING=$(echo "$JSON_OUTPUT" | /opt/homebrew/bin/jq -r .running 2>&1); then
    logger -s -t zoom-blink "ERROR: Failed to parse JSON. Raw output: $JSON_OUTPUT"
    set_blink_color "$STATE_ERROR"
    sleep 5
    continue
  fi
  IN_MEETING=$(echo "$JSON_OUTPUT" | /opt/homebrew/bin/jq -r .in_meeting)
  MIC_MUTED=$(echo "$JSON_OUTPUT" | /opt/homebrew/bin/jq -r .mic_muted)
  VIDEO_ON=$(echo "$JSON_OUTPUT" | /opt/homebrew/bin/jq -r .video_on)

  logger -s -t zoom-blink "Status: running=$RUNNING, in_meeting=$IN_MEETING, video=$VIDEO_ON, mic_muted=$MIC_MUTED"

  if [ "$RUNNING" = "false" ]; then
    set_blink_color "$STATE_NOT_RUNNING"
    logger -s -t zoom-blink "Zoom is not running."
  elif [ "$IN_MEETING" = "false" ]; then
    set_blink_color "$STATE_NO_MEETING"
    logger -s -t zoom-blink "Zoom is running, but not in a meeting."
  elif [ "$VIDEO_ON" = "true" ] && [ "$MIC_MUTED" = "false" ]; then
    set_blink_color "$STATE_MEETING_UNMUTED_VIDEO_ON"
    logger -s -t zoom-blink "In meeting, video on, unmuted."
  elif [ "$VIDEO_ON" = "true" ]; then
    set_blink_color "$STATE_MEETING_VIDEO_ON"
    logger -s -t zoom-blink "In meeting, video on."
  else
    set_blink_color "$STATE_MEETING_VIDEO_OFF"
    logger -s -t zoom-blink "In meeting, video off."
  fi

  sleep 2
done
