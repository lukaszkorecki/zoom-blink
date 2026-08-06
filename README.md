# Zoom Blink

Controls a [blink(1)](https://blink1.thingm.com/) light based on your Zoom meeting status.

This is a self-contained Swift binary: it interrogates the Zoom app natively
via the macOS Accessibility API (no AppleScript, no `jq`) and drives the light
by compiling the blink1 C library directly into the binary — no shelling out to
`blink1-tool` and no Homebrew runtime dependency.

The blink1 C library (and its HIDAPI dependency) is vendored via the
[`third_party/blink1-tool`](https://github.com/todbot/blink1-tool) git submodule
and built from source, so the resulting binary links only against macOS system
frameworks (IOKit, CoreFoundation).

## Requirements

- [Homebrew](https://brew.sh/) — bootstraps [mise](https://mise.jdx.dev/) (see
  the [`Brewfile`](./Brewfile)); everything else is driven by mise
- A blink(1) USB light

## Setup

```sh
brew bundle             # installs mise (see Brewfile)
mise run setup          # fetches submodules + installs the pinned Swift toolchain
mise run signing-setup  # one-time: keeps Accessibility across rebuilds (see below)
mise run install        # builds the binary and loads the launchd service
```

`mise run setup` initialises the git submodules (the vendored C sources). Every
build depends on the `submodules` task, so a fresh checkout builds without any
manual `git submodule` step.

The first time the binary runs it needs **Accessibility** permission to read
Zoom's menu bar. Grant it to `~/.local/bin/zoom-blink` in
**System Settings → Privacy & Security → Accessibility**, then restart the
service so it picks up the permission:

```sh
mise run restart
```

### Why `signing-setup`

macOS records an Accessibility grant against a code requirement derived from
the binary's signature. A Swift binary is ad-hoc (linker-)signed by default,
and its requirement pins an exact hash of the executable:

```
$ codesign -d -r- ~/.local/bin/zoom-blink
# designated => cdhash H"039d8dff43e8475ef48c80063a1ef1efe5045bd8"
```

That hash changes every time the binary is relinked, so **each rebuild silently
revokes the permission** — the service keeps running but sits solid red until
you re-grant it by hand.

`mise run signing-setup` creates a self-signed code-signing certificate in your
login keychain (a one-time step; macOS will ask you to authorise it) and
`install`/`update` then sign with it. The requirement references the
certificate instead of the hash, so the grant survives rebuilds. Switching to
it invalidates the current grant one last time.

The task verifies itself: it signs a throwaway copy of the binary and fails if
the resulting requirement still pins a cdhash, so it can't leave you with an
identity that doesn't actually help. To undo it:

```sh
security delete-identity -t -c "zoom-blink self-signed"
```

Without it everything still works — `install` and `update` just warn you when a
deploy has invalidated the permission, and skip the copy entirely when the
binary hasn't changed.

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

`build` declares its sources to mise and is skipped outright when none of them
changed, so the binary is never needlessly relinked.

### Deploy (writes the binary + launchd plist)

| Task            | Description                                                     |
| --------------- | --------------------------------------------------------------- |
| `signing-setup` | One-time: create the identity that preserves Accessibility.     |
| `install`       | Build, deploy the binary + plist, and load the service.         |
| `uninstall`     | Unload the service and remove the deployed files.               |
| `update`        | Rebuild and push the new binary to the running service.         |

`install` and `update` copy the binary only when it actually differs, and after
starting the service they read its log back to confirm it really does have
Accessibility permission.

### Service control (`launchctl` only — never builds)

| Task      | Description                                            |
| --------- | ------------------------------------------------------ |
| `start`   | Load the service.                                      |
| `stop`    | Unload the service.                                    |
| `restart` | Restart the running service (re-reads Accessibility).  |
| `status`  | Show whether the service is loaded and running.        |
| `logs`    | Stream the service logs.                               |

The agent is `KeepAlive`, so launchd restarts it if it ever dies unexpectedly.
`stop` and `uninstall` use `launchctl bootout`, which removes the service
outright, so they still stop it for good.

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

Polling produces an identical status line every couple of seconds, so repeated
messages are logged only when they change, plus a heartbeat every 15 minutes.
launchd owns the stderr file and holds it open for the life of the process, so
it can't be rotated by renaming — instead the binary truncates it in place once
it passes 4 MB.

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

Colours are written with `blink1_fadeToRGB` (300 ms fade, matching
`blink1-tool`'s default). The device handle is opened once and reused across
polls; if a write fails (e.g. the light is unplugged) the handle is dropped and
the next poll re-opens it.
