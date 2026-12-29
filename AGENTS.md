# For agents working in this repository

This is a theme set for sway-themectl: `lcars` and ten themes that extend it: nine LCARS variants that change tokens only, and `hairline`, which also replaces some of the frame's QML files (see docs/development.md). Each theme is a directory with a `theme.toml`. The set's templates are in `templates/`, the desktop frame is QML for Quickshell under `lcars/quickshell/`, the helper scripts are in `lcars/bin/`, and the documentation is `README.md` and `docs/`.

## Run the tests

```sh
PATH=/path/to/sway-themectl/bin:$PATH python3 -I -m unittest discover -s tests
```

The tests cover the scripts and the build. The QML has no unit tests: check it with `qmllint` and by looking at it, as below.

## Try a change without touching a desktop

`tools/stage` starts a second, invisible sway session with its own home directory, applies a theme there, and takes screenshots. `docs/development.md` describes it.

```sh
tools/stage try lcars --outputs 1 --size 1920x1080 --shot /tmp/lcars.png
```

- The session works on a copy of the set, made when it starts. An edit to the repository does not reach a running session: edit the copy in the session's home directory, or start the session again.
- The session has no pointer, so clicks, drags, and the wheel cannot be tried there.
- After a run, `tools/stage report` prints what Quickshell warned about. A change to the frame should leave that empty.

## What not to do

- Do not run `sway-themectl apply`, or restart Quickshell, on the desktop someone is sitting at in order to try something. Use `tools/stage`.
- Do not put anything of one person or one machine into the set: no host names, home paths, output names, or account details. What fits only one machine belongs in the overlay, `~/.config/sway-themectl/`; see `docs/make-it-yours.md`.
- Do not edit a `generated/` directory. It is build output and is not in version control.
- Do not add a package name to `lcars/theme.toml` without looking it up in that distribution's own package index.

## Things that are easy to miss

- The frame runs on Quickshell 0.3.2 and Qt 6. Its JavaScript engine has no `Array.flatMap`.
- Text that comes from outside the set, such as a command's output, a notification, or a session's name, is drawn with `textFormat: Text.PlainText`.
- A type that extends `Frame/Block.qml` must not declare a member that Block already has.
- A new QML type in a directory with a `qmldir` (the configuration's root, `Launcher/`, `Popups/`, `Sway/`) has to be listed in it.
- `lcars/quickshell/lcars-lock/Common/` and `lcars/sddm/lcars/Common/` must stay identical but for `Format.js`, and so must `hairline`'s two. Copy a changed file by hand; `tests/test_shared_copies.py` checks.
- The documentation says "block" for a piece of the sidebar or bar. `Modules/` and `modules.json` are only the code's names for the same thing.
- Links between `README.md` and `docs/` are relative, so that they also work on a mirror.

## Where things are

| To learn about | Read |
|---|---|
| Requirements, installing, hooking into sway, the first apply | `docs/install.md` |
| Tokens, the sidebar and strip layouts, and the overlay | `docs/make-it-yours.md` |
| The blocks, their cards, blocks on the strips, readouts, and writing a block | `docs/blocks.md` |
| Effects, the launcher, the lock and login screens | `docs/features.md` |
| Logs, and what a missing program costs | `docs/troubleshooting.md` |
| `tools/stage`, the tests, and what is not built | `docs/development.md` |
