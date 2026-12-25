# Balance simulator: Beta 0.1 vs 0.2

`lua5.1 tools/sim/sim.lua [runs]` plays seeded runs through the real run logic (Scripts/Roguelike/) with made-up players and prints the tables below. It changes no game numbers. Each row is 300 runs; "0.1" replays the same seeds with Beta 0.1's prices (20 / 45 / 80), payouts (18 down to 5), no free power-up on Standard and no Upgrade service.

**How the made-up players play:** a profile sets an average score and how many hearts a song at the band's floor costs; each meter higher costs half as much again, bosses 60% more, elites 30% more. They always take a shop over an event or rest stop, pick songs at random, buy the **cheapest** power-up that fits while a slot is open, heal in the shop at 2 hearts or less, take free power-ups when a slot is open, use the shop's Upgrade (0.2 only) whenever their slots are full and they can pay, leave events and never sell. Battery, band 9–11, elites on, the full power-up pool, no heat.

The heart losses are a guess, not measured play, so trust the coin and power-up columns more than "Won". "Solid, no losses" never loses a heart: it shows what a whole run gives at a 95% average.

| Mode · player · rules | Won | Stages | Coins earned | Coins left | Start | Bought | Free | Held at each boss | Shops with no buy |
|---|---|---|---|---|---|---|---|---|---|
| quick · casual · 0.1 | 1% | 1.8 | 20 | 18 | 1.0 | 1.2 | 0.3 | 2.7 / 4.4 | 39% |
| quick · casual · 0.2 | 1% | 1.8 | 25 | 16 | 1.0 | 1.7 | 0.2 | 3.4 / 5.0 | 15% |
| quick · solid · 0.1 | 28% | 3.1 | 54 | 35 | 1.0 | 2.3 | 0.7 | 3.5 / 4.8 | 14% |
| quick · solid · 0.2 | 30% | 3.2 | 70 | 33 | 1.0 | 2.9 | 0.5 | 4.1 / 5.0 | 5% |
| quick · strong · 0.1 | 87% | 4.8 | 107 | 90 | 1.0 | 2.9 | 1.0 | 4.0 / 5.0 | 3% |
| quick · strong · 0.2 | 89% | 4.8 | 133 | 73 | 1.0 | 3.4 | 0.5 | 4.6 / 5.0 | 1% |
| quick · solid, no losses · 0.1 | 100% | 5.0 | 98 | 87 | 1.0 | 3.0 | 1.1 | 3.9 / 5.0 | 3% |
| quick · solid, no losses · 0.2 | 100% | 5.0 | 123 | 68 | 1.0 | 3.4 | 0.7 | 4.5 / 5.0 | 1% |
| standard · casual · 0.1 | 0% | 1.9 | 20 | 10 | 0.0 | 0.5 | 0.2 | 1.2 / 3.3 / 5.0 | 83% |
| standard · casual · 0.2 | 0% | 2.0 | 27 | 9 | 1.0 | 1.1 | 0.2 | 3.2 / 5.0 / 5.0 | 49% |
| standard · solid · 0.1 | 11% | 4.2 | 70 | 31 | 0.0 | 1.6 | 0.8 | 1.9 / 4.5 / 4.9 | 57% |
| standard · solid · 0.2 | 15% | 4.6 | 102 | 27 | 1.0 | 2.6 | 0.5 | 4.3 / 5.0 / 5.0 | 14% |
| standard · strong · 0.1 | 78% | 8.9 | 204 | 170 | 0.0 | 3.4 | 1.5 | 3.2 / 5.0 / 5.0 | 12% |
| standard · strong · 0.2 | 85% | 9.3 | 259 | 95 | 1.0 | 3.5 | 0.5 | 4.9 / 5.0 / 5.0 | 2% |
| standard · solid, no losses · 0.1 | 100% | 10.0 | 196 | 176 | 0.0 | 3.5 | 1.7 | 2.6 / 5.0 / 5.0 | 17% |
| standard · solid, no losses · 0.2 | 100% | 10.0 | 245 | 79 | 1.0 | 3.5 | 0.8 | 4.8 / 5.0 / 5.0 | 2% |

Columns: **Coins earned** is song pay and interest (Coins left also counts start coins, skipped rewards and Second Wind). **Start** is power-ups held at the start. **Bought** and **Free** are power-ups bought in shops and taken from elite and boss rewards. **Held at each boss** is power-ups held going into each boss fight, for runs that got there. **Shops with no buy** is the share of shops where nothing was bought while a slot was open.

## Buying styles

