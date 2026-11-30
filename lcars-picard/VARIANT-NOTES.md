# lcars-picard

Source: thelcars Picard v27 (https://www.thelcars.com/colors.php, by Jim Robertus, under the site's own licence, https://www.thelcars.com/license/). `color`, `role`, the ship in `wallpaper`, and part of `geometry` are overridden; fonts and effects come from `lcars`.
Key names are the parent's: a colour key is a *slot* (`orange` = primary frame, `butterscotch` = secondary, `violet` = tertiary, `lilac` = quaternary, `almond` = label text, `barley` = sidebar warm block, `mauve` = decorative block, `periwinkle` = link, `slate` = dim/inactive, `red` = error, `mars` = urgent, `sunflower` = warning, `white` = body).
Black-on-fill contrast: a block fill carries black labels, so it should be at least 4.5:1 unless noted.

| Slot | Value | Palette name | Note |
|---|---|---|---|
| orange / frame_primary | #6d748c | primary-gray | listed; black text 4.5:1 |
| butterscotch / frame_secondary | #52596e | medium-dark-gray | listed; black text only 3.0:1 (the palette is dark by nature) |
| violet / frame_tertiary, almond, text_label | #9ea5ba | light-gray | listed |
| lilac / frame_quaternary, text_dim | #37a6d1 | blue | **no quaternary listed**: the accent blue is used |
| focus, periwinkle, link | #41c4f7 | bright-blue | listed |
| inactive | #2f3749 | dark-gray | listed |
| slate | #52596e | medium-dark-gray | **deviates**: `slate` is dim text and border on black in the frame, dark-gray is 1.8:1 there; only the `inactive` role keeps dark-gray |
| mars, urgent | #e7442a | orange-red | listed |
| white, active | #f3f4f7 | starlight | listed |
| text_body, hover, barley | #d2d5df | ghost-gray | text_body listed; barley and hover are the closest light neutral |
| mauve | #2a7193 | medium-dark-blue | closest listed decorative; 3.9:1 |
| red, error | #ff6753 | light-orange-red | closest listed |
| sunflower, warning | #ff977b | pale-orange-red | **no analogue**: there is no yellow; warning, error, and urgent form one orange-red ramp (pale, light, full) |

Geometry: thelcars Picard v27 scaled 0.8 to this frame's 192 px sidebar: 22 px bars, an 80 px elbow (64 here) whose inner radius equals the outer, so the corner reads as a rounded tab, and an 8 px stripe on the outer edge of every plain sidebar block (the 12 px stripe of Picard's rectangular buttons).
