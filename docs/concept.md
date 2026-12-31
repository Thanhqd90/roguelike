# Rhythm roguelike concept

Dec 18, 2026 · @Thanh

## Overview

A roguelike mode for ITGmania, built on the Simply Love theme. A run is a short chain of songs where your lifebar carries over and running out ends the run. Between songs you spend currency earned from your score and combo plate on power-ups that change how the rest of the run plays.

Think of a marathon course where the songs differ every run and your build grows as you go.

### Design pillars

- **Skill stays central.** Power-ups bend the rules but never play the chart for you. A strong player with a weak build should beat a weak player with a strong build.
- **Every choice is a trade-off.** Limited slots, rising prices and risky power-ups force decisions, like joker slots in Balatro.
- **Know before you commit.** Map nodes show each song’s BPM, meter and stream before you choose a path, the way Slay the Spire shows node types.
- **Runs fit a body.** Runs range from a 10-minute Quick mode to Endless, with Break Time and save-and-quit, because legs tire faster than thumbs.
- **Portable core.** Run logic uses only standard StepMania 5 Lua; the screens are a Simply Love layer on top, so other themes or engines can be added later.

## Version 1

Version 1 is a small, finished mode rather than a large, half-built one. Everything else in this doc waits for later versions.

### Who it’s for

The version 1 player already has Simply Love and a PC-compatible pad, from an L-Tek pad (about $450) to an arcade pad (close to $2,000). They’re at a standard to expert level: they know how the game works, download their favorite DDR songs and custom charts, and may take part in ITL.

- **Difficulty:** standard-level players should find a run hard but winnable; expert players should find it fun rather than punishing. Complete beginners aren’t a version 1 goal.
- **Language:** ITG terms like Fantastic, quad and MMod are fine on screen, since this player already uses them.

* **Stamina and tech:** no manual tagging; players’ own folders decide what they play. If chart stats make it easy, run setup can offer a simple filter (Any, Less stream, Less tech) built from numbers Simply Love already calculates, such as stream measures.
* **Keyboard players:** no separate design. Menus use whatever keys the player has bound to Up, Down, Left and Right, so pressing Up and Down together starts a run on a keyboard too.
* **Gentler play:** the regular ITG lifebar (Gauge) is the gentler option for players who find Battery too harsh.
* **Tournaments:** not a goal. Seeds are for friends comparing runs, not organized events.
* **Streamers:** no special mode. The pixel screens should stay readable at 720p, and an optional run-status text file (seed, stage, hearts, coins) updated after every song would let OBS show it in an overlay at almost no cost.

### The player’s story

1. I pick Quick or Standard, or enter a friend’s seed, and check my essential options.
2. A short map shows my paths. I can see each song’s difficulty and BPM before I choose.
3. I play a song. My hearts carry over, and my score and combo earn coins.
4. After every song I visit the shop, pick up power-ups and plan around the boss I can already see.
5. The boss throws telegraphed attacks at me during its song. If I win, I get a big reward.
6. The run ends with a summary of every song, my build and my seed. I retry the seed or start fresh.
7. Achievements unlock new power-ups and modes, so the next run has something new.
8. If I need to stop, I just leave between songs and continue later.

### What ships, and what waits

| Area             | Version 1                                                        | Later                                                             |
| ---------------- | ---------------------------------------------------------------- | ----------------------------------------------------------------- |
| Run modes        | Quick, Standard (Long and Endless added in Beta 0.2)             | Path                                                              |
| Lifebar          | Battery and Gauge, with Gauge pressure                           | —                                                                 |
| Songs            | Full songs from the starter list or the player's folders, up to 2:20, 3:00 or any length; which chart slots (all, Expert only, Hard + Expert, Hard only, Medium and up, hardest per song; named the DDR way, Challenge and Expert, for DDR folders); ITG or DDR rating scales per folder | Song cuts, medley bosses, custom difficulty pools, ratings from chart stats |
| Map              | Song, elite, shop, rest stop, event, boss                        | Themed stretches                                                  |
| Power-ups        | 16 that change hearts, payouts, song choice or existing mods     | The rest of the list, combat power-ups                            |
| Bosses           | 3 characters, one twist each, telegraphed attacks, counter meter | Tug-of-war bar, more characters                                   |
| Curses           | 4                                                                | More                                                              |
| Progression      | 10 achievements that unlock content, 2 loadouts, heat 1–5        | Heat 6–8, more achievements and loadouts                          |
| Seeds and saving | Seeds, retry, quick save, continue, daily run                    | Daily Regular, seed races                                         |
| Screens          | Run setup, options, map, shop, results, summary, achievements    | —                                                                 |
| Other            | —                                                                | Versus, call and response                                         |

**Version 1 power-ups:** Extra Life, Full Combo Heal, Vampire (heals after the song from max combo), Phoenix, Mine Sweeper, Difficulty Dial, Interest, Clutch Bonus, Grade Insurance, Streak Fever, Plate Upgrade, Reroll, Scout, Glass Cannon, Speed Demon and Blindfold. None of them needs chart editing or mid-song judgment changes.

The mock-ups also show a few later-version items, such as Combo Bank, to illustrate the full design.

## Roadmap

Version 1 is single player, but it’s built so multiplayer and doubles can be added later without a rewrite.

| Phase     | What ships                                                                                                                              | Why this order                                                 |
| --------- | --------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------- |
| Version 1 | Single player, singles charts                                                                                                           | Prove the loop is fun                                          |
| 1.1       | Path mode (see below), seed races and the daily seed: friends play the same seed at the same time with Sync Start and compare summaries | The cheapest multiplayer: no new game code, just shared seeds  |
| 1.2       | Local race: two players on one machine, same seed, each with their own map, hearts, build and shop                                      | Reuses the single-player run twice, side by side               |
| 1.3       | Doubles: one player across both pads with doubles charts                                                                                | Needs its own pool, wider screens and controls across 8 panels |
| 2.0       | Battle: in local versus, players send attacks at each other, Guitar Hero style                                                          | Builds on boss attacks and the counter meter                   |
| Later     | Co-op (shared map and coins), Pump and SMX layouts, online play                                                                         | Each needs design work of its own                              |

### Build version 1 ready for this

- **Run state per player:** keep hearts, coins, build and position in a per-player record (P1 now, P2 later), never in shared globals.
- **Step type in the seed:** a seed records singles or doubles, and the song pool filters by step type, so doubles seeds can’t pull singles charts.
- **Input by action:** menus listen for actions like move, select and cancel, not for P1’s pad specifically, so a second pad or doubles layout maps cleanly.
- **Screen layout:** keep run panels to the sides of a single notefield area, so a second player’s panels can mirror them later.
- **Doubles pool check:** count doubles charts per meter in the starter list early; if there are too few, doubles waits for the folder picker.

### Path mode

A roguelike run without the randomness, for score-focused players: a branching path of charts, chosen by the player, with no power-ups, shop or curses.

- **Between songs:** a simplified screen with the song’s results and the next fork in the path.
- **Hearts still matter:** the chosen lifebar carries over, so a run can still end early.
- **Bosses without attacks:** boss songs keep their place at the end of each stretch but play as normal charts.
- **Built for the daily seed:** with no build to luck into, the daily seed in Path mode is a fair score race, and its results can be shared as a short code.
- **Cheap to build:** it’s the main mode with systems switched off, close to the first playable, so it can ship soon after version 1.

## Run structure

A run is a chain of stages broken up by bosses. Stages count songs only; the shop sits between every two of them. Players pick a run mode before starting.

### Run modes

| Mode     | Stages   | Bosses                                              | Play time      | Unlocked by              |
| -------- | -------- | --------------------------------------------------- | -------------- | ------------------------ |
| Quick    | 5        | Mini boss on 3, boss on 5                           | 15–20 min      | Available from the start |
| Standard | 10       | Mini bosses on 4 and 7, boss on 10                  | 30–40 min      | Available from the start |
| Long     | 14       | Mini bosses on 4, 7 and 10, boss on 14              | 45–55 min      | Available from the start (Beta 0.2) |
| Endless  | No limit | 3 songs then a boss, over and over; every 3rd boss is a final boss | Until you fail | Available from the start (Beta 0.2) |

- **Quick** is a full run in miniature. It starts with 30 currency and, like every Roguelike run, one free common power-up, so a build still forms before the mini boss on stage 3.
- **Standard** is the default mode. (The daily run turned out Quick: see Daily seed under Player experience.)
- **Long** gives builds room to grow and has the highest payouts per boss.
- **Endless** (built in Beta 0.2, both styles): cycles of 12 stages (mini boss on 4, mini boss on 8, final boss on 12) repeat until the hearts run out. The band stays the same all run; the bosses grow instead: each cycle after the first adds 1 growth (up to 4), and each point gives a boss 5% more HP share to knock out (up to 95%) and 10% more attacks (final bosses usually already throw as many as fit). From the second cycle every final boss has a second twist, and from the third every mini boss too (never a second turn or a second change of rate). Each final boss beaten casts one of the "until the boss" curses, held until the next final boss instead, even on top of another curse. Starts like Standard (an extra heart, no coins, a free power-up), with no heat. The map is built a cycle at a time, when you enter a cycle's last stretch; a cycle avoids the songs of the one before but keeps the right meter first, repeating songs when the pool runs short. A run's score is stages cleared; the profile keeps the best per style, and the summary shows it. Song Path Endless has no curses or twists: bosses are the band's top songs and each beaten one adds a max heart, as usual. (The old plan, a band rising by 1 after every boss and permanent curses every third boss, was dropped: the band would quickly pass what most players can play.)
- Each mode has its own heat levels and best-run record.
- **Themed stretches:** in Long and Endless, each stretch between bosses has a theme, such as a genre, an era or a pack, and a boss character that fits it.

### Song Path

A second style of run, for players who want the branching song choices and nothing else. The main menu (docs/start-flow.md: the title menu's Play, then profile select) offers Continue (when there's a saved run, naming its style), **Roguelike** (everything in this document) and **Song Path**, then the daily run, achievements, the collection, mods and (when the operator allows profile select) Switch profile. Roguelike and Song Path open run setup for that style; Back on run setup goes back to the main menu, and the style picked last is remembered per profile. Internally Song Path is rules "songs", which saves and run codes (the O letter) keep. It works with Quick and Standard and with either lifebar.

- **What's left:** the branching map (songs link straight to songs), the difficulty band, Easy/Normal/Hard choices, and mini bosses and bosses as the hardest songs of the band.
- **Choices:** every stage offers 3 songs (Hard, Normal, Easy), or 4 (Hard, two Normals, Easy) when the run's folders have at least 1.5 times the different songs a 4-song map needs near the band (47 for Standard, 21 for Quick). Every song leads to every song of the next stage, so each choice offers all of them; only the stage before a boss leads to the boss alone.
- **Reroll:** once per run, a REROLL SONGS card after the choices (Start twice) swaps every song offered, bosses included, for other songs at the same meters, from the run's folders and Charts setting. It's seeded, so a shared seed rerolled at the same stage gets the same songs. Full runs have the Reroll power-up instead.
- **What's gone:** shops, coins, power-ups, deals and curses, elites, levels and XP, loadouts (always Standard), and boss characters, twists and attacks.
- **Healing:** each cleared song heals by its label: Easy 1 heart, Normal 2, Hard and bosses 3 (5% a heart on Gauge), up to max, so harder picks pay back what they risk (tools/sim/songpath.lua: no pick is always best). A heal with at least a heart to spare past full adds 1 max heart instead (once a song, up to the cap; 5% on Gauge), so clean play builds a cushion for the bosses (docs/balance-sim.md: the first mini boss had ended most lost runs). Each mini boss beaten adds 1 max heart, filled (5% on Gauge). Hearts and the cap are as in a full run: 4 to start, 8 at most.
- **Everything else as normal:** every Miss, Decent, hit mine and dropped hold costs a heart, Way Offs are off, Gauge pressure still rises after each boss, and quitting mid-song costs 1 heart on continue.
- **Records:** runs save to the run history but don't count toward achievements, since most are about shops and power-ups. Run codes add an O after the lifebar letter (7F3K-92QD-SBO2-0911).

