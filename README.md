# Zoom Blink

Controls a [blink(1)](https://blink1.thingm.com/) light based on your Zoom meeting status.

This is a self-contained Swift binary: it interrogates the Zoom app natively
via the macOS Accessibility API (no AppleScript, no `jq`) and drives the light
through `blink1-tool`.

## Requirements

- [mise](https://mise.jdx.dev/) — provides the Swift toolchain and the task runner
- `blink1-tool` — `brew install blink1`
- A blink(1) USB light

## Setup

```sh
mise install            # installs the pinned Swift toolchain
mise run install        # builds the binary and loads the launchd service
```

The first time the binary runs it needs **Accessibility** permission to read
Zoom's menu bar. Grant it to `~/.local/bin/zoom-blink` in
**System Settings → Privacy & Security → Accessibility**, then restart the
service so it picks up the permission:

```sh
mise run restart
```

## Tasks

Everything is driven by `mise run <task>`. Tasks are defined in
[`mise.toml`](./mise.toml); the few with multi-step bodies (`install`,
`uninstall`, `update`) delegate to scripts in [`scripts/`](./scripts). The tasks
are split into three concerns — building, deploying, and controlling the
service — so that, for example, restarting the service never triggers a
rebuild.

### Build / dev

| Task    | Description                                       |
| ------- | ------------------------------------------------- |
| `build` | Compile the release binary.                       |
| `clean` | Remove build artifacts.                           |
| `run`   | Build and run in the foreground (Ctrl-C to stop). |

### Deploy (writes the binary + launchd plist)

| Task        | Description                                                 |
| ----------- | ----------------------------------------------------------- |
| `install`   | Build, deploy the binary + plist, and load the service.     |
| `uninstall` | Unload the service and remove the deployed files.           |
| `update`    | Rebuild and push the new binary to the running service.     |

### Service control (`launchctl` only — never builds)

| Task      | Description                                            |
| --------- | ------------------------------------------------------ |
| `start`   | Load the service.                                      |
| `stop`    | Unload the service.                                    |
| `restart` | Restart the running service (re-reads Accessibility).  |
| `status`  | Show whether the service is loaded and running.        |
| `logs`    | Stream the service logs.                               |

Typical loop while hacking on the code:

```sh
mise run run        # iterate in the foreground
mise run update     # ship the change to the installed service
```

## Logs

The binary logs to the unified logging system and to stderr (captured by
launchd):

```sh
mise run logs                                      # live stream
tail -f ~/Library/Logs/zoom-blink*.log             # launchd-captured files
```

## How does it work?

The binary polls Zoom every couple of seconds and reads its state straight from
the app via the Accessibility API:

- is Zoom running? (via `NSWorkspace`)
- are we in a meeting? (the "Meeting" menu-bar item exists)
- is the mic muted? ("Mute audio" vs "Unmute audio")
- is the camera on? ("Start video" vs "Stop video")

It then sets the blink(1) colour accordingly:

| State                              | Colour        |
| ---------------------------------- | ------------- |
| Zoom not running                   | off           |
| Running, not in a meeting          | dim grey      |
| In meeting, video on, mic live     | bright green  |
| In meeting, video on, mic muted    | green         |
| In meeting, video off              | bright yellow |
| Error (e.g. no Accessibility perm) | red           |

## Roadmap

- Talk to the blink(1) C library directly instead of shelling out to
  `blink1-tool`.
