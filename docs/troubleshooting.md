# Troubleshooting

What a missing program costs you, and where to look when something does not show.

## When a program is missing

Nothing breaks. An entry whose program is missing is skipped at `apply`, with one line. These are the effects you will see:

| Missing | What happens |
|---|---|
| `rsvg-convert` | No still wallpapers, no ship, and no login screen wallpaper: the frame shows its stars, and the `low` preset's wallpaper is black. |
| `python3` | No ship on the wallpaper, the lock screen, or the login screen, `bin/lcars-fetch` does not run, and the run page shows "PYTHON3 IS NOT INSTALLED". |
| `qsb` | The frame uses the compiled shaders the set ships. A change you make to a shader's source does nothing until you install it. |
| `swayidle` | No idle lock and no idle screen-off. `$lockman` still locks. |
| `swaylock` | No fallback lock, and `~/.config/swaylock/config` is not installed. Its package brings the PAM service too: without that file nothing locks, as [Lock screen](features.md#lock-screen) explains. |
| `grimshot` | The four screenshot buttons are left out. The screenshot menu shows "GRIMSHOT IS NOT INSTALLED". |
| `cliphist` | The clipboard page shows "CLIPHIST IS NOT INSTALLED". |
| `wl-copy` | The clipboard page and the emoji page show "WL-COPY IS NOT INSTALLED". |
| A colour emoji font | The emoji page lists the names, with an empty box or nothing where each emoji should be. |
| `sway-themectl`, on the `PATH` that sway starts with | The themes page shows "SWAY-THEMECTL IS NOT INSTALLED", and without `python3` "PYTHON3 IS NOT INSTALLED". Without `notify-send`, a switch that fails says nothing. |
| `slurp` or `wf-recorder` | The record button is left out. Without `wf-recorder`, the mark's config and `record-screend` are not installed either. Without `slurp`, the area and window screenshot buttons are left out too, and the screenshot menu's AREA and WINDOW items take no picture. |
| `notify-send` | Recordings still work, with no message of where the file went, the timer block ends with no notice, the agents hook sends no notifications, the pipelines block tells of no pipeline's end, and the run page tells of no command's end. |
| `xdg-open` | A click on a pipelines block's notification does nothing, and the phone card's FILES mounts the phone's files without opening them. |
| `less` | The terminal that a click on a run page notification opens closes at once. |
| `cava` | The spectrum block is hidden. It also hides while cava cannot run, and comes back when cava plays again. |
| `wpctl` | Without `pactl` as well, a click on the audio block does nothing. |
| `pactl` | The click changes the default output but skips combined ones, and only the streams that follow the default move. A recording asked for `playing` or `both` sound is refused, with a notification that says pactl is not installed. |
| `pw-link` | A recording asked for `both` sound is refused, with a notification that says pw-link is not installed. |
| `curl` | The weather block is hidden. |
| `claude` | The agents block is hidden. |
| `systemctl` | The units block is hidden. |
| `checkupdates` or `fakeroot` | The updates block is hidden, unless the `updates.check` token names a command of your own. |
| `arch-audit` | The updates block marks no security fixes and never turns red. |
| `paru` and `yay` | The updates block counts no updates from the AUR, and its upgrade runs `sudo pacman -Syu`. |
| `kdeconnect-cli` | The phone block is hidden. |
| `glab` | The pipelines block is hidden. |
| A stock pinentry | A passphrase request that the card cannot take, as from a text console, fails with "No pinentry". |
| `blueman-manager` | A click on the Bluetooth block does nothing. |
| `fastfetch` | `bin/lcars-fetch` stops with an error. |
| `rofi`, `kvantummanager`, `qt5ct`, `qt6ct`, `konsole` | Their files are not installed. |
| `gsettings` | The GTK theme, the icon theme, the font, the dark preference, and the two event-sound switches are not set. |
| The Antonio font | The frame uses Fira Sans Condensed. |
| The JetBrains Mono font | The numbers of the disk, readout, sensor, core, and meter rows fall back to another face, and may not line up. |
| The `amdgpu` driver | The GPU rows of `cascade:counters` and the GPU meter, `meters:gpu`, are left out. |
| A CPU temperature | The temperature meter is left out. |
| An Actions button whose `needs` program is missing | The button is left out. With no button left, the block is hidden. |

## When something does not show

Start with what [sway-themectl](https://gitlab.com/slop-machine/sway-themectl/sway-themectl/-/blob/main/docs/commands.md) knows:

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

Nothing at all after you log in, though `sway-themectl apply` from a terminal works: sway did not find `sway-themectl` on its own `PATH`. `setup` writes the full path into its file; in an `exec` line of your own, write the path in full too. A frame that never appears, with `Could not find "lcars" config directory` in `~/.local/state/sway-themectl/process-logs/lcars-shell.log`, means a `shell.qml` lies directly in `~/.config/quickshell`: Quickshell then runs only that file. `sway-themectl apply` moves it aside; see [Install](install.md#install). A frame that never appears otherwise is most often Quickshell failing to start, and the reason is in `process-logs/`. Notifications that look like another program's, or a notification centre that stays empty, mean another daemon holds the name: see "Your old notification daemon" under [What `setup` does](install.md#what-setup-does). A block that is missing from the sidebar is most often hidden on purpose: [When a program is missing](#when-a-program-is-missing) lists why.

A password you copied that shows on the clipboard page means your sway file still has the clipboard offer's old line, `exec wl-paste --watch cliphist store`, which a switch keeps as you left it: run `sway-themectl setup --off clipboard --no-apply`, then `sway-themectl setup --on clipboard`, and log in again, since sway starts the watcher only when it starts.

gpg that fails with "No pinentry" after you switched to a theme of another set: your `~/.gnupg/gpg-agent.conf` names the passphrase card through `~/.config/themes/active`, where it no longer is. Name the file in the set instead, `/home/you/.config/themes/lcars/lcars/bin/lcars-pinentry`, and run `gpg-connect-agent reloadagent /bye`.

A pipelines block that says `SIGN IN` means glab is not signed in to that GitLab: run `glab auth login` once in a terminal, with `--hostname` and the host for a GitLab other than gitlab.com, since the block itself never asks.