The same runs on Standard with Beta 0.2's rules and three ways of buying: **greedy** (the cheapest thing that fits, as above), **saver** (from stage 3 on, only uncommons and rares) and **swapper** (greedy, and with full slots it sells its cheapest common for an uncommon or rare it can afford, as the shop swap allows). All three use Upgrade when their slots are full.

| Player · style | Won | Coins left | Bought | Swaps | Upgrades | Held at the end | Uncommon or rare at the end |
|---|---|---|---|---|---|---|---|
| solid · greedy | 15% | 27 | 2.6 | 0.0 | 0.9 | 4.0 | 1.4 |
| solid · saver | 12% | 38 | 1.5 | 0.0 | 0.3 | 3.3 | 1.7 |
| solid · swapper | 15% | 26 | 3.2 | 0.5 | 0.5 | 4.1 | 1.6 |
| strong · greedy | 85% | 95 | 3.5 | 0.0 | 3.5 | 5.0 | 4.3 |
| strong · saver | 81% | 137 | 2.4 | 0.0 | 1.7 | 4.8 | 4.5 |
| strong · swapper | 86% | 99 | 5.3 | 1.8 | 1.9 | 5.0 | 4.5 |
| solid, no losses · greedy | 100% | 79 | 3.5 | 0.0 | 3.8 | 4.9 | 4.5 |
| solid, no losses · saver | 100% | 125 | 2.5 | 0.0 | 1.8 | 5.0 | 4.8 |
| solid, no losses · swapper | 100% | 81 | 5.6 | 2.0 | 2.0 | 4.9 | 4.6 |

## What it says

1. **Early shops work now.** On Standard a solid player bought nothing in 57% of shops in 0.1; in 0.2 it's 14%. The free start power-up plus cheaper commons means a build starts on stage 1 instead of stage 3 or 4.
2. **Slots fill before the money runs out.** A player who buys the cheapest thing every time has all 5 slots full by the second boss even in 0.1, and nearly full by the first in 0.2.
3. **Upgrade gives late coins a use.** Without it, a strong player ended a Standard run with about 260 coins unspent. With it (40 coins), about 95–135, and their build ends with 4 or more uncommons and rares instead of 1. At 40 or 50 the leftover coins barely change (a cheaper Upgrade just runs out of commons to turn sooner); what changes is how much of the build ends up uncommon or rare. It was first tried at 60, then 45.
4. **Free rewards still go to waste late** when slots are full, unless the player sells one on the spot (Free drops from about 1.7 to 0.8 a run on Standard).

## Questions for you

- Is the 5-slot cap what felt limiting? A 6th slot (from a level-up or a boss) changes a settled rule, so it waits for your call.

## Song Path and run difficulty (2026-12-24)

