# Make it yours

The overlay: your own tokens, sidebar layout, buttons, tray rules, and sensor names, kept apart from the set.

## Make it yours: the overlay

Do not edit the set. Put your changes in the overlay, `~/.config/sway-themectl/`, and they survive updates to the set. The overlay is sway-themectl's, and its [Inheritance and the overlay](https://gitlab.com/slop-machine/sway-themectl/sway-themectl/-/blob/main/docs/writing-a-theme.md#inheritance-and-the-overlay) says exactly how it is merged.

```
~/.config/sway-themectl/
    tokens.json              merged over the tokens of every theme
    lcars/                   laid over the lcars theme, and so over all its variants
        tokens.json          tokens for lcars and its variants only
        modules.json         the sidebar and strip layouts
        actions.json         your buttons for the Actions block
        tray.json            your tray icon rules
        assets/tray/         your own tray badge SVGs
        konsole/LCARS.profile   replaces the konsole profile
    lcars-borg/              laid over one variant only
        tokens.json
```

A file in `lcars/` replaces the set's file of the same name, and a file the set does not have is added. An overlay on `lcars` reaches every variant, except where the variant has a say of its own: a variant's files win over the `lcars` overlay. So a token that a variant sets itself, such as a colour, a label, or the wallpaper's ship, needs its entry in that variant's overlay directory, or in the top-level `tokens.json`, which wins over every theme. After a change, run `sway-themectl apply <the theme you use>` again. It rebuilds the theme from the merged tokens, and the frame reads the result.

The frame shows your machine's host name in its top-left corner and in the registry strip of each screen, and the lock screen and the login screen show it too. Set `labels.host` (below) to show another name in all of those places, for example in a screenshot. `labels.top_left` replaces only the top-left corner's text.

### Tokens

`tokens.json` is a JSON object. These are the tokens the set reads beyond colours. The example shows one of each with made-up values. Do not copy it whole: put only the tokens you want in `~/.config/sway-themectl/tokens.json`, with values of your own.

```json
{
  "weather": { "lat": 51.4779, "lon": -0.0015, "label": "GREENWICH", "unit": "celsius" },
  "readouts": {
    "load": { "label": "LOAD", "command": "cut -d ' ' -f 1-3 /proc/loadavg", "interval": 30 }
  },
  "sensors": {
    "labels": { "nct6": { "fan1": "CPU FAN", "temp2": "BOARD" } },
    "fans": { "CPU FAN": { "min_duty": 20, "max_rpm": 2400 } }
  },
  "cursor": { "theme": "Adwaita", "size": 32 },
  "terminal": { "float": "foot --app-id floating" },
  "recording": { "audio": "both" },
  "notifications": { "history": 20 },
  "labels": { "host": "WORKSTATION" }
}
```

