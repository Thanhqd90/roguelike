# Boss HP (design, not built)

Boss songs are mostly endured today: attacks happen to you, and the counter meter only shortens them. Boss HP lets you hit back. Good steps fill the counter meter, the meter hits the boss when an attack arrives, playing cleanly through an attack is a parry, and emptying the boss's HP before the song ends knocks it out.

Only mini bosses and bosses have HP. Hard songs and elites keep their attacks without HP. Song Path has no attacks, so no HP.

## Rules

- **Counter hit:** when an attack arrives, the counter meter is spent on it as now (cutting up to 30% off its length), and the boss also takes damage equal to the meter spent (0 to 100). Same meter, same rates (Fantastic 1, Excellent 0.5, Great 0.25, Decent −5, Miss −10).
- **Parry:** an attack that runs its whole length with no Miss during it deals **40** damage when it ends. A paired attack (final bosses) is two attacks: each can be parried.
- **Knockout:** when total damage reaches the boss's HP, the boss is knocked out.
  - Attacks stop: one that's on eases out at once, and no more are thrown. The boss's **twist stays** for the rest of the song: it's the song's rule, not an attack.
  - The card shows K.O.; the results heading says "MINI BOSS · KNOCKED OUT" or "BOSS · KNOCKED OUT".
  - The summary's boss rows add "K.O.", and each boss's collection page counts knockouts ("Knocked out 2 of 5 times").
- **No knockout is fine.** Surviving the song still clears it, as now. HP only adds an upside: nothing about clearing, hearts or coins changes.
- **Second phase:** at half HP the boss is **enraged** (a red tag on the card). Its remaining attacks come 25% more often (mini bosses) or always in pairs (final bosses). Winning makes the fight harder, so a knockout matters more, and the extra attacks are more chances to parry.

## Fair across song lengths and charts

HP isn't a fixed number. It's worked out when the boss song starts, from that song's own fight:

1. The attack plan is already made before the song (BossFight.Plan): attacks are spaced in seconds (one every 15 s from a mini boss, 12 s from a boss, at least 4 or 5 per song), so a longer song has more of them.
2. For each attack, estimate the notes in the stretch before it: the chart's tap count (from the steps' radar values) times that stretch's share of the song. The most a perfect player's meter can reach is min(100, those notes × 1).
3. **Most damage** = the sum of those, plus 40 for each attack (every parry).
4. **HP = a share of the most damage:** 60% for mini bosses, 70% for final bosses.

So a knockout always means "you played about two-thirds of the fight at your best", whether the song is 1:30 or 3:00 and whether the chart is sparse or dense: a longer or denser song has more damage to deal and more HP to match. The enraged phase's extra attacks aren't in the estimate: they're a bonus chance, not a requirement.

The tap count from radar values is an engine call; per CLAUDE.md it gets a small in-game check before anything is built on it.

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

## Open questions for you

1. **Should a knockout also give something in the run?** Stopping attacks late in the song can feel small. Recommended: the boss's free power-up reward is **one rarity higher** after a knockout (uncommon becomes rare; a rare offer gets a third choice). No coins, so the economy stays as it is.
2. **Parry: only no Miss, or no Decent either?** Recommended: no Miss only, so it stays casual-friendly.
3. **The shares (60% / 70%):** fine as a start, to be tuned with the simulator?
