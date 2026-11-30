# lcars-nemesis

Source: thelcars Nemesis Blue v26 (https://www.thelcars.com/colors.php, by Jim Robertus, under the site's own licence, https://www.thelcars.com/license/). Only `color`, `role`, and the ship in `wallpaper` are overridden; geometry, fonts and effects come from `lcars`.
Key names are the parent's: a colour key is a *slot* (`orange` = primary frame, `butterscotch` = secondary, `violet` = tertiary, `lilac` = quaternary, `almond` = label text, `barley` = sidebar warm block, `mauve` = decorative block, `periwinkle` = link, `slate` = dim/inactive, `red` = error, `mars` = urgent, `sunflower` = warning, `white` = body).
Black-on-fill contrast: a block fill carries black labels, so it should be at least 4.5:1 unless noted.

| Slot | Value | Palette name | Note |
|---|---|---|---|
| orange / frame_primary | #2266ff | evening | listed; black text is 4.4:1 |
| butterscotch / frame_secondary | #6699ff | cool | listed |
| violet / frame_tertiary | #d1a16c | wheat | listed |
| lilac / frame_quaternary, text_dim | #b88b5c | bronze | **deviates**: the source gives galaxy-gray (#52526a), but black text on it is 2.8:1 and `lilac` is also used as value text on black |
| slate, inactive | #52526a | galaxy-gray | listed |
| focus, almond, text_label | #88bbff | ghost | listed |
| white, text_body, active | #ebf0ff | moonbeam | listed |
| mars, urgent | #da2537 | cardinal | listed; 4.3:1 |
| sunflower, warning | #ff8833 | tangerine | listed |
| barley | #ffcc99 | honey | closest listed light warm |
| mauve | #c16c3d | copper | closest listed decorative warm |
| periwinkle, link, hover | #adcaff | accent | listed |
| red, error | #cc6666 | red-copper | closest listed to a static error red |
