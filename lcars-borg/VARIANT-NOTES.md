# lcars-borg

Every colour here is an estimate. No source publishes values sampled from Borg screens; green and white on black are attested in prose (Memory Alpha: Borg cube, Regeneration alcove; Ex Astris Scientia), and one complete fan palette exists: the `borg` example theme in https://github.com/janos97/lcars, which this theme starts from; that repository's licence was not established. The mauve slot is from thelcars (https://www.thelcars.com/colors.php, by Jim Robertus, under the site's own licence, https://www.thelcars.com/license/). `color`, `role`, `palette`, and part of `geometry` are overridden; fonts and effects come from `lcars`.
Key names are the parent's: a colour key is a *slot* (`orange` = primary frame, `butterscotch` = secondary, `violet` = tertiary, `lilac` = quaternary, `almond` = label text, `barley` = sidebar warm block, `mauve` = decorative block, `periwinkle` = link, `slate` = dim/inactive, `red` = error, `mars` = urgent, `sunflower` = warning, `white` = body).
Contrast is black text on the fill; a block fill should reach 4.5:1.

| Slot | Value | Contrast | Note |
|---|---|---|---|
| orange / frame_primary | #33cc66 | 10.0 | janos97 primary; the display green |
| butterscotch / frame_secondary, almond, text_label | #66ff99 | 16.3 | janos97 tertiary; bright highlight green |
| violet / frame_tertiary, barley | #88aa88 | 8.2 | janos97 secondary; grey-green |
| lilac / frame_quaternary, slate, text_dim | #557755 | 4.2 | janos97 muted; low-emphasis blocks and dim text |
| white, text_body, hover | #b6ffb0 | 17.9 | janos97 fg |
| active | #ffffff | 21.0 | janos97 active; Memory Alpha gives alcove displays as green and white |
| periwinkle / link, focus | #ccff66 | 18.1 | janos97 accent; Memory Alpha describes the cube's light as yellow-green |
| mauve | #33cc99 | 10.2 | thelcars.com LCARS green, a cooler decorative block |
| red / error | #ff4444 | 6.2 | janos97 alert; red is attested on power conduits |
| mars / urgent | #ff2200 | 5.5 | **deviates**: the `lcars` mars kept for red alert |
| sunflower / warning | #ffcc33 | 13.9 | **deviates**: no source shows amber on Borg displays; chosen so a warning differs from focus |
| inactive | #2a332a | 1.6 | **deviates**: a dark green-grey for meter tracks; no source |

Structure: a design choice, not measured. The `conduit` token replaces the flat frame with exposed ductwork in dark metal (`role.conduit`). Header, footer, and each sidebar spine carry a large duct that runs through and a small duct beside it laid in sections with flanged ends. Flex hoses leave the large duct at saddle fittings, run alongside it in a lane on either side, and either rejoin it or stop open. The frame's green shows only as light: at cut ends, and leaking from one side or the other of some joints, each breathing at its own pace. Text sits on plates, and every sidebar block is a bare screen, a dark outlined panel joined to the spine by a short flex duct. Bars are 36 px and the sidebar 244 px to make room.

Wording: `labels` replaces the frame text (UNIMATRIX 01, GRID 03, SPECIES 5618, and the clock as Unix time), and `relabel` renames block titles to whole words (COMPUTATION, MEMORY, HEAT, INDICATORS, WAVEFORMS, and so on).

Tribute card: `assets/tribute.jpg` in this directory replaces the parent's photo when present (then `sway-themectl apply lcars-borg` to rebuild the view). None is shipped.

Not done, for lack of a source with a clear licence: Borg circular glyphs as decoration (the CTAN `circularglyphs` package, LPPL, is the best-documented reconstruction).

Load and alerts: the `Surge` singleton turns the one-minute load into flow and pressure. Pulses of light travel the frame from the top-left corner and lift each leak and open mouth as they pass, one slow pulse at rest and up to four fast ones at full load; every leak strengthens and more fittings leak. Past twice oversubscribed, more screens stutter and more often. During a red alert all conduit light turns to the urgent colour.
