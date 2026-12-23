# Install

## In short

```sh
# 1. The tool, then the set
git clone https://gitlab.com/slop-machine/sway-themectl/sway-themectl.git && install -Dm755 sway-themectl/bin/sway-themectl ~/.local/bin/sway-themectl
git clone https://gitlab.com/slop-machine/sway-themectl/lcars.git ~/.config/themes/lcars

# 2. What is missing, and the packages for it (arch, aur, debian, ubuntu, or fedora)
sway-themectl check lcars
sudo pacman -S --needed $(sway-themectl packages lcars arch)

# 3. Set it up: asks what to turn on, then switches to the theme
sway-themectl setup lcars
```

`setup` changes nothing in your own sway configuration, and `sway-themectl uninstall` takes everything off again. One thing it may ask of you first: your sway configuration has to read `~/.config/sway/config.d`, which sway's stock one does not. `setup` then stops and prints the line to add. It needs sway-themectl 0.3.0 or newer, Quickshell, and sway; with swayfx in place of sway you also get rounded corners, blur, and shadows.

## What `setup` does

It writes one file of its own, `~/.config/sway/config.d/zz-sway-themectl.conf`, which sway reads last. The file:

- gives sway the theme's look: fonts, borders, gaps, and colours;
- starts the frame each time sway starts;
- hides sway's own bar, since the frame is the bar;
- lists everything else the set offers, each **off** until you turn it on.

| Offer | What you get | Its key |
|---|---|---|
| `launcher` | The application launcher. | `$mod+d` |
| `clipboard` | What you copied earlier, to copy again. | `$mod+c` |
| `emoji` | Every emoji, to copy one. | `$mod+z` |
| `themes` | Every theme, to switch to one. | `$mod+Shift+t` |
| `power` | Lock, log out, suspend, reboot, shut down. | `$mod+Shift+e` |
| `screenshot` | The screenshot menu. | `Shift+Print` |
| `lock` | The lock screen, now. | `$mod+F1` |
| `frame-keys` | Hide or show the frame, switch its effects, restart it. | `$mod+b`, `$mod+g`, `$mod+Ctrl+r` |
| `notifications` | The set's notification service, with its centre and the volume display. | `$mod+Shift+n`, `$mod+x`, `$mod+Shift+x` |
| `idle` | Locks the screen and turns it off when the machine is idle. | |

`setup` asks about each one. Later, turn one on with `sway-themectl setup --on launcher`; `--off` turns it off, and `--yes` turns on everything. Or remove the `#` from its lines in that file and apply the theme again (`sway-themectl apply lcars`). To use another key, change it in the file: your change is kept. A key you turn on there takes that key from your own configuration, which is otherwise left as it is.

**Your old bar.** If another bar still shows, remove whatever starts it. `apply` says so, and so does a warning at login: by the bar's name under swayfx, and elsewhere by the space it takes, which the frame measures. The tool does not go looking for what starts it: it may be a line in your sway configuration, a script that line runs, or a service (`systemctl --user disable --now waybar.service`).

**Your old notification daemon.** Before you turn `notifications` on, remove whatever starts mako, dunst, or swaync. The file names any service on your machine that could bring one back, with the line to run, such as `systemctl --user mask --now mako.service`. Check who answers with `busctl --user status org.freedesktop.Notifications | grep Comm`: `qs` is the set's. If another daemon answers at login, a warning says so.

**If `setup` stops.** It needs your sway configuration to read `~/.config/sway/config.d`. When it does not, add this as its last line: `include ~/.config/sway/config.d/*`. With no `~/.config/sway/config` at all, sway is running from `/etc/sway/config`: copy that file there first.

**Quickshell used before?** A `shell.qml` directly in `~/.config/quickshell` hides every named configuration, the frame's included. `apply` moves it aside to `shell.qml.bak` and `rollback` puts it back.


## What it needs

