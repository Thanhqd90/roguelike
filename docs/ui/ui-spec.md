# UI spec: retro pixel style

The roguelike's own screens use a retro pixel style. The mock-ups in `mockups/` show the intended layout, colors and text for each screen: each one is a PNG screenshot (look at this first) plus the HTML source it was drawn from (read this for exact sizes and text). They are references, not code to ship: rebuild each screen as StepMania actors in the theme, matching the layout and style.

Normal Simply Love screens (song select outside runs, its options screens, gameplay outside runs) keep Simply Love's own look. Only roguelike screens use this style.

## Screens

| Mock-up | Screen | Notes |
| --- | --- | --- |
| `ModMenu.dc.html` | Options before a run | 7 options, locked "Set by the run" row, live preview and help panel |
| `Map.dc.html` | Run map | Branching nodes, selected song details, boss preview, curse status |
| `Shop.dc.html` | Shop | 2 power-ups, services, reroll with rising price, detail panel, timer |
| `Boss.dc.html` | Boss fight overlay | Boss banner and song progress, attack warning, counter meter, boss card |
| `Results.dc.html` | Song results run panel | Payout steps in order, hearts, power-ups that fired |
| `Summary.dc.html` | Run summary | Totals, build, song table, achievement popup, retry options |
| `Achievements.dc.html` | Achievements | Grid of 10 plus 2 secrets, detail panel with progress |

## Canvas

- Mock-ups are drawn at 1280×720. Scale positions and sizes to the theme's screen size (`_screen.w` and `_screen.h`) rather than hard-coding pixels.
- Every screen has a top bar (76 px tall at 1280×720) and a bottom prompt bar (56 px).

## Colors

| Role | Hex |
| --- | --- |
| Background | `#1A1C2C` |
| Bars (top and bottom) | `#14152A` |
| Panel | `#262B44` |
| Panel border | `#566C86` |
| Divider and empty slots | `#333C57` |
| Text | `#F4F4F4` |
| Muted text | `#94B0C2` |
| Gold (coins, selection, rare) | `#FFCD75`, shadow `#EF7D57` |
| Cyan (uncommon, Fantastic, focus) | `#73EFF7`, deep `#41A6F6` |
| Red (hearts, bosses, damage) | `#EF4F6A`, text `#FF7A8A`, deep `#B13E53` |
| Green (good news, heals, synergy) | `#A7F070` |
| Purple (curses) | `#B5A0F0` |

Rarity colors: common `#94B0C2`, uncommon `#73EFF7`, rare `#FFCD75`.
Judgment colors: Fantastic `#73EFF7`, Excellent `#FFCD75`, Great `#A7F070`, Decent `#B5A0F0`, Miss `#FF7A8A`.

## Fonts

- Headings and numbers: Press Start 2P.
- Body text: Pixelify Sans.
- Both are free fonts under the SIL Open Font License. StepMania needs bitmap fonts, so they have to be converted into StepMania's font format (a texture page plus an `.ini`) at the sizes the screens use.
- Keep body text at least 16 px at 1280×720 so it stays readable on a TV.

## Pixel style rules

- No rounded corners anywhere.
- Panels have a hard 4 px border drawn on all four sides, leaving the corners notched (the mock-ups use four offset shadows for this).
- The selected item has a gold border and a darker gold fill (`#3A3420`); a small pixel arrow points at it.
- Buttons have a 4 px solid shadow underneath instead of a gradient.
- Meters (timer, counter, Gauge pressure, achievement progress) are rows of separate blocks, not smooth bars.

## Pixel icons

Each icon is drawn on a tiny grid and scaled up with nearest-neighbor filtering. `#` is a filled pixel.

Heart (9×8):

```
.##...##.
####.####
#########
#########
.#######.
..#####..
...###...
....#....
```

Coin (8×8; outer gold, center stripe orange):

```
..####..
.######.
###oo###
###oo###
###oo###
###oo###
.######.
..oooo..
```

Arrow, pointing up (7×7); rotate it for the other directions:

```
...#...
..###..
.#####.
#######
..###..
..###..
..###..
```

Trophy (9×8):

```
..#####..
#########
#.#####.#
..#####..
....#....
....#....
..#####..
..#####..
```

## Prompt bar

Every roguelike screen shows its controls in the bottom bar, as pixel arrow keycaps plus a short label, matching the mock-ups. The Back button appears as a `BACK` keycap.
