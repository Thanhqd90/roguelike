# New bosses and attack categories (proposal)

Status: all five approved. Built so far: fight attacks (in The Leech's list and added to Static, The Hydra and The Wall), The Leech, The Wall and the 4 new combos. The Wall keeps the top of the band: Heavy is fewer, longer attacks and 10 points more HP. The Leech's Thick Hide also takes 10 points off its HP, after a knockout simulation of every boss (it was far the hardest at the planned numbers). The mod probe is built (Gameplay.lua, BossFight.Probe): an empty file at Save/Roguelike-modprobe.txt makes run songs throw the 16 untried mods in turn. Next: its results, then The Acrobat, Clockwork and The Puppeteer, then new mods for Hard songs and elites.

## Where things stand

11 bosses: 7 that can be a mini boss or a final boss, 4 final only. Their 33 attacks fall into 8 families, one per boss:

| Family | Boss | Engine mods used |
| --- | --- | --- |
| Visibility | Ghost | Hidden, Sudden, Dark, Stealth, RandomVanish |
| Wobble | Tornado | Drunk, Tornado, Tipsy, Zigzag, RandomSpeed |
| Tempo and view | DJ Rewind | speed, Reverse, Tilt/Skew, Boost, Brake, Boomerang |
| Size | The Perfectionist | Mini, Blink, PulseOuter |
| Columns | Mirror Twins | Invert, Reverse, Split, Alternate, Cross |
| Bounce | Captain Swell | Wave, Bumpy, Beat, Expand |
| Spin | The Jester | Dizzy, Confusion, Twirl |
| Combos | Static, Vertigo, Conductor, Hydra | pairs of the above |

Every attack is an arrow mod. Nothing attacks the boss fight itself (the counter meter and boss HP), and nothing touches the many ITGmania mods we don't use yet.

## Unused engine mods worth having

ITGmania's PlayerOptions has about 40 visual mods the bosses never touch. The useful ones fall into four new families:

| Family | Mods | What the player sees |
| --- | --- | --- |
| **Tumble** | ConfusionX, ConfusionY, Roll | Arrows flip end over end, or spin like a coin, as they rise |
| **Shapes** | Square, Digital, Sawtooth, Bounce | Arrows travel in hard steps, saw teeth or bounces instead of smooth curves |
| **Depth** | DrunkZ, TornadoZ, BeatZ, Space | Arrows swing toward and away from the camera, growing and shrinking |
| **Formation** | MoveX per column, Tiny, Centered, Xmode | Columns slide to new spots, squeeze together, or the receptors drift to the middle of the screen |

Two more are possible but harsh, so they'd be final only, if used at all: **Blind** (no judgment text or combo) and **VisualDelay** (arrows drawn slightly late, so you play by ear).

**Engine risk:** none of these has been set mid-song in a run yet. ITG's marathon courses proved the old mods; these newer ones go through the same mechanism, but CLAUDE.md asks for a small test first. That would be a hidden **mod probe**: a debug song option that throws each new mod for 4 seconds in turn, writing a log line for each. You'd play one song and tell me which looked right, which did nothing and which looked broken.

## A new kind of attack: fight attacks

Attacks on the boss fight instead of the arrows. They're plain Lua (no engine risk, fully testable), they don't count toward the 3-visual-effect limit, and they make boss HP matter more:

- **Jam:** the counter meter can't fill while it lasts.
- **Siphon:** each Miss while it lasts heals the boss 10 HP.
- **Guard:** counter hits deal half damage while it lasts (parries still deal full).

They'd show on the boss card like any attack (warning, chip, timer), in a different color from arrow attacks. Songs that aren't boss songs never throw them, since those songs have no HP.

## Combos from mods we already use

The final-only bosses' combo attacks pair two proven mods. More of these cost no engine risk:

| Combo | Mods | Feel |
| --- | --- | --- |
| Spotlight | Hidden + Sudden | Only a strip in the middle of the screen shows arrows |
| Seasick | Drunk + Wave | Side to side and up and down at once |
| Whiplash | Brake + Reverse | The scroll flips and the arrows crawl in |
| Funhouse | Mini + Expand | Small arrows that speed up and slow down |

## New bosses

Five new characters, each with its own portrait (12x12, like the others), taunt and twist. With them the roster is 16: 10 that can be a mini boss or a final boss, 6 final only.

| Boss | Can be | Attacks | Twist | Needs the probe |
| --- | --- | --- | --- | --- |
| **The Leech**: a polite parasite | Mini or final | Jam, Siphon, Guard, Dark, Fade | **Thick Hide:** counter hits deal half damage (parries full), so knocking it out takes clean attacks | No |
| **The Wall**: big and slow | Final only | Spotlight, Seasick, Whiplash, Funhouse (few but long: every 24 s, 1.5x length) | **Heavy:** the chart is 1 meter above your band when your songs have one; attacks come half as often | No |
| **The Acrobat**: a show-off | Mini or final | Somersault (ConfusionX), Coin Flip (ConfusionY), Barrel Roll (Roll), Twirl | **Big Finish:** the scroll flips for the final 16 seconds (like Blackout, but Reverse) | Yes |
| **Clockwork**: a wind-up toy | Mini or final | Tick (Square), Staircase (Digital), Ratchet (Sawtooth), Pendulum (Bounce) | **Overwound:** attacks come 25% more often but are 25% shorter | Yes |
| **The Puppeteer**: pulls the strings | Final only | Tangle (two columns slide past each other), Marionette (Centered + Bounce), Squeeze (Tiny + Brake) | **Strings:** the columns drift a little out of place all song | Yes |

The Wall is the one the design already planned ("a chart from band +2; few attacks"). Since bosses now sit at the top of the band, Heavy uses band +1 and falls back to the top of the band when no harder chart is left.

Hard songs and elites could also add a few of the new mild mods (Square, Bounce, DrunkZ) to their attack list, for variety outside boss fights.

## What else changes

- **Collection:** Bosses tab goes from 11 to 16 (the total "N of 58 seen" grows to 63).
- **Boss Hunter** asks for 5 different bosses; it stays at 5.
- **Final boss pick** on run setup lists all 16.
- **Placement:** a final is final-only with the same chance as now, 6 in 16 instead of 4 in 11. Mini bosses draw from the 10.
- **Seeds:** adding bosses changes which boss a seed draws. Seeds shared from Beta 0.1 would give different bosses (the rest of the map stays the same).

## Suggested order

1. **No engine risk:** fight attacks, The Leech, the 4 new combos and The Wall. Tests, stand-in and simulator, then an in-game check.
2. **The mod probe:** one song in the game; you tell me what works.
3. **After the probe:** The Acrobat, Clockwork and The Puppeteer, using only the mods that passed. Any mod that fails gets swapped for a proven one.
