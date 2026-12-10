# Install

What the set needs, how to put it in place, how to hook it into sway, and what a first apply does.

## What it needs

The set is a theme set for [**sway-themectl**](https://gitlab.com/slop-machine/sway-themectl/sway-themectl), a separate program that builds, switches, and takes off themes. Install it first, as its [getting started](https://gitlab.com/slop-machine/sway-themectl/sway-themectl/-/blob/main/docs/getting-started.md) page describes; the set needs version 0.2.1 or newer. It is one Python script and needs Python 3.11 or newer. Put it on the `PATH` that sway starts with, not only the one your shell sets up, because sway runs `sway-themectl start` (see [Hook it into sway](#hook-it-into-sway)).

`sway-themectl check lcars` prints this list for your machine, one line each, with `found` or `missing` and what follows from it. Run it first.

`sway-themectl packages lcars` then prints the packages that provide what is missing, one to a line, so you can hand them to your package manager. Name the package repository to look in:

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
| `swaylock` | The fallback lock screen. Its package also provides the PAM service, `/etc/pam.d/swaylock`, that the Quickshell lock signs in through: without that file nothing locks. See [Lock screen](features.md#lock-screen) before you rely on the lock. |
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

sway-themectl reads theme sets from `~/.config/themes/`. Put the set there under the name `lcars`, by a clone or by copying a download of the repository:

```sh
git clone https://gitlab.com/slop-machine/sway-themectl/lcars.git ~/.config/themes/lcars
sway-themectl list
sway-themectl check lcars
```

`list` shows all eleven themes as `lcars/<theme>`. A bare name such as `lcars-borg` works while no other set has a theme of that name.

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
| `$mod+g` | Switch the effect preset between `low` and `full`. |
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

The notification centre survives a restart of the server. It saves its notifications, with their text, to `~/.local/state/lcars/notify-history.json`, which only you can read, as the server makes both the file and its directory private at each start, and the next start brings them back, read or unread as they were. A notification that comes back has no action buttons, since its sender is no longer listening for them, and a very long body is cut at 2000 characters. A notification that its sender marked transient is never saved. The `notifications.history` token sets how many notifications the file keeps: the default is 100, and 0 keeps none.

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

`rollback` puts back what `apply` replaced and stops the theme's programs; sway-themectl's [How it works](https://gitlab.com/slop-machine/sway-themectl/sway-themectl/-/blob/main/docs/how-it-works.md#rollback) has every step. It leaves the lines you added to your sway configuration, your overlay, each theme's `generated/` directory, and what the frame remembers in `~/.local/state/lcars/`: remove those yourself to be rid of the set.

Where a file of yours is already in place, sway-themectl renames it to `<name>.bak` first and never deletes it. Konsole does not start using the new profile by itself: choose LCARS in its settings, or set `DefaultProfile=LCARS.profile` in `~/.config/konsolerc`.