`lua5.1 tools/sim/songpath.lua [runs]` plays 300 Song Path runs per row with the same players and heart model as above (band 9–11, Battery), picking always the lowest meter offered (easy), any song (random) or always the highest (hard), and Roguelike runs for comparison. "Close" means the run dropped to 2 hearts or less at some point (before a song's heal).

| Mode | Player | Picks | Won | Songs started at full hearts | Wins that got close | Most losses end on |
|---|---|---|---|---|---|---|
| Quick | Solid | easy | 67% | 76% | 80% | stage 3, the mini boss (71%) |
| Quick | Solid | hard | 54% | 73% | 91% | stage 3 (59%) |
| Quick | Casual | easy | 16% | 81% | 98% | stage 3 (71%) |
| Standard | Solid | easy | 57% | 75% | 91% | stage 4, the first mini boss (67%) |
| Standard | Solid | random | 51% | 71% | 91% | stage 4 (55%) |
| Standard | Solid | hard | 40% | 68% | 97% | stage 4 (42%) |
| Standard | Casual | easy | 10% | 80% | 100% | stage 4 (66%) |
| Standard | Strong | any | 94–97% | 77–79% | 39–59% | stage 4 |

Roguelike runs, same players:

| Mode | Player | Won | Songs started at full hearts | Most losses end on |
|---|---|---|---|---|
| Quick | Solid | 32% | 49% | stage 3 (41%) |
| Standard | Solid | 14% | 40% | stage 4 (30%) |
| Standard | Casual | 0% | 46% | stage 2 (30%) |
| Standard | Strong | 85% | 52% | stage 8 (20%) |

What this says:

- **Song Path's songs between bosses rarely matter.** Three songs in four start at full hearts: the heal of 2 after each song tops the 4-heart start right back up, so there's little to lose until the boss.
- **The first mini boss is a wall.** It plays at the top of the band, so 55–70% of lost Song Path runs end on it. Runs cruise, then drop all at once.
- **Easy is always the best pick.** Hard songs cost more hearts and give nothing back in Song Path, so the safest choice wins most (solid: 57% Easy vs 40% Hard in Standard). Choosing is only about which songs you like.
- **Roguelike runs are much harder than Song Path** for the same player: a solid player wins 14% of Standard Roguelike runs against 51–57% of Standard Song Path runs. For a casual mode, Standard may be harsh.
- **Caveat: the heart model is a guess** (hearts lost per song grow with the meter, bosses cost 1.6 times as much). The run history players already save (history.json: each song's meter and hearts lost) would calibrate it.

### What changed after it (2026-12-24)

Two changes were picked from this, simulated old against new (400 runs a row, `OLD_RULES=1` gives the old rules):

- **Song Path heals by label:** Easy 1 heart, Normal 2, Hard and bosses 3. Solid Standard Song Path now wins Easy 51%, any 53%, Hard 49%: the pick no longer decides the run. It doesn't fix the shape: Hard pickers still start 81–91% of songs at full hearts, and the first mini boss still ends most lost runs.
- **Standard Roguelike starts with 5 hearts** (110% on Gauge). Solid players win 21% (was 14%), strong 91% (was 85%); casual players still almost never win (0%, but they reach stage 2.5 on average instead of 2.0).

Not built yet, still options for the mini boss wall: a heal that lands on full hearts grows the cap instead, or an extra heal on the stage before each boss.

## Calibrating from real runs

From Beta 0.2, each run in a player's history.json (Save/LocalProfiles/<profile>/Roguelike/) keeps a short line per song: stage, kind, meter, score, life lost, cleared, misses, and a boss's knockout and parries. Runs from 0.1 have only totals.

`lua5.1 tools/sim/calibrate.lua <history.json> [more ...]` fits the heart model above to those songs: the "misses" and score that match best, the closest player profile, a table of hearts lost against the fitted model by kind and meter, and how far bosses and elites sit from the model's 1.6x and 1.3x. `--selftest [profile] [runs]` fits simulated runs instead, to check the fit.

Self-test, 200 Standard runs of the solid profile (misses 0.80): the fit gives 0.76 and names solid. It reads a little low because Shield, Iron and the like take hearts off after the model's losses; real runs do the same, so a fitted number is what a player loses after their power-ups.

## Song Path's mini boss wall: three fixes tried (2026-12-24)

`WALL=1 lua5.1 tools/sim/songpath.lua 300` (add `WALL_ONLY=<fix>` for one fix's rows) plays Song Path with the 0.2 rules ("now") and with each fix. None of them is in the game.

- **cap:** a heal that lands on full hearts adds a max heart instead (once a song, up to 8).
- **cap, Hard only:** the same, but only for Hard songs and bosses.
- **breather:** the stage before each boss heals 1 more heart.

Won, Standard Song Path, 300 runs a row:

| Player | Picks | Now | Cap | Cap, Hard only | Breather |
|---|---|---|---|---|---|
| Casual | easy | 5% | 17% | 8% | 9% |
| Casual | random | 3% | 21% | 9% | 6% |
| Casual | hard | 4% | 21% | 21% | 4% |
| Solid | easy | 50% | 81% | 59% | 56% |
| Solid | random | 53% | 88% | 71% | 55% |
| Solid | hard | 51% | 89% | 89% | 52% |

Quick Song Path follows the same pattern (solid: now 59–61%, cap 82–85%; casual: now 11–13%, cap 25–32%).

What it says:

- **Breather barely helps.** About 80% of songs already start at full hearts, so one more heart before the boss is usually wasted.
- **Cap works.** Clean play builds a cushion: songs started at full hearts drop from about 80% to 40–50%, and casual players win 4–5 times as often. Solid players then win most Standard runs (81–89%), and fewer wins come down to the last hearts (about 45% instead of 90%).
- **Cap, Hard only, flips the pick.** Hard becomes the clear best choice (solid: 89% against 59% for Easy), the mirror of 0.1, where Easy was best.

**Built (cap, every song, up to 8): see below.** Recommendation was: cap, for every song. Song Path is the relaxed mode, and this mode is for casual players: cap lets them get past the first mini boss without changing how songs are picked. If solid players' 81–89% feels too easy, the cap could stop at 6 hearts instead of 8 (not simulated yet).

Built in the game after this, as recommended: Song Path's full-hearts heals add a max heart (`songsOverflow` in RunState.HeartAmounts). `lua5.1 tools/sim/songpath.lua` now plays it by default (`OLD_RULES=1` turns it off along with 0.2's other changes); its "cap" rows above are what the game does now.
