# lcars-padd

Source: thelcars Lower Decks v26 PADD variant (https://www.thelcars.com/colors.php, by Jim Robertus, under the site's own licence, https://www.thelcars.com/license/); warning from the Lower Decks set and error from the `lcars` theme, see the table. `color`, `role`, the ship in `wallpaper`, and part of `geometry` are overridden; fonts and effects come from `lcars`.
Key names are the parent's: a colour key is a *slot* (`orange` = primary frame, `butterscotch` = secondary, `violet` = tertiary, `lilac` = quaternary, `almond` = label text, `barley` = sidebar warm block, `mauve` = decorative block, `periwinkle` = link, `slate` = dim/inactive, `red` = error, `mars` = urgent, `sunflower` = warning, `white` = body).
Black-on-fill contrast: a block fill carries black labels, so it should be at least 4.5:1 unless noted. Ratios below are black text on the fill.

| Slot | Value | Contrast | Note |
|---|---|---|---|
| orange / frame_primary | #5588ee | 6.1 | alpha-blue |
| butterscotch / frame_secondary, text_dim | #7799dd | 7.4 | beta-blue |
| violet / frame_tertiary, periwinkle / link | #66ccff | 11.6 | arctic-ice |
| lilac / frame_quaternary, slate | #455580 | 2.9 | night-rain; low-emphasis and borders |
| almond, text_label, hover | #99ccff | 12.4 | arctic-snow |
| barley, focus | #88eeff | 15.7 | radioactive |
| mauve, inactive | #344470 | 2.2 | night-cloud |
| white, text_body, active | #f3f3fc | 19.0 | starship-white |
| mars / urgent | #ff3500 | 5.8 | sunset-red |
| sunflower / warning | #ffaa44 | - | **deviates**: Lower Decks harvestgold, the set has no yellow |
| red / error | #cf4f4f | - | **deviates**: the `lcars` red |

Geometry: a full quarter-circle elbow (outer radius = sidebar width), for the look of a handheld screen.