### Run length and pacing

Standard targets about 35 minutes, in the range of a full Slay the Spire run; Quick is the short option at about 17 minutes.

| Game                                                                                                                      | Typical run                                                 |
| ------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------- |
| [Balatro](https://delayedrespawnse.com/?p=20947)                                                                          | 20–40 minutes for a full win                                |
| [Slay the Spire](https://slaythespire.info/en/i-looked-into-the-time-required-for-a-single-run-broken-down-by-character/) | About 31–43 minutes per character for an experienced player |
| [Hades](https://www.twoaveragegamers.com/best-roguelikes-short-sessions/)                                                 | About 25–30 minutes once comfortable                        |
| [Vampire Survivors](https://delayedrespawnse.com/games/vampire-survivors/)                                                | Capped at 30 minutes; most meaningful runs take 15–25       |
| [In the Groove](<https://en.wikipedia.org/wiki/In_the_Groove_(video_game)>)                                               | 3 songs per game by default in Dance Mode                   |

What that means here:

- **Time budget per stage:** about 2 minutes of song plus about 1 minute of map, results and shop. At least 60% of a run should be spent dancing.
- **Quick (5 stages):** about 17 minutes, an arcade credit with a build attached.
- **Standard (10 stages):** about 35 minutes, the default mode. Its first stretch is 3 songs then the mini boss, so there's room to build up; the next two are 2 songs and a boss each.
- **Long (14 stages, built in Beta 0.2, both styles):** about 50 minutes. Standard with a third mini boss: 3 songs then a mini boss, two stretches of 2 songs and a mini boss, then 3 songs and the final boss. Same band and rules as Standard; the extra stretch means more shops, power-ups and bosses. It starts like Standard (an extra heart, no coins, a free power-up), hides 3 random encounters instead of 2, and has no heat. Open from the start, since a casual player may never win Standard.
- **A build by the middle:** in Standard, the mini bosses on stages 4 and 7 each pay a power-up, so the build is in place for the last stretch, and the hardest songs come at the end, when the build pays off.
- **Map screen limit:** the map shows 7 columns, so a stretch holds at most 3 songs (song, shop, song, shop, song, shop, boss).
- **No wasted runs:** even a run lost on stage 2 counts toward achievements and fills in the collection (every power-up, boss, event and curse the player has come across, on its own screen from run setup, with how often each was taken, met or beaten), so short sessions still move the player forward. Every Roguelike run fills it in, seeded and daily ones too; Song Path doesn't.
- **Measure it:** log real run times in the first playable and tune stage counts and menu timers until Standard lands at 30 to 40 minutes.

### Before the run

- **Difficulty band:** the player picks a range by its lowest and highest meter, 2 to 5 meters wide, such as 9 to 11 (the default) or 10 to 13. On run setup, Left and Right change one end and Start switches ends; the other end follows when it has to. Songs come from that band, which stays the same all run. Its top meter is the run's peak: every mini boss and boss plays a chart at the top (with 7 to 10, bosses are all 10s), and no song goes above it. (Until Beta 0.2 the band rose by 1 after each boss, so bosses ended up one or two meters above the band.)
- **Starting loadout:** chosen from the loadouts unlocked so far.
- **Song pool:** the starter list, or folders the player picks. Charts are filtered by step type, meter, length (2:20 by default; 3:00 or any length on the Songs screen) and chart slot (every slot but Edit by default; the Charts setting can keep only Expert, Hard and Expert, Hard, or Medium and up, for packs that rate Hard and Expert close together, or each song's hardest chart; on DDR-rated folders the same settings read Challenge only, Expert+ (Expert and Challenge), Expert only and Difficult and up), and no song repeats within a run.
- **Song length:** Cuts (default) plays 45–60 seconds from each chart’s densest section; Full songs plays whole charts. The play times in the Run modes table assume full songs; cuts roughly halve them.

### The map

Each stretch between bosses is a branching map with 2 or 3 paths. Each column of songs is followed by the shop, so every path plays exactly one song per stage, visits the shop after every song, and each boss lands on its stage. Every node leads to every node of the next column, so every song on offer (and the shop, rest stop or event beside it) is always a choice, wherever you came from: playtesting found that being shut out of a song by an earlier pick felt bad in a quick casual run.

Each stage has a level, from the band's lowest meter to one below its top, weighted by how far through the run it is: the lowest level is common early and rare late (with 3 levels, as in a 9 to 12 band, about 65/22/13% from low to high on stage 1, 20/60/20% halfway, 13/22/65% on the last stage). Its 2 or 3 songs are labeled by difficulty around that level: **Easy** (one meter below), **Normal** (at the level) and **Hard** (one above, so at most the band's top). Three songs offer all three; two offer Easy and Normal, or Normal and Hard. Harder songs sit higher on the map and pay a bigger bonus (see Economy), so every stage is a choice between safety and coins. If the song list has no chart at a meter and a nearby one is used, the label follows the chart's real meter.

| Node      | What happens                                                                           |
| --------- | -------------------------------------------------------------------------------------- |
| Song      | A chart labeled Easy, Normal or Hard around the stage's level; clear it to earn currency |
| Elite     | Takes the top place, one meter above Hard, but never the band's top meter, which stays the bosses' (in a 12-16 band an elite is at most 15; in a one-meter band it plays that meter), or a forced modifier; pays Hard's bonus and a guaranteed uncommon or rare power-up |
| Shop      | 2 power-ups, healing and Break Time, with a reroll that costs more each time; see Shop |
| Rest stop | Beside some shops (about 1 in 4, never the one before the boss): no song and no shop. Rest heals 2 hearts (10% on Gauge), or Train gives a level-up reward without spending XP |
| Event     | Beside some shops (about 1 in 4, never the one before the boss), shown as ?: a small scene with 1 to 3 choices, most with a way to leave. Ten events, none twice in a run; see docs/events.md |
| Boss      | Mini boss or boss, depending on the mode; see Bosses                                   |

**Random encounters (Standard):** two songs in each Standard run hide one of the events, which opens on the map once you clear the song, before the shop, headed ENCOUNTER instead of EVENT. Nothing on the map gives them away. They sit in two different stretches, never on the run's first song, an elite or the song right before a boss (where Speed Trap and Double or Nothing would land on the boss), and they never repeat an event the run's ? nodes already have. Failing the song skips its encounter. Which songs comes from its own map stream, so the rest of a seed's map is the same as before. Quick and Song Path have none.

The shop comes after every song, so healing is always on offer and a bad map alone can’t end a run. Some shop columns also hold a rest stop or an event below the shop, so the choice after a song is sometimes "shop or rest" (a breather that trades the shop for a free heal or a level-up reward) or "shop or ?" (an event). Rest stops and events never sit before a boss, so Second Wind's shop is always there. Song Path has neither.

**What the map shows:** paths, node types, meters, and each boss with its twist are always shown for the whole stretch, so players can plan a route, as in Slay the Spire. Song details (title, BPM, stream measures and length) show for the next 2 columns, enough to pick a speed mod for the songs on offer; Scout extends that to 4 columns and reveals elite modifiers. Nodes already passed keep their details. Stream measures count measures with 16 or more notes, the same rule as Simply Love's stream breakdown. The STREAM tile also draws the chart's shape from the density graph: its measures squeezed into at most 30 pixel bars, left to right, each as tall as its measures' average notes (24 a measure fills the tile), cyan where most of them are stream and grey for breaks, so players can see where the streams and rests are before picking a song.

**Second Wind:** a shop follows every song, so Second Wind happens in the shop right before a boss. If the player arrives there at 1 heart (or under 20% on Gauge), a panel opens before the shop: heal 2 hearts (10% on Gauge) for free, or turn it down for 50 coins. It is offered once per shop, and the shop timer waits until it is answered. Desperate players get a lifeline, and confident ones get paid for refusing it.

### Lifebar types

Players choose a lifebar before the run, and it shapes how the run feels. Gauge is the default; Battery is the harder choice. Either way, the bar carries over between songs, and running out ends the run.

| Lifebar | How it works                                                                                                                                                                                                                                          | Feels like                                                                      |
| ------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------- |
| Battery | 4 lives (max 8), like ITG's 4-life battery; level ups grow it. A Miss, a Decent, a hit mine, or a dropped hold or roll costs 1 life; nothing else drains it |
| Gauge   | The normal ITG meter, carried over exactly between songs with no recovery. During a song it drains as usual but refills at a quarter of the normal rate, so lost life is hard to win back; only the shop and healing power-ups restore it | Classic ITG survival: forgiving of a few misses, punishing on long bad sections |

- **One currency for healing:** power-ups heal in “hearts.” One heart is 1 battery life or 5% of the gauge. Max gauge grows 10% at a time, though, from the level-up reward and Extra Life (RunState.GrowScale): at 5% the growth was too small to notice (Beta 0.2 balance). Heals stay at 5% a heart, so every power-up works with both bars. On Gauge runs the text says the percentage (“Heal 5%”, “Greats drain 2% of the gauge”), since those players never see hearts.
- **Payout:** Battery runs pay 10% more, since one bad section can end them.
- **Winning hearts back on Battery:** clean play scores points during the song: Fantastic +3, Excellent +2, Great +1, a held freeze or roll +1. Anything that costs a heart (a Miss, a Decent, a hit mine, a dropped hold, or a Great under Brittle) halves the count. Every 600 points is 1 heart back, up to max hearts; at max the count waits, full. The count starts at 0 each song and never carries over. A thin green bar under the hearts fills toward the next one. 600 points is about 200 Fantastics, so a clean 600-note song wins back 3 hearts. (The first version needed 900 and reset to 0 on a loss; playtesting found that too strict.) Gauge has its own refill, so this is Battery only.
- **Shared rules:** mines break combo on both bars. A Decent costs a heart on Battery and takes 2% of the gauge, and lowers score and plate on both. Way Offs are off in every run, so those hits count as misses.

#### Gauge pressure

On Gauge, each boss you pass makes misses drain more and good hits refill less, so the end of a run is the tightest part.

| Point in the run              | Drain on losses | In-song refill            |
| ----------------------------- | --------------- | ------------------------- |
| Start to first boss           | Normal          | 25% of normal             |
| After the first boss          | 1.15×           | 20%                       |
| After the second boss         | 1.3×            | 15%                       |
| After the third boss          | 1.45×           | 10%                       |
| Each boss after that          | +0.15× more     | 5 points less, down to 0% |

- **Losses** are Misses, Decents, hit mines and dropped holds; all of them drain more. Tornado's Drain twist halves refill for its song.
- **Shown on screen:** the map's top bar shows the pressure level (Gauge · Pressure II), and the results after a boss show the step up as a chip ("Pressure II: losses x1.15, refill 20%"), so the change is never a surprise. During songs, from Pressure II on, a small red tag under the lifebar says the same ("PRESSURE II · losses x1.15, refill 20%"; Standard lifebar only).
- **A full bar is your max:** in the song, the bar's full mark stands for the player's max life. At 120% max, each loss is scaled down so it still costs the same share of the starting bar: a bigger max feels like a bigger health pool, like Battery's extra hearts.
- **Between songs** the run screens show the gauge as a bar as wide as the max, filled to the current life, with the percentage (73%).
- **Healing keeps its value:** hearts from the shop and power-ups restore the same amount at every stage, so late heals matter more.
- **Battery is unchanged:** a Miss, Decent, hit mine or dropped hold always costs one heart.
- **In the song, Battery shows hearts:** Simply Love's lifebar is replaced by a row of pixel hearts in the same spot, one per heart of max life (rows of 8), filled for the hearts left, with a count such as "7/12". A heart that empties flashes; at 1 heart the hearts pulse red. Gauge keeps Simply Love's bar.

#### Level ups

Every cleared song earns XP, and a full XP bar is a level up: the player picks 1 of 3 rewards. Like Hades or Vampire Survivors, the run grows a little after most songs instead of only at bosses.

| A cleared song earns | XP |
| --- | --- |
| Clearing it | 10 |
| Its label | Easy 0, Normal 5, Hard 10, elite 15, mini boss 20, boss 30 |
| Plate | Quad 10, FEC 6, FC 3, 1-2 breaks 1 |
| Score | +1 per percent above 90%, up to +10 |

- **XP to the next level:** 40 from level 1, then 10 more each level (40, 50, 60...). A clean Standard run levels up about 3 times, a Quick run about twice. A failed song earns nothing.
- **Rewards:** 3 of these, drawn from the rewards stream keyed by the level, so a seed always offers the same ones:

  | Reward | Battery | Gauge |
  | --- | --- | --- |
  | +1 Max Heart | Max hearts +1, and the new heart is full (cap 8) | Bar +10%, filled (cap 150%) |
  | Coins | +30 coins, rising 15% after each boss like prices | Same |
  | Lucky Find | The next shop's power-ups have a 20% rare chance, like after an elite | Same |
  | Thick Skin | Attacks last 10% shorter for the rest of the run; stacks up to 3 picks (30%) | Same |
  | Focus | The counter meter starts each song 20% fuller for the rest of the run; stacks up to 3 picks (60%) | Same |

  +1 Max Heart isn't offered at the cap, Lucky Find isn't offered while it's already on, and Thick Skin and Focus stop being offered after 3 picks each. Thick Skin and Focus are the only rewards that last the whole run, so levelling up can build toward the attacks as well as toward survival.
- **Where:** level ups wait in the same queue as power-up rewards, so the map's reward screen shows them first, with green LEVEL UP cards and no Skip. When its timer runs out, the highlighted reward is taken. The results screen shows the song's XP, the bar to the next level and a "Level up" chip.
- **Not after the final boss:** the run is over, so its XP is counted but no reward is offered.
- **Bosses still matter:** a boss pays the most XP, and each boss raises Gauge pressure and recharges armed power-ups, as before. Beating a boss no longer grows max life by itself.
- **Extra Life overlap:** Extra Life grows max life too, toward the same cap.

## Song pool

The mod ships no songs. It ships a starter list of ITG-rated packs and songs, and players find and install those packs themselves. ITG ratings come first because Simply Love players already think in that scale and play with ITG timing.

### Phase 1: starter list

- **List, not files:** a data file names the packs and songs in the starter pool, with their meters.
- **Detection:** at launch the mod scans installed songs, matches them by title, artist and step count (so renamed folders still match), and shows what’s missing.
- **Partial pools work:** a run uses whatever part of the list is installed, as long as the chosen band has at least 30 charts.
- **Fallback:** the Club Fantastic packs that come with ITGmania count toward the pool, so a fresh install can play right away.
- **Daily seed:** daily runs draw only from songs every player is guaranteed to have, so everyone plays the same chart list.

### Phase 2: folder picker

- Players choose one or more song folders to build runs from. Built: run setup's Songs row opens a folder screen with Max length (2:20, 3:00, Any), Charts (All charts, Expert only, Hard + Expert, Hard only, Medium and up, Hardest per song; DDR folders show DDR names: Challenge only, Expert+, Expert only, Difficult and up), Starter list, All folders, and every installed folder with a checkbox and its song count.
  - **All folders** uses every installed folder, including ones installed later; unchecking a folder leaves it out. Start on All folders turns every folder back on.
  - **A pick** uses only the checked folders. Checking a folder while on the starter list keeps the starter packs and adds it.
  - **Song lists** are the player's own picks of charts, from any folders (Scripts/Roguelike/SongLists.lua). The folder screen lists them under All folders, with **+ New song list** after them; Start on a list uses it for runs, Right opens it in the builder (ScreenRoguelikeList). The builder shows the folders, then a folder's songs, each with chips for ALL and every chart and its meter: Left and Right pick a chip, Start puts it on or takes it off, and a Whole folder row does the lot. It also renames the list (the engine's text entry) and deletes it (Start twice). The status line counts the list's charts in the player's band and warns under 30, the least a run needs. Lists ignore Max length and Charts.
    - Each list is a text file in the profile's Roguelike/lists folder, one Pack/Song folder/Difficulty per line, so it can be copied into a friend's profile; charts they don't have are counted as not installed. The engine can't delete files, so a deleted list is overwritten with a marker and skipped. Guests have no lists.
    - A run keeps its list's chart ids and name, so editing the list later doesn't change a run in progress. Its run code is list 0, like other own-folder runs, and the summary names the list and its folders.
    - A list keeps the order its charts were added in (the file's order; taking a chart off and on again moves it to the end).
    - **Setlists** (built after Beta 0.1): Start again on the list in use switches it from a pool to a setlist, and back. A setlist run plays the list's stages in order, bosses included, and starts again from the top after the last stage (Endless carries on down the list). A stage is one chart, or up to 4 to choose from on the map: in the list builder, the Setlist order row lists the charts in order, Start makes a chart another choice for the stage above (or its own stage again), and Left/Right move it. In the list file a choice is a line starting with +. A boss plays its stage's first chart. A stage's charts are rated against each other for their tier: below the stage's middle meter Easy, above it Hard, a stage of one Normal. There are no elites; shops, rests, events, encounters, twists, attacks and curses work as usual. Charts that aren't installed are skipped, and so is a stage left with none. Run setup takes the band from the list's lowest and highest meter and can't change it, and one chart is enough to start. Setlist runs are marked like a typed seed: no achievements, unlocks, heat progress or records, while lifetime totals, the collection and run history still count. The summary's subtitle says "Setlist (doesn't count)".
  - The choice is saved per profile (settings.json); a guest's lasts until the game closes.
  - **Run codes:** a run on the starter list at its own length limit names the list version (7F3K-92QD-SB2-0913). Any other choice is list 0, "your own folders" (7F3K-92QD-SB0-0913): the code can't hold folder names, so the run summary shows them. Retry and New run from the summary keep the run's folders.
  - Runs on the player's own folders count toward achievements.
- **Rating scales:** each folder has a scale, set with Left and Right on its row. Runs work in ITG numbers, so folders on different scales can share a run. The DDR tables are first guesses, to tune in playtests.

  | Scale    | For                                       | Converted to ITG                                                     |
  | -------- | ----------------------------------------- | -------------------------------------------------------------------- |
  | ITG      | Old ITG (1–13), ITL and most packs today  | Unchanged                                                            |
  | DDR 1-10 | Classic DDR feet                          | 1–6 unchanged, 7→8, 8→9, 9→10, 10→12                                 |
  | DDR 1-19 | DDR X to World                            | Low numbers roughly halve; 10→6, 12→8, 14→9, 15→10, 17→12, 19→14     |

  - The map shows a converted chart's own number too, such as "10 (DDR 9)".
  - Setting a starter pack to a DDR scale makes the run list 0, like any other custom choice.
- **Sparse tops:** many folders have only a few charts at their highest meters (an old DDR pack's single 10; ITL Online 2026 has five 14s and one 15). Bosses pick their songs first, from the top of their band down through it, and only then go above it. So the hardest chart goes to a boss, not to the Hard song before it, and the next boss takes the meter below.
- Later, if the above isn't enough: custom difficulty pools (Easy, Normal, Hard and Boss ranges set by hand) as an advanced option.

### Phase 3: rating from the chart

- The mod estimates difficulty from chart stats, such as notes per second and stream measures, so any folder fits one scale whatever its original rating system.

## Economy

Coins are worked out in a fixed order, and the results screen shows each step in that order:

1. **Base** from the song’s score (table below).
2. **× plate** multiplier.
3. **× percentage bonuses added together:** the song's difficulty label (Easy +0%, Normal +15%, Hard and elites +30%; mini bosses +15%, bosses +30%), +10% on Battery.
4. **× power-up multipliers** multiplied together, capped at ×2 combined.
5. **Cap:** a song pays at most 4 times its base.
6. **Round down.** Interest is paid separately after the song.

| ITG score  | Base |
| ---------- | ---- |
| 99% and up | 22   |
| 98–98.99%  | 20   |
| 96–97.99%  | 18   |
| 94–95.99%  | 15   |
| 91–93.99%  | 13   |
| 88–90.99%  | 10   |
| Below 88%  | 6    |

The first table (36 down to 10) gave too many coins, with a good player buying two or three things every shop, so it was halved (18 down to 5). That left a full run too few power-ups, so Beta 0.2 raised it about 25% (to these numbers) and cut power-up prices (see Shop).

| Plate                       | Multiplier |
| --------------------------- | ---------- |
| Full Fantastic Combo (quad) | ×2         |
| Full Excellent Combo        | ×1.5       |
| Full Combo                  | ×1.25      |
| 1–2 combo breaks            | ×1.1       |
| Clear                       | ×1         |

**What breaks a plate:** plates follow ITG’s combo rules. A combo break is a Miss, a Decent or a hit mine; each one knocks the player out of Full Combo and counts toward the 1–2 combo breaks tier. Dropped holds and rolls don’t affect the plate, though on Battery they still cost a heart.

Example: a 97% Full Excellent Combo on an Easy song on Battery pays 14 × 1.5 × 1.1 = 23; the same on a Hard song pays 14 × 1.5 × 1.4 = 29.

### Simulated runs

Made with the first payout table, before it was halved; coins per song are now about half these.

A simulation of 3,000 Standard runs per player type, counting coins earned before the final boss (5 songs plus interest):

| Player   | Typical score | Coins per song | Coins before final boss |
| -------- | ------------- | -------------- | ----------------------- |
| Average  | 90–95%        | about 24       | about 140 (127–156)     |
| Advanced | 98–99%        | about 48       | about 260 (236–297)     |

- **Average players** can afford 2 to 3 power-ups plus a heal before the final boss; **advanced players** about twice that. Skill pays without making the shop trivial.
- **A steeper table** (5 coins below 90%, 35 at 98% and up, quads ×3) gave average players about 84 coins a run and advanced players about 320, a 4× gap that starves most players.
- **Stacking:** an advanced player with Streak Fever and Glass Cannon earns about 95 a song, and about 1 song in 10 hits the ×4 cap.
- **Check in playtests:** the simulation assumes plate odds and score spreads, and predates the difficulty labels (it used +10% per meter above the band floor), so Hard picks now earn somewhat more; replace it with real numbers from the first playable.

* **Difficulty bonus:** Easy +0%, Normal +15%, Hard +30%, so the harder choice on each stage always pays more.
* **Rising prices:** shop prices go up 15% after each boss, so early savings and late spending stay balanced.
* **Multiplier cap:** power-ups can raise a song’s total multiplier to ×4 at most, and power-up multipliers together to ×2, so stacked boosts can’t break the economy.
* **Skipping pays:** passing on a reward choice gives 10 currency.
* **Full slots:** picking a reward with every slot full opens a list of the player's power-ups with their sell prices; selling one makes room and takes the reward. Back returns to the choices, where Skip still pays 10.
* **Cut songs:** payouts scale with note count, so a quad on a 45-second cut pays less than a quad on a full song.
* **Starting coins:** Standard, Long and Endless start with 0 coins; Quick starts with 30. Every Roguelike run (not Song Path) starts with one free common power-up, on top of any a loadout gives; the map's message line names it (and what it does) on the run's first visit.
* **Score for tiers:** the score is cut off at two decimals, the way Simply Love shows it, so the tier always matches the number on screen.

### Shop

The shop shows little, so every reroll is a real decision, as in Balatro, where a shop offers about 2 joker slots and each reroll costs more than the last.

- **2 power-up slots.** With 16 power-ups in version 1, showing 3 at a time would reveal most of the pool in a few visits and leave nothing to reroll for.
- **Services:** Heal 1 heart and Break Time are always there. **Upgrade** (once per shop) shows while the player holds a power-up that isn't upgraded yet: pick one and it becomes its "+" version, a stronger form of the same power-up (Vampire+ heals per 75 combo, up to 3), in the same slot. Each power-up upgrades once. It costs 40 for a common, 55 for an uncommon and 70 for a rare; the card shows the cheapest of yours, and the detail panel shows the "+" text before paying. The "+" shows on its name and tag (Vampire+, VMP+). It counts as paid for the power-up plus the upgrade, for selling, and keeps its theme. The "+" numbers are in the "+" versions list below and docs/upgrades-proposal.md. It gives coins a use once the slots are full (see docs/balance-sim.md). Remove curse appears only while the player holds a curse. With one curse it's a card named after it; with two or more they share one "Remove a curse" card, and Start opens a pick in the details panel (Left and Right go through the curses, Start lifts the one shown, Up or Back cancels), so the row never grows with the curses. About 1 shop in 3 also has a Deal (see Curses). Break Time stays hidden until its break screen is built.
- **Reroll:** costs 10, then 15, then 20 within the same shop, and resets at the next shop. It replaces only the 2 power-ups, never shows an item already offered in that shop, and draws from the shop’s own random stream so seeds stay fair.
- **Later:** an unlockable upgrade can add a third power-up slot, like Balatro’s Overstock voucher.
- **Prices:** common 15, uncommon 35, rare 65, Heal 25, Break Time 15, Upgrade 40 / 55 / 70 by rarity, all rising 15% after each boss. (Beta 0.1 had 20, 45 and 80 for power-ups; a full run gave too few.)
- **Rarity odds per slot:** 70% common, 25% uncommon, 5% rare. Each shop without a rare adds 3 points to the rare odds until one appears.
- **Early shops fit your coins:** before the first boss, a shop never offers a power-up that costs more than the coins you have when its stock is rolled (walking in, or after paying for a reroll). A rarity that costs too much drops to the next one down, and commons are offered even when they don't fit, so the shop is never empty. From the first boss on, shops roll by the odds above whatever your coins, so a rare you see is something to save up for. (Playtest: Standard starts with 0 coins, so the first shop after one song's pay kept showing uncommons and rares out of reach.)
- **Lucky encounters:** beating an elite raises the next shop’s rare odds to 20%. Elite rewards are uncommon or better, and boss rewards are rare.
- **One of each:** a player can’t hold two of the same power-up, and the shop never offers one they hold.
- **Selling:** returns half the price paid, rounded up (Piggy Bank returns all of it, plus the interest saved in it). Power-ups received free (rewards, and the starting power-up) sell for 10 coins, the same as skipping a reward, so taking a reward just to sell it never beats skipping.

## Power-ups

Players hold up to 5 power-ups. Taking one more means selling one, which keeps builds focused. On Standard, Long and Endless each mini boss beaten opens one more slot, up to 7 (Quick stays at 5): the slot opens before the mini boss's free reward, so the build grows across the run and late coins still buy something. The results screen says "New slot: you can hold 6 power-ups", and the top bar and the shop's power-up row show the extra slots.

- **Rewards:** each reward offers 3 choices plus a skip. Elites and bosses lean toward rare.
- **Rarity:** common, uncommon and rare. Shop prices follow rarity.
- **Activation:** every power-up is passive, or armed before a song and fired automatically at a set point, such as the densest 8 measures. Nobody has to hit a menu button mid-stream, and many home pads have none.
- **Consumables:** marked “once”; they’re used up when they fire.
- **Score integrity:** notes handled by an assist never count toward a plate.
- **Hearts:** “life” in the effects below means one heart, so every power-up works on both lifebars.
- **Only upsides:** no power-up trades a weakness for a bigger reward. Playtesting showed debuffs for a payout feel bad, so risk lives in the map's choices (Hard songs and elites, which can curse) and in shop deals instead. Storm Chaser is the one exception, on purpose: it makes Hard songs and elites throw 1 more attack for +20% pay, a choice for players who want attacks.
- **Armed power-ups recharge:** Mine Sweeper and Difficulty Dial are armed before a song and can be used once per stretch between bosses. They recharge after each boss, so they stay useful all run without being used on every song.
- **Before the song:** choosing a song on the map opens a small panel when the player holds Mine Sweeper, Difficulty Dial or Reroll, or has TINKER 2's free swap. Start arms or uses the highlighted one (the dial cycles off, one chart down, one chart up; Reroll asks for a second Start), and Play enters the song. Back puts everything away and returns to the map. If the map timer runs out on the panel, the song starts with what's armed; from the map itself the timer skips the panel. Without those power-ups, Start plays straight away.
- **Dialing down pays less:** a song dialed one chart lower pays as the next tier down (Hard and elites as Normal, Normal as Easy), so it trades coins for safety the way dialing up trades safety for +50%.
- **Elites from the first run:** elite nodes are on the map from the start, as in Slay the Spire, since they're the map's main risky choice.
- **Bosses can't be swapped:** Reroll and Difficulty Dial work on regular songs and elites, not boss songs, which are the stretch's planned fight. The dial picks the same song's chart one meter away if it has one, else another song at that meter, the same one every time for a seed.

| Power-up        | Type      | Rarity   | Effect                                                         |
| --------------- | --------- | -------- | -------------------------------------------------------------- |
| Extra Life      | Survival  | Common   | +1 max heart and heal 1                                        |
| Full Combo Heal | Survival  | Common   | Heal 2 hearts on a full combo                                  |
| Grip            | Survival  | Common   | Dropped holds and rolls cost no life                           |
| Mender          | Survival  | Uncommon | Heal 1 heart after every cleared song                          |
| Soft Step       | Survival  | Uncommon | Decents cost no life (not on boss songs)                       |
| Shield          | Survival  | Rare     | The first heart you'd lose in each song is blocked             |
| Vampire         | Survival  | Uncommon | Every 100 combo heals 1 heart, up to 2 per song                |
| Overheal        | Survival  | Uncommon | Heals can go 4 past max life; extra lives fade after each song |
| Last Stand      | Survival  | Uncommon | At 2 hearts or fewer, every 50 Fantastics heal 2               |
| Phoenix         | Survival  | Rare     | Once: a run-ending fail replays the song at 2 hearts           |
| Lifeline        | Survival  | Uncommon | Once a song: down to your last heart (Gauge: below 30%), heal 2 hearts (15%) on the spot |
| Window Widener  | Judgment  | Uncommon | Timing windows 1.5× for one song; plate capped at Full Combo   |
| Steady Hands    | Judgment  | Uncommon | Only misses break your combo                                   |
| Precision Lens  | Judgment  | Rare     | Fantastic window 25% tighter; +25% coins when 60%+ of the steps are Fantastics |
| Mine Sweeper    | Chart     | Common   | Removes all mines from the next song                           |
| Breather        | Chart     | Common   | Removes the 4 beats of notes before the longest stream         |
| Jump Thinner    | Chart     | Uncommon | Jumps in the densest 8 measures become single notes            |
| Crossover Cut   | Chart     | Uncommon | Removes crossovers and spins from the next song                |
| Difficulty Dial | Chart     | Uncommon | Next song one chart lower for less pay, or one higher for +50% pay |
| Autoplay Burst  | Chart     | Rare     | Once: autoplays the densest 2 seconds of a song                |
| Interest        | Scoring   | Common   | +1 currency per 5 saved after each song, up to 10              |
| Bargain         | Scoring   | Common   | Shop prices −20%                                               |
| Grade Insurance | Scoring   | Uncommon | Once: score payout can’t fall below the 95% tier               |
| Streak Fever    | Scoring   | Uncommon | Ending a song at 300+ combo pays ×1.5                          |
| Combo Bank      | Scoring   | Rare     | Your combo carries into the next song                          |
| Plate Upgrade   | Scoring   | Rare     | Plate counts one tier higher, up to Full Excellent Combo       |
| Reroll          | Selection | Common   | Once: swap the next song for another at the same meter         |
| Comfort Pick    | Selection | Uncommon | Once: play any song from your past runs at this meter          |
| Boss Bane       | Selection | Rare     | Removes the next boss’s twist                                  |
| Steady Eyes     | Combat    | Common   | Attacks in your songs last 25% shorter                         |
| Charged Up      | Combat    | Uncommon | Counter meter starts each song half full; Excellents fill it as much as Fantastics |
| Thrill Seeker   | Scoring   | Uncommon | Each attack played through adds +5% pay, up to +25%            |
| Calm Waters     | Combat    | Rare     | Every song throws 1 fewer attack, bosses too                   |
| Stun            | Combat    | Uncommon | Once: the boss skips its next attack                           |
| Clean Sweep     | Scoring   | Common   | A song with no Misses pays +20%                                |
| Lightning Rod   | Combat    | Common   | +2 coins per attack that arrives with the counter meter at least half full |
| Storm Chaser    | Combat    | Uncommon | Hard songs and elites throw 1 more attack and pay +20%         |
| Piggy Bank      | Scoring   | Uncommon | Sells for what you paid plus the interest earned while held    |
| Spare Parts     | Selection | Uncommon | Used-up Reroll, Phoenix and Grade Insurance come back after each boss |

**Version 1 power-ups (26):** Extra Life, Full Combo Heal, Grip, Mine Sweeper, Interest, Bargain, Reroll, Steady Eyes, Clean Sweep and Lightning Rod (common); Vampire, Mender, Soft Step, Difficulty Dial, Grade Insurance, Streak Fever, Charged Up, Thrill Seeker, Storm Chaser, Piggy Bank, Spare Parts and Lifeline (uncommon); Shield, Phoenix, Plate Upgrade and Calm Waters (rare). Glass Cannon, Speed Demon, Blindfold, Clutch Bonus and Scout were cut: the first three traded a weakness for a reward, Clutch Bonus only paid when nearly dead, and Scout added little to what the map already shows.

- **"+" versions (the shop's Upgrade):** Extra Life+ +2 max hearts and heal 2; Full Combo Heal+ heals 3; Grip+ also frees hit mines; Vampire+ 1 heart per 75 max combo, up to 3; Mender+ 2 hearts after a song with no Misses; Shield+ blocks 2 hearts; Soft Step+ works on boss songs; Phoenix+ replays at 4 hearts; Lifeline+ heals 3 hearts (25%); Mine Sweeper+ removes mines from every song, no arming; Difficulty Dial+ up pays x1.75 and down pays in full; Interest+ up to 15; Bargain+ -30%; Grade Insurance+ floor at the 98% tier; Streak Fever+ at 200 combo; Plate Upgrade+ two tiers; Reroll+ two uses; Steady Eyes+ 40% shorter; Charged Up+ meter from 75%; Calm Waters+ 2 fewer attacks in songs, 1 on bosses; Thrill Seeker+ 8% per attack up to 40%; Clean Sweep+ 35%; Lightning Rod+ 3 coins; Storm Chaser+ 35%; Piggy Bank+ twice the interest; Spare Parts+ restocks after elites too. The payout caps still apply.
- **Attack power-ups:** Steady Eyes, Charged Up, Calm Waters and Thrill Seeker are the only ones that touch the attacks every song throws, so a run can build around them instead of only healing. Steady Eyes and the Thick Skin level-up pick add up, but attacks never shrink below 40% of their length. Thrill Seeker counts the attacks that actually hit (not ones dropped for lack of room) and adds to the percentage bonuses, so the payout caps still apply.
- **Build themes:** every power-up belongs to one of five themes, and holding 2 or 3 of a theme switches on a bonus (Themes.lua; the reasoning is in docs/build-themes.md). Shop and reward cards show what taking one would switch on ("IRON 1 → 2: heals +1 heart"), the map and shop show the bonuses that are on ("IRON 2/3 · STORM 3/3"), and selling warns when it would switch one off. Shops stay fully random.

  | Theme  | Power-ups | At 2 | At 3 |
  | ------ | --------- | ---- | ---- |
  | IRON   | Extra Life, Grip, Soft Step, Mender, Shield, Phoenix, Lifeline | Heals restore 1 more heart (rest stops, the shop, Full Combo Heal, Vampire; not Mender) | The first heart lost in each song comes back after it |
  | FLOW   | Full Combo Heal, Vampire, Streak Fever, Plate Upgrade, Clean Sweep | A song at 96% or more pays +10% | +1% pay per 20 max combo, up to +30% |
  | STORM  | Steady Eyes, Charged Up, Thrill Seeker, Lightning Rod, Storm Chaser | A song with 3 or more attacks heals 1 heart after it | Boss and elite songs pay +25% |
  | HOARD  | Interest, Bargain, Grade Insurance, Piggy Bank | +3 coins after every cleared song | Each shop puts one power-up on sale at half price |
  | TINKER | Mine Sweeper, Reroll, Difficulty Dial, Calm Waters, Spare Parts | One free song swap per stretch | Song swaps offer 2 songs to choose from |

  Percent bonuses add to the song's percentage bonuses, under the usual caps; coin bonuses (Hoard 2, Lightning Rod) are paid after the payout, like interest. No theme switches off or weakens boss twists.
- **Shield on Battery:** the life meter gets one spare life for the song, and a SHIELD tag shows under the hearts until it's gone. **On Gauge:** the first 5% lost comes back after the song (it can't stop a fail mid-song).
- **Soft Step and Brittle cancel:** holding Soft Step while the Brittle curse is on leaves Greats and Decents costing as normal. Soft Step does nothing on boss songs, so The Perfectionist's Brittle twist always bites (playtesting: Soft Step cancelled it).

## Curses

Curses are forced modifiers, taken as deals or cast by risky choices on the map. Every curse states how long it lasts and can be removed at a shop. A held curse is always in view: a purple CURSED chip in the map's and shop's top bars (its name and time left), a purple "Cursed: …" line beside the notefield during songs, and a CURSED card on the results screen of the song that cast it.

- Hidden or Sudden for the next 3 songs
- Shuffle until the next boss
- Drunk, Tornado or another visual mod for 2 songs
- Arrow Color Lock: quantization colors become one color until the next boss
- Tight Belt: max hearts −1 until the next boss

**Version 1 curses (12):** each is set before a song, changes what costs a heart, changes the shop, or changes the song's attacks, so none needs new mid-song engine work. Arrow Color Lock waits for later, since it depends on noteskin support.

| Curse | Lasts | Effect |
| --- | --- | --- |
| Hidden | 3 songs | Arrows fade out near the receptors |
| Sudden | 3 songs | Arrows appear late, about halfway up (SuddenOffset 0.5 moves plain Sudden's line out) |
| Drunk | 2 songs | The arrow columns sway |
| Brittle | 2 songs | Greats cost a heart (2% on Gauge) |
| Shuffle | Until the next boss | Arrows shuffled between columns |
| Tax | Until the next boss | Shop prices +25% |
| Heavy Heart | Until the next boss | Power-ups don't heal (the shop's Heal still works) |
| Tight Belt | Until the next boss | Max hearts −1 |
| Restless | 2 songs | Attacks come 25% more often |
| Lingering | 2 songs | Attacks last 2 seconds longer |
| Ambush | 2 songs | Attack warnings come 1 beat ahead instead of a measure |
| Escalation | Until the next boss | Easy and Normal songs throw the strong attacks |

**How curses arrive:**
- **Risky choices:** clearing a Hard song has a 15% chance to cast a random curse, and an elite 40%. The map's song details show the chance, so it's a choice made knowingly. It comes from the events stream keyed by the node, so a seed always curses the same songs.
- **Deals:** taken by choice in the shop, for a reward (below).
- **One curse at a time:** while a player holds a curse, nothing casts or offers another. More than one at once felt bad in playtesting with this few curses; that can loosen once there's more variety.
- **Removing:** curses wear off on their own, or the shop's Remove curse lifts one.

A typical deal: “Take Hidden for the next 3 songs and gain 2 hearts.”

**Version 1 deals happen in the shop**, since mystery nodes wait for later and a shop follows every song. About 1 shop in 3 shows a Deal card next to the services: a curse the player doesn't hold, and what taking it pays. Deals are always optional, cost nothing, and don't count as buying (Window Shopper).

| Curse | Pays |
| --- | --- |
| Hidden for 3 songs | +2 hearts or +45 coins |
| Sudden for 3 songs | +2 hearts or +45 coins |
| Drunk for 2 songs | +1 heart or +35 coins |
| Brittle for 2 songs | +2 hearts or +55 coins |
| Shuffle until the next boss | +1 heart or +35 coins |
| Tax until the next boss | +1 heart or +30 coins |
| Heavy Heart until the next boss | +45 coins |
| Tight Belt until the next boss | +55 coins |
| Restless for 2 songs | +1 heart or +40 coins |
| Lingering for 2 songs | +1 heart or +40 coins |
| Ambush for 2 songs | +1 heart or +35 coins |
| Escalation until the next boss | +45 coins |

- **Hearts or coins:** even odds, from the seed; coins when the hearts wouldn't fit. Coins rise 15% after each boss, like prices.
- **No instant refunds:** a curse taken in a deal can't be removed in the same shop, so paying more than Remove curse costs (40) isn't free money.
- **Seeds:** the deal comes from the events stream, keyed by the shop's node, so it never changes the shop's power-ups.

## Bosses

Bosses come in two sizes. Their twists are shown at the start of the stretch leading to them, like Balatro’s boss blinds, so players can build toward them.

- **Mini boss:** a chart at the top of the band (or the highest meter below it that has one left) with one twist. Beating it levels the player up and grants an uncommon power-up.
- **Boss:** a chart at the top of the band (or the highest meter below it that has one left) with one twist; in Endless, from the 3rd boss on, two twists. Beating it levels the player up (see Level ups) and grants a rare power-up. It doesn’t heal, so missing life still needs the shop.
- **Final boss:** the last boss of a Quick, Standard or Long run. Beating it wins the run.
- **Picking the final boss:** run setup's Final boss row (Roguelike only) is Random by default; Left and Right pick any of the bosses, met or not (ones not met yet show as ???), so a player missing a boss for the collection doesn't have to hunt for it. The mini bosses are then drawn from the others, and the songs and the rest of the map are the same as without the pick. The run keeps the pick (Retry keeps it too), the summary says "Final boss: picked", and the run still counts toward achievements. Run codes and seeds don't carry it.

**Bosses (13):** eight can appear as a mini boss or a final boss; five only ever end a run. Each has one twist. Attacks use only arrow mods ITG's marathon courses already changed mid-song, or are fight attacks on the counter meter and HP (see Boss attacks and counters); twists are set before the song, change only the lifebar, or change only the boss fight. More bosses that use newer engine mods are planned in docs/bosses-proposal.md.

| Boss | Attacks | Twist |
| --- | --- | --- |
| Ghost | Hidden, Sudden, Dark, Fade (arrows half see-through), Vanish (arrows vanish midway and reappear near the receptors) | Blackout: Hidden for the final 12 seconds |
| Tornado | Drunk, Tornado, Tipsy, Zigzag, Scatter (each arrow at its own speed) | Drain: half healing (half, rounded up, after the song on Battery) |
| DJ Rewind | Speed up or slow down 10%, Boost, Brake, Reverse, perspective, Boomerang (arrows fly past, then come back), Throwback (your speed mod at 1x) | Tempo: song rate 1.1× |
| The Perfectionist | Mini (arrows shrink), Blink, Pulse (arrows grow and shrink) | Brittle: Greats cost a heart |
| Mirror Twins | Reverse, and three that take turns, swapping every measure: Ping-pong (the scroll flips and flips back), Seesaw (Split, then Cross: the right half, then the middle columns, scroll the other way), Tag team (Alternate, then Split) | Mirror: the chart is mirrored |
| Captain Swell | Wave, Bumpy, Beat, Expand | Undertow: a light Tipsy sway all song |
| The Jester | Dizzy, Confusion, Twirl | Turned: the chart is turned Left or Right, from the seed |
| The Leech | Jam, Siphon, Guard (fight attacks), Dark, Fade | Thick Hide: counter hits deal half damage and parries full, but it has 10 points less HP (60% mini, 65% final) |
| Static (final only) | Glitch (Zigzag + Blink), Snow (Fade + Scatter), Dead channel (Dark + Vanish), Jam | Interference: the receptors half dark all song |
| Vertigo (final only) | Spiral (Tornado + Twirl), Freefall (Hallway view + Boost), Tilt-a-whirl (Distant view + Dizzy) | High Wire: the arrows wobble side to side all song (Drunk at 40%) |
| The Conductor (final only) | Crescendo (Boost + Beat), Rubato (Brake + Wave), Fermata (10% slower + Pulse), Throwback (1x) | Tempo: song rate 1.1× |
| The Hydra (final only) | Hidden, Drunk, Wave, Mini, Boost, Tipsy, Siphon, every one paired | Regrowth: each attack lasts a second longer than the one before, up to 6 more |
| The Wall (final only) | Spotlight (Hidden + Sudden), Seasick (Drunk + Wave), Whiplash (Brake + scroll flip), Funhouse (Mini + Expand), Guard | Heavy: half as many attacks, each half again as long, and 10 points more HP (85%) |

**Stacking:** mini bosses throw one attack at a time. Final bosses pair about half their attacks with a second, different one that starts a measure later, so two run at once; The Hydra pairs every attack. Two attacks that set the same mod never pair, and the limit of 3 visual effects still holds (a second attack waits its turn). Combo attacks, the final-only bosses' own, set two mods at once and count as one attack; they're the disorienting length (5 seconds before the song's scale). **Placement:** a run's mini bosses and most finals come from the eight that can be either. The seven from Beta 0.1 are shuffled with the map's stream as before, and bosses added since are slotted into that order from their own stream, so a seed's map and songs stay the same as bosses are added (only which boss sits where changes). A final has a 5-in-13 chance of being one of the final-only bosses instead, drawn from its own stream. The map's boss box says "Some attacks come two at once" (or "two at a time" for The Hydra), and the song details add it to the attack line.

The Perfectionist and Mirror Twins came back in a form that needs no mid-song rule change: Brittle and the turn are set before the song, and Invert only moves where columns are drawn. Flip (left and right columns swapped mid-song) was tried and cut: it wasn't fun. The Wall arrived in Beta 0.2 with Heavy instead of its planned band +2 chart, since bosses sit at the top of the band.

### Medley bosses

Boss songs are medleys: one continuous track made of cuts from 3 songs, with a short pause of about 2 seconds between them as the music changes, like the mashup boss in Pump It Up RISE’s Skill Up Zone.

- **Final exam:** a final boss’s medley is built from songs cleared earlier in the run, so it changes every run.
- **Ramp:** each segment is harder than the last, ending at the top of the band.
- **One lifebar:** the bar carries through all segments with no healing in between.
- **How it’s built:** before the boss, the mod trims each song’s audio, joins the clips with silence between them, and merges the charts into one file. Each segment keeps its own BPM and offset, and the pause covers the jump between them.
- **Transitions:** each pause is filled with a sound effect, such as a DJ scratch, a vinyl stop or a rewind, picked at random from a small set that players can replace. It plays only inside the pause, never over notes.
- **Count-in:** the effect ends with 4 ticks at the next segment’s BPM, and a banner shows the segment number (2/3) and its BPM, so players can find the new tempo before the first note.

### Boss characters

Every boss is a character with a name, a portrait and a one-line taunt, like the opponents in Friday Night Funkin’. Its twist and attacks match its personality.

| Boss              | Personality                     | Twist and attacks                           |
| ----------------- | ------------------------------- | ------------------------------------------- |
| DJ Rewind         | Showboat who loves tempo tricks | Speed ups, slow downs and sudden BPM-display changes |
| The Perfectionist | A fussy judge                   | Greats cost a heart; shrink and blink bursts |
| Ghost             | Quiet and sneaky                | Hidden and Sudden bursts                    |
| Mirror Twins      | Two voices finishing each other's lines | Mirrored chart; scroll flips that take turns |
| Tornado           | Chaotic                         | Drunk and Tornado wobbles                   |
| Captain Swell     | A seasick pirate                | A swaying chart; wave, bump and beat bursts |
| The Jester        | A prankster                     | A turned chart; spinning arrows and receptors |
| The Leech         | A polite parasite               | Thick Hide; attacks the meter and HP        |
| The Wall          | Big and slow                    | Heavy: few long combo attacks, more HP      |

### Boss attacks and counters

Bosses fight back during the song, like Guitar Hero’s Battle Mode.

- **Attacks:** short modifier bursts in the spirit of ITG’s old marathon courses, starting on a measure line and lasting a set number of seconds whatever the BPM. Each kind has its own base length: calm ones 8 seconds (Hidden, Sudden, Dark, Drunk, Tipsy, Wave, Bumpy, Beat, Expand, Mini, Boost, Brake, Fade, Zigzag, Pulse, the 10% speed change), medium ones 6 (Tornado, Blink, Twirl, Vanish, Scatter, Boomerang, Hallway, Distant, Incoming) and disorienting ones 5 (Reverse, Invert, Split, Alternate, Cross, Dizzy, Confusion). The song scales that: ×0.75 on Easy, ×0.875 Normal, ×1 Hard, ×1.125 elites and mini bosses, ×1.25 bosses, give or take half a second.
- **Auras:** a light effect for the whole song on top of the twist, about as noticeable as Undertow's sway. Final bosses have their own (a boss that can also be a mini boss has it only as the final): Ghost Haunt (arrows 20% see-through), Tornado Breeze (a little Tornado swirl), DJ Rewind Bass drop (Beat at 50%), The Perfectionist Fine print (smaller arrows), The Jester Giddy (slow Dizzy spin), The Leech Sap (Brake at 30%), The Conductor Baton (Pulse at 15%: at 30% it may have cost a playtest song), The Wall Looming (bigger arrows). Captain Swell, Static and Vertigo's twists already last the song; Mirror Twins and The Hydra have none. Every elite rolls one of the eight from the events stream. An aura adds to the player's own value (their Mini, say), takes one of the 3 visual effect slots, and shows on the map (the boss box, an elite's details) and on the boss card. Not in Song Path.
- **Speed attacks come alone:** an attack that changes how fast the arrows come (Boost, Brake, the 10% speed changes, Throwback, and the combos Rubato, Crescendo, Freefall, Whiplash and Fermata) never pairs with a second attack, in the plan or when a boss is enraged. In the first logged playtest, every attack missed against DJ Rewind was in a pair, 4 of 5 with a speed change. The Conductor's attacks are all speed attacks, so it never stacks; enraged, it attacks more often like a mini boss.
- **Attack log:** each song with attacks saves every attack to the run history (history.json): its kind, whether it overlapped another, whether it had a Miss, and the taps, Fantastics, Greats-or-worse and Misses during it. The log file gets a line per song too ("each attack"). For seeing what a player keeps missing, and for tuning from friends' files.
- **Throwback** sets the player's own kind of speed mod to what reads as 1x: XMod 1, a CMod of the BPM playing when it lands, or an MMod of the song's top BPM. The tempo bosses (DJ Rewind, The Conductor) and Hard songs and elites throw it; it lasts like a medium attack and never pairs with another speed change.
- **Sudden** (the attack, the curse and Spotlight) also sets SuddenOffset 0.5, so arrows appear about halfway up instead of a third of the way: plain Sudden was too late to read.
- **Warning:** an icon shows each attack one measure before it lands, and no more than 3 visual effects (curses, twists and attacks together) are active at once; an attack that would make a fourth waits its turn.
- **Counter meter:** each Fantastic adds 1% (100 in a row fill it), an Excellent 0.5% and a Great 0.25%; a Decent takes 5% off and a Miss 10%. The meter is spent on each attack as it lands, cutting its length by up to 30%: a full meter takes 30% off, a half-full one 15%. It goes back to 0 either way. Attacks are never blocked outright (playtesting: blocks and big cuts made attacks too easy to skip, and half off still felt too short).
- **Fight attacks:** Jam (the meter can't fill), Siphon (each Miss heals the boss 10 HP) and Guard (counter hits deal half, the Guard's own included; parries still deal full). They set no arrow mods, so they don't count toward the 3 visual effects; they last like medium attacks (Siphon like calm ones), can be parried, and show as plum chips, with the meter's note saying which one is on. Only bosses throw them: The Leech (all three), Static (Jam), The Hydra (Siphon) and The Wall (Guard).
- **Boss HP** (docs/boss-hp.md): bosses and mini bosses have HP, worked out per song from its attacks and tap count. The meter an attack spends hits the boss (a counter hit), and an attack played through with no Miss hits it for 40 (a parry). At half HP the boss is enraged: a mini boss's attacks come 25% more often, a final boss's come in pairs. Knocking it out (70% of the most damage for a mini boss, 80% for a final boss) stops the attacks for the rest of the song (the twist stays), and a knocked-out mini boss's reward is rare instead of uncommon. Surviving still clears the song as before.
- **How often:** about one attack every 30 seconds on Easy songs, 24 on Normal, 18 on Hard, 14 on elites, 15 from mini bosses and 12 from bosses, with at least 2, 3, 4, 5, 4 and 5 when the song has room. Each attack gets a measure of warning, and they never overlap. Easy and Normal draw from a mild list (Hidden, Sudden, Drunk, Tipsy, Wave, Dark, Boost, Brake, Fade, Zigzag, Pulse); Hard and elites add the 10% speed change, Expand, Bumpy, Beat, Mini, Blink, Tornado, Vanish, Scatter, Boomerang and Cross; bosses use their own. The song details on the map say how often, and non-boss songs get a short card (label, attacks left, chips) with the counter meter. Not in Songs only.
- **First version:** the plan comes from the run's seed and the boss node, so a seed always throws the same attacks at the same beats, spread across the song with none in the first 4 or last 2 measures. The speed change works on whatever kind of speed mod the player uses. An attack that never finds room before the end is dropped. The boss card from the Boss mock-up sits on the side away from the player's notefield, with the warning above it and the counter meter below; Simply Love keeps its own score, lifebar and song progress, so the mock-up's left panel isn't drawn. Each boss has a pixel portrait and a taunt.
- **How it’s built:** attacks are timed modifiers, the same technique ITG’s Marathon mode used for its scripted distortions.

### Tug-of-war bar

Boss fights add a tug-of-war bar that starts in the middle. Good hits pull it toward you and misses pull it toward the boss.

- **Win:** end the song with the bar on your side to beat the boss and get its reward.
- **Lose:** end on the boss’s side and you lose 4 hearts and the reward, but the run continues if you have hearts left.
- Your lifebar still works as usual during the fight, so running out ends the run.
- **Final boss:** losing the tug-of-war on a final boss ends the run without a win.

| Twist         | Effect                                                                           |
| ------------- | -------------------------------------------------------------------------------- |
| Heavy         | The Wall: half as many attacks, each half again as long, and more HP              |
| Thick Hide    | The Leech: counter hits deal half, parries full, less HP                          |
| Blackout      | Hidden for the final 12 seconds                                                  |
| Drain         | Half healing: the gauge refills at half its rate during the song, and on Battery (which never refills mid-song) power-ups heal half, rounded up, after it |
| Perfectionist | Decents cost 2 hearts                                                            |
| Tempo         | Song rate 1.1×                                                                   |
| Back to Back  | Two songs in a row with no shop between                                          |
| Swap          | Plays on the other lifebar type for this song, starting from your current hearts |

## Synergies

Power-ups combine into builds, the way jokers stack in Balatro. When two held power-ups interact, the shop and reward screens mark them, so players discover combos instead of reading a wiki.

- **Combo Bank + Streak Fever + Steady Hands:** a combo carried across songs keeps paying ×1.5, and one miss breaks the engine.
- **Glass Cannon + Shield + Hold Steady:** few lives but forgiving rules, for double payouts.
- **Precision Lens + Plate Upgrade:** a precision build that turns near-quads into jackpots.
- **Interest + Scout:** a saver build that plans a safe path and spends big before the final boss.
- **Speed Demon + Window Widener:** faster songs with looser windows; it pays through score, since the plate is capped.

## Meta progression

Unlocks add options, not raw power, as in Slay the Spire and Balatro. Permanent stat boosts would let grinding replace skill.

- **Gradual pool:** a new profile's runs draw from 14 power-ups: Extra Life, Full Combo Heal, Grip, Mine Sweeper, Reroll, Vampire, Bargain, Grade Insurance, Streak Fever, Plate Upgrade, Steady Eyes, Charged Up, Calm Waters and Thrill Seeker. Achievements add the other 6 (see the table below). Seeded runs and retries use all 20, so a shared seed plays the same for everyone; guests get the starting 14.
- **Loadouts:** Tank (14 lives, prices +20%), Precision (starts with Precision Lens, 8 lives), Gambler (starts with All In and 30 currency).
- **Version 1 loadouts:** Standard (the usual hearts: 4, or 5 in a Standard run; normal prices), Tank (unlocked by Boss Hunter: 2 more hearts and a heart cap 2 higher, shop prices +20%) and Precision (unlocked by Precision Run: 1 fewer heart and a cap 1 lower, starts with a free Plate Upgrade, since Precision Lens comes later). Run setup has a Loadout row; Left and Right pick among the unlocked ones, and Retry and New Run on the summary keep it. Loadouts aren't part of the run code, like the difficulty band.
- **Heat levels:** each win unlocks a harder tier that adds one rule, such as fewer starting lives, pricier shops or nastier boss twists, like Ascension in Slay the Spire.
- **Version 1 heat (5 levels):** each level keeps the ones below it. 1: shops cost 15% more. 2: every song throws 1 more attack. 3: Hard songs and elites curse twice as often (30% and 80%). 4: start 1 heart lower (Gauge: at 90%); the maximum stays, so it can be healed back. 5: bosses' attacks last 25% longer, and rest stops heal 1 heart (Gauge: 5%). Quick and Standard each have their own ladder; winning a normal run at a mode's highest heat unlocks the next (seeded runs and retries don't). Song Path has no heat. Run setup's Heat row, under Loadout, chooses from 0 up to the highest either mode has unlocked and starts at the highest; a mode with less unlocked plays at its own highest, and the mode rows say which heat each would use. The map header, the run summary and retries carry the heat, the song panel lists "Heat N" with what hurts the attacks, and the summary pops up "Heat unlocked" after a win that unlocks one. Not in run codes yet.
- **Run history:** past runs, best currency and furthest stage per mode and profile.

## Achievements

Achievements are the main way new content unlocks, like Balatro’s discovery goals: each one names a challenge, and most unlock a power-up, loadout, mode or cosmetic.

| Achievement      | How to earn it                                        | Unlocks                        |
| ---------------- | ----------------------------------------------------- | ------------------------------ |
| First Steps      | Finish your first run, win or lose                    | Shield, Soft Step, Difficulty Dial |
| Mini Menace      | Beat a mini boss                                      | Phoenix                        |
| Champion         | Win a Standard run                                    | Title: Champion (Long is open from the start in Beta 0.2) |
| Long Hauler      | Win a Long run                                        | Title: Long Hauler (built after Beta 0.1; designed as "Marathoner", renamed because Marathoner is a lifetime title, and Endless it would have unlocked is open from the start) |
| Deep End         | Clear 25 stages in one Endless run                    | Title: Deep Diver (built in Beta 0.2) |
| Untouchable      | Win a run without losing a heart                      | Profile title                  |
| Clutch           | Beat a boss at 1 heart                                          | Mender                         |
| Precision Run    | Win with every song at Full Excellent Combo or better | Precision loadout              |
| Quad Squad       | Quad 3 songs in one run                               | Precision Lens (a profile title in version 1, until Precision Lens arrives) |
| Hoarder          | End a run with 300+ currency                          | Interest                       |
| Minimalist       | Win holding 1 power-up or fewer                       | Profile title                  |
| Cursed and Proud | Win while holding 3 curses                            | Curse-themed transition sounds |
| High Roller      | Win an All In bet                                     | Gambler loadout                |
| Shut Down        | Block 5 attacks in one boss fight                     | Lightning Rod                  |
| Boss Hunter      | Beat every named boss at least once                   | Boss Bane                      |
| Both Bars        | Win once with Battery and once with Gauge             | Profile title                  |
| Heat Wave        | Win at Heat 5                                         | Heat 6 to 8                    |
| Daily Regular    | Finish 7 daily runs                                   | Daily badge                    |

**Version 1 ships 10 of these:** First Steps, Mini Menace, Champion, Untouchable, Clutch, Precision Run, Quad Squad, Hoarder, Both Bars and Boss Hunter, plus 2 secrets. In version 1, Boss Hunter unlocks the Tank loadout, since Boss Bane comes later, and asks for 5 different bosses of the 7 rather than all of them, since a Standard run meets only 3. A new profile's shops draw from 10 power-ups: Extra Life, Full Combo Heal, Grip, Mine Sweeper, Reroll, Vampire, Bargain, Grade Insurance, Streak Fever and Plate Upgrade.

- **Lifetime ladders, Song Path goals and titles:** see docs/achievements-lifetime.md. Every song finished in either mode adds to six lifetime totals (Fantastics, notes hit, songs cleared, bosses beaten, best combo, and a secret Misses ladder), each with tiers that earn titles. Song Path runs have their own 7 goals. A profile wears one title, picked on the achievements screen, shown on run setup, the map, the run summary and under the side column during songs.
- **Secret achievements:** a few stay hidden as “???” with a vague hint until earned. Version 1 has two, each unlocking a profile title: **Window Shopper**, win a run without buying anything in a shop (rerolling is only looking) (hint: “Some shops are just for looking.”), and **By a Thread**, beat the final boss with exactly 1 heart left (hint: “Hang on until the very end.”). Secrets don't count toward the “N of 10 earned” total.
- **What counts:** normal runs and daily runs. Seeded runs and retries never count, the same rule as unlocks.
- **Popups:** an earned achievement appears as a small pixel badge on the song results or run summary screen, never during a song.
- **Achievements screen:** reached from the title, with earned badges, locked ones with their goal, and progress bars for counting goals like Daily Regular. The first version is reached from run setup's Achievements row instead, so Simply Love's title menu stays unchanged; newly earned ones are marked NEW until the screen has been seen.
- **First version:** the 10 version-1 achievements are tracked per profile in `Roguelike/progress.json` and checked when a run ends; the run summary shows each one earned as a popup. Power-up unlocks are granted: they join the pool for the profile's next unseeded run, and the popup says what's new in the shops. Loadouts, modes and titles are named but not built yet. Untouchable also fails if continuing an interrupted song cost hearts.
- **Healthy goals:** no achievements for playing many songs in one session; stamina is the player’s, not the game’s.

## Player experience

- **Save and quit:** the run saves after every song and screen, and players resume from the map. Abandon Run is always one menu away.
- **No mid-song restarts:** Simply Love players restart out of habit, so restart is off during a run, and pausing or quitting mid-song saves and exits the run, and the song costs 1 heart when it restarts. Without this, losing a run means nothing.
- **Speed mods:** the run uses the profile’s own speed mod (MMod or CMod), and nodes flag songs with big BPM changes or stops.
- **Score saving:** ITGmania can submit scores to GrooveStats automatically ([GrooveStats](https://groovestats.com/)), so runs never submit scores. Unassisted clears may still save to the local profile, tagged as roguelike.
- **Free assists:** the assist tick, beat bars and other accessibility options stay free toggles in the options menu, never power-ups to buy.
- **Clear numbers:** every power-up shows exact values and the next song’s adjusted rules before the song starts.
- **Fast menus:** map, shop and reward screens work with the standard menu buttons, in a few presses.
- **Run summary:** the run ends on a screen with the seed, mode, build (power-ups, then Thick Skin and Focus with their stacks), total currency and what ended it, plus a song-by-song list of score, plate, hearts lost and currency earned. It’s ready to screenshot and share, and it’s saved to run history (the last 100 runs, in the profile’s `Roguelike/history.json`; guests’ runs aren’t saved). The first version shows four totals (coins earned, hearts left, best score, stages cleared), names bosses in the song list, and has no achievement popup yet. A Packs panel under the bosses lists the packs the run's songs came from, with how many songs each gave, so a friend knows what to install for the same songs (one a line, or all on one line when a big build leaves little room); history entries keep the pack names too.
- **Daily seed:** a shared map and song list each day from the default pool, so friends can compare runs or race with Sync Start.
- **Version 1 daily run:** the main menu's Daily run row starts today's run right away (asking first when a saved run would end): a Quick run from the starter list with Gauge, the Standard loadout and no heat, drawing from every power-up like a typed seed, at the band of the player's last new run (kept in the profile's Roguelike/settings.json; setup's default before the first). Friends at the same band play the exact same run; at other bands, the same map, shops and bosses with their own songs. The seed comes from the date alone. Only the first daily run of the day counts toward achievements and heat; the try is used when it starts, so quitting doesn't give another, and later tries and retries are practice. The map title says DAILY RUN, and the summary says "Daily Dec 23 first try" or "practice". progress.json keeps the last day played and how many days have had a counted try (for Daily Regular later).
- **First run:** one-time tips instead of a tutorial run (Hints.lua): a TIP panel over the screen, closed with Start or Back, each shown once per profile (kept in its Roguelike/settings.json; a guest's last while the game runs). The first map explains picking a stop, the stops, and how hearts or the gauge carry over (Song Path's says what each label heals); the first shop explains slots, selling, services and interest; and the first time a boss or mini boss is one of the map's choices, a BOSS AHEAD tip explains attacks, the counter meter, parries and knockouts. A profile with finished runs only gets the boss tip. The map's and shop's timers wait while a tip is open.
- **Shop timer:** the shop closes after 45 seconds by default (30, 45, 60, 90 seconds or off in options). A visible countdown keeps runs moving; when time runs out, the shop closes and nothing is bought automatically. Map and reward screens have their own 15-second timer; when the map’s runs out, it takes the highlighted path.
- **Break Time:** a shop item that buys a 60-second break before the next song, for 15 currency, up to 3 minutes at once. The break screen shows a countdown and the next song’s BPM and meter, and players can skip it at any time.
- **Song results:** after every song, the run’s own pixel results screen replaces Simply Love’s evaluation screen: the score, plate, judgment counts and a timing histogram on the left, and a run panel on the right: the currency earned (score payout × plate × bonuses, shown step by step), hearts lost and healed, power-ups that fired, and boss attacks blocked. A gold NEW BEST tag ("was 91.05%") sits beside the plate badge when a cleared song beat the profile's old best on that chart (read from the engine's saved scores on this screen; a chart's first score isn't a best, and guests don't get one). Start continues to the map, and the screen moves on by itself after 15 seconds so it never stalls a run. Run scores never go to GrooveStats, since the run’s power-ups can change charts.

### Menu controls

Every run screen uses the standard menu buttons, like Simply Love's own menus: the arrows move, Start confirms and Back goes back. Most ITG setups have these mapped, on the pad's menu buttons or a keyboard.

| Input                    | Shop                     | Map                        | Reward pick                                   |
| ------------------------ | ------------------------ | -------------------------- | --------------------------------------------- |
| Up / Down / Left / Right | Left/Right move along a row; Down moves to your power-ups, Up back to the shop | Move between paths | Move between choices; Down moves to Skip |
| Start                    | Buy the highlighted item at once; on your own power-up, press twice to sell it | Choose path | Take the choice, or skip it on Skip |
| Back                     | Save and quit, asks first | Save and quit, asks first | Save and quit, asks first                     |

- **Input grace period:** each screen ignores input for its first second, so stepping off after a song doesn't trigger anything.
- **One row:** the 2 power-ups, then the services, then Reroll with its current price, then Leave Shop, all in one row.
- **Full slots:** buying a power-up with every slot full moves the cursor down to your power-ups with a note to sell one for it. Selling one then buys the picked power-up in the same step (a swap) if the refund covers it; the panel says so before the second Start ("Sells for 10, then buys Mender", or how many coins short). Going back up to the shop or moving to another card forgets the pick. There's no separate replace screen.
- **Save and quit in the shop:** the shop stays open in the save, so Continue returns to the same shop with the same stock, timer reset.
- **On-screen prompts:** keycaps in the bottom bar show what each button does on every screen.
- **Build and stats:** the map's view of the run's build no longer opens with Down, which now moves; its button is chosen when the view is built.
- **Pump layout (later):** on a 5-panel pad, down-left and down-right move, the center confirms, and up-left or up-right go back, matching Pump It Up's own menus.

### Mod menu before the run

The main menu has a Mods row that opens one short options screen, starting from the settings saved in the profile. It shows only the essentials, in plain words. During a run, the same screen opens between songs: just after choosing a song on the map, "Press START for options" shows for 1.5 seconds (as on Simply Love's song wheel), and a second Start opens it for that song. Leaving it, by Start or Back, plays the song. It opens before the run's own mods (curses, boss twists) are put on, so those never show there or get saved as the player's.

| Option           | Default                       | Why it’s here                                                                                             |
| ---------------- | ----------------------------- | --------------------------------------------------------------------------------------------------------- |
| Scroll speed     | Profile’s speed mod           | The one setting every player must have right                                                              |
| Scroll direction | Profile’s Standard or Reverse | Many players play Reverse; bosses can flip it                                                             |
| Note size        | Profile’s Mini                | Comfort and readability                                                                                   |
| Arrow style      | Profile’s noteskin            | Personal preference                                                                                       |
| Judgment font    | Profile’s judgment graphic    | Players read timing through it                                                                            |
| Visual offset    | Profile’s visual delay        | Sync matters more when every miss costs a heart; the machine’s global offset stays in ITGmania’s settings |
| Background dim   | Profile’s screen filter       | Readability during busy boss fights                                                                       |

- **Set by the run:** Mirror, Shuffle and other Turn mods, Hidden, Sudden and other visibility mods, perspective, song speed, lifebar type and fail rules appear locked, with one line explaining that curses, bosses and run setup control them.
- **No Way Offs:** Way Offs are off in every run, which also hides stray hits from worn or sensitive pads. A hit in the Way Off window counts as a miss. Decents stay.
- **Quiet settings:** everything else (error bar, measure counter, 10 ms Fantastics, column flash, notefield position, combo font, clap on notes and what to hide) comes from the profile without being shown, so players set it once in Simply Love’s own options.
- **Explanations:** the selected option shows a plain-language description and a tip next to a live preview of the arrows.
- **Controls:** this screen alone uses Up and Down to move between options and Left and Right to change them. Jumping on Up and Down together starts the run, so no menu button is needed.
- **Saved:** changes made here are saved back to the profile as soon as the player returns to the main menu.
- **Always visible:** the main menu and run setup show a YOUR MODS panel (speed, Mini, noteskin, judgment, scroll, perspective, filter, visual delay and any turn, hide or remove mods), so players can check them without opening the options.
- **Notes stay in:** mods that take notes out of the chart (No Mines, Little, No Holds, No Rolls, No Jumps, No Hands, No Quads, No Stretch, No Lifts) are turned off for run songs and put back afterwards; the YOUR MODS panel lists them as "Off in runs". Mine Sweeper's own No Mines still works. Run songs save to the player's normal high scores like any song, so this keeps those scores fair. Runs are a quick, different way to play, not a score-attack mode: no leaderboards.
- **Run effects come off:** what curses, boss twists and power-ups change applies to one song and is taken off after it, and anything the run sets (song speed, lifebar, Way Offs) goes back to the player's own setting when the run's song is over, so nothing carries into normal play.
- **First version:** the Mods row opens Simply Love's own options screen, without its Song Speed and Stepchart rows; its "what comes next" row offers Back to Main Menu instead of Gameplay. Run songs play at 1x whatever rate the player had set.

## Seeds and saving

### Shareable seeds

Every run has an 8-character seed, like Balatro’s, so friends can play the same run and compare.

- **What a seed fixes:** the map, the song on each node, shop stock, reward offers, mystery events, and each boss with its twists and attack timing.
- **Separate random streams:** the map, shops, rewards and events each draw from their own stream, so rerolling a shop or skipping a reward doesn’t change what comes later. Two players on one seed always see the same songs.
- **Readable codes:** letters and digits without look-alikes (no 0/O or 1/I), shown as two groups of four, such as 7F3K-92QD.
- **Entering a seed:** on the run setup screen, Left and Right move between the 8 slots and Up and Down change the character; a keyboard can type it directly.
- **Settings travel with it:** the run summary shows the seed with its mode, heat and lifebar (“7F3K-92QD · Standard · Heat 1 · Battery”), and the shareable run code carries them (see Run codes).
- **Missing songs:** a seed also records which song list it was made from. If a player lacks some songs, the mod swaps in a song at the same meter, chosen the same way for everyone, and the summary says how many were swapped.
- **No farming:** seeded runs go into run history but don’t count toward unlocks, as in Balatro.
- **Retry or start fresh:** when a run ends, win or lose, the run summary offers Retry Same Seed, with the same mode, heat, lifebar and difficulty, and New Run, with a fresh seed: Up and Down choose, Start starts it. The Back button returns to the title. A retry counts as a seeded run.
- **Run codes:** the seed itself stays pure randomness, 8 characters. What players share is a run code: the seed plus a short settings suffix, such as 7F3K-92QD-SB2-0913 (S for Standard, B for Battery, 2 for version 2 of the starter song list, and 0913 for a difficulty band of meters 9 to 13). The band is always 4 digits, so it can't be confused with the song list number; codes made before the band was added end after the song list number and use the band already chosen. Mode letters are Q, S, L, E and P (Path); lifebar letters are B and G. Entering a full run code fills in the settings; entering just the 8-character seed uses whatever settings are already chosen. This format is fixed before anyone shares a seed.

### Quick save and continue

- **Save and quit anywhere between songs:** pressing the mapped Back (exit) button on the map, shop, reward or results screen opens Save and Quit, which returns to the title in one step. It can’t be reached from the pad arrows, so a stray step never ends a session. Players without a Back button mapped see a one-time tip to map one in ITGmania’s input settings.
- **Autosave:** the run also saves after every song, purchase and choice, so nothing is lost if the game closes. Pad-only players can simply close the game between songs and continue later.
- **Continue first:** when a profile has a saved run, the first thing the mod shows is Continue, with the mode, stage, hearts and currency. One press resumes on the screen the player left.
- **No saving mid-song:** there is no pausing to rest. Pressing pause mid-song shows a warning that the run will be saved and exited; confirming returns to the title, and the player has to re-enter the mode to continue. After a mid-song pause, crash or power loss, the song restarts from the beginning when the run resumes, at the cost of 2 hearts, so force-quitting isn’t a free retry.
- **One run per profile:** starting a new run while one is saved asks the player to abandon the saved one first.
- **Guests:** players without a profile see a warning before the run starts: they can play, but nothing is saved and nothing counts toward achievements or unlocks.
- **Missing files:** if a saved run’s song files are gone when the player continues, the run ends. Deleting packs mid-run isn’t a case to design around.
- **Interrupted at 1 heart:** the 1-heart cost of an interrupted song ends the run if the player had 1 heart left (on Gauge, if the gauge was at 5% or less). The quit warning says so when it applies: while Back or Start is held during the song, a red panel over the notefield reads “Quitting now ends your run” and gives the reason (for example, “A restart costs 1 heart, and you have 1.”). After a fail it stays hidden, since quitting then counts as the fail.

## Balance risks and safeguards

These are the ways the design could break, and the rule above that prevents each one.

| Risk                                                         | Safeguard                                                                                                 |
| ------------------------------------------------------------ | --------------------------------------------------------------------------------------------------------- |
| Stacked payout boosts make currency meaningless              | 5 slots (up to 7 on longer runs), a ×5 multiplier cap, and 15% higher prices after each boss                                       |
| Assists make top plates free                                 | Assisted notes never count toward a plate; Window Widener caps the plate at Full Combo                    |
| Adding rest beats would desync the music                     | Breather removes notes; it never adds time                                                                |
| Difficulty Dial finds no chart one level away                | It rerolls to another song at the target meter                                                            |
| Restarting a bad song undoes permadeath                      | Restart is off; pausing or quitting mid-song saves and exits, and the song costs 1 heart when it restarts  |
| Assisted scores pollute GrooveStats leaderboards             | Runs never submit scores                                                                                  |
| Leg fatigue ends runs, not skill                             | Short modes, songs under 3 minutes, Break Time, save and quit                                             |
| A bad map can’t be survived                                  | The shop comes after every song                                                                           |
| Gimmick charts break speed mods                              | Charts with big BPM changes or stops are flagged or filtered out                                          |
| Too few charts in the chosen band                            | The run checks the pool first and warns below 30 charts                                                   |
| Gauge refills fully on easy streams, so damage never matters | Nothing refills between songs, and in-song refill runs at a quarter of the normal rate                    |
| Healing effects don’t fit both lifebars                      | All healing is measured in hearts                                                                         |
| Curses stack forever                                         | Every curse has a duration and can be removed at a shop                                                   |
| New players drown in options                                 | The first runs use a small power-up pool that grows with unlocks                                          |
| Quads on short cuts are too easy and flood the economy       | Payouts scale with note count                                                                             |
| Medley seams drift out of sync                               | Each segment keeps its own BPM and offset, with a pause between segments                                  |
| A cut starts mid-phrase or on a stream with no lead-in       | Cuts start on a measure boundary with at least 2 measures of lead-in                                      |
| Mid-song boss attacks feel cheap                             | Every attack is shown a measure ahead, attacks never overlap, and the counter meter can block them        |
| Players idle in the shop to rest for free                    | The shop timer closes it; extra rest is bought as Break Time                                              |
| Players replay a known seed to farm unlocks                  | Seeded runs don’t count toward unlocks                                                                    |
| Force-quitting mid-song to retry it                          | An interrupted song restarts at the cost of 1 heart                                                        |
| Rerolls change later songs, so shared seeds drift apart      | Separate random streams for map, shops, rewards and events                                                |

## Getting started

### PC setup

| Tool                                 | What it’s for                                                                                                                                                                                                                           |
| ------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| ITGmania with Simply Love            | The game and the base theme, from [itgmania.com](https://www.itgmania.com/)                                                                                                                                                             |
| A second, portable ITGmania copy     | A dev install with its own profiles and scores; an empty `Portable.ini` in its folder keeps saves inside it ([StepMania docs](https://github.com/Highlogic/stepmania-event/wiki)). Turn off GrooveStats there so test runs never submit |
| Git and a GitHub fork of Simply Love | Version control; clone the fork into the dev copy’s Themes folder                                                                                                                                                                       |
| VS Code with a Lua extension         | Editing and autocomplete for theme Lua                                                                                                                                                                                                  |
| Lua reference                        | StepMania can export its Lua API to Lua.xml with `--ExportLuaInformation`; Simply Love’s own code is the best set of examples                                                                                                           |
| ArrowVortex                          | Inspecting generated charts (cuts, medleys, Jump Thinner)                                                                                                                                                                               |
| ffmpeg plus Node or Python           | Later: trimming audio and merging charts for cuts and medleys                                                                                                                                                                           |
| Keyboard, then a pad                 | Keyboard for fast testing; a pad for feel and the jump-to-start control                                                                                                                                                                 |

### First playable

The smallest version that proves the loop is fun, with nothing that needs engine changes or chart generation.

- **Quick mode only:** 3 songs and a boss, on a straight path with one shop before the boss.
- **Both lifebars:** run setup's Lifebar row picks Battery or Gauge. Battery hearts carry over by setting the battery's lives before each song and reading what's left after it. Gauge sets the bar's values and level before each song and reads the level after it (see docs/engine-notes.md; not yet confirmed in the game).
- **Full songs:** up to 2:20, from the Club Fantastic packs, so every tester has them. Only 5 of the 32 songs are under 2 minutes; the 2:20 cap keeps 28. The cap is part of starter list version 2, so runs and run codes from version 1 keep their songs. Cuts and medleys come later.
- **8 power-ups** that only change lives or payouts: Extra Life, Full Combo Heal, Vampire, Mine Sweeper, Interest, Clutch Bonus, Glass Cannon and Reroll.
- **One boss:** the hardest song in the band with one twist (Hidden). No attacks or tug-of-war yet.
- **Screens:** the pixel map, shop, song results run panel and run summary. Simply Love’s own options screen stands in for the mod menu.
- **Save file:** the run state saved as JSON in the profile folder after every song.

If testers want one more run after playing this, build cuts, bosses with attacks and the other modes next.

## Future ideas

- **Versus:** two players on the same seed send attacks at each other, started together with Sync Start.
- **Call and response:** a boss plays a pattern on screen and the player repeats it, like Friday Night Funkin’. It needs specially written charts, so it comes after the core game works.

## Open questions

- When does All folders replace the starter list as the default? (The starter list stays the default for now, so a fresh install's runs share codes.)
- Starting lives, gauge refill rate and heal amounts all need playtesting.
- Is Battery’s 10% payout bonus enough to make it worth choosing?
- Single player first; versus on the same seed later?
- Should unassisted clears save to the profile’s normal scores?
- Doubles support, or Pump charts through the SMX converter, later?
- Endless: should the boss interval stay at 5, or should players set it?
- Cuts: start at the densest section, or at a musically natural point such as a chorus?
- Medleys: always 3 segments, or more for bigger bosses?
- Which packs go on the starter list, and does it cover meters 6 to 13 well enough?

### Questions by audience

| Audience             | Question to answer                                                                                                                     |
| -------------------- | -------------------------------------------------------------------------------------------------------------------------------------- |
| Everyone             | What does success look like: runs per session, share of runs finished, players returning within a week, seeds shared?                  |
| Score players        | Where do daily-seed results live, since GrooveStats shouldn’t take assisted scores? A local leaderboard, or a shared code people post? |
| Home pad owners      | Should there be a quick sync check before the first run, since offsets matter more when misses cost hearts?                            |
| Pump and SMX players | Are 5-panel and 6-panel layouts wanted, and does the chart converter make them realistic?                                              |
| Long-term players    | After the 10 version-1 achievements, what keeps them coming back: heat levels, new bosses, seasonal seeds?                             |

## UI

Roguelike screens use the retro pixel style in docs/ui/ui-spec.md. For each screen, look at its PNG in docs/ui/mockups/ first, then read its .dc.html source for exact sizes, colors and text. Rebuild screens as StepMania actors scaled to \_screen.w and \_screen.h; don't ship the HTML. Normal Simply Love screens keep their own look.
