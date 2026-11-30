# lcars-first-contact

Source: trekcolors `first_contact` (https://github.com/leonawicz/trekcolors, under the MIT licence); mars and the inactive shade are not in that set, see the table. Only `color`, `role`, and the ship in `wallpaper` are overridden; geometry, fonts and effects come from `lcars`.
Key names are the parent's: a colour key is a *slot* (`orange` = primary frame, `butterscotch` = secondary, `violet` = tertiary, `lilac` = quaternary, `almond` = label text, `barley` = sidebar warm block, `mauve` = decorative block, `periwinkle` = link, `slate` = dim/inactive, `red` = error, `mars` = urgent, `sunflower` = warning, `white` = body).
Black-on-fill contrast: a block fill carries black labels, so it should be at least 4.5:1 unless noted. Ratios below are black text on the fill.

| Slot | Value | Contrast | Note |
|---|---|---|---|
| orange / frame_primary | #C198B0 | 8.4 | the mauve |
| butterscotch / frame_secondary, red / error | #B46757 | 5.0 |  |
| violet / frame_tertiary, almond, text_label, periwinkle / link | #BEBCDF | 11.4 | lavender |
| lilac / frame_quaternary, slate, text_dim | #97567B | 3.9 | 3.9 on black for dim text |
| barley | #B28452 | 6.3 |  |
| mauve | #AE697D | 5.1 |  |
| focus, hover | #C2B74B | 10.2 | olive gold, the one warm-bright value |
| sunflower / warning | #C67825 | 6.1 |  |
| white, text_body, active | #e8e5f2 | - | **deviates**: the set has no light neutral; lavender lifted toward white |
| mars / urgent | #ff2200 | - | **deviates**: no red in the set; the `lcars` mars kept for red alert |
| inactive | #5c4a55 | - | **deviates**: #97567B darkened |
