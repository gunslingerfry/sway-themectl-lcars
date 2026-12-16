# lcars

Ten LCARS desktop themes, and one drawn in thin lines, for [sway-themectl](https://gitlab.com/slop-machine/sway-themectl/sway-themectl), with a Quickshell frame, a lock screen, a notification server, a launcher, and a login screen.

![The lcars theme on one screen: the frame, its sidebar blocks, and the ship in the wallpaper](pictures/lcars.jpg)

This is a fan work. It is not affiliated with or endorsed by the owners of Star Trek.

The set draws a flat-colour LCARS frame round your screens: bars along the top and bottom, a sidebar of live blocks, and a wallpaper of drifting stars with a ship. It also themes sway's title bars and borders, GTK, Qt, konsole, rofi, and the login screen, and offers colours for wezterm, nvim, and a zsh prompt. `lcars` is the base theme; the other nine are variants that extend it and change the palette, and two of them a little more. Switching between them is one command.

It is designed for two screens side by side. With three or more, each screen between the leftmost and the rightmost gets the top and bottom bars and no sidebar, and its windows get its whole width. One screen is a secondary goal: it has a layout of its own and it works, but less care has gone into how it looks there.

## Quick start

You need [sway-themectl](https://gitlab.com/slop-machine/sway-themectl/sway-themectl) 0.3.0 or newer, Quickshell, and sway. With SwayFX in place of sway you also get rounded corners, blur, and shadows.

```sh
git clone https://gitlab.com/slop-machine/sway-themectl/lcars.git ~/.config/themes/lcars

sway-themectl check lcars                # what is installed, and what is missing
sway-themectl packages lcars             # the packages for what is missing, for your package manager
sway-themectl setup lcars                # asks what to turn on, then switches to the theme
sway-themectl apply lcars-borg           # or lcars-voyager, hairline, ... to switch
sway-themectl uninstall                  # takes everything off again
```

`setup` changes nothing in your own sway configuration: it writes one file of its own, hides sway's bar, and lists what the set offers, each off until you turn it on. [Install](docs/install.md) explains each step, including what to do where a distribution does not carry Quickshell.

## Documentation

- [Install](docs/install.md): what the set needs, putting it in place, hooking it into sway, and the first apply.
- [The themes](docs/themes.md): the eleven themes.
- [Make it yours](docs/make-it-yours.md): your own tokens, sidebar and strip layouts, buttons, and tray rules, kept apart from the set.
- [Blocks](docs/blocks.md): the sidebar's blocks, their cards, blocks on the top and bottom strips, the todo and agents blocks, and readouts and blocks of your own.
- [Features](docs/features.md): effects, the launcher, screenshots and recording, the lock and login screens, the [passphrase card](docs/features.md#passphrase-card) for gpg, which stays off until you turn it on, and colours for other programs.
- [Troubleshooting](docs/troubleshooting.md): what a missing program costs, and where to look when something does not show.
- [Development](docs/development.md): trying a change without touching your desktop, the tests, and what is not built yet.

## Where it lives

The home of this project is <https://gitlab.com/slop-machine/sway-themectl/lcars>. A copy anywhere else, such as on GitHub, is a mirror: please open issues and merge requests on GitLab.

## Contributing

Merge requests are welcome on GitLab. A new block is accepted into the main branch if it is judged not to overlap with one that already exists. A new theme is accepted on the same condition. If you keep themes of your own elsewhere and want a link to them here, create an issue.

## Licence

MIT, in `LICENSE`, except for a few paths under other terms. [Licence](docs/licence.md) lists them, and where the colours come from. Star Trek and LCARS are marks of their owners.