The set is a theme set for [**sway-themectl**](https://gitlab.com/slop-machine/sway-themectl/sway-themectl), a separate program that builds, switches, and takes off themes. Install it first, as its [getting started](https://gitlab.com/slop-machine/sway-themectl/sway-themectl/-/blob/main/docs/getting-started.md) page describes; the set needs version 0.3.0 or newer. It is one Python script and needs Python 3.11 or newer. Put it on the `PATH` that sway starts with, not only the one your shell sets up, because sway runs `sway-themectl start` (`setup` writes the tool's full path into its file for that reason).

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
| `sway` | The compositor. Stock sway will do. |

**Optional.** An entry that needs one of these is skipped when it is missing, and `apply` says which. Everything else works.

| Program | What it adds |
|---|---|
| swayfx, in place of sway | Rounded corners, blur, shadows, and the dimming of unfocused windows. Without it the windows are square and plain; the frame is the same. |
| `rsvg-convert` | The build renders the still wallpapers, the wallpaper ship, and the login screen's wallpaper from SVG. It comes with librsvg (`librsvg2-bin` on Debian). Without it the frame shows its stars and no ship, the still wallpaper of the `low` preset is black, and so is the login screen behind its frame. |
| `python3` | The build draws the wallpaper ship with it, and `bin/lcars-fetch` and the run page (`bin/lcars-run`) run on it. sway-themectl needs it too, so it is normally there. |
| `qsb` | The build compiles a shader again when you have changed its source, or when your Qt cannot load the compiled copy the set ships. It is part of the Qt 6 shader tools. The check also accepts the file named by the `QSB` variable, or `/usr/lib/qt6/bin/qsb`. Without it the frame uses the compiled shaders the set ships. |
| `swayidle` | Locks the screen after 770 seconds idle and before sleep, and turns the outputs off after 1070 seconds. The manual lock also uses it for its own output-off timer. |
| `swaylock` | The fallback lock screen. Its package also provides the PAM service, `/etc/pam.d/swaylock`, that the Quickshell lock signs in through: without that file nothing locks. See [Lock screen](features.md#lock-screen) before you rely on the lock. |
| `gsettings` | Sets the GTK theme (`adw-gtk3-dark`), the icon theme (`Papirus-Dark`), the font (`Fira Sans Condensed 11`), and the dark preference, and turns GTK's event sounds off. |
| `kvantummanager` | The LCARS style for Qt applications. |
| `qt5ct`, `qt6ct` | Point Qt 5 and Qt 6 applications at the Kvantum style and the icons. |
| `konsole` | A colour scheme and a profile named LCARS. |
| `rofi` | An LCARS theme for rofi. The set's own menus are Quickshell pages and do not use rofi. |
| `grimshot` | The screenshot buttons and the screenshot menu. |
| `cliphist` | The clipboard page, which lists what it has stored. The `clipboard` offer starts its watcher; by hand, add `exec wl-paste --watch ~/.config/themes/active/bin/lcars-clip-store` to your sway configuration. That stores what you copy as `cliphist store` does, but never what a password manager marks as a password. |
| `wl-copy` (wl-clipboard) | The clipboard page and the emoji page copy with it. |
| A colour emoji font | The emoji page draws each emoji with it. Noto Color Emoji is one. |
| `sway-themectl`, on the `PATH` that sway starts with | The themes page lists and switches themes with it, through `bin/lcars-themes`, which runs on `python3`. |
| `slurp` | Picks the area for a screen recording, and the area or window for grimshot's screenshots. |
| `wf-recorder` | Screen recording: the record button, `bin/lcars-record`, and a mark round the recorded area. |
| `notify-send` | `bin/lcars-record` uses it to say where a recording was saved, the timer block to say when it is done, the agents hook to say when a session waits for you or has finished a long turn, the pipelines block to tell of a pipeline's end, and the run page to tell of a command's end. |
| `less` | A click on a run page notification, and Enter on a command still running, show its output with it in a terminal. |
| `xdg-open` (xdg-utils) | A click on a pipelines block's notification opens the pipeline's page with it, and the phone card's FILES the phone's files. |
| `cava` | The audio spectrum block. |
| `claude` (Claude Code) | The agents block, which lists its sessions. |
| `systemctl` (systemd) | The units block, which lists failed units. |
| `checkupdates` (pacman-contrib), `fakeroot`, `arch-audit`, and `paru` or `yay` | The updates block: `checkupdates`, which needs `fakeroot`, counts the waiting updates, `arch-audit` marks the security fixes, and paru or yay counts the AUR's and runs the upgrade. Elsewhere a command of your own takes their place. |
| `kdeconnect-cli` (KDE Connect) | The phone block, which shows a paired phone, its notifications, and what it plays, and rings, pings, locks, or sends it the clipboard, or opens its files. |
| `glab` | The pipelines block, which asks GitLab with it. |
| A stock pinentry (`pinentry`, `pinentry-curses`, or another) | The [passphrase card](features.md#passphrase-card) hands a request to it when it cannot draw the card, as from a text console. |
| `wpctl` | The audio block's click makes the next output the default when `pactl` is missing; combined outputs are left out. |
| `pactl` | The audio block's click makes the next output the default, combined ones included, and moves the streams to it, also those that were sent to one output on purpose. A recording of what is playing, or of both sides of a call, also needs it. |
| `pw-link` (PipeWire) | A recording with both the input and what is playing mixed. |
| `curl` | The weather block fetches its forecast from Open-Meteo. |
| `blueman-manager` | A click on the Bluetooth block, which you can add to a sidebar, opens it. |
| `fastfetch` | `bin/lcars-fetch`, a system facts panel for a terminal. |
| Fonts | Antonio is the frame's display face; without it the frame falls back to Fira Sans Condensed. Fira Sans Condensed is the body face. JetBrains Mono sets the numbers of the disk, readout, sensor, core, and meter rows, which line up only in a face with equal-width digits. JetBrainsMono Nerd Font, a separate family, supplies the icon glyphs in the frame. |
| A font with the Nerd Font glyphs, such as Symbols Nerd Font | The glyph icons of the windows block, and workspace names that use such glyphs. Without one they draw as empty boxes. Any Nerd Font will do, JetBrainsMono Nerd Font included. |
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

## Put the set in place


sway-themectl reads theme sets from `~/.config/themes/`. Put the set there under the name `lcars`, by a clone or by copying a download of the repository:

```sh
git clone https://gitlab.com/slop-machine/sway-themectl/lcars.git ~/.config/themes/lcars
sway-themectl list
sway-themectl check lcars
```

`list` shows all eleven themes as `lcars/<theme>`. A bare name such as `lcars-borg` works while no other set has a theme of that name.

If you have used Quickshell before, look at the last line of `check`. Quickshell takes a `shell.qml` that lies directly in `~/.config/quickshell` for its only configuration, and then finds neither of the two named ones the set links beside it: the frame never appears, and its log says `Could not find "lcars" config directory`. `check` reports such a file as `in the way`. `apply` renames it to `shell.qml.bak`, and `sway-themectl rollback` puts it back.

Keep the set's `generated/` directories out of version control. The set's `.gitignore` already does.

## By hand, without `setup`

Before sway-themectl 0.3 the set was hooked in by three lines of your own, and that still works, on swayfx only:

```
# ~/.config/sway/config
include ~/.config/themes/active/sway/vars.conf

# ... your configuration ...

include ~/.config/themes/active/sway/theme.conf
exec sway-themectl start
```

`theme.conf` is the whole look, swayfx lines included, with the five `frame-keys` and notification keys bound. Every process starts, the notification service among them. Remove your `bar { }` block yourself; without `setup`'s file nothing hides it, and nothing warns about another bar or notification daemon. `vars.conf` sets `$mod` to the logo key, unless a `set $mod` of your own follows it, and defines a variable for each menu, for bindings of your own after it:

| Variable | Runs |
|---|---|
| `$menu` | The launcher. |
| `$powermenu` | The power menu. |
| `$lockman` | The lock screen, now. |
| `$shotmenu` | The screenshot menu. |
| `$clipmenu` | The clipboard page. |
| `$emojimenu` | The emoji page. |
| `$recorder` | Starts recording an area, or stops the recording in progress. |
| `$notifcenter` | Opens or closes the notification centre. |
| `$my_cursor`, `$my_cursor_size` | The `cursor` token, for `seat * xcursor_theme $my_cursor $my_cursor_size`. |
| `$term-float` | The `terminal.float` token: the command for a floating-terminal binding. |
| `$lc_*`, `$lr_*`, `$lg_*` | The theme's colours by name and by role, and its sizes, for your own borders and rules. |

The frame draws its own wallpaper, so you need no wallpaper program. The notification centre keeps its notifications across a restart, in `~/.local/state/lcars/notify-history.json`, which only you can read.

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
