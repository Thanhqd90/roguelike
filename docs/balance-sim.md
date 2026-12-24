# Balance simulator: Beta 0.1 vs 0.2

`lua5.1 tools/sim/sim.lua [runs]` plays seeded runs through the real run logic (Scripts/Roguelike/) with made-up players and prints the table below. It changes no game numbers. Each row is 300 runs; "0.1" replays the same seeds with Beta 0.1's prices (20 / 45 / 80), payouts (18 down to 5) and no free power-up on Standard.

**How the made-up players play:** a profile sets an average score and how many hearts a song at the band's floor costs; each meter higher costs half as much again, bosses 60% more, elites 30% more. They always take a shop over an event or rest stop, pick songs at random, buy the **cheapest** power-up that fits while a slot is open, heal in the shop at 2 hearts or less, take free power-ups when a slot is open, leave events and never sell. Battery, band 9–11, elites on, the full power-up pool, no heat.

The heart losses are a guess, not measured play, so trust the coin and power-up columns more than "Won". "Solid, no losses" never loses a heart: it shows what a whole run gives at a 95% average.

| Mode · player · rules | Won | Stages | Coins earned | Coins left | Start | Bought | Free | Held at each boss | Shops with no buy |
|---|---|---|---|---|---|---|---|---|---|
| quick · casual · 0.1 | 1% | 1.8 | 20 | 18 | 1.0 | 1.2 | 0.3 | 2.7 / 4.4 | 39% |
| quick · casual · 0.2 | 1% | 1.8 | 25 | 18 | 1.0 | 1.7 | 0.2 | 3.4 / 5.0 | 15% |
| quick · solid · 0.1 | 28% | 3.1 | 54 | 35 | 1.0 | 2.3 | 0.7 | 3.5 / 4.8 | 14% |
| quick · solid · 0.2 | 30% | 3.2 | 70 | 49 | 1.0 | 2.9 | 0.5 | 4.1 / 5.0 | 5% |
| quick · strong · 0.1 | 87% | 4.8 | 107 | 90 | 1.0 | 2.9 | 1.0 | 4.0 / 5.0 | 3% |
| quick · strong · 0.2 | 89% | 4.8 | 135 | 122 | 1.0 | 3.4 | 0.5 | 4.6 / 5.0 | 1% |
| quick · solid, no losses · 0.1 | 100% | 5.0 | 98 | 87 | 1.0 | 3.0 | 1.1 | 3.9 / 5.0 | 3% |
| quick · solid, no losses · 0.2 | 100% | 5.0 | 124 | 117 | 1.0 | 3.4 | 0.7 | 4.5 / 5.0 | 1% |
| standard · casual · 0.1 | 0% | 1.9 | 20 | 10 | 0.0 | 0.5 | 0.2 | 1.2 / 3.3 / 5.0 | 83% |
| standard · casual · 0.2 | 0% | 2.0 | 27 | 9 | 1.0 | 1.1 | 0.2 | 3.2 / 5.0 / 5.0 | 49% |
| standard · solid · 0.1 | 11% | 4.2 | 70 | 31 | 0.0 | 1.6 | 0.8 | 1.9 / 4.5 / 4.9 | 57% |
| standard · solid · 0.2 | 11% | 4.5 | 102 | 66 | 1.0 | 2.6 | 0.5 | 4.3 / 5.0 / 5.0 | 14% |
| standard · strong · 0.1 | 78% | 8.9 | 204 | 170 | 0.0 | 3.4 | 1.5 | 3.2 / 5.0 / 5.0 | 12% |
| standard · strong · 0.2 | 81% | 9.2 | 271 | 261 | 1.0 | 3.5 | 0.5 | 4.9 / 5.0 / 5.0 | 2% |
| standard · solid, no losses · 0.1 | 100% | 10.0 | 196 | 176 | 0.0 | 3.5 | 1.7 | 2.6 / 5.0 / 5.0 | 17% |
| standard · solid, no losses · 0.2 | 100% | 10.0 | 261 | 275 | 1.0 | 3.5 | 0.6 | 4.8 / 5.0 / 5.0 | 2% |

Columns: **Coins earned** is song pay and interest (Coins left also counts start coins, skipped rewards and Second Wind). **Start** is power-ups held at the start. **Bought** and **Free** are power-ups bought in shops and taken from elite and boss rewards. **Held at each boss** is power-ups held going into each boss fight, for runs that got there. **Shops with no buy** is the share of shops where nothing was bought while a slot was open.

## Buying styles

The same runs on Standard with Beta 0.2's rules and three ways of buying: **greedy** (the cheapest thing that fits, as above), **saver** (from stage 3 on, only uncommons and rares) and **swapper** (greedy, and with full slots it sells its cheapest common for an uncommon or rare it can afford, as the new shop swap allows).

| Player · style | Won | Coins left | Bought | Swaps | Held at the end | Uncommon or rare at the end |
|---|---|---|---|---|---|---|
| solid · greedy | 11% | 66 | 2.6 | 0.0 | 4.1 | 0.6 |
| solid · saver | 12% | 53 | 1.5 | 0.0 | 3.3 | 1.4 |
| solid · swapper | 12% | 41 | 3.3 | 0.7 | 4.0 | 1.2 |
| strong · greedy | 81% | 261 | 3.5 | 0.0 | 5.0 | 0.9 |
| strong · saver | 80% | 223 | 2.4 | 0.0 | 4.8 | 2.7 |
| strong · swapper | 84% | 156 | 6.0 | 2.4 | 5.0 | 3.3 |
| solid, no losses · greedy | 100% | 275 | 3.5 | 0.0 | 5.0 | 0.9 |
| solid, no losses · saver | 100% | 222 | 2.4 | 0.0 | 5.0 | 3.0 |
| solid, no losses · swapper | 100% | 151 | 6.1 | 2.6 | 5.0 | 3.4 |

Saving or trading up turns most of the build into uncommons and rares (about 3 of 5 instead of 1), but even the swapper finishes with about 150 coins it can't use, and the saver about 220.

## What it says

1. **Early shops work now.** On Standard a solid player bought nothing in 57% of shops in 0.1; in 0.2 it's 14%. The free start power-up plus cheaper commons means a build starts on stage 1 instead of stage 3 or 4.
2. **Slots fill before the money runs out.** Even with 0.1's prices, a player who buys the cheapest thing every time has all 5 slots full by the second boss. In 0.2 they're nearly full by the first (4.8 of 5 on Standard). After that, coins pile up: a strong player ends a Standard run with about 260 coins unspent (170 in 0.1).
3. **So "too few power-ups" is probably about slots and choice, not coins.** Saving up or trading up (see Buying styles) gets a better build, not a bigger one, and still leaves coins over: once 5 slots are full, the late game has little to spend on but Heal, Break Time and rerolls.
4. **Free rewards go to waste late.** With full slots, elite and boss rewards are skipped for 10 coins (Free drops from 1.7 to 0.6 a run on Standard), unless the player sells something on the spot.

## Questions for you

- Is the 5-slot cap what felt limiting? If so, options include a 6th slot from a level-up or a boss, or cheaper selling so swapping feels free. These change a settled rule, so they wait for your call.
- If coins pile up late, a late-run use for them could help: for example, shop rerolls that favor uncommons and rares after the second boss. Listed under Ideas in docs/backlog.md.
