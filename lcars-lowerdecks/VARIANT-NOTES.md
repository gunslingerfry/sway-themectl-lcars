# lcars-lowerdecks

Source: thelcars Lower Decks v26, with the PADD variant for blues (https://www.thelcars.com/colors.php, by Jim Robertus, under the site's own licence, https://www.thelcars.com/license/). `color`, `role`, the ship in `wallpaper`, and part of `geometry` are overridden; fonts and effects come from `lcars`.
Key names are the parent's: a colour key is a *slot* (`orange` = primary frame, `butterscotch` = secondary, `violet` = tertiary, `lilac` = quaternary, `almond` = label text, `barley` = sidebar warm block, `mauve` = decorative block, `periwinkle` = link, `slate` = dim/inactive, `red` = error, `mars` = urgent, `sunflower` = warning, `white` = body).
Black-on-fill contrast: a block fill carries black labels, so it should be at least 4.5:1 unless noted.

| Slot | Value | Palette name | Note |
|---|---|---|---|
| orange / frame_primary | #ff7700 | orange | listed |
| butterscotch / frame_secondary, focus | #ffaa44 | harvestgold | listed; focus is not listed, the secondary is used as in `lcars` |
| violet / frame_tertiary, hover | #ffcc99 | honey | listed; hover is a lighter step of the focus |
| lilac / frame_quaternary, text_dim | #cc5500 | pumpkin-pie | listed |
| almond, text_label | #ff9911 | daybreak | listed (text.onBlack) |
| barley, text_body | #ffeecc | butter | listed (body) |
| slate, inactive | #91550b | darkpumpkin | not listed; chosen for the inactive role |
| mars, urgent | #ff4400 | october-sunset | listed |
| red, error | #ff3500 | sunset-red | PADD list; close to urgent, the difference is that urgent pulses |
| white, active | #f3f3fc | starship-white | PADD list |
| periwinkle, link | #66ccff | arctic-ice | PADD list; no cool colour in the base palette |
| mauve | #7799dd | beta-blue | PADD list; closest decorative cool |
| sunflower, warning | #ffaa44 | harvestgold | **no analogue**: no separate yellow; shares the secondary colour |

Geometry: thelcars Lower Decks v26 scaled 0.8: 100 px elbow (80 here), inner radius 0.44 of it, and the wider 0.4 rem grout (7 px).
