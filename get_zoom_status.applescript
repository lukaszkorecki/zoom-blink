on is_app_running(appName)
    tell application "System Events"
        return exists (processes where name is appName)
    end tell
end is_app_running

on get_zoom_status()
    set zoomAppName to "zoom.us"
    set isRunning to is_app_running(zoomAppName)
    set inMeeting to false
    set micMuted to false
    set videoOn to false

    if isRunning then
        tell application "System Events"
            tell application process zoomAppName
                -- Check for "in meeting" status by looking for the "Leave" button
                -- This is a reliable indicator of being in a meeting.
                if exists (button "Leave" of window 1) then
                    set inMeeting to true
                end if

                -- Check for microphone and video status via menu bar items
                -- This assumes the standard Zoom UI
                if exists (menu bar 1) then
                    -- Check for "Mute Audio" / "Unmute Audio"
                    if exists (menu item "Mute Audio" of menu 1 of menu bar item "Meeting" of menu bar 1) then
                        set micMuted to false
                    else if exists (menu item "Unmute Audio" of menu 1 of menu bar item "Meeting" of menu bar 1) then
                        set micMuted to true
                    end if

                    -- Check for "Start Video" / "Stop Video"
                    if exists (menu item "Start Video" of menu 1 of menu bar item "Meeting" of menu bar 1) then
                        set videoOn to false
                    else if exists (menu item "Stop Video" of menu 1 of menu bar item "Meeting" of menu bar 1) then
                        set videoOn to true
                    end if
                end if
            end tell
        end tell
    end if

    -- Construct the JSON output
    set json to "{ \"running\": " & isRunning & ", \"in_meeting\": " & inMeeting & ", \"mic_muted\": " & micMuted & ", \"video_on\": " & videoOn & " }"
    return json
end get_zoom_status

get_zoom_status()
