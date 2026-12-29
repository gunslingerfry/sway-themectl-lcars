# Features

Effects, the launcher and its menus, screenshots and recording, the lock screen, the login screen, and colours for other programs.

## Effects

The frame has two effect presets:

| Preset | What it does |
|---|---|
| `full` | Turns on the animated wallpaper with its star warp, a light that sweeps round the frame, the drifting glow of the frame's colours, the red alert, the particles on the lock screen, and sway's blur. `strain`, `battery_low`, and `shift` stay as you set them. |
| `low` | A still wallpaper (black where the build had no `rsvg-convert`), no warp, sweep, or drift, no lock screen particles, and sway's blur switched off. The red alert stays. |

Use `low` on a weak machine. `bin/lcars-effects` switches them, and also prints the preset now in use:

```sh
~/.config/themes/active/bin/lcars-effects            # status: prints low or full
~/.config/themes/active/bin/lcars-effects low
~/.config/themes/active/bin/lcars-effects full
~/.config/themes/active/bin/lcars-effects toggle
```

It exits 1 with a message when no frame answers, and 2 on a usage error. The choice lasts across restarts and theme switches. It is kept in `~/.local/state/lcars/fx.json`, which wins over the `effects` tokens.

Single keys go through the frame:

```sh
qs ipc -c lcars call fx get
qs ipc -c lcars call fx set fps 20
```

The keys are `wallpaper` (`animated`, `static`, or `off`), `fps`, `warp`, `sweep`, `drift`, `redalert`, `lockfx`, `drift_depth`, `drift_period`, `strain`, `strain_gain`, `battery_low`, `shift`, `shift_period`, and `shift_fade`. With `strain`, the frame works visibly harder as the load average climbs. With `battery_low`, the frame goes to `low` while on battery and back to `full` on mains. A preset you pick by hand holds until the power source changes.

With `shift`, the sidebars' colour order walks down each sidebar: every `shift_period` seconds (300 by default) each block takes the colour of the block above it, fading over `shift_fade` seconds (30 by default). `lcars-borg` turns it on, so that no one screen is always the bright one. No preset changes it.

## Launcher, menus, screenshots, and recording

