# What's new in Beta 0.2

Beta 0.2 is mostly a balance update: more power-ups in a run, curses that are easy to spot, and a few changes to healing and the Gauge. Your saved runs, achievements and collection carry over from Beta 0.1.

## New

- **Long runs.** A run length between Standard and Endless, in both styles: 14 songs with mini bosses on the 4th, 7th and 10th and the final boss on the 14th, about 50 minutes. Same rules as Standard, with more shops and power-ups and 3 hidden encounters. Open from the start, no heat. Winning a Standard run (Champion) now gives the title Champion.
- **Endless runs.** A third run length on run setup, in both styles: three songs then a boss, over and over, until your hearts run out. Every third boss is a final boss. The songs stay in your band, but the bosses grow each round: more HP to knock out, more attacks, and from the second round two twists at once. Each final boss you beat curses you until the next one. Your score is stages cleared; the summary shows your best, and **Deep End** (clear 25 stages) gives the title Deep Diver.
- **Two new bosses.** **The Leech** (mini or final boss) attacks the fight itself: Jam (your counter meter can't fill), Siphon (each Miss heals it) and Guard (your counter hits deal half). Its twist, Thick Hide, halves counter hits for the whole song, so parries win it. **The Wall** (final boss only) throws half as many attacks, each half again as long, all of them combos: Spotlight, Seasick, Whiplash and Funhouse. Static, The Hydra and The Wall also throw one of the new fight attacks.
- **Random encounters.** In Standard runs, two songs hide one of the ? scenes (a merchant, a bet, a cursed shrine...). Nothing on the map gives them away: clear the song and the ENCOUNTER opens before the shop. An event never comes twice in a run, counting the ? nodes.
- **New best.** When a run song beats your best score on that chart, its results screen shows a gold NEW BEST tag with your old best. (Run songs have always saved as your normal scores.)
- **Tips for new players.** A short tip on your first map, your first shop, and the first time a boss is on the map (how attacks, the meter, parries and knockouts work). Each shows once; Start closes it. If you played Beta 0.1, you only see the boss tip.
- **A free power-up to start.** Every Roguelike run now starts with one free common power-up, Standard runs included (before, only Quick got one). Song Path still has none.
- **Curses you can see.** While you hold a curse:
  - a purple **CURSED** box in the top bar of the map and the shop says which curse and how long it lasts;
  - a purple line beside the notes during songs says the same ("Cursed: Hidden · 2 songs left");
  - the results screen of the song that cursed you shows a purple **CURSED** card with what the curse does.

- **More power-up slots on longer runs.** On Standard, Long and Endless, each mini boss you beat opens one more slot, up to 7, so your build keeps growing after the first boss. Quick stays at 5.
- **Swap in the shop.** With every slot full, pick the power-up you want, then sell one of yours: the shop buys your pick with the refund in the same step.

- **Upgrade in the shop.** Once per shop: pick one of your power-ups and it becomes its stronger "+" version, once each (Shield+ blocks 2 hearts, Interest+ pays up to 15, Mine Sweeper+ works every song...). 40 coins for a common, 55 for an uncommon, 70 for a rare. You see the "+" text before you pay. Something to spend coins on once your slots are full.

- **Boss HP.** Bosses and mini bosses now have an HP bar on their card. Every attack spends your counter meter on the boss, and playing an attack through without a Miss is a **parry** (40 damage). At half HP the boss gets **enraged**: a mini boss attacks more often, a final boss pairs its attacks. Empty the bar to **knock it out**: no more attacks for the rest of the song, and a knocked-out mini boss gives a rare reward instead of an uncommon one. HP is worked out from each song's length and notes, so short and long songs are equally fair. You still clear the song by surviving it, as before. Hits, parries and knockouts each have a sound, and the run summary counts your knockouts and parries.

- **Three new achievements,** each with a title: **Heavy Hitter** (knock out a final boss), **Sweep** (win a Standard run knocking out every boss) and **Riposte** (parry 10 attacks in one boss song).

- **Song shape on the map.** The song details' STREAM tile now draws the chart left to right, one small bar per stretch of measures: cyan where it's stream, grey for breaks. See at a glance whether a song is one long stream, short bursts or mostly rests.

- **Gauge pressure in songs.** After your first boss on Gauge, a small red tag under the lifebar shows the pressure: "PRESSURE II · losses x1.25, refill 15%". Before, only the map and the results screen showed it.

- **Look back at your map.** The run summary has two new buttons: **View Map** shows the run's map with your path marked (Left and Right go through its stretches), and **Main Menu**.

## Changed

- **A tidier map.** Where every node links to every node in the next column, the map now draws one rail between the two columns instead of a criss-cross of lines. The route to the choice you have highlighted lights up.
- **Final bosses are a bit tougher to knock out:** their HP went from 75% to 80% of the most damage you can deal.
- **Standard Roguelike runs start with an extra heart** (5 on Battery, 110% on Gauge). Quick runs and Song Path keep 4. A loadout still adds or takes hearts on top.
- **Song Path heals by label:** clearing an Easy song heals 1 heart, Normal 2, Hard and bosses 3 (before, always 2). Hard songs now pay you back for the risk. The map's labels say what each song heals: "Hard +3".
- **Song Path builds a cushion:** if a song's heal finds you already full, with a heart or more to spare, you get a max heart instead (up to 8; +5% on Gauge, up to 150%). Clean play now carries you into the bosses with more hearts, where before the first mini boss ended most runs.
- **Cheaper power-ups:** common 15 coins, uncommon 35, rare 65 (were 20, 45 and 80). Prices still rise 15% after each boss.
- **Songs pay more,** about a quarter more at every score: 99% and up pays 22 coins (was 18), 96–97.99% pays 18 (was 14), below 88% pays 6 (was 5).
- **Level-ups no longer offer a heal.** Rest stops and the shop's Heal still heal.
- **The map's top line is shorter:** stage, heat, pressure (on Gauge) and level, without the lifebar's name.
- **Gauge runs:** a level-up's max reward and Extra Life now grow your max gauge by 10% (was 5%). Heals are the same as before (5% for a heart).

## Fixed

- **Japanese song titles and artists** showed as blank in the pixel fonts; songs whose title has a romanized version (most DDR packs) now show that instead.
- **Long names** (songs, artists, packs, folders, boss themes) on the map, results, folder and song list screens get smaller and then end in "…" instead of being squeezed until they can't be read.
- **Song Path's map labels** showed a coin bonus ("Hard +30%") even though Song Path has no coins; they now show what the song heals ("Hard +3", or "Hard +15%" on Gauge).
- **Back on the run summary** goes to the main menu, like every other screen, instead of the title screen.
- **A run saved in Beta 0.1 carries on in 0.2.** If it was waiting on a level-up that offered Heal (gone in 0.2), that level-up shows its other two rewards instead of stopping the game.

## Tell us

The main questions for this version: does a full run now give you too many power-ups, still too few, or about right? And do boss knockouts feel earned: too easy, too hard, or about right? If you can, send the log file from a run with bosses (Logs/log.txt): it records how the fights went, for tuning. Feedback goes to jellyslosh on Discord.
