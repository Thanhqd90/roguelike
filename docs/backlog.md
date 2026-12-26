# Roguelike backlog

The work list for the improvement loop. **You** decide what goes in **Ready** and in what order; the loop only builds what's there. Everything else in this file is for the loop to report back to you.

To start the loop in a Claude Code session, type:

```
/loop Work through docs/backlog.md, following its "How the loop works" section.
```

To stop it, press Esc, or empty **Ready**: the loop ends itself when there's nothing left.

## How the loop works

Rules for Claude, each round:

1. Read this file, CLAUDE.md and the parts of docs/concept.md the item touches.
2. Take the **first** item in **Ready**. Never start an item that isn't in Ready, and never reorder Ready.
3. If the item needs a design decision CLAUDE.md, concept.md or the item itself doesn't settle (a new rule, a number to pick, which of two behaviors), don't guess: move it to **Waiting on you** with the question and a recommended answer, then go to the next Ready item.
4. Build it the CLAUDE.md way: plain-Lua logic in `Scripts/Roguelike/` with tests, a thin engine layer, small `-- Roguelike:` edits to Simply Love's own files, and pixel-style screens.
5. Check it:
   - `lua5.1 tests/run.lua`: every test passes.
   - `luac5.1 -p` on every changed Lua file.
   - `lua5.1 tools/standin/standin.lua` and `lua5.1 tools/standin/standin.lua 4:3`: both end in `SMOKE OK` and report `LAYOUT AUDIT: 0 issue(s)`.
   - If a check fails and the fix isn't clear in two tries, revert the item's changes, move it to **Waiting on you** with what went wrong, and go on.
6. Update docs/concept.md, tools/release/README-BETA.md and docs/playtest-mvp.md when the item changes what players see or the rules.
7. Commit on the `roguelike` branch, one commit per item, message ending with the Co-Authored-By line. Never push, never touch `itgmania-release`, and never touch the normal ITGmania install.
8. Move the item to **Done** with the commit id and one line on what changed. If it needs a look in the game, also add it to **Check in the game** with exact steps and what to look for.
9. When **Ready** is empty, stop the loop.

Things the loop never does on its own:
- Retune numbers you already settled (prices, hearts, payouts, attack lengths, timers) unless the item says to.
- Add features, modes or content that aren't in Ready. It may add a line under **Ideas** instead.
- Change anything under "Later" in docs/concept.md.
- Install anything, or send anything outside this computer.

## Ready



## Waiting on you

Questions the loop couldn't settle. Answer under the item (or move it back to Ready with the answer), and the loop picks it up.

- **Precision Lens** (from Later; rules settled): rare Judgment power-up. The Fantastic window is 25% tighter (21.5 ms to about 16 ms; Excellent and below unchanged), and a song where Fantastics are 60% or more of the steps pays +25%, added with the other percentage bonuses, under the usual caps. Waiting on the lens probe in the mod probe run: build it once the log says "the tighter window took effect".

## Check in the game

Things built but only checkable in ITGmania. Tick them during a playtest; anything that's wrong, tell Claude.

