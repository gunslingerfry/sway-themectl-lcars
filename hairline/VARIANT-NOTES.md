# hairline

The frame drawn as thin outlined panels with corner brackets, ring gauges, and tick-mark bars, in the manner of the instrument screens of science-fiction films. The colours and every drawing are this theme's own; nothing is taken from a film.

Unlike the LCARS variants, this theme replaces QML files as well as tokens. The files under `quickshell/` and `sddm/` here take the place of the base's files of the same path; `docs/development.md` says what such a file must keep.

Palette (on the ground `#04070a`):

| Colour | Used for | Contrast on the ground |
|---|---|---|
| `#a9dbe8` pale cyan | lines, labels, the value arc of a gauge | 13.4:1 |
| `#e9f6f9` near-white | focus, hover, the selected state | 18.3:1 |
| `#d5e9ee` | body text and text inside blocks | 16.1:1 |
| `#e8dfb0` cream | warning | 15.0:1 |
| `#ff5630` orange-red | urgent, error, the hatching of an alarm | 6.4:1 |
| `#5f8591` | dim text | 5.0:1 |
| `#3d5c66` | inactive outlines | 2.8:1, for lines only |

Key names are the parent's slots, so `orange`, `violet`, and the rest name places in the frame, not hues: here most of them are the one line colour. `role.text_on_color` is the ground colour, for text on the few solid shapes (a selected box); text on the ground itself uses `text_on_block`, `text_body`, or the block's own colour.

`geometry.panels` turns on the base's outlined panels and plates. The `hairline` section holds this theme's own sizes: the outline's opacity, the bracket length, the label size and face, the ring's diameter, and the track's opacity.

The labels are set in Michroma (`fonts/Michroma-Regular.ttf`, copyright 2011 The Michroma Project Authors, SIL Open Font License 1.1, in `fonts/OFL.txt`). It is wide, so it is used for labels only; values use the parent's body face.
