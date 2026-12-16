# Developing the frame

This is for working on the set itself, in a copy of it that you develop, such as a clone. To change how the set looks or behaves for you, use the overlay that the set's README describes instead, and leave the set alone.

`tools/stage` (see the README's "Try a change") is the safest way to look at a change: it runs the set in a hidden sway session and never touches your desktop. The staging copy below is for quicker turns on the frame's QML in your own session.

The commands below name the theme directory of your copy as `$LCARS`, for example:

```sh
LCARS=~/src/lcars/lcars        # the `lcars` theme directory inside your copy of the set
```

## Make a staging copy

`lcars-next` is a staging copy of the frame's config. Edit there; the live frame (`qs -c lcars`) keeps running untouched. It is not part of the set, and `.gitignore` leaves it out. Make it beside the config, so its links into `lcars-common/` still resolve:

```sh
cd "$LCARS/quickshell" && cp -a lcars lcars-next
```

## Run a staging instance

```sh
LCARS_NO_ZONES=1 qs -p "$LCARS/quickshell/lcars-next" -n
```

`LCARS_NO_ZONES=1` sets every spacer in `Frame/FrameSurfaces.qml` to `ExclusionMode.Ignore`. Without it the staging spacers reserve the same screen edges as the live ones and shrink every window. `exclusiveZone` values are unchanged, so the real geometry is still what the live shell uses.

The staging frame paints over the live one at the same size, so use `grim -g "<x>,<y> <w>x<h>"` crops to inspect it. Always stop it afterwards:

```sh
qs kill -p "$LCARS/quickshell/lcars-next"
pgrep -af 'qs -p'   # prints nothing once the staging instance is gone
```

The theme's own instances keep running: `qs -c lcars` (the frame), `qs -c lcars-notify` (the notifications), `qs -c lcars-lock` while the screen is locked, and `qs -c lcars-mark` while a recording runs.

Both instances read the active theme's `generated/theme.json` and follow it when it changes. A token edit reaches that file only when `sway-themectl build <theme>` or `sway-themectl apply <theme>` rebuilds it.

## Promote staging to live

The operator swaps; staging work never edits `quickshell/lcars`. The switch defaults to `Normal`, so a promoted copy needs no edits.

```sh
cd "$LCARS"
cp -a quickshell/lcars quickshell/lcars-prev                                          # 1. back up
rsync -a --delete --exclude DEVELOPING.md quickshell/lcars-next/ quickshell/lcars/    # 2. sync
```

3. Quickshell reloads on file changes. If the live frame does not update, run `bin/lcars-restart.sh`.

## What hangs out of a strip

In `hairline`, an item inside a strip's row gets no hover and no presses below the strip's height, for a reason not yet found. So whatever hangs out of a strip, such as the whole form of a strip block, is put on the frame's root item (`Frame/Chrome.qml`) and placed over the strip from there, as `Frame/StripStack.qml` does with it.