- **Launcher.** The `launcher` offer's key, `$mod+d` unless you change it, opens a list of your applications. Type to filter, Up, Down, Tab, and Shift+Tab move, Enter starts the application, Escape or a click outside closes. Applications you use most come first. The history is `~/.local/state/lcars/launcher.json`; delete it to forget it. Icons come from Papirus-Dark. A rofi window that is already open in this sway session, such as an emoji picker, is closed first.
- **Power menu.** The `power` offer's key, or a click on the PWR block. LOCK, LOGOUT, SUSPEND, REBOOT, and SHUTDOWN. The last three run `systemctl`.
- **Screenshot menu.** The `screenshot` offer's key. ACTIVE, SCREEN, OUTPUT, AREA, and WINDOW, each run with `grimshot --notify save`. It shows "GRIMSHOT IS NOT INSTALLED" and no items without grimshot.
- **Clipboard page.** The `clipboard` offer's key lists what `cliphist` has stored, the newest first. Type to filter, and Enter copies that item back. A picture shows as cliphist's one-line note about it, and copies back as the picture. The page shows "NOTHING COPIED YET" while cliphist has stored nothing, which is also what you see if its watcher is not running.
- **Emoji page.** The `emoji` offer's key lists every emoji with its name and group, in Unicode's order. Type part of a name to filter, and Enter copies the emoji. The list is `lcars/emoji/emoji.tsv`, made from Unicode's own list by `tools/make-emoji-list`.
- **Themes page.** The `themes` offer's key, `$mod+Shift+t` unless you change it, lists every theme that `sway-themectl list` shows, by name and set: the active one first, marked ACTIVE, then the rest in the tool's order. Beside each are four of its frame colours, from its built `generated/theme.json`, else from the `tokens.json` of the theme and of those it extends. Type to filter, Enter switches to the theme as `sway-themectl apply` does, and Escape closes. The switch, done by `bin/lcars-themes`, outlives the frame it stops. One that fails says so in one notification, with the last lines the tool printed; one that works says nothing. A theme of another set can be chosen too, and its own frame then decides what there is.
- **Run page.** The `run` offer's key, `$mod+Shift+d` unless you change it, or `>` typed first in the launcher, opens a field for a shell command. Type one, press Enter, and get on with things: `bin/lcars-run` runs it apart from the frame, so closing the page or restarting the frame does not stop it. When it ends, one notification says DONE, FAILED (EXIT n), or STOPPED AFTER the time limit, with the command and the last four lines of its output that are not blank. A click on it opens the whole output in the `terminal.float` terminal, with `less`, which the mouse wheel scrolls; to select text there with the mouse, hold Shift. Opened again, the page lists the commands still running, with how long each has run, then the earlier ones, newest first. Typing filters them, and the first row is always what you typed. Enter on a running one shows its output so far, and on an earlier one runs it again. The tokens under `run` choose the shell, the time limit, and how many commands are kept; see [Tokens](make-it-yours.md#tokens).
- **What the run page keeps.** The output goes to a file only you can read, under `$XDG_RUNTIME_DIR/lcars-run/`, which is cleared at logout, never to the journal. The commands, without their output, are kept in `~/.local/state/lcars/run-history.json`. The notification of an ordinary run, with its command and the last lines of its output, is kept in the notification history (`notifications.history`), and while it waits for its click those words are in the command line of `notify-send`, which other users of the machine can read. A command typed with a space in front is private: it is not written to the history, and its notification says only how it ended, names neither the command nor its output, and is not kept. The space is the only way to keep a command out; `>` in the launcher drops the spaces after it, so type a private command on the page itself.
- **Screenshot buttons.** The Actions block has four, each of which saves a file and copies it. grimshot chooses the directory: `XDG_SCREENSHOTS_DIR`, else `XDG_PICTURES_DIR`, from your environment or `~/.config/user-dirs.dirs`, else your home directory. The area and window buttons need `slurp` as well, and are left out without it.
- **Recording.** The record button, or a key of your own bound to `~/.config/themes/active/bin/lcars-record`, lets you drag out an area with slurp, then records it with wf-recorder into `~/Videos/Recordings/` as `YYYY-MM-DD_HH-MM-SS.mp4`. Run it again to stop. Escape in slurp records nothing. `LCARS_RECORD_DIR` names another folder, `LCARS_RECORD_NAME` another pattern for the file names in date(1)'s format, and any extra arguments go to wf-recorder. `LCARS_RECORD_AREA` gives the area as slurp would print it, such as `100,100 640x480`, and slurp is not asked. While it records, the button shows a red stop square, an outline in the theme's urgent colour marks the area, and a clock pill counts the time: under the area, else over it, else beside it. A recording of a whole output gets no clock. `notify-send` says where the file went. `record-screend` follows the recording to draw the mark. It follows only the recordings `bin/lcars-record` makes in this sway session, never a wf-recorder you start yourself. A recording covers one output.
- **Sound in a recording.** A recording has no sound unless the `recording.audio` token says which: `mic` is the default input, `playing` is what the default output is playing, and `both` is the two mixed, which is what recording both sides of a call needs. For `both`, the recorder makes an input that mixes the two for the length of the recording and removes it when the recording ends. It shows among your inputs meanwhile, never among your outputs, and it is fed by the input and the output that were the defaults when the recording began. Change a default mid-recording and the recording keeps the old device; unplug that device and its half of the recording goes silent. `playing` needs `pactl`; `both` needs PipeWire, with `pactl` and `pw-link`.

  The record button and `$recorder` both take the token, so one line in your overlay's `tokens.json` covers them: `"recording": { "audio": "both" }`, then `sway-themectl apply` again. `LCARS_RECORD_AUDIO`, with the same four values, overrides the token for one run. A key that records differently puts it in its binding: `bindsym $mod+r exec env LCARS_RECORD_AUDIO=mic $recorder`.
