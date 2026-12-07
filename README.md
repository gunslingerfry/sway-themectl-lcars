# lcars

Ten LCARS desktop themes for sway-themectl, with a Quickshell frame, a lock screen, a notification server, a launcher, and a login screen.

![The lcars theme on one screen: the frame, its sidebar blocks, and the ship in the wallpaper](pictures/lcars.jpg)

This is a fan work. It is not affiliated with or endorsed by the owners of Star Trek.

The set draws a flat-colour LCARS frame round your screens: bars along the top and bottom, a sidebar of live blocks (CPU, memory, temperatures, network, weather, disks, audio, a notification count, tray icons, and buttons), and a wallpaper of drifting stars with a ship. It also themes the title bars and borders of sway, GTK, Qt through Kvantum, konsole, rofi, and the login screen, and offers colours for wezterm, nvim, and a zsh prompt.

`lcars` is the base theme. The other nine extend it and change the palette, and for two of them a little more. Switching between them is one command.

The set is designed for two screens side by side: that is the desk its frame, its sidebars, and its wallpaper were worked out on. One screen is a secondary goal. It has a layout of its own and it works, but less care has gone into how it looks there.

## Contents

- [The themes](#the-themes)
- [What it needs](#what-it-needs)
- [Install](#install)
- [Hook it into sway](#hook-it-into-sway)
- [Apply a theme](#apply-a-theme)
- [Make it yours: the overlay](#make-it-yours-the-overlay)
- [The sidebar](#the-sidebar)
- [Effects](#effects)
- [Launcher, menus, screenshots, and recording](#launcher-menus-screenshots-and-recording)
- [Lock screen](#lock-screen)
- [Login screen](#login-screen)
- [When a program is missing](#when-a-program-is-missing)
- [When something does not show](#when-something-does-not-show)
- [Colours for other programs](#colours-for-other-programs)
- [Try a change](#try-a-change)
- [To do](#to-do)
- [Licence](#licence)

## The themes

![All ten themes, each on one screen](pictures/themes.jpg)

| Theme | What it looks like | Ship on the wallpaper |
|---|---|---|
| `lcars` | The base: pure black, butterscotch and orange blocks, violet accents, Antonio capitals. | Enterprise-D |
| `lcars-voyager` | Command gold and autumn orange, Andorian blue accents, science-blue focus. | Voyager |
| `lcars-nemesis` | Evening blue frame, wheat and honey accents, tangerine warnings. | Enterprise-E |
| `lcars-picard` | Blue-grey frame, bright-blue focus, orange-red alerts. | La Sirena |
| `lcars-lowerdecks` | All-orange blocks, daybreak labels, butter body text, PADD-blue links. | Cerritos |
| `lcars-terok-nor` | Cardassian ochre and brown frame, teal accents, pale-yellow text. | Deep Space Nine |
| `lcars-first-contact` | Mauve and brown frame, lavender text, olive-gold focus. | Phoenix |
| `lcars-farpoint` | Canary and tangerine frame, lilac accents, powder-blue focus. | Enterprise-D, dorsal view |
| `lcars-padd` | Blue frame, arctic-ice accents, radioactive-cyan focus. | Shuttlecraft |
| `lcars-borg` | Display green on black, red laser alerts. The frame is exposed ductwork with bare screens, the block titles are relabelled in Borg terms, and the recording clock says ASSIMILATING. | Borg cube |

Each variant directory holds a `VARIANT-NOTES.md` with its palette, the contrast of each colour, and where the colours came from.

![The lcars-borg theme: exposed ductwork, bare screens, and the cube in the wallpaper](pictures/lcars-borg.jpg)

The pictures on this page were taken on one 1920×1080 screen, with a made-up host name, Greenwich for the weather, and one readout block added.

## What it needs

The set is a theme set for **sway-themectl**, a separate program that builds, switches, and takes off themes. Install it first, as its own README describes; the set needs version 0.2.1 or newer. It is one Python script and needs Python 3.11 or newer. Put it on the `PATH` that sway starts with, not only the one your shell sets up, because sway runs `sway-themectl start` (see [Hook it into sway](#hook-it-into-sway)).

`sway-themectl check lcars` prints this list for your machine, one line each, with `found` or `missing` and what follows from it. Run it first.

`sway-themectl packages lcars` then prints the packages that provide what is missing, one to a line, so you can hand them to your package manager. Name the repository to look in:

```sh
sudo pacman -S --needed $(sway-themectl packages lcars arch)   # Arch's own repositories
paru -S $(sway-themectl packages lcars aur)                    # what only the AUR has, with paru or another helper
sudo apt install $(sway-themectl packages lcars debian)        # Debian; say ubuntu on Ubuntu
sudo dnf install $(sway-themectl packages lcars fedora)        # Fedora
```

With no repository named it reads `/etc/os-release`. The package names were checked in December 2026 against Arch's repositories, the AUR, Debian 13, Ubuntu 26.04 LTS, and Fedora 45. What your repository does not carry is listed on standard error, with the repositories that do. Know before you start that the two hard requirements are not everywhere: of these, only Arch and Fedora carry Quickshell, and only the AUR carries SwayFX, so elsewhere you build those two yourself or take them from a third party.

**Required.** `apply` stops without these.

| Program | Why |
|---|---|
| `qs` (Quickshell) | Draws the frame, the notifications, and the lock screen. The set was built and tried on Quickshell 0.3.2. |
| swayfx | The compositor. The rounded corners, blur, shadows, and layer effects are swayfx commands. Plain sway does not parse them. The check looks for "swayfx" in `sway --version`. |

**Optional.** An entry that needs one of these is skipped when it is missing, and `apply` says which. Everything else works.

| Program | What it adds |
|---|---|
| `rsvg-convert` | The build renders the still wallpapers, the wallpaper ship, and the login screen's wallpaper from SVG. It comes with librsvg (`librsvg2-bin` on Debian). Without it the frame shows its stars and no ship, the still wallpaper of the `low` preset is black, and so is the login screen behind its frame. |
| `python3` | The build draws the wallpaper ship with it, and `bin/lcars-fetch` runs on it. sway-themectl needs it too, so it is normally there. |
| `qsb` | The build compiles a shader again when you have changed its source, or when your Qt cannot load the compiled copy the set ships. It is part of the Qt 6 shader tools. The check also accepts the file named by the `QSB` variable, or `/usr/lib/qt6/bin/qsb`. Without it the frame uses the compiled shaders the set ships. |
| `swayidle` | Locks the screen after 770 seconds idle and before sleep, and turns the outputs off after 1070 seconds. The manual lock also uses it for its own output-off timer. |
| `swaylock` | The fallback lock screen. Its package also provides the PAM service, `/etc/pam.d/swaylock`, that the Quickshell lock signs in through: without that file nothing locks. See [Lock screen](#lock-screen) before you rely on the lock. |
| `gsettings` | Sets the GTK theme (`adw-gtk3-dark`), the icon theme (`Papirus-Dark`), the font (`Fira Sans Condensed 11`), and the dark preference, and turns GTK's event sounds off. |
| `kvantummanager` | The LCARS style for Qt applications. |
| `qt5ct`, `qt6ct` | Point Qt 5 and Qt 6 applications at the Kvantum style and the icons. |
| `konsole` | A colour scheme and a profile named LCARS. |
| `rofi` | An LCARS theme for rofi. The set's own menus are Quickshell pages and do not use rofi. |
| `grimshot` | The screenshot buttons and the screenshot menu. |
| `cliphist` | The clipboard page, which lists what it has stored. Start its watcher from your sway configuration: `exec wl-paste --watch cliphist store`. |
| `wl-copy` (wl-clipboard) | The clipboard page and the emoji page copy with it. |
| A colour emoji font | The emoji page draws each emoji with it. Noto Color Emoji is one. |
| `slurp` | Picks the area for a screen recording, and the area or window for grimshot's screenshots. |
| `wf-recorder` | Screen recording: the record button, `bin/lcars-record`, and a mark round the recorded area. |
| `notify-send` | `bin/lcars-record` uses it to say where a recording was saved. |
| `cava` | The audio spectrum block. |
| `claude` (Claude Code) | The agents block, which lists its sessions. |
| `wpctl` | The audio block's click makes the next output the default. |
| `pactl` | The same click also moves streams that were sent to one output on purpose. A recording of what is playing, or of both sides of a call, also needs it. |
| `pw-link` (PipeWire) | A recording with both the input and what is playing mixed. |
| `curl` | The weather block fetches its forecast from Open-Meteo. |
| `blueman-manager` | A click on the Bluetooth block, which you can add to a sidebar, opens it. |
| `fastfetch` | `bin/lcars-fetch`, a system facts panel for a terminal. |
| Fonts | Antonio is the frame's display face; without it the frame falls back to Fira Sans Condensed. Fira Sans Condensed is the body face. JetBrains Mono sets the numbers of the disk, readout, sensor, core, and meter rows, which line up only in a face with equal-width digits. JetBrainsMono Nerd Font, a separate family, supplies the icon glyphs in the frame. |
| Icons and GTK | The Papirus-Dark icon theme, and the `adw-gtk3-dark` GTK theme that the colours are laid over. |

The set ships no fonts, icons, or GTK themes.

The frame also reads these system services through Quickshell. `check` does not list them, and the frame works without each one:

| Service | What reads it |
|---|---|
| PipeWire | The audio block, the spectrum (through cava), and the volume pop-up of the notification server. |
| UPower | The battery block of the `away` layout, and the `battery_low` effect. |
| BlueZ | The Bluetooth block, if you add it to a sidebar. |
| A media player with MPRIS | The now-playing block in the bar. |

The bars also show sway's binding mode while one is active, and the notification server shows a pop-up for volume and brightness changes.

For the login screen you also need SDDM built for Qt 6. Install the Antonio font system-wide for it as well; without it the login screen falls back to Fira Sans Condensed, as the frame does.

## Install

sway-themectl reads theme sets from `~/.config/themes/`. Put this directory there under the name `lcars`:

```sh
# Install the set: clone or copy it so that this directory exists.
mkdir -p ~/.config/themes
cp -r /path/to/this/directory ~/.config/themes/lcars
sway-themectl list
sway-themectl check lcars
```

`list` shows all ten themes as `lcars/<theme>`. A bare name such as `lcars-borg` works while no other set has a theme of that name.

If you have used Quickshell before, look at the last line of `check`. Quickshell takes a `shell.qml` that lies directly in `~/.config/quickshell` for its only configuration, and then finds neither of the two named ones the set links beside it: the frame never appears, and its log says `Could not find "lcars" config directory`. `check` reports such a file as `in the way`. `apply` renames it to `shell.qml.bak`, and `sway-themectl rollback` puts it back.

Keep the set's `generated/` directories out of version control. The set's `.gitignore` already does.

## Hook it into sway

sway-themectl never edits your sway configuration. Add two include lines and one `exec` line, once. Everything else in the file stays yours. Or let the tool write the three lines to a file of its own: see the end of this section.

```
# ~/.config/sway/config
include ~/.config/themes/active/sway/vars.conf

# ... your configuration, which may use the variables below ...

include ~/.config/themes/active/sway/theme.conf
exec sway-themectl start
```

Write the paths with `~` or `$HOME`, as above. `exec sway-themectl start` starts the theme's programs, the frame and the notification server among them, each time sway starts. sway runs that line with the `PATH` your session began with, which may lack `~/.local/bin` even when your shell has it: if nothing starts at login, write the full path, `exec ~/.local/bin/sway-themectl start`.

If you have no `~/.config/sway/config` yet, sway is running from `/etc/sway/config`. Copy that file first and add the lines to the copy, since a file with only these lines in it would leave you no key bindings:

```sh
mkdir -p ~/.config/sway && cp /etc/sway/config ~/.config/sway/config
```

sway's default configuration starts swaybar, in a `bar { ... }` block. Remove that block, or swaybar shows as well as the frame.

**Without touching your configuration.** If it already includes a directory of your own, as with a last line `include ~/.config/sway/config.d/*`, this writes the same three lines to `~/.config/sway/config.d/sway-themectl.conf`:

```sh
sway-themectl include lcars
```

`rollback` removes that file again. One thing differs from adding the lines by hand: the theme's variables are then defined at the place where your configuration includes the directory, so a key binding of your own that uses one of them (next section) has to come after that line, or in a file of that directory that sorts after `sway-themectl.conf`.

### Variables for your key bindings

`sway/vars.conf` defines these. Use them in your own bindings.

| Variable | Value |
|---|---|
| `$mod` | `Mod4`. Define your own `set $mod` after the `vars.conf` include to change it; one before it is overwritten. The theme's own bindings use `$mod` too. |
| `$menu` | The launcher: `bin/lcars-launch.sh`. |
| `$powermenu` | The power menu: `bin/power-menu.sh`. |
| `$lockman` | Locks the screen now: `bin/lcars-lockman.sh`. |
| `$shotmenu` | The screenshot menu: `bin/screenshot-menu.sh`. |
| `$clipmenu` | The clipboard page: `bin/clipboard-menu.sh`. |
| `$emojimenu` | The emoji page: `bin/emoji-menu.sh`. |
| `$recorder` | Starts recording an area, or stops the recording in progress: `bin/lcars-record`. |
| `$notifcenter` | Opens or closes the notification centre. |
| `$my_cursor`, `$my_cursor_size` | From the `cursor` token. Use them in `seat * xcursor_theme $my_cursor $my_cursor_size`. |
| `$term-float` | From the `terminal.float` token. The command a floating-terminal binding runs. |
| `$lc_*`, `$lr_*`, `$lg_*` | The theme's colours by name (`$lc_orange`), by role (`$lr_focus`), and its geometry (`$lg_border`), for your own borders and rules. |

sway keeps the last `set` of a variable. So a `set $menu ...` of your own, or of any other variable here, after the `vars.conf` include replaces the theme's, and one before it is overwritten. sway's default configuration sets `$menu` itself: remove that line, or keep it before the include, to use the LCARS launcher.

A few bindings, using them:

```
bindsym $mod+d exec $menu
bindsym $mod+Shift+e exec $powermenu
bindsym $mod+F1 exec $lockman
bindsym $mod+Shift+n exec $notifcenter
bindsym Shift+Print exec $shotmenu
bindsym $mod+Return exec $term-float
```

The theme binds these itself, in `sway/theme.conf`. That file is included after your configuration, so these replace any binding of yours on the same keys. sway's default configuration binds `$mod+b` to `splith`; give that one another key.

| Keys | Action |
|---|---|
| `$mod+b` | Show or hide the frame. |
| `$mod+g` | Switch the effects between `low` and `full`. |
| `$mod+Ctrl+r` | Restart the frame. |
| `$mod+x` | Do not disturb on or off. |
| `$mod+Shift+x` | Dismiss every notification and clear the red alert. |

The theme also sets fonts, borders, gaps, the dim of inactive windows, shadows, blur, and layer effects for its own surfaces. `sway/theme.conf` is the place to read what it changes.

The frame draws its own wallpaper, so you need no wallpaper program. The set paints the sway background black behind it.

### Notifications

The set's notification server takes the `org.freedesktop.Notifications` name. Stop mako, dunst, or any other daemon first. While another daemon holds the name, the set's server waits and takes it over when it is released.

A daemon that is only installed can take the name too. mako and swaync each install a D-Bus service for it, so a notification that arrives while the set's server is not up, at login or during a restart, starts one of them, and it keeps the name. Mask the unit of each one you have installed, then check who holds the name:

```sh
systemctl --user mask mako.service swaync.service
busctl --user status org.freedesktop.Notifications | grep Comm    # qs is the set's server
```

The notification centre survives a restart of the server. It saves its entries, with their text, to `~/.local/state/lcars/notify-history.json`, which only you can read, as the server makes both the file and its directory private at each start, and the next start brings them back, read or unread as they were. An entry that comes back has no action buttons, since its sender is no longer listening for them, and a very long body is cut at 2000 characters. A notification that its sender marked transient is never saved. The `notifications.history` token sets how many entries the file keeps: the default is 100, and 0 keeps none.

## Apply a theme

```sh
sway-themectl check lcars          # what is installed, what is missing
sway-themectl apply lcars          # builds the theme, then switches to it
sway-themectl apply lcars-voyager  # a variant; the frame keeps running and changes colour
sway-themectl status
sway-themectl rollback             # takes the theme off again
```

`apply` builds the theme first: it renders the templates into the theme's `generated/` directory, draws the wallpapers, compiles the shaders, and prepares the login screen files. It then checks your sway configuration with `sway -C`, puts the files in place, points `~/.config/themes/active` at the theme, reloads sway, starts the programs, and sets the gsettings. `sway-themectl apply lcars --dry-run` shows what it would do. A dry run builds nothing, and its `sway -C` check reads the theme's `generated/` as it is, so on a fresh copy of the set run `sway-themectl build lcars` first. The sway-themectl documentation has the details, including how it backs up what it replaces and how `rollback` restores it.

### What `apply lcars` puts in your home directory

| What | Where | Needs |
|---|---|---|
| The frame, notification, and lock configs, as links | `~/.config/quickshell/lcars`, `lcars-notify`, `lcars-lock` | `qs` |
| The recording mark config, as a link | `~/.config/quickshell/lcars-mark` | `wf-recorder` |
| The Kvantum theme, as a link | `~/.config/Kvantum/LCARS-Kvantum` | `kvantummanager` |
| The rofi theme, as a link | `~/.local/share/rofi/themes/lcars.rasi` | `rofi` |
| GTK 3 and GTK 4 settings and CSS, with event and input feedback sounds off | `~/.config/gtk-3.0/` and `~/.config/gtk-4.0/`: `settings.ini`, `gtk.css` | |
| The Kvantum choice | `~/.config/Kvantum/kvantum.kvconfig` | `kvantummanager` |
| The Qt settings | `~/.config/qt5ct/qt5ct.conf`, `~/.config/qt6ct/qt6ct.conf` | `qt5ct`, `qt6ct` |
| The swaylock config | `~/.config/swaylock/config` | `swaylock` |
| The konsole colour scheme and profile | `~/.local/share/konsole/LCARS.colorscheme`, `LCARS.profile` | `konsole` |
| Processes | the frame, the notification server, `swayidle`, and the recording follower `record-screend` | `swayidle`, `wf-recorder` for the last two |
| gsettings | `org.gnome.desktop.interface`: `gtk-theme`, `icon-theme`, `font-name`, `color-scheme`; `org.gnome.desktop.sound`: `event-sounds` and `input-feedback-sounds`, both off | `gsettings` |

`rollback` puts back what `apply` replaced and stops the theme's programs. It leaves the lines you added to your sway configuration, your overlay, each theme's `generated/` directory, and what the frame remembers in `~/.local/state/lcars/`: remove those yourself to be rid of the set.

Where a file of yours is already in place, sway-themectl renames it to `<name>.bak` first and never deletes it. Konsole does not start using the new profile by itself: choose LCARS in its settings, or set `DefaultProfile=LCARS.profile` in `~/.config/konsolerc`.

## Make it yours: the overlay

Do not edit the set. Put your changes in the overlay, `~/.config/sway-themectl/`, and they survive updates to the set.

```
~/.config/sway-themectl/
    tokens.json              merged over the tokens of every theme
    lcars/                   laid over the lcars theme, and so over all its variants
        tokens.json          tokens for lcars and its variants only
        modules.json         the sidebar layout
        actions.json         your buttons for the Actions block
        tray.json            your tray icon rules
        assets/tray/         your own tray badge SVGs
        konsole/LCARS.profile   replaces the konsole profile
    lcars-borg/              laid over one variant only
        tokens.json
```

A file in `lcars/` replaces the set's file of the same name, and a file the set does not have is added. An overlay on `lcars` reaches every variant, except where the variant has a say of its own: a variant's files win over the `lcars` overlay. So a token that a variant sets itself, such as a colour, a label, or the wallpaper's ship, needs its entry in that variant's overlay directory, or in the top-level `tokens.json`, which wins over every theme. After a change, run `sway-themectl apply <the theme you use>` again. It rebuilds the theme from the merged tokens, and the frame reads the result.

The frame shows your machine's host name in its top-left corner and in the registry strip of each frame, and the lock screen and the login screen show it too. Set `labels.host` (below) to show another name in all of those places, for example in a screenshot. `labels.top_left` replaces only the top-left corner's text.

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
| `readouts` | Your own blocks. See [Your own readout block](#your-own-readout-block). |
| `todo.file` | The file that holds the todo block's list. See [The todo block](#the-todo-block). |
| `sensors` | Names for the temperature and fan sensors on your machine. See [The sensor tables](#the-sensor-tables). |
| `cursor` | `theme` and `size` of the mouse cursor. They reach your sway configuration as `$my_cursor` and `$my_cursor_size`, and the GTK settings files. The defaults are `default` and 24. |
| `terminal.float` | The command that `$term-float` holds. The default is `foot`. |
| `recording.audio` | The sound a screen recording takes: `none` (the default), `mic`, `playing`, or `both`. See [Sound in a recording](#launcher-menus-screenshots-and-recording). |
| `agents` | For the agents block: `interval`, the seconds between its looks (default 5); `rows`, how many lines its list may take (default 6); `config_dirs`, other Claude Code configuration directories to ask; and `blink`, `false` to keep the line of a session that waits for you steady (default `true`). See [The agents block](#the-agents-block). |
| `popups.pinned_layer` | Where a pinned card sits: `top` (the default), above ordinary windows and below fullscreen ones, or `overlay`, above those too. See [Pinning a card](#pinning-a-card). |
| `notifications.history` | How many notifications the server saves, with their text, to bring back after a restart. The default is 100, and 0 saves none. See [Notifications](#notifications). |
| `labels` | Replaces frame text: `host` (the host name wherever it is shown; empty keeps the real one), `top_left`, `top_right`, `registry`, `locked`, and `recording` (the word on the recording clock). `"time": "unix"` shows seconds since the epoch in the clock corner, and as the clock of the lock screen and the login screen, in the mono face with no date line. |
| `relabel` | Renames a block's title, in capitals: `{ "CPU": "PROCESSING POWER" }`. `lcars-borg` uses this. |
| `effects` | Starting values for the [effects](#effects). |
| `color`, `role`, `font`, `geometry` | The palette, the colour roles, the fonts and sizes, and the frame's measurements. Read `lcars/tokens.json` for the names. |
| `wallpaper` | The ship. `ship` names a drawing: `enterprise-d`, `enterprise-d-dorsal`, `enterprise-e`, `phoenix`, `voyager`, `la-sirena`, `cerritos`, `deep-space-nine`, `shuttlecraft`, or `borg-cube`. `ship_height` is its height as a share of the screen's (0.42 in `lcars`; each variant sets its own), `ship_x` and `ship_y` its centre as shares of the right-hand screen (default 0.47 and 0.5), `ship_screens` is `left` (default), `right`, or `both`, and `ship_line`, `ship_accent`, and `ship_pale` name a role or give a `#rrggbb` colour. A theme with no `ship` shows stars only. |

### The sidebar layout

`modules.json` chooses which blocks each sidebar shows, and in what order. It holds a list per layout: `left` and `right` are the sidebars of a pair of screens, and `away` is the single frame of a lone screen. A layout you leave out keeps its default.

```json
{ "right": ["notify", "tray", "actions", "readout:load", "disks", "audio", "spectrum?", "cascade:counters"] }
```

The defaults are:

| Layout | Blocks |
|---|---|
| `left` | `meters`, `net`, `weather`, `todo`, `cascade:procs` |
| `right` | `notify`, `tray`, `actions`, `disks`, `audio`, `spectrum?`, `cascade:counters` |
| `away` | `battery`, `notify`, `audio`, `meters`, `net`, `tray?`, `actions?`, `weather?`, `disks?`, `todo?`, `cascade:procs?` |

The notation: a leading `-` hides a block but keeps its place, a trailing `?` lets the frame drop the block when the screen is too short, and `:name` passes an argument. `cascade:procs` and `cascade:counters` fill the height that is left with a process list or with counters. `readout:<name>` is your own block, and a name the set does not know is a block you wrote yourself.

The frame reads the file when it changes. You can also change the layout from a shell, and the change is saved to your overlay:

```sh
qs ipc -c lcars call slots get
qs ipc -c lcars call slots toggle right disks
qs ipc -c lcars call slots toggle right readout:load   # a block with an argument; plain `readout` is the first one
qs ipc -c lcars call slots order right notify,tray,actions,disks,audio,cascade:counters
qs ipc -c lcars call slots fit right     # which blocks fit, and what each needs
```

### Your own readout block

A readout runs a command and shows what it prints. As it comes, that is the first line as the value and the next two lines as detail lines; `shape` and `rows`, below, change it. Define it under `readouts` (the example above defines `load`), then add `readout:load` to a layout.

- `command` is a list of words, or a string that `sh` runs.
- `interval` is in seconds. The default is 60.
- `label` is the title. It defaults to the name in capitals.
- `instance` is an optional word passed to the command, for one script that serves several blocks.
- `shape` and `rows` choose how the block is drawn and how tall it is; see below.
- The block is hidden while no readout of that name exists, so a layout can list one that a machine does not define.

You can list as many readouts as the sidebar has room for.

**Shapes.** A readout is drawn in one of four shapes:

| `shape` | What it shows | Height |
|---|---|---|
| `value`, the default | The first line large, then up to `rows` small lines (default 2). | Grows with `rows`; `"rows": 0` leaves the large line alone. |
| `list` | Up to `rows` small lines (default 4) and no large one. | Grows with `rows`. |
| `line` | The label and the first line side by side, cut short where they do not fit. | One bar. |
| `meter` | A bar, with the first line beside the label as its reading. | The same as a built-in meter. |

`rows` is at most 12. A command that prints fewer lines gets a shorter block.

**Meters.** A `meter` draws its bar from the first number on the first line, so a command may print `63`, `63%`, or `412 GB free`. Print the number plainly, with no thousands separator: `1,234` reads as 1. A line with no number leaves the bar empty and the block its own colour.

- `min` and `max` are the numbers at the bar's two ends. The defaults are 0 and 100.
- `unit` is added to a reading that is a bare number: with `"unit": "%"`, a command that prints `63` shows `63%`.
- `warn` and `crit`, in the command's own numbers, are where the block takes the theme's warning colour and its urgent colour. Leave them out and the block keeps its colour.
- For a gauge where low is bad, such as a battery or free disk space, give `crit` below `warn`. The block then changes colour as the number falls past them.

```json
{
  "readouts": {
    "gpu":  { "label": "GPU", "shape": "meter", "interval": 5, "unit": "%", "warn": 80, "crit": 95,
              "command": "nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits" },
    "cell": { "label": "CELL", "shape": "meter", "warn": 30, "crit": 15,
              "command": "cat /sys/class/power_supply/BAT0/capacity" },
    "up":   { "label": "UP", "shape": "line", "command": "uptime -p | cut -d' ' -f2-" },
    "addr": { "label": "ADDRESSES", "shape": "list", "rows": 4, "command": "ip -br -4 addr | awk '{print $1, $3}'" }
  }
}
```

A meter of your own has no graph: a click on it runs its command, as on any readout.

A click on a readout, or a step of the mouse wheel over it, runs its command again at once, the way i3blocks does. The command finds the button in its environment as `BLOCK_BUTTON`, the name older i3blocks scripts read, and as `button`, the name the current i3blocks uses:

| Button | Value |
|---|---|
| Left | 1 |
| Middle | 2 |
| Right | 3 |
| Wheel up | 4 |
| Wheel down | 5 |

A timed run has neither variable. Every run has the readout's name as `BLOCK_NAME` and `name`, and its `instance` as `BLOCK_INSTANCE` and `instance`. A press while the command is still running is dropped. This volume block turns the wheel into volume steps and a right click into mute:

```json
{
  "readouts": {
    "vol": {
      "label": "VOLUME",
      "interval": 5,
      "command": "case \"$BLOCK_BUTTON\" in 3) wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle ;; 4) wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+ ;; 5) wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%- ;; esac; wpctl get-volume @DEFAULT_AUDIO_SINK@"
    }
  }
}
```

The output differs from i3blocks in one way: here the lines after the first are more text for the `value` and `list` shapes to show, where i3blocks reads the second and third as a short text and a colour.

### A block of your own

A readout shows what a command prints. For anything more, such as a graph or a layout of your own, write the block: a QML file that gets its own data and draws it. The frame gives it its place in the column, its colour, and in `lcars-borg` its ducts.

Put the file in your overlay, in `~/.config/sway-themectl/lcars/quickshell/lcars/Modules/`, and list it in `modules.json` by its name in lower case. A dash starts a new capital: `uptime` is `Uptime.qml`, and `disk-io` is `DiskIo.qml`. A name may hold lower-case letters, digits, and single dashes, and starts with a letter. Run `sway-themectl apply` once after adding the file, which is when the overlay is laid over the theme. After that the frame reloads by itself when the file is written in place. Many editors save by replacing the file, which the frame does not notice: then restart it with `~/.config/themes/active/bin/lcars-restart.sh`.

This one shows how long the machine has been up:

```qml
import QtQuick
import Quickshell.Io
import "../Sidebar"
import ".."

// How long the machine has been up. List it as "uptime", or as "uptime:days" to count in days.
ValueBlock {
    id: root

    property string arg              // what follows the colon in modules.json
    property real seconds: 0

    label: "Uptime"
    value: arg === "days" ? Math.floor(seconds / 86400) + " D" : Math.floor(seconds / 3600) + " H"
    detail: "Since boot"

    FileView {
        id: file

        path: "/proc/uptime"
        onLoaded: root.seconds = parseFloat(text())
    }

    // Read again each minute, and only while the block is on screen.
    Timer {
        interval: 60000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: file.reload()
    }
}
```

```json
{ "left": ["meters", "net", "weather", "uptime", "todo", "cascade:procs"] }
```

What a block can rely on:

- **Its root.** Build on `ValueBlock`, as here, for a large value over one or two small lines, or on `Block` from `../Frame` for anything else. Either gives it the title, the colour, the ducts, and `clicked`, `rightClicked`, `middleClicked`, and `wheel` signals. Give it an `implicitHeight`, which is how the column knows what it needs; `ValueBlock` works its own out.
- **`arg`.** Whatever follows a colon in the list, as in `uptime:days`, reaches a property called `arg`, if the block has one. List a block twice with different arguments for two of it.
- **`available`.** Set it to false while the block has nothing to show, and the column gives its place to the blocks after it.
- **`visible`.** It is false while the block is hidden or dropped for want of room. Poll only while it is true, as the timer here does.
- **Data.** `Process` runs a command, and `FileView` reads a file, both from `Quickshell.Io`. `SystemStats` has the processor, memory, temperature, fan, and load readings the frame already takes. `Theme.tokens` holds your tokens, for settings of the block's own. Quickshell's services cover sound, the battery, and what is playing.

A block whose file is missing, or does not load, is left out, and the frame's log says so: `qs log -c lcars`. The set's own blocks, in `lcars/quickshell/lcars/Modules/`, are the fuller examples. A file of the same name as one of them replaces it.

### The todo block

![The todo block in lcars-borg with its window open beside it](pictures/borg-todo.jpg)

`todo` is a list of things to do. The block shows how many items are open. An item you mark in its window shows above the count, on up to two lines. A click opens the window:

- Type on the `ADD` line and press Enter to add an item at the end. The window has the keyboard while it is open, and Escape closes it.
- Click an item to check it off, which takes it out of the list.
- Hover an item and click `SHOW` at the end of its row to mark it as the one the block shows. Click `SHOWN` to clear the mark. One item at a time can have it. When you check off the marked item, the mark passes to the item at the top of the list, and `UNDO` gives it back.
- `UNDO` appears once something has been checked off, and puts the last item back where it was. It reaches back through the last fifty items checked off since the frame started.
- A list taller than half the screen scrolls.

The list is a plain text file, one item per line, at `~/.config/sway-themectl/todo.txt`. That is beside your overlay, so you can keep it in version control with it. The frame watches the file, so a line appended from a shell shows at once, and it makes the file when you add the first item. The marked item's line starts with `* `. For that reason a star at the start of what you type is dropped. The `todo.file` token names another file; a leading `~` is your home directory:

```json
{ "todo": { "file": "~/notes/todo.txt" } }
```

From a shell or a key binding:

```sh
qs ipc -c lcars call todo toggle          # also open, close
qs ipc -c lcars call todo add "Realign the dish"
qs ipc -c lcars call todo list            # numbered from 1, a star on the marked one
qs ipc -c lcars call todo done 2
qs ipc -c lcars call todo mark 1          # show item 1 on the block; again to clear
qs ipc -c lcars call todo undo
```

### The agents block

`agents` lists the Claude Code sessions that are live on your machine, with what each is doing: `WORKING`, `IDLE`, or what it waits for, such as `PERMISSION` or `INPUT`. Each line takes its state's colour: green while the session works, red while it waits for a permission, amber while it waits for anything else, and none while it is idle. Those are the theme's `ok`, `urgent`, and `warning` roles; a failed session takes `error`. The number beside the block's title is how many sessions there are. A click opens a card with more about each session: the directory it works in, whether it is interactive or a background one, how long it has run, its process id, and what it waits for in Claude Code's own words. It is in no layout by default; add it to one in `modules.json`:

```json
{ "left": ["meters", "net", "agents", "todo", "cascade:procs"] }
```

The list is Claude Code's own. The block asks `claude agents --json`, the command Claude Code documents for status bars, every few seconds while it shows; it reads none of Claude Code's files and needs no hooks or settings in Claude Code for that. A session shows under the name Claude Code gives it, which you can change there with `/rename`.

If you run Claude Code under more than one configuration directory, chosen with `CLAUDE_CONFIG_DIR`, name the others and the block asks each of them as well as the default one. The sessions are then listed directory by directory, each under its directory's path:

```json
{ "agents": { "config_dirs": ["~/.config/claude-other"], "interval": 5, "rows": 6 } }
```

`rows` is how many lines the list may take on the block, headings included; when there are more, the last line says how many sessions are left out, and the card has them all. A directory named in `config_dirs` is given as a full path or one from `~`. It is asked only if it already holds a `.claude.json` and is not your home directory, so a mistyped name cannot make Claude Code set up a new configuration. `bin/lcars-agents` is the helper that does the asking, and prints the merged list as JSON if you want it for something else.

**What each session is doing.** Claude Code's list says only that a session is working or waiting. For the rest, let Claude Code run the set's script, `lcars/bin/lcars-agent-hook`, at each step of a session. The card then shows, for each session:

- a line of status: how long it has been working, waiting for you, idle, or compacting; its running subagents; the tool calls its turn has made and how many failed; the background tasks it left running; its permission mode; how long its last turn took; and its model;
- `WANTS`, the exact command or file behind a permission prompt;
- `ASKS`, the question it is waiting for you to answer, or the plan it wants approved;
- `NOW`, the tool it is running;
- `ASKED`, the first line of your last prompt to it;
- `LAST`, the end of the message its last turn ended with: its final line, and in an opened entry its last five lines.

Each takes one line, cut short where it is longer. Click a session to open its entry and read them in full, with the kinds of its subagents and background tasks, how long the session has run, and its process id; click again to shut it. On the block, a session that is compacting says `COMPACTING`.

Two things need no hook: the git branch checked out in a session's directory stands beside the directory on the card, and the line of a session that waits for you blinks on the block (the `blink` setting of the `agents` token turns that off).

Hooks are a Claude Code setting, which the set does not touch. Add this to the `hooks` of `~/.claude/settings.json`, and of the `settings.json` in every other configuration directory you use, merging it with any hooks you have:

```json
{
  "hooks": {
    "SessionStart":       [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "UserPromptSubmit":   [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "PreToolUse":         [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "PermissionRequest":  [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "PostToolUse":        [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "PostToolUseFailure": [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "PermissionDenied":   [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "PostToolBatch":      [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "SubagentStart":      [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "SubagentStop":       [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "PreCompact":         [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "PostCompact":        [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "PostModelSwitch":    [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "Stop":               [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "StopFailure":        [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "SessionEnd":         [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook" }] }]
  }
}
```

Leave any of them out and the card only lacks what that event tells it. The script only watches: it prints nothing and always exits 0, and `async` keeps it from holding a session up. It writes one small file per session under `$XDG_RUNTIME_DIR/lcars-agents/`, readable only by you and gone when you log out; when a session ends, its file is emptied. Know what you are turning on: the first line of your prompts, the last lines of each session's closing message, and the commands and file names your sessions work on, will be in those files and on the card, on your screen. A session that was already running picks the hooks up by itself and shows its notes from its next step on; if one does not, open `/hooks` in it once, or restart it.

### Your own directives buttons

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

## The sidebar

The blocks you can list in `modules.json`:

| Block | Shows |
|---|---|
| `meters` | CPU, memory, and temperature meters. A temperature that cannot be read is left out. Click one for its graph. |
| `net` | Network traffic. |
| `weather` | The weather block. Click it for the next 24 hours. Hidden without `curl`. |
| `disks` | Mounted filesystems and their use. Click to switch between percent and size. |
| `audio` | The default output. A click makes the next output the default and moves every stream to it. |
| `spectrum` | A spectrum of what is playing. Hidden without `cava`, and while cava cannot run, for example without PipeWire; it is tried again every 30 seconds. |
| `notify` | The unread notification count. Click it for the centre. |
| `tray` | Status-notifier icons. A right click opens an icon's menu. A submenu starts closed, and a click on its row opens and closes it. A menu taller than half the screen scrolls, and fades at the edge that hides rows. |
| `actions` | The buttons. |
| `battery` | The battery. It is part of the `away` layout. Hidden without a laptop battery. |
| `bluetooth` | The Bluetooth adapter and its connected devices. A click opens `blueman-manager`. Hidden without an adapter. In no layout by default. |
| `readout:<name>` | Your own block. A click or the wheel runs its command again, with the button in its environment. |
| `agents` | Claude Code's sessions and what each is doing. Hidden without `claude`. In no layout by default. See [The agents block](#the-agents-block). |
| `todo` | The count of open items on your to-do list, and the item you marked to show. Click it for the list. See [The todo block](#the-todo-block). |
| `cascade:procs`, `cascade:counters` | A process list, or counters (load, uptime, and GPU rows when an `amdgpu` card is found). |
| Any other name | A block of your own: see [A block of your own](#a-block-of-your-own). |

A hidden block, or one the height fit drops, polls nothing until it shows again.

### Pinning a card

A block's card, such as the calendar, the weather, the todo list, the agents, or a meter's graph, closes at a click elsewhere or after a while. To keep one, click the pin on the small tab that stands on the card's top edge, or drag the card away by that tab:

- A pinned card stays until you unpin it or click its block. It no longer closes by itself, and a click elsewhere goes to whatever is under it.
- Drag it by its bracket or pipe to anywhere on its screen. Unpinning puts it back beside its block.
- Several can be pinned at once, and a pinned card stays when you open another.
- It sits above ordinary windows and below fullscreen ones. `"popups": { "pinned_layer": "overlay" }` in your `tokens.json` keeps it above fullscreen windows too.
- Pins and positions last until the frame restarts.

From a shell or a key binding:

```sh
qs ipc -c lcars call popups pin agents      # clock, weather, todo, agents, or meters
qs ipc -c lcars call popups unpin agents
qs ipc -c lcars call popups pinned          # the pinned cards, as a JSON list
```

The frame also has a clock card, a PWR block that opens the power menu, a workspace indicator, a now-playing block and a binding-mode block in the bar, and a memorial card, `qs ipc -c lcars call tribute open`.

The IPC targets that show and hide something call that `open` and `close`, because `qs ipc` reads `show` as a command of its own.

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

Single settings go through the frame:

```sh
qs ipc -c lcars call fx get
qs ipc -c lcars call fx set fps 20
```

The keys are `wallpaper` (`animated`, `static`, or `off`), `fps`, `warp`, `sweep`, `drift`, `redalert`, `lockfx`, `drift_depth`, `drift_period`, `strain`, `strain_gain`, `battery_low`, `shift`, `shift_period`, and `shift_fade`. With `strain`, the frame works visibly harder as the load average climbs. With `battery_low`, the frame goes to `low` while on battery and back to `full` on mains. A preset you pick by hand holds until the power source changes.

With `shift`, the sidebars' colour order walks down the column: every `shift_period` seconds (300 by default) each block takes the colour of the block above it, fading over `shift_fade` seconds (30 by default). `lcars-borg` turns it on, so that no one screen is always the bright one. No preset changes it.

## Launcher, menus, screenshots, and recording

- **Launcher.** `$menu` opens an overlay of your applications. Type to filter, Up, Down, Tab, and Shift+Tab move, Enter starts the application, Escape or a click outside closes. Applications you use most come first. The history is `~/.local/state/lcars/launcher.json`; delete it to forget it. Icons come from Papirus-Dark. A rofi window that is already open in this sway session, such as an emoji picker, is closed first.
- **Power menu.** `$powermenu`, or a click on the PWR block. LOCK, LOGOUT, SUSPEND, REBOOT, and SHUTDOWN. The last three run `systemctl`.
- **Screenshot menu.** `$shotmenu`. ACTIVE, SCREEN, OUTPUT, AREA, and WINDOW, each run with `grimshot --notify save`. It shows "GRIMSHOT IS NOT INSTALLED" and no entries without grimshot.
- **Clipboard page.** `$clipmenu` lists what `cliphist` has stored, the newest first. Type to filter, and Enter copies that item back. A picture shows as cliphist's one-line note about it, and copies back as the picture. The page shows "NOTHING COPIED YET" while cliphist has stored nothing, which is also what you see if its watcher is not running.
- **Emoji page.** `$emojimenu` lists every emoji with its name and group, in Unicode's order. Type part of a name to filter, and Enter copies the emoji. The list is `lcars/emoji/emoji.tsv`, made from Unicode's own list by `tools/make-emoji-list`.
- **Screenshot buttons.** The Actions block has four, each of which saves a file and copies it. grimshot chooses the directory: `XDG_SCREENSHOTS_DIR`, else `XDG_PICTURES_DIR`, from your environment or `~/.config/user-dirs.dirs`, else your home directory. The area and window buttons need `slurp` as well, and are left out without it.
- **Recording.** `$recorder`, or the record button, lets you drag out an area with slurp, then records it with wf-recorder into `~/Videos/Recordings/` as `YYYY-MM-DD_HH-MM-SS.mp4`. Run it again to stop. Escape in slurp records nothing. `LCARS_RECORD_DIR` names another folder, `LCARS_RECORD_NAME` another pattern for the file names in date(1)'s format, and any extra arguments go to wf-recorder. `LCARS_RECORD_AREA` gives the area as slurp would print it, such as `100,100 640x480`, and slurp is not asked. While it records, the button shows a red stop square, an outline in the theme's urgent colour marks the area, and a clock pill counts the time: under the area, else over it, else beside it. A recording of a whole output gets no clock. `notify-send` says where the file went. `record-screend` follows the recording to draw the mark. It follows only the recordings `bin/lcars-record` makes in this sway session, never a wf-recorder you start yourself. A recording covers one output.
- **Sound in a recording.** A recording has no sound unless the `recording.audio` token says which: `mic` is the default input, `playing` is what the default output is playing, and `both` is the two mixed, which is what recording both sides of a call needs. For `both`, the recorder makes an input that mixes the two for the length of the recording and removes it when the recording ends. It shows among your inputs meanwhile, never among your outputs, and it is fed by the input and the output that were the defaults when the recording began. Change a default mid-recording and the recording keeps the old device; unplug that device and its half of the recording goes silent. `playing` needs `pactl`; `both` needs PipeWire, with `pactl` and `pw-link`.

  The record button and `$recorder` both take the token, so one line in your overlay's `tokens.json` covers them: `"recording": { "audio": "both" }`, then `sway-themectl apply` again. `LCARS_RECORD_AUDIO`, with the same four values, overrides the token for one run. A key that records differently puts it in its binding: `bindsym $mod+r exec env LCARS_RECORD_AUDIO=mic $recorder`.

These can be driven from a shell as well:

```sh
qs ipc -c lcars call launcher toggle       # also open, close, and query <text>
qs ipc -c lcars call power toggle          # also open and close
qs ipc -c lcars call screenshot toggle
qs ipc -c lcars call clipboard toggle
qs ipc -c lcars call emoji toggle
```

The menus close one another and the launcher. Opening one closes whichever is open.

![The emoji page in lcars-borg: a cracked screen hung on a pipe, listing emoji](pictures/borg-emoji-page.jpg)

In `lcars-borg` each of these pages is a screen that has been struck, and each in a different place: the launcher by the end of its entry line, the power menu in its bottom right corner, the screenshot menu on its top edge, the clipboard page in its top right corner, and the emoji page on its bottom edge. Each break is kept off the names.

## Lock screen

The lock is `quickshell/lcars-lock`, its own Quickshell process, so a crash or reload of the frame cannot unlock it. It is an ext-session-lock client. It signs in through the PAM service named `swaylock`, which is the file `/etc/pam.d/swaylock`. **Check that the file exists before you rely on the lock:**

```sh
ls /etc/pam.d/swaylock
```

The swaylock package normally provides it. The lock checks your password through that service, so without it nothing could sign you back in. `bin/lcars-lock.sh` looks for the file each time. When it is missing it locks nothing, says so in a notification, and exits 1, so an idle lock or a lock before sleep does not happen either.

- It is drawn in the active theme's forms, as the frame is: the same bars and elbows, or Borg's ducts and plates; the theme's clock, which under Borg is the epoch second; the light that sweeps the header, when that effect and `lockfx` are on; and the desktop's wallpaper with the theme's ship, dimmed so the clock stays readable. With the wallpaper effect `off` it shows neither.
- `bin/lcars-lock.sh` starts the lock and returns once the compositor reports every output covered.
- `swayidle` runs it after 770 seconds and before sleep, and switches the outputs off after 1070 seconds.
- `$lockman` (`bin/lcars-lockman.sh`) locks now, switches the outputs off after 300 seconds while locked, and stops that timer after the unlock. The timer needs `swayidle`; without it the lock works and the outputs stay on.
- If the Quickshell lock is not secure within 3 seconds, `lcars-lock.sh` stops it and starts `swaylock -f` with `~/.config/swaylock/config`. A swaylock that is already running in this session is left alone. Without swaylock there is nothing to fall back to: `lcars-lock.sh` leaves a Quickshell lock that started as it is, says in a notification that the session may not be locked, or is not when nothing started, and exits 1.
- Only the lockers of this sway session count: a swaylock or lock screen of another user, or of another session of yours, never stands in for this session's lock.
- `qs log -c lcars-lock` shows its log while locked. The code you type is never logged.

If the locker dies while locked, sway keeps the session locked, and you get a blank screen that ignores input. From a text console, for example Ctrl+Alt+F3, start swaylock to take the lock over and unlock it normally:

```sh
WAYLAND_DISPLAY=wayland-1 XDG_RUNTIME_DIR=/run/user/$(id -u) swaylock -f
```

If that fails, end the session: `swaymsg -s "$(ls /run/user/$(id -u)/sway-ipc.*.sock | head -n 1)" exit`. Try the lock from a text console once, before you depend on it.

## Login screen

`lcars/sddm/lcars` is an SDDM theme. It is plain QtQuick and needs SDDM built for Qt 6. Each variant builds its own copy with its own colours, wallpaper, and ship into its `sddm/lcars/` directory. The login screen is self-contained because the `sddm` user cannot read your home directory.

`sway-themectl` never runs anything as root. To install the login screen, let it print the commands and run them yourself:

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

A variant's own `sddm/lcars/` holds only its colours, wallpaper, and ship; the rest comes from `lcars` through the merged view that `active` points at, so preview a variant through `active`, not through its own directory.

SDDM falls back to its own theme when a theme fails to load, and QML errors print only when stderr is a terminal.

## When a program is missing

Nothing breaks. An entry whose program is missing is skipped at `apply`, with one line. These are the effects you will see:

| Missing | What happens |
|---|---|
| `rsvg-convert` | No still wallpapers, no ship, and no login screen wallpaper: the frame shows its stars, and the `low` preset's wallpaper is black. |
| `python3` | No ship on the wallpaper, the lock screen, or the login screen, and `bin/lcars-fetch` does not run. |
| `qsb` | The frame uses the compiled shaders the set ships. A change you make to a shader's source does nothing until you install it. |
| `swayidle` | No idle lock and no idle screen-off. `$lockman` still locks. |
| `swaylock` | No fallback lock, and `~/.config/swaylock/config` is not installed. Its package brings the PAM service too: without that file nothing locks, as [above](#lock-screen). |
| `grimshot` | The four screenshot buttons are left out. The screenshot menu shows "GRIMSHOT IS NOT INSTALLED". |
| `cliphist` | The clipboard page shows "CLIPHIST IS NOT INSTALLED". |
| `wl-copy` | The clipboard page and the emoji page show "WL-COPY IS NOT INSTALLED". |
| A colour emoji font | The emoji page lists the names, with an empty box or nothing where each emoji should be. |
| `slurp` or `wf-recorder` | The record button is left out. Without `wf-recorder`, the mark's config and `record-screend` are not installed either. Without `slurp`, the area and window screenshot buttons are left out too, and the screenshot menu's AREA and WINDOW entries take no picture. |
| `notify-send` | Recordings still work, with no message of where the file went. |
| `cava` | The spectrum block is hidden. It also hides while cava cannot run, and comes back when cava plays again. |
| `wpctl` | A click on the audio block does nothing. |
| `pactl` | The click changes the default output, and only the streams that follow the default move. A recording asked for `playing` or `both` sound is refused, with a notification that says pactl is not installed. |
| `pw-link` | A recording asked for `both` sound is refused, with a notification that says pw-link is not installed. |
| `curl` | The weather block is hidden. |
| `claude` | The agents block is hidden. |
| `blueman-manager` | A click on the Bluetooth block does nothing. |
| `fastfetch` | `bin/lcars-fetch` stops with an error. |
| `rofi`, `kvantummanager`, `qt5ct`, `qt6ct`, `konsole` | Their files are not installed. |
| `gsettings` | The GTK theme, the icon theme, the font, the dark preference, and the two event-sound switches are not set. |
| The Antonio font | The frame uses Fira Sans Condensed. |
| The JetBrains Mono font | The numbers of the disk, readout, sensor, core, and meter rows fall back to another face, and may not line up. |
| The `amdgpu` driver, or a CPU temperature | The GPU rows and the temperature meter are left out. |
| An Actions button whose `needs` program is missing | The button is left out. With no button left, the block is hidden. |

## When something does not show

Start with what the tool knows:

```sh
sway-themectl check lcars     # what is installed, and what is missing
sway-themectl status          # the active theme, and which of its programs run
```

Then read what the programs said. Each Quickshell process keeps a log, and sway-themectl keeps the output of every program it starts:

| To read | Run or open |
|---|---|
| The frame's log | `qs log -c lcars` |
| The notification server's log | `qs log -c lcars-notify` |
| The lock screen's log, while locked | `qs log -c lcars-lock` |
| What a program printed when it was started | `~/.local/state/sway-themectl/process-logs/<name>.log` |
| What `apply` and `rollback` did, line by line | `~/.local/state/sway-themectl/journal.log` |

Nothing at all after you log in, though `sway-themectl apply` from a terminal works: sway did not find `sway-themectl` on its own `PATH`. Give the `exec` line in your sway configuration the full path, as [Hook it into sway](#hook-it-into-sway) says. A frame that never appears, with `Could not find "lcars" config directory` in `~/.local/state/sway-themectl/process-logs/lcars-shell.log`, means a `shell.qml` lies directly in `~/.config/quickshell`: Quickshell then runs only that file. `sway-themectl apply` moves it aside; see [Install](#install). A frame that never appears otherwise is most often Quickshell failing to start, and the reason is in `process-logs/`. Notifications that look like another program's, or a notification centre that stays empty, mean another daemon holds the name: see [Notifications](#notifications). A block that is missing from the sidebar is most often hidden on purpose: [When a program is missing](#when-a-program-is-missing) lists why.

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

## Try a change

`tools/stage` starts a second, invisible sway session, so you can apply a theme and look at it without touching the desktop you are sitting at. It runs in its own user, mount, and process namespaces with its own home directory and its own session bus. Nothing in it can reach your processes, and the system bus is hidden from it, so nothing in it can suspend, reboot, or power off the machine. The header of `tools/stage` is the full reference.

The session works on a copy of the set, made when it starts, without the `generated/` directories, and on a copy of the overlay you give it. So nothing it builds, switches, or saves reaches the set, the directory the set sits in, your overlay, or the `active` link of your desktop, wherever the set is installed. Start a new session to try an edit.

It needs `sway` (swayfx for these themes), `sway-themectl`, `qs`, `grim`, `dbus-run-session`, `tar`, and `unshare` and `nsenter` from util-linux with unprivileged user namespaces. It must be able to find `sway-themectl` on `PATH`.

```sh
tools/stage try lcars --outputs 2 --shot /tmp/lcars.png    # up, apply, wait, screenshot, report, down
tools/stage try lcars-borg --overlay ~/.config/sway-themectl --offline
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
- `--outputs 1|2` and `--size WxH` choose the screens. The default is one 3440x1440 output.
- The session runs no PipeWire, so Quickshell logs one PipeWire error. Start `pipewire` inside it with `tools/stage run pipewire &` to silence it.
- Every `up` makes a new home under `~/.cache/lcars-stage/homes`, with its copy of the set, a few megabytes. Old ones stay until you remove them.
- `try` ends its session however it goes. After `up`, always run `tools/stage down` when you finish.

The frame is QML in `lcars/quickshell/lcars`. `lcars/quickshell/lcars/DEVELOPING.md` describes a staging copy for working on it, and `bin/sync-common.sh` keeps the files that the Quickshell configs share, in `lcars/quickshell/lcars-common`, linked into each. Edit only the canonical copies there.

The login screen cannot use links: SDDM runs as its own user, who cannot read your home directory. So `lcars/sddm/lcars/Common` holds copies of the lock screen's `lcars/quickshell/lcars-lock/Common`, and its `Format.js` is a shorter file of its own. Change a file in one and copy it to the other; a test fails while they differ.

The compiled shaders, `lcars/quickshell/lcars/shaders/*.frag.qsb`, are in git beside their sources, with each source's checksum in `compiled.sha256`. After you change a shader, run `bash lcars/bin/build-shaders.sh` and commit all three; a test fails while the record and a source disagree.

### Tests

From the top of this directory:

```sh
python3 -I -m unittest discover -s tests
```

`test_render_ship.py` runs the ship drawings. `test_make_emoji_list.py` checks the tool that makes the emoji list, and the list the set ships. `test_shared_copies.py` checks that the login screen's copies of the lock screen's files match them. `test_build_shaders.py` runs the shader build with a stand-in for qsb, and checks that the set's record of its compiled shaders matches their sources. `test_lcars_agents.py` runs the agents block's helper against a stand-in for `claude`. `test_lcars_agent_hook.py` feeds the agents hook the events Claude Code sends. `test_lcars_lock.py` runs the lock script with stand-ins for Quickshell and swaylock, and locks nothing. `test_build_themes.py` builds every theme with `sway-themectl` in a temporary home directory, on a copy of the set, and is skipped with a message when `sway-themectl` is not on `PATH`, or when `rsvg-convert`, `qsb`, or `bash`, which make the files it checks, is missing:

```sh
PATH=/path/to/sway-themectl/bin:$PATH python3 -I -m unittest discover -s tests
```

## To do

Not built yet:

- **A block that raises its own alarm.** A meter readout changes colour past its `warn` and `crit`; the other shapes cannot. A way for any readout's command to turn the block to the theme's warning or alert colour is not there yet. i3blocks does the like with a third output line that holds a colour. A colour of the block's own, in place of the theme's, could follow.
- **Emoji you use most, first.** The emoji page lists every emoji in Unicode's order each time. The launcher already remembers what you start; the emoji page could do the same.
- **Pictures in the clipboard page.** A copied picture shows as one line of text about it. A thumbnail would say more.
- **An order of your own for the todo list.** Items stay in the order they were added. Dragging a row, or keys to move one, would let you sort them.

## Licence

The set is under the MIT licence, in `LICENSE`, except for the paths below. `LICENSE` lists the same exceptions.

| Path | Terms |
|---|---|
| `lcars/Kvantum/LCARS-Kvantum/` | The GNU General Public License, version 3. Its text is `LICENSE` in that directory. Both files in it are a colour retune of LCARS-Kvantum by DrGordBord, from the KDE Store (store.kde.org), and each says what was changed. |
| `lcars/assets/tribute.jpg` | CC BY 2.0 (https://creativecommons.org/licenses/by/2.0/). A cropped and resized photograph by Beth Madison. Its credit and source are in `lcars/assets/tribute-attribution.txt`, and the tribute card shows the credit. Keep that file beside the image. |
| `lcars/emoji/emoji.tsv` | The Unicode License V3, in `lcars/emoji/LICENSE-UNICODE.txt`. The list is made from Unicode's `emoji-test.txt`, copyright Unicode, Inc. |
| `templates/tray/discord.svg.tmpl`, `slack.svg.tmpl`, `teams.svg.tmpl` | The logo glyphs are from Simple Icons (simpleicons.org), under CC0 1.0. The Discord, Slack, and Microsoft Teams logos are trademarks of their owners, used only to mark those applications' tray icons. |

The colour values of the variants come from other people's palettes, under their own terms, which the MIT licence of this set does not change:

| Source | Terms | Used by |
|---|---|---|
| trekcolors, https://github.com/leonawicz/trekcolors | MIT | `lcars-farpoint`, `lcars-first-contact`, `lcars-terok-nor` |
| thelcars.com Color Guide by Jim Robertus, https://www.thelcars.com/colors.php | The site's own licence, https://www.thelcars.com/license/ | `lcars-lowerdecks`, `lcars-nemesis`, `lcars-padd`, `lcars-picard`, and `lcars-voyager` |
| Stills of Borg displays in *The Next Generation*, *Voyager*, and *Picard*, from TrekCore's screencap galleries, one frame of *First Contact*, and a *First Contact* poster, which only confirms the red | Colour values only, measured from the stills. No still is included. | `lcars-borg` |

The set takes only colour values from them, no code. Each `VARIANT-NOTES.md` says which value came from where.

Star Trek and LCARS are marks of their owners. This set is a fan work, not affiliated with or endorsed by the owners of Star Trek. No licence here grants any right in the Star Trek and LCARS names and designs, in the ships that the drawings in `lcars/bin/ships/` depict, which are the studios' designs drawn again in code, some from measurements of published plan views, or in the likeness of the person the tribute card names.