| Token | What it does |
|---|---|
| `weather` | The location of the weather block: `lat` and `lon` in decimal degrees as numbers, `label` (default WEATHER), and `unit`, `fahrenheit` (wind in mph, the default) or `celsius` (wind in km/h). Without a location the block asks for one and fetches nothing. Data comes from Open-Meteo, which needs no key, every 10 minutes. A failed fetch keeps the last good reading, and STALE appears after 30 minutes without one. |
| `readouts` | Your own readouts. See [Your own readout block](blocks.md#your-own-readout-block). |
| `todo.file` | The file that holds the todo block's list. See [The todo block](blocks.md#the-todo-block). |
| `awake.limits` | The time limits a right click on the awake block steps through, in minutes, where 0 means until turned off. The default is `[0, 30, 60, 120]`. See [The awake block](blocks.md#the-awake-block). |
| `timer.minutes` | The length a timer starts with, in minutes, before you have set one in the block. The default is 25. See [The timer block](blocks.md#the-timer-block). |
| `backlight` | For the backlight block: `step`, the per cent a notch of the wheel moves it (default 5), and `floor`, the per cent it never goes below (default 1). See [The backlight block](blocks.md#the-backlight-block). |
| `sensors` | Names for the temperature and fan sensors on your machine. See [The sensor tables](#the-sensor-tables). |
| `load` | For the load meter, `meters:load`, in multiples of the CPU threads: `warn`, where its warning colour starts (default 1), and `critical`, where its urgent colour starts and the top of its bar (default 2). See [The GPU and load meters](blocks.md#the-gpu-and-load-meters). |
| `cursor` | `theme` and `size` of the mouse cursor. They reach your sway configuration as `$my_cursor` and `$my_cursor_size`, and the GTK settings files. The defaults are `default` and 24. |
| `terminal.float` | The command that `$term-float` holds. The default is `foot`. |
| `recording.audio` | The sound a screen recording takes: `none` (the default), `mic`, `playing`, or `both`. See [Sound in a recording](features.md#launcher-menus-screenshots-and-recording). |
| `agents` | For the agents block: `interval`, the seconds between its looks (default 5); `rows`, how many lines its list may take (default 6); `config_dirs`, other Claude Code configuration directories to ask; `dir_names`, names of your own for configuration directories, by path; `blink`, `false` to keep the line of a session that waits for you steady (default `true`); `notify`, which notifications the hook sends: `true` (default), `false`, `"waiting"`, or `"finished"`; and `finished_after`, the minutes a turn must take for a notification that it finished (default 5, and 0 sends none). See [The agents block](blocks.md#the-agents-block). |
| `units` | For the units block: `interval`, the seconds between its looks (default 60), and `ignore`, shell patterns for units it does not count. See [The units block](blocks.md#the-units-block). |
| `windows` | For the windows block: `scope`, `all` (the default) or `screen` for only the windows on its own screen; `group`, `true` to give an application's windows on one workspace one icon (default `false`); `icons`, a map from app id to a glyph, where an empty string means the application's own icon; and `glyphs`, `false` to draw no application as a glyph (default `true`). See [The windows block](blocks.md#the-windows-block). |
| `updates` | For the updates block: `interval`, the minutes between looks (default 60, never under 15); `upgrade`, the command its card runs in a terminal; and `check`, a command of your own in place of the Arch programs. See [The updates block](blocks.md#the-updates-block). |
| `phone` | For the phone block: `device`, the name or id of the phone to show when several are reachable (default the first); `interval`, the seconds between its looks (default 30); `notifications`, how much of the phone's notifications the frame shows: `"list"` (the default), `"count"`, or `false`; and `rows`, how many of them the card lists (default 5). See [The phone block](blocks.md#the-phone-block). |
| `pipelines` | For the pipelines block: `projects`, `rows`, `scope`, `host`, `interval`, `hover`, `program`, and `notify`. See [The pipelines block](blocks.md#the-pipelines-block). |
| `strip.open_after`, `strip.close_after`, `strip.marker` | How long the pointer rests on a block on a top or bottom strip before it opens, how long after it leaves before it closes, and whether the strip shows its marker. See [Blocks on the strips](blocks.md#the-tokens). |
| `quiet.after` | How many seconds a block in an entry marked `~` must have had nothing to show before it leaves the sidebar. The default is 5. See [Blocks that go quiet](blocks.md#blocks-that-go-quiet). |
| `pinentry.fallback` | The stock pinentry that the [passphrase card](features.md#passphrase-card) hands a request to when it cannot draw the card: a program on your `PATH` or a full path. Empty, the default, takes the first one installed. |
| `popups.pinned_layer` | Where a pinned card sits: `top` (the default), above ordinary windows and below fullscreen ones, or `overlay`, above those too. See [Pinning a card](blocks.md#pinning-a-card). |
| `run` | For the [run page](features.md#launcher-menus-screenshots-and-recording): `shell`, the words that run a command, to which the command is added, such as `["bash", "-c"]`; empty, the default, takes your login shell, and `zsh` or `bash` as an interactive shell (`-i -c`), so that the functions and aliases of your `.zshrc` or `.bashrc` work. `limit`, the seconds before a command is stopped (default 7200, and 0 for none). `history`, how many commands, and outputs, are kept (default 20, and 0 keeps none). |
| `notifications.history` | How many notifications the server saves, with their text, to bring back after a restart. The default is 100, and 0 saves none. The file is `~/.local/state/lcars/notify-history.json`. |
| `labels` | Replaces frame text: `host` (the host name wherever it is shown; empty keeps the real one), `top_left`, `top_right`, `registry`, `locked`, `recording` (the word on the recording clock), and `sector` and `stardate` (the words in the foot bar; an empty `stardate` takes the stardate out of it). `registry` and `stardate` also reach the lock screen and the login screen. `"time": "unix"` shows seconds since the epoch in the clock corner, and as the clock of the lock screen and the login screen, in the mono face with no date line. |
| `relabel` | Renames a block's title, in capitals: `{ "CPU": "PROCESSING POWER" }`. `lcars-borg` uses this. |
| `effects` | Starting values for the [effects](features.md#effects). |
| `color`, `role`, `font`, `geometry` | The palette, the colour roles, the fonts and sizes, and the frame's measurements. Read `lcars/tokens.json` for the names. |
| `wallpaper` | The ship. `ship` names a drawing: `enterprise-d`, `enterprise-d-dorsal`, `enterprise-e`, `phoenix`, `voyager`, `la-sirena`, `cerritos`, `deep-space-nine`, `shuttlecraft`, `borg-cube`, or `survey` (a contour-line survey, not a ship: a field made to fill the screen). `ship_height` is its height as a share of the screen's (0.42 in `lcars`; each variant sets its own; 1 in `hairline`, whose survey stands as tall as the screen and loses its ends beyond the sides), `ship_x` and `ship_y` its centre as shares of the right-hand screen or of one between two others (default 0.47 and 0.5), `ship_screens` is `left` (default), `right`, or `both` (on the desktop only `both` reaches a screen between two others; the lock screen treats such a screen as a right-hand one), and `ship_line`, `ship_accent`, and `ship_pale` name a role or give a `#rrggbb` colour. `ship_pixels` is the height in pixels the drawing is rendered at, for one shown larger than it is drawn (`hairline` uses 2160); without it the drawing has its own size. A theme with no `ship` shows stars only. |

### The sidebar layout

`modules.json` chooses which blocks each sidebar shows, and in what order. It holds a list per layout: `left` and `right` are the sidebars of the leftmost and the rightmost screen, and `away` is the single sidebar of a lone screen. A layout you leave out keeps its default. The top and bottom strips of each screen have layouts too, which start empty: see [Blocks on the strips](blocks.md#blocks-on-the-strips).

```json
{ "right": ["notify", "tray", "actions", "readout:load", "disks", "audio", "spectrum?", "cascade:counters"] }
```

The defaults are:

| Layout | Blocks |
|---|---|
| `left` | `meters`, `net`, `weather`, `todo`, `cascade:procs` |
| `right` | `notify`, `privacy`, `tray`, `actions`, `disks`, `audio`, `spectrum?`, `cascade:counters` |
| `away` | `battery`, `notify`, `privacy`, `audio`, `meters`, `net`, `tray?`, `actions?`, `weather?`, `disks?`, `todo?`, `cascade:procs?` |

A theme may ship layouts of its own: `hairline` puts the CPU and memory meters side by side. Your `modules.json` still wins over the theme's, layout by layout.

The notation: a leading `-` hides a block but keeps its place, a trailing `?` lets the frame drop the block when the screen is too short, a trailing `~` leaves it out while it has nothing to show (see [Blocks that go quiet](blocks.md#blocks-that-go-quiet)), and `:name` passes an argument. `~` and `?` may come in either order, as in `"tray~?"`. `cascade:procs` and `cascade:counters` fill the height that is left with a process list or with counters. `readout:<name>` is a readout of your own, and a name the set does not know is a QML block you wrote yourself.

A list inside the list is a row: its blocks stand side by side and share the sidebar's width. The same row can be one string with its blocks joined by `+`, as in `"meters:cpu+meters:mem"`.

```json
{ "left": [["meters:cpu", "meters:mem"], "meters:temp", "net", "weather", "todo", "cascade:procs"] }
```

Each block in a row keeps its own `-`, `?`, `~`, and argument. A row is as tall as its tallest block, and a block that is hidden or absent gives its width to the others. The frame drops a row for want of room only when every block in it is marked `?`. A row's blocks take the next colours in turn. In `lcars-borg`, whose ducts need the width, they stand one above the other instead. [Blocks side by side](blocks.md#blocks-side-by-side) says which blocks suit half a sidebar.

The frame reads the file when it changes. You can also change the layout from a shell, and the change is saved to your overlay. Under a theme that ships layouts of its own, and with no file of yours for it, the change goes to that theme's directory of the overlay (`~/.config/sway-themectl/hairline/modules.json`), so the other themes keep their layout:

```sh
qs ipc -c lcars call slots get                         # a row prints as a+b
qs ipc -c lcars call slots toggle right disks
qs ipc -c lcars call slots toggle right readout:load   # a block with an argument; plain `readout` is the first one
qs ipc -c lcars call slots toggle left meters:mem      # a block in a row, where the layout has that row
qs ipc -c lcars call slots order right notify+audio,tray,actions,disks,cascade:counters
qs ipc -c lcars call slots fit right     # which blocks fit, and what each needs
qs ipc -c lcars call slots order left-top meters:cpu,meters:mem  # a strip is filled with order or move; toggle only hides or shows a block already on it
qs ipc -c lcars call slots move todo left right-top ""     # from one layout to the end of another, or before an entry's index
```

### Your own Actions buttons

The Actions block, titled DIRECTIVES in `lcars-borg`, is a row of icon buttons. By default it holds four grimshot screenshot buttons and a record button. Put `actions.json` in `~/.config/sway-themectl/lcars/` to add your own, or to replace the set:

```json
{ "add": [ { "icon": "\uf120", "label": "Terminal", "command": ["foot"], "needs": "foot" } ] }
```

`{ "add": [...] }` adds buttons after the built-in ones. A plain list `[...]` with at least one button in it replaces them; an empty list keeps the built-in buttons. A button has these keys:

| Key | Meaning |
|---|---|
| `icon` | A glyph of the Nerd Font, written as a JSON escape such as `"\uf120"` or as the character itself. |
| `label` | The block's title while the pointer is on the button. |
| `command` | What a click runs, as a list of words. It is not a shell line; for one, use `["sh", "-c", "..."]`. |
| `needs` | Optional. A program, or a list of programs, that must be installed for the button to show. |
| `active` | Optional, for a button whose action goes on for a while, such as recording: `{ "watch": [...], "icon": "...", "label": "..." }`. The block keeps the `watch` command running. Each line it prints says whether the action is going: `0` for idle, anything else for in progress. Meanwhile the button shows the `active` icon and label, in the urgent colour. A click runs `command` in either state, so the command does the toggling. |

Buttons that do not fit one row wrap onto the next. The frame reads the file when it changes.

### Your own tray icon rules

The tray block shows status-notifier icons. A few known applications get an LCARS badge, which the build draws in each theme's own colours from `templates/tray/`, and any other icon is redrawn in the block's colour. `tray.json` adds your own rules, which are tried before the built-in ones. The first match wins:

```json
[ { "badge": "chat", "keywords": ["signal"] }, { "badge": "", "keywords": ["steam"] } ]
```

A keyword matches anywhere in the item's id or title, ignoring case. `badge` names a badge without the extension: `audio`, `bluetooth`, `chat`, `discord`, `generic`, `input`, `network`, `slack`, or `teams` come with the set, and your own are SVGs in `~/.config/sway-themectl/lcars/assets/tray/`, under names of their own. A badge of yours is shown as it is drawn. A badge of `""` keeps the application's own icon in its own colours.

### The sensor tables

The temperature and fan lists show every sensor in `/sys/class/hwmon` that can be read, except that of an NVMe drive only the Composite temperature is shown: its other sensors are left out, and a `sensors.labels` entry for them does nothing. A chip is named by the `name` file of its hwmon directory, such as `k10temp`, `coretemp`, `amdgpu`, `nvme`, or `nct6798`. The set already names the common CPU, GPU, drive, memory, and network chips, and shows an unknown sensor by the label the kernel gives it, else as the chip and key, in capitals. A name too long for its column loses its middle. `sensors` names the rest:

- `sensors.labels` maps a chip to its sensors, and a sensor to the name to show. A sensor is named by its key, such as `fan1` or `temp2`, or by the label the kernel gives it. A chip matches by the start of its name, and the longest match wins.
- `sensors.fans` maps a shown fan name to `min_duty`, the lowest duty in percent that the fan's curve runs it at, and `max_rpm`, its full speed. A fan with `max_rpm` has its duty worked out from its speed and shown with a `~`. This is for boards whose duty register does not hold the real duty. A fan without it shows its register's duty.

The fan graph follows the fan named `CPU FAN`, else the first fan whose name starts with `CPU`, else the first fan.

### Konsole, and any other file

Any file in the set can be replaced from the overlay by putting a file at the same path. For example, `~/.config/sway-themectl/lcars/konsole/LCARS.profile` replaces the konsole profile the set installs. An overlay cannot add a new `[[link]]` or `[[copy]]` entry to the manifest, so it can replace only a file that the set already installs.
