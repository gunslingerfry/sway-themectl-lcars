# Development

Trying a change without touching your desktop, the tests, and what is not built yet.

## Try a change

`tools/stage` starts a second, invisible sway session, so you can apply a theme and look at it without touching the desktop you are sitting at.
It runs in its own user, mount, and process namespaces with its own home directory and its own session bus.
Nothing in it can reach your processes, and the system bus is hidden from it, so nothing in it can suspend, reboot, or power off the machine.
The header of `tools/stage` is the full reference.

The session works on a copy of the set, made when it starts, without the `generated/` directories, and on a copy of the overlay you give it. So nothing it builds, switches, or saves reaches the set, the directory the set sits in, your overlay, or the `active` link of your desktop, wherever the set is installed. Start a new session to try an edit.

It needs `sway` (swayfx for these themes), [`sway-themectl`](https://gitlab.com/slop-machine/sway-themectl/sway-themectl), `qs`, `grim`, `dbus-run-session`, `tar`, and `unshare` and `nsenter` from util-linux with unprivileged user namespaces. It must be able to find `sway-themectl` on `PATH`.

```sh
tools/stage try lcars --outputs 2 --shot /tmp/lcars.png    # up, apply, wait, screenshot, report, down
tools/stage try lcars-borg --overlay ~/.config/sway-themectl --offline
tools/stage try lcars --outputs 1 --bus org.freedesktop.UPower    # on a laptop: the battery block, with its real battery
```

Or step by step:

```sh
tools/stage up --outputs 2
tools/stage run sway-themectl check lcars
tools/stage run sway-themectl apply lcars
tools/stage run qs ipc -c lcars call slots get
tools/stage shot /tmp/x.png -s 0.25                        # grim options pass through
tools/stage report                                         # Quickshell warnings and errors
tools/stage down
```

- `--overlay DIR` gives the session a copy of that directory as its `~/.config/sway-themectl`. Without it the session has no overlay.
- `--offline` gives the session no network, so the weather block cannot fetch.
- `--bus NAME` lets one service of the system bus back in, so a block that reads hardware shows what the machine really has. Give it once for each service: `--bus org.freedesktop.UPower` for the battery block, with `--bus org.freedesktop.UPower.PowerProfiles` for its card's power profile, and `--bus org.bluez` for Bluetooth. Everything in the session can then call those services and no others; the two that suspend and power off the machine are refused. It needs `xdg-dbus-proxy`.
- The session has no backlight. To try the backlight block, make a directory laid out as `/sys/class/backlight` is, such as `~/fake/panel` holding `max_brightness` and `brightness`, and start the frame again inside the session with `LCARS_BACKLIGHT_ROOT` naming it: `tools/stage run sh -c 'LCARS_BACKLIGHT_ROOT=$HOME/fake setsid bash ~/.config/themes/active/bin/lcars-restart.sh >/dev/null 2>&1 </dev/null &'`. The helper then reads that directory, and writes a change to its `brightness` file. It is a test aid only.
- The session has no phone. To try the phone block, write the stand-ins of `tests/test_lcars_phone.py` (`STAND_INS`) into a directory, give them a `phones.json` as that file describes, and apply the theme inside the session with that directory first on `PATH` and `FAKE` naming the one that holds `phones.json`: `tools/stage run sh -c 'PATH=/tmp/fake-bin:$PATH FAKE=/tmp/fake sway-themectl apply lcars'`. A control then only adds a line to `FAKE/actions`; for FILES, put a stand-in `xdg-open` there too. Run them with `--offline` too, so that nothing in the session can reach a real phone.
- The session has no GitLab, and the frame in it would run whatever `glab` it finds. To try the pipelines block, put a stand-in that prints canned answers in the overlay you give it, and name it in the overlay's `tokens.json`: `{ "pipelines": { "program": "~/.config/sway-themectl/fake/glab" } }`.
- To try the passphrase card, feed `bin/lcars-pinentry` a request by hand inside the session, such as `{ printf 'SETDESC Try me\nGETPIN\n'; sleep 60; } | ~/.config/themes/active/bin/lcars-pinentry` (the `sleep` keeps its input open: at its end it takes the agent to have gone, and ends the card), and type into the card with `wtype`. The session's seat has no keyboard of its own, and each `wtype` adds one and takes it away again, which takes the card's keyboard focus with it; start `setsid wtype -s 1800000 &` in the session first to hold one. The environment variable `LCARS_PINENTRY_CARD` names a program that `bin/lcars-pinentry` starts in place of its card, which gets the socket's path in `LCARS_PINENTRY_SOCKET`. It is a test aid only.
- `--outputs 1` to `4` and `--size WxH` choose the screens, side by side from left to right; with 3 or 4 the screens between the outer two show their frame. The default is one 3440x1440 output.
- The session runs no PipeWire, so Quickshell logs one PipeWire error. Start `pipewire` inside it with `tools/stage run pipewire &` to silence it.
- Every `up` makes a new home under `~/.cache/lcars-stage/homes`, with its copy of the set, a few megabytes. Old ones stay until you remove them.
- `try` ends its session however it goes. After `up`, always run `tools/stage down` when you finish.

The frame is QML in `lcars/quickshell/lcars`. `lcars/quickshell/lcars/DEVELOPING.md` describes a staging copy for working on it, and `bin/sync-common.sh` keeps the files that the Quickshell configs share, in `lcars/quickshell/lcars-common`, linked into each. Edit only the canonical copies there.

The login screen cannot use links: SDDM runs as its own user, who cannot read your home directory. So `lcars/sddm/lcars/Common` holds copies of the lock screen's `lcars/quickshell/lcars-lock/Common`, and its `Format.js` is a shorter file of its own. Change a file in one and copy it to the other; a test fails while they differ. The same holds for `hairline`, which has its own of both.

The compiled shaders, `lcars/quickshell/lcars/shaders/*.frag.qsb`, are in git beside their sources, with each source's checksum in `compiled.sha256`. After you change a shader, run `bash lcars/bin/build-shaders.sh` and commit all three; a test fails while the record and a source disagree.

### Tests

From the top of the repository:

```sh
python3 -I -m unittest discover -s tests
```

`test_lcars_themes.py` runs the themes page's helper against stand-ins for `sway-themectl` and `notify-send`, in a made-up home directory.
`test_lcars_run.py` runs the run page's helper with made-up commands, in a made-up home and runtime directory, with stand-ins for `notify-send` and the terminal, and its rows (`Run.js`) with `node`.
`test_lcars_clip_store.py` runs the clipboard history filter against a stand-in for `cliphist`.
`test_render_ship.py` runs the ship drawings.
`test_make_emoji_list.py` checks the tool that makes the emoji list, and the list the set ships.
`test_shared_copies.py` checks that the login screen's copies of the lock screen's files match them.
`test_rows.py` runs the notation of `modules.json`, the arithmetic of rows, the key that keeps a row's blocks through a change of its list, the fit, room, level, and one line of a strip, the move of a block between layouts, and how the layouts are saved and printed (`Frame/Rows.js`), and the catalog of blocks (`Frame/Blocks.js`), with `node`, and is skipped without it. It also checks that the QML calls those rules.
`test_awake.py`, `test_countdown.py`, and `test_privacy.py` run the rules of the awake, timer, and privacy blocks the same way.
`test_gpu_load.py` runs the rules of the GPU and load meters the same way: which card is read, when it sleeps, the mean of its samples, the temperature rules, and the load's scale and uptime (`Sidebar/GpuLoad.js`).
`test_windows.py` runs those of the windows block the same way, and `test_desktop.py` where a moved card may lie across several screens (`Popups/Desktop.js`).
`test_agent_window.py` runs, the same way, which session the agents target's `focus` names and the command that goes to its window (`Modules/AgentWindow.js`).
`test_agent_dirs.py` runs, the same way, what the agents block calls a configuration directory (`Modules/AgentDirs.js`).
`test_agent_subs.py` runs, the same way, what the agents card says of a session's subagents (`Popups/AgentSubs.js`).
`test_lcars_units.py` runs the units block's helper against a stand-in for `systemctl`.
`test_lcars_updates.py` runs the updates block's helper against stand-ins for `checkupdates`, `paru`, `yay`, and `arch-audit`, and its rules (`Modules/Updates.js`) with `node`.
`test_build_shaders.py` runs the shader build with a stand-in for qsb, and checks that the set's record of its compiled shaders matches their sources.
`test_lcars_agents.py` runs the agents block's helper against a stand-in for `claude`, and its search for a session's window on made-up sway trees and a made-up `/proc`.
`test_lcars_agent_hook.py` feeds the agents hook the events Claude Code sends, and made-up subagent meta files, good and bad, with stand-ins for `swaymsg`, `notify-send`, and the bus tools, so that no test sends a real notification.
`test_lcars_power.py` runs the battery card's helper against a made-up `/sys/class/power_supply`.
`test_lcars_backlight.py` runs the backlight block's helper against a made-up `/sys/class/backlight` and stand-ins for `busctl` and `brightnessctl`, and its rules (`Backlight.js`) with `node`.
`test_lcars_phone.py` runs the phone block's helper against stand-ins for `kdeconnect-cli` and `busctl` that answer for made-up phones, with made-up notifications and tracks, and its rules (`Phone.js`) with `node`.
`test_lcars_pipelines.py` runs the pipelines block's helper against a stand-in for `glab`, its rules (`Modules/Pipelines.js`) with `node`, and its notification with stand-ins for `notify-send` and `xdg-open`.
`test_stage_options.py` checks what `tools/stage` refuses before it starts anything.
`test_lcars_lock.py` runs the lock script with stand-ins for Quickshell and swaylock, and locks nothing.
`test_lcars_pinentry.py` speaks the pinentry protocol to `bin/lcars-pinentry` as gpg-agent does, with a stand-in for its card and stand-ins for the stock pinentry programs, checks that the made-up passphrase reaches no file, command line, or environment, that a process other than the card is shut out of its socket, that the socket and its directory are private, and that a runtime directory others can reach sends the request to the stock pinentry, and runs the card's rules (`Pinentry/Answer.js`) with `node`; it runs no gpg program and no real pinentry.
`test_build_themes.py` builds every theme with `sway-themectl` in a temporary home directory, on a copy of the set, and is skipped with a message when `sway-themectl` is not on `PATH`, or when `rsvg-convert`, `qsb`, or `bash`, which make the files it checks, is missing:

```sh
PATH=/path/to/sway-themectl/bin:$PATH python3 -I -m unittest discover -s tests
```

## A theme that draws the frame its own way

A theme that extends `lcars` can replace any of the frame's QML files: a file at `<theme>/quickshell/lcars/Frame/Block.qml` is used in place of `lcars/quickshell/lcars/Frame/Block.qml`, for the whole frame, and every other file is the base's. The same holds under `quickshell/lcars-notify`, `quickshell/lcars-lock`, and `sddm/lcars`. `hairline` is built this way.

- **Keep the interface.** A replacement declares every property, signal, and function its base file declares, since the blocks and cards use them. Members that only Borg's pipes need stay as plain properties with the base's defaults.
- **Keep where things go.** A block's label stays in its bottom outer corner and its content in the same place, because the blocks lay themselves out around them.
- **New helper files** go in a directory with no `qmldir` (`Frame/`, `Sidebar/`, or a new subdirectory). A type added beside a `qmldir` is not found.
- **Restart on a switch.** A running shell keeps the files it loaded. So the theme declares the `lcars-shell` and `lcars-notify` processes again with a start line that differs from the parent's, which makes a switch stop and start them. See `hairline/theme.toml`.
- **The login screen** is its own set of files, under `sddm/lcars`, and it cannot use a font from a home directory. The build copies what a theme has in `fonts/` into `sddm/lcars/fonts/`, where a `FontLoader` finds it. Its values come from `templates/sddm-Palette.qml.tmpl`, which is rendered for every theme, so a token it names needs a value in `lcars/tokens.json`.
- **Two base switches help.** `Theme.panels` (the `panels` geometry token) says blocks are outlined panels that hold their content, and `Theme.plates` (`plates`, on wherever `panels` is) says small shapes such as title tabs and day cells are outlined plates. Borg has both through `conduit`.

Check a replacement in the hidden session after a switch in each direction, and again with a card open.

## To do

Not built yet:

- **A block that raises its own alarm.** A meter readout changes colour past its `warn` and `crit`; the other shapes cannot. A way for any readout's command to turn the block to the theme's warning or alert colour is not there yet. i3blocks does the like with a third output line that holds a colour. A colour of the block's own, in place of the theme's, could follow.
- **Emoji you use most, first.** The emoji page lists every emoji in Unicode's order each time. The launcher already remembers what you start; the emoji page could do the same.
- **Pictures in the clipboard page.** A copied picture shows as one line of text about it. A thumbnail would say more.
- **Stopping a run from the page.** A command the run page started stops at `run.limit`, or when you end it yourself, as with `pkill`. A key on its row to stop it would be quicker.
- **An order of your own for the todo list.** Items stay in the order they were added. Dragging a row, or keys to move one, would let you sort them.
