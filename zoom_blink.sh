#!/bin/bash

# Path to the AppleScript
SCRIPT_PATH="/Users/lukasz.korecki/pj/lukaszkorecki/zoomblink/get_zoom_status.applescript"

# Function to set blink1 color
set_blink_color() {
    blink1-tool --rgb $1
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
        set_blink_color "255,0,0"
        sleep 5
        continue
    fi

    # Parse the JSON output
    RUNNING=$(echo $JSON_OUTPUT | jq -r .running)
    IN_MEETING=$(echo $JSON_OUTPUT | jq -r .in_meeting)
    MIC_MUTED=$(echo $JSON_OUTPUT | jq -r .mic_muted)
    VIDEO_ON=$(echo $JSON_OUTPUT | jq -r .video_on)

    if [ "$RUNNING" = "false" ]; then
        # Not running, turn off the light
        turn_off_light
    elif [ "$IN_MEETING" = "false" ]; then
        # Running but not in a meeting, dim light
        set_blink_color "20,20,20"
    elif [ "$VIDEO_ON" = "true" ] && [ "$MIC_MUTED" = "false" ]; then
        # In meeting, video on, unmuted - bright green
        set_blink_color "128,255,128"
    elif [ "$VIDEO_ON" = "true" ]; then
        # In meeting, video on - green
        set_blink_color "0,255,0"
    else
        # In meeting, video off - bright yellow
        set_blink_color "255,255,0"
    fi

    sleep 2
done
