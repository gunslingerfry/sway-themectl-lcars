# lcars-borg

The greens here are measured from stills of Borg displays as they appear on screen. Each was taken from a screencap by reducing the lit part of the display to its nine commonest colours and reading off the one that plays the part named. Nothing of the stills is included in the set: only the colour values. Stills are compressed and graded, so each value is true to that frame and no closer. `color`, `role`, `labels`, `relabel`, the ship in `wallpaper`, part of `geometry`, and the `shift` effect are overridden; fonts and the other effects come from `lcars`.
Key names are the parent's: a colour key is a *slot* (`orange` = primary frame, `butterscotch` = secondary, `violet` = tertiary, `lilac` = quaternary, `almond` = label text, `barley` = sidebar warm block, `mauve` = decorative block, `periwinkle` = link, `slate` = dim/inactive, `red` = error, `mars` = urgent, `sunflower` = warning, `white` = body).
Contrast is against black, which is what these colours are drawn on in this theme. Text should reach 4.5:1.

| Slot | Value | Contrast | Measured from |
|---|---|---|---|
| orange / frame_primary | #2dd35c | 10.6 | Voyager "Drone" (5x02), frame 573: the lit lines of the round display behind the drone |
| lilac / frame_quaternary, slate, text_dim | #119431 | 5.3 | the same display: the body of its lines |
| butterscotch / frame_secondary, almond, text_label | #92f0a9 | 15.3 | Picard "The Impossible Box" (1x06), frame 641: the cube's holographic schematic |
| white, text_body, hover, text_on_block | #bff9d4 | 17.7 | the same schematic: its highlights |
| violet / frame_tertiary, barley | #92b795 | 9.4 | The Next Generation "Q Who" (2x16), frame 202: the pale highlights of the console the drone has taken over |
| active | #e8fbdb | 19.3 | Voyager "Dark Frontier" (5x15), frame 1443: the centres of the circle glyphs on a cube wall panel |
| periwinkle / link, focus | #abc365 | 10.7 | the same panel: its yellow-green accents |
| mauve | #33e292 | 12.4 | Voyager "Drone", frame 321: the lit wall strips |
| mars / urgent, red / error | #f8100b | 5.1 | First Contact (1996), a frame of two drones aboard the Enterprise-E: the lit core of the nearer drone's red eyepiece laser. The red fields of a First Contact poster measure the same within a few units. |
| sunflower / warning | #ffcc33 | 13.9 | **not measured**: no still shows amber on a Borg display; chosen so a warning differs from focus |
| inactive | #2a332a | 1.6 | **not measured**: a dark green-grey for meter tracks |

The numbered frames are from TrekCore's screencap galleries (voy.trekcore.com, tng.trekcore.com, picard.trekcore.com), where each episode's album numbers them. The First Contact frame came without a frame number. What the stills agree on, across four productions: Borg displays are green on near-black, with a pale mint for highlights and a yellow-green for emphasis, and the one red is the drones' laser. A saturated lime, which fan palettes often use, is in none of them.

Structure: a design choice, not measured. The `conduit` token replaces the flat frame with exposed ductwork in dark metal (`role.conduit`). Header, footer, and each sidebar spine carry a large duct that runs through and a small duct beside it laid in sections with flanged ends. Flex hoses leave the large duct at saddle fittings, run alongside it in a lane on either side, and either rejoin it or stop open. The frame's green shows only as light: at cut ends, and leaking from one side or the other of some joints, each breathing at its own pace. Text sits on plates, and every sidebar block is a bare screen, a dark outlined panel joined to the spine by a short flex duct. Bars are 36 px and the sidebar 244 px to make room.

Wording: `labels` replaces the frame text (UNIMATRIX 01, GRID 03, SPECIES 5618, and the clock as Unix time), and `relabel` renames block titles to whole words (COMPUTATION, MEMORY, HEAT, INDICATORS, WAVEFORMS, and so on).

Tribute card: `assets/tribute.jpg` in this directory replaces the parent's photo when present (then `sway-themectl apply lcars-borg` to rebuild the view). None is shipped.

Not done, for lack of a source with a clear licence: Borg circular glyphs as decoration (the CTAN `circularglyphs` package, LPPL, is the best-documented reconstruction).

Load and alerts: the `Surge` singleton turns the one-minute load into flow and pressure. Pulses of light travel the frame from the top-left corner and lift each leak and open mouth as they pass, one slow pulse at rest and up to four fast ones at full load; every leak strengthens and more fittings leak. Past twice oversubscribed, more screens stutter and more often. During a red alert all conduit light turns to the urgent colour.
