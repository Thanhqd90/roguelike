# Balance simulator: Beta 0.1 vs 0.2

`lua5.1 tools/sim/sim.lua [runs]` plays seeded runs through the real run logic (Scripts/Roguelike/) with made-up players and prints the tables below. It changes no game numbers. Each row is 300 runs; "0.1" replays the same seeds with Beta 0.1's prices (20 / 45 / 80), payouts (18 down to 5), no free power-up on Standard and no Upgrade service.

**How the made-up players play:** a profile sets an average score and how many hearts a song at the band's floor costs; each meter higher costs half as much again, bosses 60% more, elites 30% more. They always take a shop over an event or rest stop, pick songs at random, buy the **cheapest** power-up that fits while a slot is open, heal in the shop at 2 hearts or less, take free power-ups when a slot is open, use the shop's Upgrade (0.2 only) whenever their slots are full and they can pay, leave events and never sell. Battery, band 9–11, elites on, the full power-up pool, no heat.

The heart losses are a guess, not measured play, so trust the coin and power-up columns more than "Won". "Solid, no losses" never loses a heart: it shows what a whole run gives at a 95% average.

| Mode · player · rules | Won | Stages | Coins earned | Coins left | Start | Bought | Free | Held at each boss | Shops with no buy |
|---|---|---|---|---|---|---|---|---|---|
| quick · casual · 0.1 | 1% | 1.8 | 20 | 18 | 1.0 | 1.2 | 0.3 | 2.7 / 4.4 | 39% |
| quick · casual · 0.2 | 1% | 1.8 | 25 | 17 | 1.0 | 1.7 | 0.2 | 3.4 / 5.0 | 15% |
| quick · solid · 0.1 | 28% | 3.1 | 54 | 35 | 1.0 | 2.3 | 0.7 | 3.5 / 4.8 | 14% |
| quick · solid · 0.2 | 30% | 3.2 | 70 | 36 | 1.0 | 2.9 | 0.5 | 4.1 / 5.0 | 5% |
| quick · strong · 0.1 | 87% | 4.8 | 107 | 90 | 1.0 | 2.9 | 1.0 | 4.0 / 5.0 | 3% |
| quick · strong · 0.2 | 89% | 4.8 | 133 | 65 | 1.0 | 3.4 | 0.5 | 4.6 / 5.0 | 1% |
| quick · solid, no losses · 0.1 | 100% | 5.0 | 98 | 87 | 1.0 | 3.0 | 1.1 | 3.9 / 5.0 | 3% |
| quick · solid, no losses · 0.2 | 100% | 5.0 | 124 | 61 | 1.0 | 3.4 | 0.7 | 4.5 / 5.0 | 1% |
| standard · casual · 0.1 | 0% | 1.9 | 20 | 10 | 0.0 | 0.5 | 0.2 | 1.2 / 3.3 / 5.0 | 83% |
| standard · casual · 0.2 | 0% | 2.0 | 27 | 9 | 1.0 | 1.1 | 0.2 | 3.2 / 5.0 / 5.0 | 49% |
| standard · solid · 0.1 | 11% | 4.2 | 70 | 31 | 0.0 | 1.6 | 0.8 | 1.9 / 4.5 / 4.9 | 57% |
| standard · solid · 0.2 | 13% | 4.6 | 102 | 29 | 1.0 | 2.6 | 0.5 | 4.3 / 5.0 / 5.0 | 14% |
| standard · strong · 0.1 | 78% | 8.9 | 204 | 170 | 0.0 | 3.4 | 1.5 | 3.2 / 5.0 / 5.0 | 12% |
| standard · strong · 0.2 | 83% | 9.2 | 261 | 64 | 1.0 | 3.5 | 0.5 | 4.9 / 5.0 / 5.0 | 2% |
| standard · solid, no losses · 0.1 | 100% | 10.0 | 196 | 176 | 0.0 | 3.5 | 1.7 | 2.6 / 5.0 / 5.0 | 17% |
| standard · solid, no losses · 0.2 | 100% | 10.0 | 249 | 63 | 1.0 | 3.5 | 0.8 | 4.8 / 5.0 / 5.0 | 2% |

Columns: **Coins earned** is song pay and interest (Coins left also counts start coins, skipped rewards and Second Wind). **Start** is power-ups held at the start. **Bought** and **Free** are power-ups bought in shops and taken from elite and boss rewards. **Held at each boss** is power-ups held going into each boss fight, for runs that got there. **Shops with no buy** is the share of shops where nothing was bought while a slot was open.

## Buying styles

The same runs on Standard with Beta 0.2's rules and three ways of buying: **greedy** (the cheapest thing that fits, as above), **saver** (from stage 3 on, only uncommons and rares) and **swapper** (greedy, and with full slots it sells its cheapest common for an uncommon or rare it can afford, as the shop swap allows). All three use Upgrade when their slots are full.

| Player · style | Won | Coins left | Bought | Swaps | Upgrades | Held at the end | Uncommon or rare at the end |
|---|---|---|---|---|---|---|---|
| solid · greedy | 13% | 29 | 2.6 | 0.0 | 0.6 | 4.0 | 1.1 |
| solid · saver | 11% | 38 | 1.5 | 0.0 | 0.2 | 3.3 | 1.6 |
| solid · swapper | 14% | 27 | 3.2 | 0.6 | 0.3 | 4.0 | 1.4 |
| strong · greedy | 83% | 64 | 3.5 | 0.0 | 2.8 | 4.9 | 3.6 |
| strong · saver | 81% | 103 | 2.4 | 0.0 | 1.6 | 4.8 | 4.3 |
| strong · swapper | 85% | 81 | 5.6 | 2.1 | 1.3 | 4.9 | 4.2 |
| solid, no losses · greedy | 100% | 63 | 3.5 | 0.0 | 2.8 | 4.9 | 3.5 |
| solid, no losses · saver | 100% | 92 | 2.5 | 0.0 | 1.7 | 4.9 | 4.7 |
| solid, no losses · swapper | 100% | 73 | 5.8 | 2.2 | 1.4 | 4.9 | 4.2 |

## What it says

1. **Early shops work now.** On Standard a solid player bought nothing in 57% of shops in 0.1; in 0.2 it's 14%. The free start power-up plus cheaper commons means a build starts on stage 1 instead of stage 3 or 4.
2. **Slots fill before the money runs out.** A player who buys the cheapest thing every time has all 5 slots full by the second boss even in 0.1, and nearly full by the first in 0.2.
3. **Upgrade gives late coins a use.** Without it (the first version of this report), a strong player ended a Standard run with about 260 coins unspent. With it, about 65, and their build ends with 3 or 4 uncommons and rares instead of 1. Players who die early barely meet it: at 60 coins it's a late-run thing, as intended.
4. **Free rewards still go to waste late** when slots are full, unless the player sells one on the spot (Free drops from about 1.7 to 0.8 a run on Standard).

## Questions for you

- Is Upgrade's 60 coins right? The strong players above still end with 60–100 coins; 50 would use a bit more, 75 would make it a rarer choice.
- Is the 5-slot cap what felt limiting? A 6th slot (from a level-up or a boss) changes a settled rule, so it waits for your call.
