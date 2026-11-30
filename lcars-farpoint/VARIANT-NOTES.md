# lcars-farpoint

Source: trekcolors `lcars_2357` (https://github.com/leonawicz/trekcolors, under the MIT licence); body white, red, and mars from the `lcars` theme, see the table. Only `color`, `role`, and the ship in `wallpaper` are overridden; geometry, fonts and effects come from `lcars`.
Key names are the parent's: a colour key is a *slot* (`orange` = primary frame, `butterscotch` = secondary, `violet` = tertiary, `lilac` = quaternary, `almond` = label text, `barley` = sidebar warm block, `mauve` = decorative block, `periwinkle` = link, `slate` = dim/inactive, `red` = error, `mars` = urgent, `sunflower` = warning, `white` = body).
Black-on-fill contrast: a block fill carries black labels, so it should be at least 4.5:1 unless noted. Ratios below are black text on the fill.

| Slot | Value | Contrast | Note |
|---|---|---|---|
| orange / frame_primary | #FF9933 | 9.9 | neon-carrot |
| butterscotch / frame_secondary | #FFCC66 | 14.1 | golden-tanoi |
| violet / frame_tertiary | #CC99CC | 9.0 | lilac |
| lilac / frame_quaternary, inactive | #664466 | 2.6 | eggplant; low-emphasis and inactive only |
| almond, text_label | #FFCC99 | 14.3 | tanoi |
| barley, sunflower / warning, hover | #FFFF99 | 20.0 | pale-canary |
| periwinkle / link, focus | #99CCFF | 12.4 | anakiwa |
| mauve, slate, text_dim | #3366CC | 3.9 | mariner |
| white, text_body, active | #f5f6fa | - | **deviates**: space-white from the TV-saturated set |
| red / error | #cf4f4f | - | **deviates**: the `lcars` red |
| mars / urgent | #ff2200 | - | **deviates**: the `lcars` mars |