- **Timer.** Two countdowns in the sidebar, set and worked in the block by clicks, its two tabs, and the wheel, or by `qs ipc -c lcars call timer`. See [The timer block](blocks.md#the-timer-block).
- **Stopwatch.** A count upwards beside it, worked by clicks or `qs ipc -c lcars call stopwatch`. See [The stopwatch block](blocks.md#the-stopwatch-block).
- **Backlight.** A laptop screen's brightness in the sidebar, changed by the wheel or `qs ipc -c lcars call backlight`. See [The backlight block](blocks.md#the-backlight-block).
- **Phone.** A phone paired through KDE Connect in the sidebar, with its battery and how many notifications wait, and a card that rings it, pings it, locks it, sends it the clipboard, opens its files, lists its notifications, and plays, pauses, or skips what it plays; also `qs ipc -c lcars call phone`. See [The phone block](blocks.md#the-phone-block).

These can be driven from a shell as well:

```sh
qs ipc -c lcars call launcher toggle       # also open, close, and query <text>
qs ipc -c lcars call power toggle          # also open and close
qs ipc -c lcars call screenshot toggle
qs ipc -c lcars call clipboard toggle
qs ipc -c lcars call emoji toggle
qs ipc -c lcars call themes toggle         # also open, close, and rows: what the open page lists, as JSON
qs ipc -c lcars call run toggle            # also open, close, type <text>, start <command>, and rows
```

The menus close one another and the launcher. Opening one closes whichever is open.

![The emoji page in lcars-borg: a cracked screen hung on a pipe, listing emoji](../pictures/borg-emoji-page.jpg)

In `lcars-borg` each of these pages is a screen that has been struck, and each in a different place: the launcher by the end of its entry line, the power menu in its bottom right corner, the screenshot menu on its top edge, the clipboard page in its top right corner, and the emoji page on its bottom edge. Each break is kept off the names.
The themes page is struck in its bottom left corner, under the colours.
The run page is struck in its top left corner, and its breaks run along the two edges only.

## Lock screen

The lock is `quickshell/lcars-lock`, its own Quickshell process, so a crash or reload of the frame cannot unlock it. It is an ext-session-lock client. It signs in through the PAM service named `swaylock`, which is the file `/etc/pam.d/swaylock`. **Check that the file exists before you rely on the lock:**

```sh
ls /etc/pam.d/swaylock
```

The swaylock package normally provides it. The lock checks your password through that service, so without it nothing could sign you back in. `bin/lcars-lock.sh` looks for the file each time. When it is missing it locks nothing, says so in a notification, and exits 1, so an idle lock or a lock before sleep does not happen either.

- It is drawn in the active theme's forms, as the frame is: the same bars and elbows, or Borg's ducts and plates; the theme's clock, which under Borg is the epoch second; the light that sweeps the header, when that effect and `lockfx` are on; and the desktop's wallpaper with the theme's ship, dimmed so the clock stays readable. With the wallpaper effect `off` it shows neither. On three or more screens it draws every screen alike, a middle one with elbows and all, and places the ship there as on a right-hand screen.
- `bin/lcars-lock.sh` starts the lock and returns once the compositor reports every output covered.
- `swayidle` runs it after 770 seconds and before sleep, and switches the outputs off after 1070 seconds.
- While the `awake` block is on, the idle lock and the screen-off wait; the lock before sleep does not. See [The awake block](blocks.md#the-awake-block).
- `$lockman` (`bin/lcars-lockman.sh`) locks now, switches the outputs off after 300 seconds while locked, and stops that timer after the unlock. The timer needs `swayidle`; without it the lock works and the outputs stay on.
- If the Quickshell lock is not secure within 3 seconds, `lcars-lock.sh` stops it and starts `swaylock -f` with `~/.config/swaylock/config`. A swaylock that is already running in this session is left alone. Without swaylock there is nothing to fall back to: `lcars-lock.sh` leaves a Quickshell lock that started as it is, says in a notification that the session may not be locked, or is not when nothing started, and exits 1.
- Only the lockers of this sway session count: a swaylock or lock screen of another user, or of another session of yours, never stands in for this session's lock.
- `qs log -c lcars-lock` shows its log while locked. The code you type is never logged.

If the locker dies while locked, sway keeps the session locked, and you get a blank screen that ignores input. From a text console, for example Ctrl+Alt+F3, start swaylock to take the lock over and unlock it normally:

```sh
WAYLAND_DISPLAY=wayland-1 XDG_RUNTIME_DIR=/run/user/$(id -u) swaylock -f
```

If that fails, end the session: `swaymsg -s "$(ls /run/user/$(id -u)/sway-ipc.*.sock | head -n 1)" exit`. Try the lock from a text console once, before you depend on it.

## Passphrase card

`bin/lcars-pinentry` is a pinentry: the program that gpg-agent, and anything else that speaks the pinentry protocol, runs to ask you for a passphrase, a yes or no, or an acknowledgement. It asks on a card in the active theme's look, on the screen that has the focus, above everything else, and it holds the keyboard until you answer. Enter accepts, and in the first of two passphrase fields moves to the second; Escape cancels; Tab moves between the fields and the buttons, and a confirmation starts on Cancel unless the program asking prefers OK. Each request gets its own card, `quickshell/lcars/pinentry.qml` run as a Quickshell process of its own and ended with the request, so the passphrase is in a process that lives for that one request, and a frame that is restarting cannot lose it. The card is drawn with the theme's parts but runs none of the frame's machinery: in a theme of pipes its pipe stands still, and it starts no program, polls nothing, and writes no state of the frame's. Its words can be renamed with `relabel`: PASSPHRASE, CONFIRM, MESSAGE, OK, CANCEL, and DOES NOT MATCH.

To use it, add this line to `~/.gnupg/gpg-agent.conf`, with your own home directory written out in full, and then tell the agent to read its configuration again:

```
pinentry-program /home/you/.config/themes/lcars/lcars/bin/lcars-pinentry
```

```sh
gpg-connect-agent reloadagent /bye
```

Name the file in the set, as above, and not the one under `~/.config/themes/active`. It draws the card of whichever LCARS theme is active either way, but the path through `active` is gone as soon as you switch to a theme from another set, and gpg then has nothing to ask with.

To go back, delete the line and run the same command. The set never edits gpg's files and never restarts the agent. Any other program that lets you name its pinentry can name this one the same way.

When the card cannot be drawn, the request is not lost: without a Wayland display in what the agent handed over (a request from a text console, or over ssh), without Quickshell or the card's file, or when the card is not up within 8 seconds or ends without an answer, `lcars-pinentry` starts the first stock pinentry it finds (`pinentry`, `pinentry-qt`, `pinentry-gnome3`, `pinentry-gtk`, `pinentry-gtk-2`, `pinentry-curses`, or `pinentry-tty`), tells it everything it was told, and passes the request and the answer through it. The token `pinentry.fallback` names the one to use.

The passphrase goes from the card to `lcars-pinentry` over a socket that only the card it started may use, and from there only to the agent. It is never on a command line, in the environment, in a file, or in a log. `lcars-pinentry` leaves no core dump, cannot be read by your other programs, and locks the memory that holds the passphrase where the system lets it. The card cannot do that. The stock pinentry programs keep what you type in memory that is never written to swap; the card is Quickshell and Qt, which keep it in ordinary memory, where the system may write it to swap and where it is not wiped when the card ends. If that matters to you, use a stock pinentry.

## Login screen

`lcars/sddm/lcars` is an SDDM theme. It is plain QtQuick and needs SDDM built for Qt 6. Each variant builds its own copy with its own colours, wallpaper, and ship into its `sddm/lcars/` directory. The login screen is self-contained because the `sddm` user cannot read your home directory.

`sway-themectl` never runs anything as root. To install the login screen, let it print the commands and run them yourself, as its [login screen](https://gitlab.com/slop-machine/sway-themectl/sway-themectl/-/blob/main/docs/how-it-works.md#the-login-screen) section describes:

```sh
sway-themectl apply lcars --system
```

It prints a `sudo cp -rTL` of the theme into `/usr/share/sddm/themes/lcars`, and a `sudo tee` of a `[Theme]` section into `/etc/sddm.conf.d/zz-sway-themectl.conf`. After a token change, run `sway-themectl build <theme>` and repeat the copy. The new screen shows at the next greeter start. `sway-themectl rollback` prints the commands that undo it.

The login screen's name, `lcars`, is fixed in the set: it is the `sddm/lcars` directory, `sddm_theme` in `lcars/theme.toml`, and `Theme-Id` in `metadata.desktop`, and an overlay cannot change it. If `/usr/share/sddm/themes/lcars` already exists from something else, such as an earlier copy of this theme, the tool does not copy over it and says so. Move the old one aside before you run `apply --system`, for example with `sudo mv /usr/share/sddm/themes/lcars /usr/share/sddm/themes/lcars.old`. Once `apply --system` has seen the old one, the tool remembers that and leaves the copy to you, until a `rollback`:

```sh
sudo cp -rTL ~/.config/themes/active/sddm/lcars /usr/share/sddm/themes/lcars
```

At the login screen: type your password and press Enter, Left and Right change user while the field is empty, and F3 changes the session. SUSPEND, REBOOT, and SHUTDOWN ask for a second click, labelled CONFIRM, within three seconds.

Preview it without root. It opens a window per output, and the login is fake. After an `apply`, this previews the active theme, variant or not:

```sh
sddm-greeter-qt6 --test-mode --theme ~/.config/themes/active/sddm/lcars
```

A variant's own `sddm/lcars/` holds only its colours, wallpaper, and ship, and for `hairline` its drawing and font; the rest comes from `lcars` through the merged view that `active` points at, so preview a variant through `active`, not through its own directory.

SDDM falls back to its own theme when a theme fails to load, and QML errors print only when stderr is a terminal.

## Colours for other programs

`apply` builds files into the theme's `generated/` directory that the set does not install anywhere, so that you can include them in your own configuration:

| File | Use |
|---|---|
| `generated/wezterm-colors.lua` | A wezterm colour table. `wezterm/theme.lua` in the theme loads it for you: `dofile(os.getenv('HOME') .. '/.config/themes/active/wezterm/theme.lua')` in your `wezterm.lua` returns that table, or an empty one when the file is missing. Its open windows follow a theme switch: the loader has WezTerm watch `~/.local/state/sway-themectl/current`, which the tool writes again at each switch. A WezTerm that was started before your first `apply` has to be restarted once, or told to reload, before it does. |
| `generated/nvim-base16.lua` | A table of base16 colours, written for base16-nvim. |
| `generated/p10k-lcars.zsh` | Source it right after `~/.p10k.zsh` for LCARS pill segments in powerlevel10k. |
| `generated/colors.rasi` | The colours the rofi theme reads. |
| `generated/theme.json` | Every token, merged, as JSON. The frame reads it. |

`bin/lcars-fetch` prints system facts as an LCARS panel in the active theme's colours, from fastfetch's data. It needs a truecolor terminal and a Nerd Font.
