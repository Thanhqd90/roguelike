# Simply Love Roguelike: {{VERSION_NAME}}

Thanks for testing! This is a roguelike run mode for ITGmania, built on Simply Love. You play a short run of songs on one life pool: hearts carry over from song to song, coins buy power-ups in a shop after every song, and a boss waits at the end.

Build {{VERSION_NUMBER}} · {{COMMIT}} · {{DATE}}

## What you need

- ITGmania 1.3 or newer. This build was tested on Windows.
- A local profile. Runs, unlocks and history are saved to it; a guest can play, but nothing is kept.
- Songs: the starter list uses Club Fantastic Seasons 1 and 2, which come with ITGmania. You can also pick your own song folders, and on the same screen limit runs to Expert charts only (or Hard and Expert, each song's hardest chart, and so on). For folders set to a DDR scale, these use DDR names: Challenge only, Expert+, Expert only. Or make a song list: on the same screen, + New song list lets you pick songs and charts from any folders (Right on a list edits it). A list is a file in your profile's Roguelike/lists folder, so you can send it to a friend. Press Start on a list in use again to play it as a **setlist**: each stage plays the next chart on the list, in the order you added them, bosses included. In the list's **Setlist order** you can give a stage up to 4 charts to choose from (Start joins a chart to the stage above; Left and Right move it). Setlist runs don't count toward achievements, like a typed seed.

## Install

1. Unzip this into the **Themes** folder inside your ITGmania folder (the one next to **Songs**). You should end up with `Themes\Simply Love Roguelike`.
2. Start ITGmania and go to **Options > System Options > Theme**. Pick **Simply Love Roguelike**.

Your normal Simply Love isn't changed. To go back, pick **Simply Love** in the same place.

## Start a run

1. On the title menu, pick **Play**, then your profile.
2. The main menu: **Roguelike** (shops, power-ups, curses, levels and bosses that attack mid-song), **Song Path** (just the songs), **Daily run** (today's Quick run, the same for everyone; it starts right away), **Achievements**, **Collection** and **Mods** (your speed mod, noteskin and so on). A saved run shows as **Continue** at the top. To change mods during a run, press Start again right after picking a song on the map (as on the normal song wheel). Mods that take notes out (No Mines, Little, No Holds and the like) are off in runs. Scores from run songs still count as your normal high scores.
3. Roguelike and Song Path open run setup: check **Lifebar** (Gauge or Battery, see below; Gauge is the default) and **Difficulty** (the meter range songs come from; every boss plays its top meter, and no song goes above it). Back goes back to the main menu.
4. Pick **New Quick run** (5 songs and 2 bosses, about 17 minutes), **New Standard run** (10 songs and 3 bosses, about 35 minutes), **New Long run** (14 songs and 4 bosses, about 50 minutes) or **New Endless run** (until your hearts run out).

The title menu also has **Options** (the game's own settings), **Change theme** (to go back to Simply Love, for example to chase scores) and **Exit**.

Menus use the normal menu buttons: arrows to move, Start to choose, Back to go back.

Your first map and first shop show a short tip, and so does the first time a boss is on the map; Start closes it and it doesn't come back.

## How a run works

- **Gauge:** the normal ITG lifebar, carried from song to song. It refills at a quarter of the usual rate, and each boss makes losses drain more (a red PRESSURE tag under the lifebar says how much). The default, and the gentler choice. Heals and power-ups show their amounts as a share of the gauge (Heal 5%). Max gauge grows 10% at a time, from level-ups and Extra Life.
- **Battery (hearts):** 4 hearts to start, 5 in a Standard, Long or Endless run (up to 8 as you level up). Every Miss, Decent, hit mine and dropped hold costs a heart; clean play in a song wins one back (the thin green bar under your hearts; a lost heart halves it). Run out and the run ends. The harder choice; pays 10% more coins.
- **Way Offs** are turned off in every run.
- **Levelling up:** every cleared song earns XP for clearing it, its difficulty, your plate and your score. Fill the bar to level up and pick 1 of 3 rewards on the map: +1 max heart, coins, better odds of rare power-ups in the next shop, or one of two picks that last the whole run and stack 3 times: Thick Skin (attacks 10% shorter) and Focus (the counter meter starts each song 20% fuller).
- **The map:** after each song you choose your next one. Some shops have a green **Zz** rest stop beside them: pick it instead of the shop to heal 2 hearts (10% on Gauge) or take a free level-up reward. Every song throws attacks (see Bosses below), more often and longer on harder songs. Hard songs pay more coins than Normal or Easy ones, but clearing one has a 15% chance to curse you. Elites pay more again, with a 40% chance. The song details show the chance, and the STREAM tile draws the chart's shape: cyan bars where it streams, grey where it rests. Later in a run, the easiest songs show up less.
- **The shop:** after every song. Every run starts with one free common power-up. Buy power-ups (5 slots, one of each; on Standard, Long and Endless each mini boss you beat opens one more, up to 7), heal, upgrade one of yours to its stronger "+" version (once per shop), or save your coins. Until you beat the first boss, shops only offer power-ups you can afford. Lifeline heals you on the spot once a song when you fall to your last heart (below 30% on Gauge). Some power-ups work on the attacks: shorter (Steady Eyes), fewer (Calm Waters), a head start on the counter meter (Charged Up), or more pay for each attack you play through (Thrill Seeker). Selling gives back half the price. With full slots, pick what you want, then sell one of yours: it swaps them in one go. **Upgrade** makes one of yours its stronger "+" version, once each and once per shop (Shield+ blocks 2 hearts, Interest+ pays up to 15...): 40 coins for a common, 55 for an uncommon, 70 for a rare, and you see the "+" text before paying. If your slots are full when a boss or elite offers a power-up, you can sell one on the spot to take it. If you reach the shop before a boss at 1 heart (under 20% on Gauge), you get Second Wind first: a free heal of 2 hearts, or 50 coins to turn it down. Some shops offer a Deal: take a curse (like Hidden for 3 songs) and get hearts or coins for it. You only ever hold one curse at a time; it wears off by itself, or you can pay to remove it in a shop. While you hold one, a purple CURSED box sits in the top bar of the map and shop, and a purple line beside the notes says which curse and how long it lasts.
- **Build themes:** every power-up belongs to a theme: IRON (don't lose hearts), FLOW (play clean), STORM (attacks), HOARD (coins) or TINKER (bend the songs). Hold 2 or 3 of the same theme for a bonus on top, like extra healing, a sale in every shop or picking from 2 songs when you swap one. Cards tell you what buying one would switch on, and the map shows your bonuses ("IRON 2/3").
- **Events:** some shops have a **?** beside them instead of a rest stop. Step on it for a small scene with a choice: a merchant, a bet on your next song, a cursed shrine, a mystery box and more. You can almost always just leave. In Standard runs, two songs also hide one of these scenes (three in Long runs): clear the song and it opens before the shop, as an ENCOUNTER.
- **Curses:** Hidden or Sudden (arrows fade or show up late), Drunk (arrows wobble), Brittle (Greats cost a heart too), Shuffle, Tax (shop prices up), Heavy Heart (power-ups don't heal), Tight Belt (one fewer max heart), and four that make attacks harsher: Restless (more often), Lingering (longer), Ambush (less warning) and Escalation (Easy and Normal songs throw the strong attacks).
- **Bosses:** thirteen bosses, each with its own attacks and a twist that lasts the whole song, like a mirrored chart or Greats costing hearts. During its song a boss throws an attack about every 12 seconds (15 for a mini boss), each lasting 6 to 10 seconds: fading arrows, wobble, arrows that vanish, scatter or boomerang back, your scroll speed 10% faster or slower or forced to 1x, a tilted view and more. A gold warning shows each one a measure ahead. Mini bosses throw one at a time; final bosses can stack two at once (but anything that changes arrow speed always comes alone), and five bosses only ever appear as the final boss, with combo attacks that change two things at once. Most final bosses also have an aura, a light effect for the whole song (arrows a little faded, smaller, spinning...), and so does every elite; the map shows it. Some attacks hit the fight instead of the arrows (plum chips): Jam stops the meter filling, Siphon lets each Miss heal the boss, and Guard halves your counter hits. Fantastics, Excellents and Greats fill the counter meter (Fantastics fastest); Decents and Misses take it down. Each attack spends it: a full meter cuts the attack by 30%, a half-full one by 15%. The meter it spends also hits the boss, and playing an attack through with no Miss is a parry that hits for 40. At half HP the boss is enraged: a mini boss attacks more often, a final boss pairs its attacks. Empty the boss's HP bar to knock it out: no more attacks that song, and a knocked-out mini boss's reward is rare.
- **Daily run:** the Daily run row on the main menu is the same Quick run for everyone each day (starter list, Gauge, no heat, at the difficulty of your last run). Your first try of the day counts; more tries are practice. Play it with friends and compare summaries.
- **Heat:** win a run to unlock Heat 1, then win at your highest heat to unlock the next, up to 5, separately for Quick and Standard (Long and Endless have no heat). Each level adds one rule (pricier shops, more attacks, more curses, a lower start, tougher bosses). Pick it on run setup's Heat row.
- **Achievements:** on the main menu. Earning them unlocks more power-ups for the shop, and two loadouts (Tank and Precision) to start a run with.
- **Collection:** on the main menu. Every power-up, boss, event and curse you've come across, and how often you took, met or beat each one. Every run fills it in, even one you lose early.
- **Lifetime and titles:** the achievements screen has three pages (press Up from the top row, then Left or Right): Roguelike, Song Path and Lifetime. Lifetime totals (Fantastics, notes hit, songs cleared, bosses, best combo) grow with every song in either mode, and each tier earns a title. Press Start on an earned one to wear it.
- **Quitting:** Back twice on the map saves and quits. Leaving during a song, or holding Start to give up, also saves the run, but continuing restarts that song and costs 1 heart. If that would end your run, a red warning says so first.
- **Song Path:** pick it on the main menu for just the branching song choices: no shops, power-ups, curses, levels or boss attacks. Bosses are the hardest songs of the band. Every stage offers 3 or 4 songs, and once per run the REROLL SONGS card (after the choices) swaps them all for others at the same levels. Each cleared song heals by its label: Easy 1 heart, Normal 2, Hard and bosses 3. If you're already full with a heart or more to spare, you get a max heart instead (up to 8). Each mini boss adds a max heart too. Song Path runs have their own achievements (the Song Path page), and don't count toward the Roguelike ones.
- **Seeds:** the summary at the end shows the run's seed and the packs its songs came from. A friend can type its 8 characters on run setup's Seed row and play the same map, as long as they pick the same run length, difficulty, songs and heat.

## Not in this build yet

- Run codes and seeds don't carry the heat: a friend playing your seed picks their own.
- Seeds don't carry a picked final boss either (run setup's Final boss row).
- Prices, payouts and difficulty steps are first guesses, and so is the DDR rating conversion on the Songs screen. Tell us what feels off.
- A run saved in one beta build may not continue properly in the next. If Continue acts strangely after an update, start a new run.

## Reporting a problem

Please include:

1. **The build:** it's shown at the bottom right of the main menu and run setup ({{VERSION_NAME}}).
2. **What you did and what happened,** and what you expected.
3. **Your log file,** copied before you restart the game, because each start overwrites it:
   - normal install: `%APPDATA%\ITGmania\Logs\log.txt` (paste that into File Explorer's address bar)
   - portable install: `Logs\log.txt` inside your ITGmania folder
4. A screenshot helps: press **Print Screen** in the game. It's saved in the Screenshots folder next to Logs.

Send reports to **jellyslosh** on Discord.

**Want a checklist?** The newest parts of the game to try, in the order a run meets them: https://github.com/Thanhqd90/roguelike/blob/roguelike/docs/playtest-0.2.md

Your roguelike saves are in your profile folder, under `Save\LocalProfiles\<your profile>\Roguelike\`. Deleting that folder resets your runs, unlocks and history.
