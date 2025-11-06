# Zoom Blink

This project provides a script to control a [blink1](https://blink1.thingm.com/) light based on the Zoom meeting status.

## Setup

The `manage.sh` script is used to manage the installation.

### Commands

- `./manage.sh install`: Installs the service.
- `./manage.sh uninstall`: Uninstalls the service.
- `./manage.sh update`: Updates the scripts and restarts the service.
- `./manage.sh restart`: Restarts the service.
- `./manage.sh check`: Checks the status of the service.


To see the logs run `tail -f ~/Library/Logs/zoom-blink*.log`.

## How does it work?

The main Bash script invokes a pre-compiled Apple Script which checks the Zoom.app state:

- is it on
- are we in a meeting?
- is the mic muted?
- is the camera on?


and then sets the blink1 light color accordingly.
