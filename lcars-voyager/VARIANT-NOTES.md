# lcars-voyager

Source: thelcars Voyager v26 (https://www.thelcars.com/colors.php, by Jim Robertus, under the site's own licence, https://www.thelcars.com/license/). `color`, `role`, the ship in `wallpaper`, and part of `geometry` are overridden; fonts and effects come from `lcars`.
Key names are the parent's: a colour key is a *slot* (`orange` = primary frame, `butterscotch` = secondary, `violet` = tertiary, `lilac` = quaternary, `almond` = label text, `barley` = sidebar warm block, `mauve` = decorative block, `periwinkle` = link, `slate` = dim/inactive, `red` = error, `mars` = urgent, `sunflower` = warning, `white` = body).
Black-on-fill contrast: a block fill carries black labels, so it should be at least 4.5:1 unless noted.

| Slot | Value | Palette name | Note |
|---|---|---|---|
| orange / frame_primary | #ffbb33 | command-gold | listed |
| butterscotch / frame_secondary | #fb9004 | autumn-leaves | listed |
| violet / frame_tertiary | #55a7ff | andorian-blue | listed |
| lilac / frame_quaternary, text_dim | #828cad | silver | listed |
| focus | #2288ff | science-blue | listed |
| inactive, slate | #585a68 | smoke | listed |
| mars, urgent | #ff3300 | red-alert | listed |
| almond, text_label | #ffe1ca | pumpkin-seed | listed (text.onBlack) |
| white, text_body, active | #e6f2ff | frozen-pond | no body colour listed; lightest listed |
| barley | #cc9966 | flat-dark-earth | closest listed warm block |
| mauve | #74788b | pewter | closest listed neutral; rust (#994400) is too dark for black labels |
| periwinkle, link | #99ccff | frost | closest listed light blue |
| hover | #99ccff | frost | lighter step of the blue focus |
| red, error | #e98181 | salmon | closest listed red that is not the alert |
| sunflower, warning | #ffbb33 | command-gold | **no analogue**: no yellow other than the primary; warnings share the primary colour |

Geometry: thelcars Voyager v26 scaled 0.8: 100 px elbow (80 here), inner radius 0.44 of it.
