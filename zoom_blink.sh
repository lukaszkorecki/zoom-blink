#!/bin/bash

# Path to the AppleScript
SCRIPT_PATH="/Users/lukasz.korecki/pj/lukaszkorecki/zoomblink/get_zoom_status.applescript"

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
        blink1-tool --off
    else
        blink1-tool --rgb $1
    fi
}

# Function to turn off the light on exit
turn_off_light() {
    blink1-tool --off
}

trap turn_off_light EXIT

while true; do
    # Execute the AppleScript and get the JSON output
    JSON_OUTPUT=$(osascript "$SCRIPT_PATH")

    # Check if osascript was successful
    if [ $? -ne 0 ]; then
        # Set blink1 to red for error
        set_blink_color $STATE_ERROR
        sleep 5
        continue
    fi

    # Parse the JSON output
    RUNNING=$(echo $JSON_OUTPUT | jq -r .running)
    IN_MEETING=$(echo $JSON_OUTPUT | jq -r .in_meeting)
    MIC_MUTED=$(echo $JSON_OUTPUT | jq -r .mic_muted)
    VIDEO_ON=$(echo $JSON_OUTPUT | jq -r .video_on)

    if [ "$RUNNING" = "false" ]; then
        set_blink_color $STATE_NOT_RUNNING
    elif [ "$IN_MEETING" = "false" ]; then
        set_blink_color $STATE_NO_MEETING
    elif [ "$VIDEO_ON" = "true" ] && [ "$MIC_MUTED" = "false" ]; then
        set_blink_color $STATE_MEETING_UNMUTED_VIDEO_ON
    elif [ "$VIDEO_ON" = "true" ]; then
        set_blink_color $STATE_MEETING_VIDEO_ON
    else
        set_blink_color $STATE_MEETING_VIDEO_OFF
    fi

    sleep 2
done
