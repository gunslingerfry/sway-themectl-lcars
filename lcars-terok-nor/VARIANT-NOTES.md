# lcars-terok-nor

Source: trekcolors `cardassian` (https://github.com/leonawicz/trekcolors, under the MIT licence). `color`, `role`, the ship in `wallpaper`, and part of `geometry` are overridden; fonts and effects come from `lcars`.
Key names are the parent's: a colour key is a *slot* (`orange` = primary frame, `butterscotch` = secondary, `violet` = tertiary, `lilac` = quaternary, `almond` = label text, `barley` = sidebar warm block, `mauve` = decorative block, `periwinkle` = link, `slate` = dim/inactive, `red` = error, `mars` = urgent, `sunflower` = warning, `white` = body).
Black-on-fill contrast: a block fill carries black labels, so it should be at least 4.5:1 unless noted. Ratios below are black text on the fill.

| Slot | Value | Contrast | Note |
|---|---|---|---|
| orange / frame_primary | #D78017 | 7.0 | the station ochre |
| butterscotch / frame_secondary | #C86C18 | 5.6 |  |
| violet / frame_tertiary | #3C999C | 6.2 | Cardassian teal |
| lilac / frame_quaternary | #9B5928 | 3.9 | brown; low-emphasis blocks only |
| almond, text_label, hover | #F9AB3C | 10.9 | amber label text |
| white, text_body, active | #FFF7A3 | 19.1 | Cardassian displays carry pale-yellow text |
| barley, red / error | #B46356 | 4.9 |  |
| mauve | #2F7270 | 3.8 | decorative teal |
| slate, text_dim | #8B799C | 5.3 on black |  |
| focus | #66FFFF | 17.3 | display cyan |
| periwinkle / link | #13A4EB | 7.5 |  |
| mars / urgent | #CA480D | 4.4 | vermilion |
| sunflower / warning | #FFE705 | 16.7 | station yellow |
| inactive | #524559 | 2.4 | dark |

Geometry: `chamfer` turns the elbow's outer and inner corners into straight 45-degree cuts (96 px and 40 px). This is a design choice for the angular Cardassian look, not a measured value; no reference implementation was found.
