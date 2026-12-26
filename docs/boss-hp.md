# Boss HP

Boss songs are mostly endured today: attacks happen to you, and the counter meter only shortens them. Boss HP lets you hit back. Good steps fill the counter meter, the meter hits the boss when an attack arrives, playing cleanly through an attack is a parry, and emptying the boss's HP before the song ends knocks it out.

Only mini bosses and bosses have HP. Hard songs and elites keep their attacks without HP. Song Path has no attacks, so no HP.

## Rules

- **Counter hit:** when an attack arrives, the counter meter is spent on it as now (cutting up to 30% off its length), and the boss also takes damage equal to the meter spent (0 to 100). Same meter, same rates (Fantastic 1, Excellent 0.5, Great 0.25, Decent −5, Miss −10).
- **Parry:** an attack that runs its whole length with no Miss during it deals **40** damage when it ends. Decents don't break a parry. A paired attack (final bosses) is two attacks: each can be parried.
- **Knockout:** when total damage reaches the boss's HP, the boss is knocked out.
  - Attacks stop: one that's on eases out at once, and no more are thrown. The boss's **twist stays** for the rest of the song: it's the song's rule, not an attack.
  - The card shows K.O.; the results heading says "MINI BOSS · KNOCKED OUT" or "BOSS · KNOCKED OUT".
  - The summary's boss rows add "K.O.", and each boss's collection page counts knockouts ("Knocked out 2 of 5 times").
- **Knockout reward:** a mini boss's free power-up reward is drawn as rares instead of uncommons, under the heading KNOCKOUT REWARD. (A final boss ends the run, so it has no reward.) No coins, so the economy stays as it is.
- **No knockout is fine.** Surviving the song still clears it, as now. HP only adds an upside: nothing about clearing, hearts or coins changes.
- **Second phase:** at half HP the boss is **enraged** (a red tag on the card). Its remaining attacks come 25% more often (mini bosses) or always in pairs (final bosses). Winning makes the fight harder, so a knockout matters more, and the extra attacks are more chances to parry.

## Fair across song lengths and charts

HP isn't a fixed number. It's worked out when the boss song starts, from that song's own fight:

1. The attack plan is already made before the song (BossFight.Plan): attacks are spaced in seconds (one every 15 s from a mini boss, 12 s from a boss, at least 4 or 5 per song), so a longer song has more of them.
2. For each attack, estimate the notes in the stretch before it: the chart's tap count (from the steps' radar values) times that stretch's share of the song. The most a perfect player's meter can reach is min(100, those notes × 1).
3. **Most damage** = the sum of those, plus 40 for each attack (every parry).
4. **HP = a share of the most damage:** for mini bosses and for final bosses, set from the simulator below (started at 60% and 70%).

So a knockout always means "you played about two-thirds of the fight at your best", whether the song is 1:30 or 3:00 and whether the chart is sparse or dense: a longer or denser song has more damage to deal and more HP to match. The enraged phase's extra attacks aren't in the estimate: they're a bonus chance, not a requirement.

The tap count comes from the steps' radar values, read the way Simply Love reads them (SL-Helpers.lua); if it can't be read, the game guesses 6 taps a second and the log says so.

## How hard (first guesses, tuned with the simulator)

Rough share of the most damage each player deals:

| Player | Meter at each attack | Parries | Share of most damage | Mini boss (60%) | Final boss (70%) |
|---|---|---|---|---|---|
| Strong (~98%) | nearly full | almost all | 85–95% | almost always | usually |
| Solid (~95%) | about 60–80% | most | 60–75% | about half | about a third |
| Casual (~90%) | about 30–50% | some | 35–50% | rarely | rarely |

For a solid player a knockout lands in the last third of the song, so it's earned; a strong player gets there sooner and skips more attacks. The simulator gets a per-attack model (meter fill and parries by profile) to check these and set the two shares before it ships.

## The boss card

```
┌──────────────────────────────────────┐
│ ┌────────┐  MINI BOSS                │
│ │portrait│  Captain Swell            │
│ │        │  HP ███████████░░░░░  64% │   ← new: red bar, percent
│ └────────┘                 ENRAGED   │   ← at half HP
│ ┌──────────────────────────────────┐ │
│ │ "taunt..."                       │ │
│ └──────────────────────────────────┘ │
│ Twist: Undertow                      │
│ Attacks left: 3 of 6 · Effects 1/3   │
│ [DRUNK] [WAVE] [BUMPY]               │
└──────────────────────────────────────┘
COUNTER                              72%
▮▮▮▮▮▮▮▯▯▯
```

