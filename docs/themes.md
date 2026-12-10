# The themes

The eleven themes and what sets each apart: ten LCARS themes, and `hairline`, which draws the same frame another way.

![The ten LCARS themes, each on one screen](../pictures/themes.jpg)

| Theme | What it looks like | Ship on the wallpaper |
|---|---|---|
| `lcars` | The base: pure black, butterscotch and orange frame, violet accents, Antonio capitals. | Enterprise-D |
| `lcars-voyager` | Command gold and autumn orange, Andorian blue accents, science-blue focus. | Voyager |
| `lcars-nemesis` | Evening blue frame, wheat and honey accents, tangerine warnings. | Enterprise-E |
| `lcars-picard` | Blue-grey frame, bright-blue focus, orange-red alerts. | La Sirena |
| `lcars-lowerdecks` | All-orange frame, daybreak labels, butter body text, PADD-blue links. | Cerritos |
| `lcars-terok-nor` | Cardassian ochre and brown frame, teal accents, pale-yellow text. | Deep Space Nine |
| `lcars-first-contact` | Mauve and brown frame, lavender text, olive-gold focus. | Phoenix |
| `lcars-farpoint` | Canary and tangerine frame, lilac accents, powder-blue focus. | Enterprise-D, dorsal view |
| `lcars-padd` | Blue frame, arctic-ice accents, radioactive-cyan focus. | Shuttlecraft |
| `lcars-borg` | Display green on black, red laser alerts. The frame is exposed ductwork with bare screens, the block titles are relabelled in Borg terms, and the recording clock says ASSIMILATING. | Borg cube |

Each variant directory holds a `VARIANT-NOTES.md` with its palette, the contrast of each colour, and where the colours came from.

![The lcars-borg theme: exposed ductwork, bare screens, and the cube in the wallpaper](../pictures/lcars-borg.jpg)

## hairline

![The hairline theme: outlined panels with corner brackets, ring gauges, and a contour-line survey in the wallpaper](../pictures/hairline.jpg)

`hairline` is the same frame, with the same blocks, cards, launcher, notifications, and lock screen, drawn as thin outlined panels with corner brackets in place of solid blocks. It is in the manner of the instrument screens of science-fiction films, in pale cyan and cream on near-black with one orange-red accent.

- The meters are ring gauges with the reading beside them, CPU and memory side by side, and bars are rows of tick marks.
- A block in alarm turns orange-red and fills with diagonal hatching.
- The swept elbows are two hairlines meeting in an arc.
- The wallpaper is a contour-line survey with a reticle ring, in place of a ship. It stands as tall as the screen and fills one of any shape up to 2.6:1.
- The labels are set in Michroma, which the theme carries (`hairline/fonts/`, under the SIL Open Font License) and links into `~/.local/share/fonts/hairline/` while it is applied.

The login screen is not redrawn yet: under `hairline` it is the LCARS one in this theme's colours. How a theme replaces the frame's drawing is in [Working on the set](development.md#a-theme-that-draws-the-frame-its-own-way).

The pictures on this page were taken on one 1920×1080 screen, with a made-up host name, Greenwich for the weather, and one readout block added.