- [ ] Map rails (8bf5eaaa). On a Standard map, columns that all link to each other show one dashed vertical rail between them with short lines to each node, instead of crossing diagonals. Move Up/Down: the line from "You are here" along the rail to the highlighted node turns cyan. Check passed nodes' lines stay dim and nothing runs through a node's label.
- [ ] Song shape (4d16531b). On the map, highlight a song: the STREAM tile says "STREAM N" and draws bars under it, left to right through the song, cyan where it streams and grey where it rests. Pick a song you know well and check the bars match where its streams are. Continue a run saved before this change: its songs should show the shape too. If a tile shows a number but no bars, send the log.
- [ ] Endless (af9d4bdb). Start a New Endless run. Check: the top bar says "Stage N cleared"; beating stage 12's final boss gives its reward and a CURSED card "until the next final boss", and the map carries on to stage 13 (the log says "Endless: built cycle 2"); second-round bosses show "Grown x1" on the map and the boss song's card lists two twists (e.g. "High Wire + Regrowth") on the final; the run ends only when hearts run out, and the summary shows STAGES CLEARED. Then Continue an Endless run from the main menu: its row says "Endless · Stage N" with no total. Send the log if anything looks off.
- [ ] Random encounters (84d4a09e). Play a Standard run: twice, after clearing a song (never your first song or the one before a boss), an ENCOUNTER panel opens before the shop with one of the event scenes, and its event isn't one you met at a ? node. Check that the shop still opens after it, and that a level-up from the same song comes after it.
- [ ] NEW BEST (b305a1a0). *Playtest log, December 25: the engine had saved the score in time ("#1 of 1"); the tag itself still needs a chart you've played before.* On a chart you have played before, beat your best score in a run: the results screen should show a gold NEW BEST box beside the plate (or where the plate would be) with "was" and your old best. Then send the log: the line "personal best: this score is #1 of N saved for the chart, the old best X%" confirms the engine had saved the score in time. If it says "not in the list" or "couldn’t read it" on a song that did beat your best, tell me.
- [ ] First-run tips (8f875b9e). Your own profile has finished runs, so it only gets the boss tip: play until a boss or mini boss is on the map, and a BOSS AHEAD panel should cover the map (dimmed behind it), the map clock should stop, and Start should close it for good. To see the other two, play as a guest (or a new profile): the first map shows HOW A RUN WORKS and the first shop THE SHOP. Check the text fits inside the panel and nothing sits on top of it.
- [ ] Old saves (77c6d1a5). If you or a tester has a run in progress from Beta 0.1, continue it in 0.2: it should pick up where it left off. A waiting level-up shows 2 rewards if it had offered Heal.
- [ ] Summary choices and View Map (38fda206). Finish a run: the summary has four buttons, RETRY SAME SEED and NEW RUN, then VIEW MAP and MAIN MENU, moved with all four arrows; the line under them says what the chosen one does. VIEW MAP opens the run's map headed YOUR RUN'S MAP, with no RUN WON cover: Left and Right turn the stretches ("Stretch 1 of 2"), the right panel shows that stretch's boss song, and Start goes back to the summary (the achievement popups show again, but nothing is counted twice).
- [ ] Knockout achievements (4db71329). The achievements screen's Roguelike page has 3 new tiles in a third row (Heavy Hitter, Sweep, Riposte) above the secrets, and the last row clears the bottom bar. Knock out a final boss: Heavy Hitter is earned on the summary, and its title can be worn.
- [ ] Boss HP sounds and summary (cf93d567). On a boss song: a soft thump when an attack starts with meter in it, a bright ping on a parry, and a short stinger on a knockout. None should cover the music. On the run summary, the bosses box gets a gold second line: "Knocked out 1 of 2 · 10 parries".
- [ ] Boss HP (5f83dbd4). *Playtest log, December 25: the chart's tap count was read (600), and a final Leech was knocked out with 7 of 8 parries, so final bosses went to 80% (b118fa0e).* Play a run to a mini boss. The boss card shows a red HP bar under the name with "HP 100%". When an attack starts with some meter, the bar drops, flashes white and "-N" floats up; finishing an attack with no Miss floats "PARRY -40" in cyan. At half HP a red ENRAGED tag shows and the banner says "Attacks come faster" (mini) or "in pairs" (final). Emptying it: gold K.O. over the portrait, banner "Knocked out! No more attacks", and no attacks for the rest of the song (the twist stays). The results heading says "MINI BOSS · KNOCKED OUT" and the reward is KNOCKOUT REWARD with 3 rares. The summary's bosses line adds K.O., and the collection's boss page counts K.O.s. Then send the log: the lines "boss HP: ... chart taps N" (N should be the chart's note count, not "unreadable"), "attack log" and "boss HP log" are for tuning.
- [ ] Upgrade (f6a5e762): hold a common power-up and visit a shop. An UP card (SERVICE, 40 coins, "Once per shop") sits after Heal. Start on it: the cursor drops to your power-ups, starting on a common, the row label says "Start twice on a common to upgrade it", and the panel says "Becomes <uncommon>" with what it does. Left/Right to another common shows a different target; an uncommon says "Only commons can be upgraded". Start twice: the common is replaced in the same slot, coins go down by 40, and the card says Done. A second shop offers it again. Selling the new one gives back half of what you paid for both.
- [ ] Start power-up line (1b3a1624): start a new Roguelike run. Under the map, the message line says "You start with <name>: <what it does>" (names only with a loadout that gives a second one). Play a song and come back, or quit and continue: it doesn't show again.
- [ ] Shop swap (deaa42e3): fill all 5 slots, then press Start on a power-up in the shop. The cursor drops to your power-ups and the message says "Pick one to sell for <name>"; the panel on the right says "Sells for 10, then buys <name>" (in red with how many coins short if you can't afford it). Start twice on one of yours: it's sold, the pick is bought, the message says "Sold X, bought Y." and the cursor goes back up. Up, or Left/Right on the shop row, forgets the pick.
- [ ] Summary Back (7d6cb327): finish or lose a run; on the summary the bottom bar says BACK · Main menu, and Back takes you to the main menu as the same profile (before, it went to the title screen).
- [ ] More power-ups and visible curses (923b0046). Start a Standard run: you should hold one free common power-up from the start (it sells for 10). Shop prices are 15 / 35 / 65 for common / uncommon / rare before any boss, and a song pays about a quarter more (97% FEC on an Easy Battery song: 29 coins). Get cursed (take a shop Deal, or clear Hard songs until one curses you): the map's and shop's top bars should show a purple CURSED box with its name and time left, in place of the "POWER-UPS n/5" label on the map; during the next song a purple "Cursed: … songs left" line sits above your name at the bottom of the side column; and when a song casts a curse, its results screen shows a purple CURSED card under the timing. Tell me if a full run now gives too many or still too few power-ups.
- [ ] Beta 0.2 balance (previous commit). Level-up rewards no longer offer a Heal (rest stops and the shop still heal). On a Gauge run, a level-up's max reward should say "+10% Max Gauge" and grow the bar by 10%, and Extra Life's card should say "+10% max gauge and heal 5%". Heals (Mender, the shop's Heal, rest stops) should still say 5% and 10% as before.
- [ ] Final boss pick (this commit). On run setup, move to Final boss and press Right: met bosses show their name and twist, others ???. Start a Quick run with one picked: the map's boss box for the final stretch should name that boss, the mini boss should be someone else, and the summary line should end with "Final boss: picked". Retry from the summary should keep the same final boss.
- [ ] Song lists (this commit). On run setup, open Songs and pick **+ New song list**. In the builder: open a folder, use Left/Right and Start to put single charts on, try ALL on a song and Whole folder; Back goes back to the folders, then Back again saves. Rename it (Start on Name: a keyboard box should open; type a name and press Enter) and check the new name shows. Back on the Songs screen the list shows with its chart count and is checked; start a run and check only your list's songs show up, and the summary's Songs line names the list. Then check the file in your profile folder (Save/LocalProfiles/<id>/Roguelike/lists/). Tell me if the keyboard box doesn't take input, or the name doesn't change.
- [ ] Every song is a choice (this commit). From any node on the map, Up and Down should reach every node in the next column: from a ? or Zz, both the Elite and the songs; from any song, the shop and the ? or Zz beside it. The dashed lines show every link.
- [ ] Title in songs (5f140259). Wear a title on the achievements screen, then play a run song: your profile name and the title (gold, upper case) show at the bottom right, under the counter meter (bottom left if your notefield is on the right). It shouldn't cover anything. A guest, or a profile wearing no title, shows nothing there.
- [ ] Map and shop music (this commit; tools/sounds/make-music.js). An 8-bit loop should start on the map, keep playing without restarting when you go into the shop and back, stop when a song starts, and loop after 48 seconds without a gap or click. Check it sits under the sound effects, not over them. Tell me if it's too loud, too quiet, too busy, or gets old: the tune, tempo and mix are numbers at the top of the script.
- [ ] Events (1ed2b495; docs/events.md). In a Standard run, take a **?** beside a shop when you see one. Check: the event chime plays and the panel shows the event's name, a line of flavor and its cards; a card you can't afford is greyed and Start on it buzzes with the reason; Leave closes it; the map's timer running out leaves for you. Try to meet: Speed Trap (the next song should sound faster, and the results' Bonuses row says Speed Trap), Double or Nothing (results show "Bet won" or "Bet lost"), Boss Scout (the boss's info box says 1 fewer attack), and the Mystery Box (the prize shows as a card; Leave it pays nothing). With full slots, Lost and Found or the Merchant should open the sell list.
- [ ] Bosses at the band's top (e76e0c8e). Set the band to 7–10 and play a Quick run: both bosses should be 10s, no song on the map above 10, and the band shouldn't move after the mini boss. Hard songs top out at 10 too.
- [ ] Build themes (dec82bb0; docs/build-themes.md). Seeds don't help here, so buy toward one theme when the shop offers it:
  - Shop and reward cards: a colored line under the text says the theme ("IRON 0 → 1", or "IRON 1 → 2: heals +1 heart" when it switches a bonus on). The shop's held power-ups say "IRON 2/3", and selling one that drops a bonus warns in red first.
  - With 2 of a theme, "IRON 2/3" shows in gold at the right of "CHOOSE YOUR PATH" on the map and above your power-ups in the shop.
  - Iron 2: the shop's heal card says "Heal 2 hearts", a rest stop heals 3. Iron 3: lose 2 hearts in a song and the results show "IRON 3: 1 heart back".
  - Flow 2: a 96%+ song's Bonuses row names Flow 2. Storm 2: a song with 3+ attacks shows a "STORM 2" heal chip. Hoard 2: results show "Bonus coins (paid after) +3".
  - Hoard 3: one shop card says "Sale: half price" in gold, at half the price.
  - Tinker 2: choosing a song opens the before-the-song panel with a "Free swap" row; after using it, it says Recharging until the next boss. Tinker 3: swapping shows PICK A SONG with two Take rows and Keep; Back keeps the song without using the swap.
  - New power-ups: Clean Sweep (no Misses: +20% on the Bonuses row), Lightning Rod (a chip like "Lightning Rod: 2 charged attacks, +4"; fill the counter meter past half before an attack), Storm Chaser (Hard songs say "1 more from Storm Chaser" on the map), Piggy Bank (its sell price grows with Interest), Spare Parts (after a boss, a used Reroll or Phoenix is back in your slots).
  - Check the log for errors on the map, shop and results.

- [ ] Sound effects (commit 9592ed29): see the Sounds section of docs/playtest-mvp.md.
- [ ] Gauge wording (3dba6364): on a Gauge run, the shop's heal card says "Heal 5%", power-up cards (Mender, Vampire) say percentages, and The Perfectionist's map box says "Greats drain 2% of the gauge". No card on a Gauge run mentions hearts.
- [ ] New final bosses and stacking (aa496647): play several runs to the end (seeds help: try a few until the map's last boss box shows Static, Vertigo, The Conductor or The Hydra). On a final boss, some attacks arrive while another is still on, a measure apart; on a mini boss, never. Each combo attack changes two things at once (Glitch: arrows zigzag and blink). Static dims the receptors all song, Vertigo wobbles the arrows, The Hydra's attacks always come in pairs and get longer. Everything goes back to normal after the song. Check the log for errors.
- [ ] Packs on the run summary (336a4eaf): after a run, a PACKS panel under "Bosses beaten" lists each pack the songs came from, such as "Club Fantastic Season 1 · 3 songs". With several packs (your own folders) each gets a line; with a full build of 5 power-ups and level picks they share one line. Nothing overlaps the bottom bar.
- [ ] Daily run (b7b840ac): the main menu shows a Daily run row with today's date ("Dec 23 · Quick") and "First try counts". Start it (with a saved run, Start twice): the map title says DAILY RUN, the lifebar is Gauge, there's no heat, and the difficulty is your last run's. Quit and come back to the main menu: the row says "Played today: practice". Finish or lose a daily: the summary says "Daily Dec 23 first try". A friend on the same band and the same day gets the same seed (the summary's seed line matches). Tomorrow the row says first try again.
- [ ] Heat levels (800e7185): win a Quick run, and the summary pops up "HEAT UNLOCKED · Quick · Heat 1". Back on run setup, the Heat row (under Loadout) shows Heat 1, the Quick row says "Heat 1 · about 17 minutes" and the Standard row has no heat. Start a Quick run at Heat 1: the map header says Heat 1, and shop prices are 15% higher than before (the first shop's heal costs 29 coins instead of 25). A Standard win unlocks Standard's own Heat 1. Check the log for no errors on setup and summary.
- [ ] New attacks (526222e3): Fade, Vanish, Scatter, Boomerang, Zigzag, Pulse and Cross show up in Hard and elite songs (Fade, Zigzag and Pulse also in Easy and Normal) and from bosses: Ghost (Fade, Vanish), Tornado (Zigzag, Scatter), DJ Rewind (Boomerang), The Perfectionist (Pulse), Mirror Twins (Cross). For each one you see: the arrows change as its name says, it eases in and out, and everything is back to normal after. The log's "boss attack check" line, a second after each starts, should show the mod (Stealth, RandomVanish, RandomSpeed, Boomerang, Zigzag, PulseOuter, Cross) set on the Song level. Pulse is the least certain: if arrows don't grow and shrink, say so. A boss with 5 or more kinds shows its chips on two rows, and the counter meter sits below the taller card.
- [ ] Attack power-ups and curses (6524b43e). Buy or take each when offered, then play a song:
  - Steady Eyes: attacks end sooner than before (the log's "boss attacks (beats)" line shows shorter spans).
  - Charged Up: the counter meter on the side panel starts half full, and Excellents fill it as fast as Fantastics.
  - Calm Waters: one fewer attack than the song details' "Attacks about every N s" suggests.
  - Thrill Seeker: the results' Bonuses row names Thrill Seeker, and a chip says how many attacks counted.
  - Ambush (curse): the gold warning appears only a beat before the attack.
  - Restless, Lingering, Escalation (curses): more attacks, longer attacks, and strong attacks (speed, Mini, Tornado) on Easy and Normal songs.
- [ ] Side panel in songs: an Easy or Normal song's card says EASY SONG or NORMAL SONG (it said HARD SONG for every song). With an attack power-up, Thick Skin or Focus, a green line under the counter meter names them; with Restless, Lingering, Ambush or Escalation, a red line names the curse. The map's "Attacks about every N s" drops to 19 s on a Normal song under Restless, and adds "strong ones" under Escalation.
- [ ] Thick Skin and Focus (9ffc8168): level up and take one; the next level up says "Stacks: 1 of 3 taken". With Focus, the meter starts 20% full.
- [ ] Rest stops (9041d4e9): after some songs the choice is a shop (top) or a green Zz rest stop (below). Rest heals; Train shows LEVEL UP cards headed "REST STOP: TRAINING". The map moves on to the next songs afterwards.
- [ ] Collection: the main menu has a Collection row, "N of 58 seen". Start opens a grid of tiles with four tabs (Power-ups, Bosses, Events, Curses); Start turns the page, the arrows move, Back returns to the main menu. Play a run and quit partway: what the shop and rewards offered, the boss you reached, events you stepped on and curses you got are filled in. Finish a run: a power-up you took says "Taken in 1 run" (and "won 1 time" after a win). Song Path runs add nothing.
- [ ] Lifetime, Song Path goals and titles: the achievements screen has three tabs (Up from the top row, then Left/Right): Roguelike, Song Path, Lifetime. Play any run, either mode: the Lifetime tiles' totals grow (Fantastics, notes, songs cleared...). Reaching a tier shows a "LIFETIME · ..." popup on the summary. Win a Song Path run: Path Finder (and others) pop up. Start on an earned tile with a title wears it ("WORN" on the tile); the title then shows after your name on the main menu and run setup, after the run name on the map, and on the summary. Start again takes it off.
- [ ] Start flow and main menu (docs/start-flow.md): the title menu shows Play, Options, Change theme and Exit. Play goes to profile select, then straight to the main menu: no color, style, Casual/ITG or play mode screens. The log has a "[Roguelike] start flow: P1 joined, style single, game mode ITG" line. Change theme lists your themes; picking Simply Love switches to it. On the main menu, centered cards like the old style screen: Continue (with a saved run), Roguelike, Song Path, Daily run, Achievements, Collection, Mods and Switch profile, with what the chosen card does under them. With a saved run, Roguelike, Song Path and Daily run say in red that a new run replaces it, and starting one doesn't ask again (on setup or the menu). Mods opens the options screen, whose last row says Back to Main Menu. Achievements and Collection come back to the main menu. Switch profile opens profile select and, after picking, comes back to the main menu as that profile. Back asks first, then goes to the title menu. Run setup has only Quick, Standard, Lifebar, Difficulty, Songs, Loadout, Heat and Seed.
- [ ] Options between songs: on the map, pick a song (or Play on the power-up panel). "PRESS START FOR OPTIONS" shows over the map with a bar running out in about 1.5 s; without a press, the song starts as before. Press Start in time: Simply Love's options open for that song, and the last row says Play the Song. Change your speed, then Start (or Back): the song plays at the new speed, and the main menu's Mods card shows it afterwards. A curse or boss twist (Hidden, Mirror...) must not show on the options screen, nor stay on after the run.
- [ ] Counter meter: during a song with attacks, Excellents and Greats now fill the meter too (Fantastic 1%, Excellent 0.5%, Great 0.25%); a Decent takes 5% off, a Miss 10%. The card shows whole percents. With Charged Up, Excellents fill it as fast as Fantastics.
- [ ] Side nodes reachable: after a song, when a ? event or Zz rest stop sits below the shop, Down always moves to it (before, songs in the top row could only reach the shop).
- [ ] Standard starts bigger, Song Path heals by label: a new Standard Roguelike run starts at 5 hearts on Battery (110% on Gauge); Quick and Song Path start at 4. The setup's Standard card says "an extra heart" (Battery) or "10% more gauge" (Gauge). On a Song Path map, song labels read "Easy +1", "Normal +2", "Hard +3" (on Gauge +5%, +10%, +15%), each fully readable next to its neighbors, the stage heading says "HEALS 3 HEARTS", and clearing the song heals that much.
- [ ] Song Path cushion: on Song Path, clear a Normal or Hard song at full hearts (or with fewer missing than the heal). The results add "Full hearts: +1 heart max" (Gauge "+5% max") after "Song cleared", and the top bar shows one more max heart, filled. At 8 hearts (150% on Gauge) it stops. A heal that only just fills you (Easy at 1 missing) adds nothing.
- [ ] Gauge pressure tag: on a Gauge Roguelike run, beat the first boss, then play any song. A small red "PRESSURE II · losses x1.25, refill 15%" sits just under Simply Love's lifebar, centered on it, above the score and difficulty box without touching them (please send a screenshot). Before the first boss there's no tag. With the Surround or Vertical lifebar there's no tag. After the second boss it says PRESSURE III.
- [ ] Drain is half healing: Tornado's map box and boss card say "half healing". On Gauge the bar still refills during the song, at half the usual rate (the log's "gauge song" line shows Fantastic at half another boss's value at the same pressure). On Battery, two hearts of healing after the song become one.
- [ ] Mod probe (8cc02cc9): create an empty file named Roguelike-modprobe.txt in C:\Games\ITGmania-Dev\Save, start a run and play the first song (pick a long one, 3 minutes or more, so all 16 fit). Each mod shows on the banner as "Probe N/16: name: what you should see" for 4 seconds. Note which looked right, which did nothing, and which looked broken, then delete the file and send the log (lines "attack ProbeN" and "boss attack check"). The same song also tests Precision Lens: while the file is there, run songs play with a 25% tighter Fantastic window, so expect a few more Excellents. The log's "lens probe" lines say whether the engine used it, and "lens: the Fantastic window is back" shows it was put back after the song.
- [ ] The Leech and The Wall (b99dd2a1): set Final boss on run setup to each. The Leech: card says "Thick Hide, hits deal half"; Jam stops the meter (note "Jam: the meter can't fill"); a Miss during Siphon floats "+10" by the HP bar (log: "boss healed 10 by Siphon"). The Wall: few, long two-mod attacks (Spotlight leaves a strip of arrows in the middle); Guard's note shows while it's on, and the log's hits during it are halved.

## Done

| Commit | Item |
|---|---|
| 8bf5eaaa | Map rails: columns where every node links to every node share one rail instead of crossing diagonals; the route to the highlighted choice lights up. From the playtest screenshot. |
| b118fa0e | Final bosses' HP share 75% to 80%, from the first playtest; a solid player now knocks out about 4 in 10 final bosses. |
| fe33d7c3 | Lens probe: with the mod probe file in place, run songs tighten the Fantastic window to 75% and log whether the engine used it; the window goes back after the song. For Precision Lens. |
| 4d16531b | Song shape (from Later): the map's STREAM tile draws the chart's notes per measure as up to 30 bars, cyan for stream, grey for breaks; old saves get it filled in. |
| 8cc02cc9 | Mod probe: an empty Save/Roguelike-modprobe.txt makes run songs throw 16 untried engine mods in turn, for The Acrobat, Clockwork and The Puppeteer. |
| b99dd2a1 | The Leech and The Wall, fight attacks (Jam, Siphon, Guard), 4 new combos; new bosses slot in without changing a seed's map (docs/bosses-proposal.md). |
| af9d4bdb | Endless runs (from Later), both styles: cycles of mini, mini, final boss built as you go; band stays, bosses grow (HP, attacks, second twist); each final boss curses until the next; best stages per profile; Deep End achievement. |
| 84d4a09e | Random encounters on Standard (from Later): 2 songs a run hide an event, opened once the song is cleared, headed ENCOUNTER; own map stream, no repeats with ? nodes. |
| b305a1a0 | NEW BEST on the results screen (from Later): a gold tag with the old best when a cleared song beat the profile’s best on the chart. Needs the in-game check below. |
| 28b72c63 | Boss card: after ENRAGED (or K.O.) shows for 3 s, the banner goes back to the attack still on instead of hiding. Found in the Boss HP review. |
| 8f875b9e | First-run tips: a TIP panel on the first map, first shop and first boss choice, once per profile (veterans only get the boss tip); timers wait while open. |
| 14a92f2d | Old profile files: progress.json and history.json from 40 Beta 0.1 runs read by today’s achievements, collection and setup code, then 40 new runs added; nothing lost, worn title kept, no fix needed. Part of tools/release/old-saves.lua. |
| 77c6d1a5 | Old saves: a Beta 0.1 run saved while a level-up offered Heal crashed in 0.2; Save.Read drops gone rewards (redraws if none left). New tools/release/old-saves.lua finishes 0.1 mid-run saves with today’s code: 160 of 160. Run it before each release. |
| cbfbc529 | Gauge pressure during songs, as recommended (a): a red tag under Simply Love's Standard lifebar from Pressure II on, loaded from the lifebar file (a small marked edit) so it draws above the header. Needs a screenshot to check it clears the score. |
| b3a230cd | Song Path cushion: a heal with a heart or more to spare past full adds a max heart (up to 8; 5% on Gauge). Simulated: casual Standard wins ~4% → ~20%, solid ~51% → ~86%. Also fixed the tester README, which said Song Path runs don't count toward achievements. |
| 68cb1eef | Layout audit (internal tooling, from Ideas): overlapping text is now caught across background boxes too, so map labels that run into a neighbor's are reported. Checked: the old "Normal +2 hearts" labels give 1 issue, today's screens 0. |
| 30bc49bd | 0.2 text read-through: prices, payouts, Upgrade, Swap, boss HP, achievements and Song Path heals all match the code. Fixed the tester README, which still said only Fantastics fill the counter meter, and added enrage to it. |
| 26ba1aff | Song Path wall fixes simulated (docs/balance-sim.md): a pre-boss heal barely helps; growing the cap on full-heart heals lifts casual Standard wins from ~4% to ~20% and solid from ~51% to ~86%; Hard-only cap makes Hard the best pick. Recommended: cap for every song (see Ideas). |
| 7afa782f | History calibration: run history now keeps a short line per song (stage, kind, meter, score, life lost...), which it didn't before; tools/sim/calibrate.lua fits the simulator's heart model to friends' history.json files (self-test: 0.76 fitted for a 0.80 profile). |
| 6eb98197 | Beta 0.2 playtest guide for testers (docs/playtest-0.2.md): every 0.2 change in the order a run meets it, the three main questions, and how to send history.json and the log. Linked from the tester README (it isn't in the zip, so the link goes to GitHub). |
| cc01d27e | 0.2 screen sweep at 16:9 and 4:3 (boss card with HP, enraged and K.O.; summary choices and knockouts line; View Map; achievements with 13 goals; shop Upgrade, Swap and curse chip; results CURSED card): nothing clipped or overlapping, no fixes needed. The stand-in's achievement dates read "2026-2027-2026" because its clock stubs all return 2026 (only in the stand-in; a real clock changes its seeds and its scripted run). |
| 52d08a0a | Song Path map snapshots in the stand-in (Battery and Gauge). Battery labels like "Normal +2 hearts" covered each other under the nodes, so they're now "Normal +2"; the panel heading still says "HEALS 2 HEARTS". |
| f2141e2a | Standard Roguelike runs start with an extra heart (simulated solid win rate 14% → 21%); Song Path heals by label (Easy 1, Normal 2, Hard and bosses 3), so Easy, any and Hard picks win about equally; Song Path map labels show heals instead of a coin bonus. |
| 38fda206 | Summary: four choices (Retry, New Run, View Map, Main Menu); View Map looks back over the run's map, stretch by stretch. |
| 4db71329 | Knockout achievements with titles: Heavy Hitter (knock out a final boss), Sweep (win Standard knocking out every boss), Riposte (10 parries in one boss song). |
| cf93d567 | Boss HP sounds (hit, parry, knockout) and a summary line with knockouts and parries. |
| 5f83dbd4 | Boss HP: counter hits and parries, HP from each song's plan and tap count (70% mini, 75% final), enraged at half HP, knockouts stop attacks and make a mini boss's reward rare; an attack log for tuning. |
| f6a5e762 | Upgrade, a new shop service: once per shop, 40 coins (first tried at 60, then 45), a held common becomes an uncommon of its theme. The simulator's strong players now end with ~65 coins instead of ~260. |
| 1b3a1624 | The map names your free start power-up (and what it does) on a new run's first visit. |
| 4fa32c62 | Simulator buying styles (saver, swapper): better builds, but 150-220 coins still left over at the end. |
| deaa42e3 | Swap in the shop: with full slots, selling one buys your pick in the same step. |
| 2d60abf2 | Tests for the curse chip, the in-song curse line, the shop's chip and the results card (4 new tests). |
| 7d6cb327 | Screen sweep at 16:9 and 4:3: no clipping found; the run summary's Back now goes to the main menu (it still went to the title screen). |
| 11e7209b | Beta 0.2 change list for testers: tools/release/CHANGES-0.2.md. |
| cb1148a5 | Balance simulator (tools/sim/sim.lua, docs/balance-sim.md): 0.2 fixes empty early shops; slots, not coins, are the late-run limit. |
| 57dbaf8a | Text audit for 0.2: the Standard setup card mentions the free power-up; the playtest guide's coin checks match the new prices. |
| 5cb16752 | Quieter stand-in: the layout audit skips drop shadows and text under dimming overlays; both screen shapes report 0 issues. |
| 770ee047 | Map stats squeeze: long stat values like "10 (DDR 9)" step down a size to fit instead of squeezing. |
| 8e2bebd3 | Map: top-bar hearts at the mock-up's size; dashed links pass under node labels instead of through them. |
| 7fa59d05 | Shop: top-bar hearts at the mock-up's size; the line after the coins fits before "Shop closes". |
| 3dba6364 | Gauge runs show heal and curse amounts as a share of the gauge. |
| 6524b43e | Four attack power-ups (Steady Eyes, Charged Up, Calm Waters, Thrill Seeker) and four attack curses (Restless, Lingering, Ambush, Escalation). |
| 9ffc8168 | Level-up picks that stack for the run: Thick Skin and Focus. |
| 9041d4e9 | Rest stops beside some shops; long titles fit on the summary and the PLAY row. |

## Ideas

Suggestions from the loop. Not built: move one to Ready to approve it.

- **Shop row with many curses.** Checked again with the Upgrade card in the row: up to 3 curses fit (cards narrow to about 100 px); a 4th pushes Reroll off the right edge. Song curses and deals only come while you hold none, so a 4th needs two shrine curses taken while another is still running, within a few songs. Left alone unless it shows up in a playtest; the fix would be one "Remove a curse" card that opens a pick.
- **Late-run coin sink (mostly answered by Upgrade).** Simulated after Upgrade and the cheaper shop: strong players end Standard runs with about 104 unspent coins (was 192), solid players about 32. If testers still sit on coins late, a second idea is rerolls that favor uncommons and rares after the second boss.

## Later

Agreed for later; not for the loop until you move one to Ready.

- Screenshots in the README (after the MVP playtest).
- Long mode.