- The HP bar sits under the name, right of the portrait (where there's room today), with the percent at its end.
- A counter hit flashes the bar white and floats the damage ("−72") above it; a parry floats "PARRY −40" in cyan.
- Knockout: the portrait dims, a gold "K.O." stamps over it, and the attacks line says "Knocked out!".

## What doesn't change

Clearing, hearts, the Gauge, payouts, the counter meter's rates and its cut on attack lengths, the twist, and every power-up. Storm power-ups (Charged Up, Steady Eyes, Thick Skin, Focus) get a little better for free, since a fuller meter and shorter attacks mean more damage and easier parries.

## Simulator results

`lua5.1 tools/sim/bosshp.lua [songs]` plays these rules on 2,000 made-up boss songs of each kind (1:35 to 3:20, 130 to 190 BPM, 4.5 to 8 taps a second with busy and quiet stretches) using the game's own attack plans and meter rates. Players are judged per tap: strong ≈ 98%, solid ≈ 95%, casual ≈ 90%, with some songs going better than others. Boss songs are a bit harder than a floor song, and during an attack Greats, Decents and Misses come 2.5 times as often (a guess; see below).

Damage over a whole song with no HP, as a share of the most damage:

| Boss | Player | 25th pct | Median | 75th pct | Attacks parried |
|---|---|---|---|---|---|
| Mini | Strong | 91% | 94% | 97% | 92% |
| Mini | Solid | 70% | 79% | 85% | 65% |
| Mini | Casual | 41% | 53% | 66% | 36% |
| Final | Strong | 90% | 94% | 97% | 92% |
| Final | Solid | 61% | 72% | 81% | 61% |
| Final | Casual | 33% | 45% | 58% | 34% |

Knockout rates by HP share (with the enraged phase):

| HP share | Mini: strong | Mini: solid | Mini: casual | Final: strong | Final: solid | Final: casual |
|---|---|---|---|---|---|---|
| 60% | 100% | 90% | 36% | | | |
| 70% | 100% | 77% | 20% | 100% | 63% | 12% |
| 75% | 100% | 68% | 12% | 100% | 52% | 7% |
| 80% | 99% | 53% | 5% | 98% | 37% | 4% |
| 90% | | | | 88% | 16% | 1% |

What this says:

- **The meter isn't what separates players; parries are.** At 4.5–8 taps a second the meter fills between attacks for anyone above casual, so counter hits are near their most for strong and solid players alike. Parries (no Miss through an attack) make the difference.
- **60% / 70% is easier than planned:** a solid player knocks out 9 in 10 mini bosses and 6 in 10 final bosses. The first goal (half the minis, a third of the finals) needs about **80% for both**. Final bosses are still harder at the same share, because paired attacks are harder to parry through.
- **Strong players knock out nearly every boss** at any share up to 80%; only above that does it get uncertain for them. This mode isn't for score-chasers, so that's fine.
- **Knockouts land late:** at 70–80% of the song for a solid player, skipping about 1–2 attacks. That's why the reward (one rarity higher) matters: stopping attacks alone would feel small.
- **The biggest unknown is how much harder attacks make a chart.** With attacks 1.5x harder instead of 2.5x, a solid player knocks out 62% of final bosses at 80%; at 4x, 17%. A playtest log of misses inside and outside attacks would settle this before the numbers are fixed.

### Over whole runs

`lua5.1 tools/sim/bosshp.lua run [runs]` plays 300 whole runs per mode and player with tools/sim/sim.lua (Battery, band 9–11, no heat) and fights each boss those runs reach, with the power-ups and curses the run holds by then. Three ways to set the share: flat (70% minis, 75% final), rising 65 / 70 / 75, and rising 60 / 70 / 80 (Quick runs use the first and last numbers).

Knockout rate at each boss, among runs that reach it:

| Player | Scheme | Standard: mini 1 | Standard: mini 2 | Standard: final | Quick: mini | Quick: final |
|---|---|---|---|---|---|---|
| Solid | flat 70 / 75 | 79% | 77% | 47% | 75% | 56% |
| Solid | flat 70 / 80 (chosen after the playtest) | 77% | 82% | 42% | 75% | 47% |
| Solid | rising 65 / 70 / 75 | 86% | 77% | 47% | 84% | 56% |
| Solid | rising 60 / 70 / 80 | 91% | 77% | 35% | 88% | 46% |
| Casual | flat 70 / 75 | 35% | 20% | (rarely reached) | 31% | 13% |
| Strong | any | 100% | 100% | 98–100% | 100% | 97–99% |

What this says:

- **The fight doesn't get easier through a run.** Every boss plays a chart at the top of the band, so at the same share the second mini boss is knocked out about as often as the first (79% vs 77%). Power-ups help but don't snowball: holding an attack power-up (Steady Eyes, Charged Up, Calm Waters, Thick Skin, Focus) lifts a solid player's knockout rate from 69% to 80%, and about 4 in 10 boss fights have one.
- **Flat already rises.** The final boss throws more attacks and pairs them, so at 75% it's knocked out about half as often as a mini boss at 70%. A rising scheme mostly makes the first mini boss a gimme (86–91%) without changing the final.
- **About one knockout a run** for a solid player (1.0 in Standard, 0.9 in Quick); strong players knock out every boss.
- **Chosen: flat 70% / 75%,** later 70% / 80% after the first playtest. Simpler to explain, and the step up at the final boss comes from its own attacks.

## Decided

1. HP share: **70% for mini bosses, 80% for final bosses, the same all run** (see "Over whole runs"). Final bosses were 75% until the first playtest (December 2026): a final Leech went down with 7 of 8 attacks parried, so they went up to 80%.
2. A knockout makes the mini boss's free power-up reward rare.
3. A parry needs no Miss; Decents are fine.

## The playtest log

Every song with attacks writes two lines to the log when it ends, for retuning the shares with tools/sim/bosshp.lua:

- `[Roguelike] attack log: during attacks N taps (W1 .., W2 .., W3 .., W4 .., W5 .., Miss ..); outside N taps (...)`: how much harder attacks make the chart (the simulator guesses Greats, Decents and Misses 2.5 times as often during attacks; set ATTACK_HARDER to the real figure).
- `[Roguelike] boss HP log: D of H dealt, P of A attacks parried, knocked out at beat B` (bosses only).

When the boss song starts, `[Roguelike] boss HP: H (share of the most damage M); chart taps T` shows the tap count read from the chart.
