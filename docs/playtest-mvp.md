# MVP playtest

One session before the friends' beta. It checks what was built or fixed since the last real run. Tick each box, and write down anything that looks wrong as you go.

Before you start: restart ITGmania (it doesn't reload scripts while running). F9 skips a song in this dev copy: hold it during a song to clear it with a good score.

## Run 1: Standard, Battery, Roguelike (about 30 minutes)

- [ ] Picking Roguelike in Select Mode opens the style screen: Continue (if you have a saved run, naming its style), Roguelike and Song Path. Back once asks, twice goes back to Select Mode.

Pick **Roguelike**. On run setup (titled ROGUELIKE, no Rules row): Lifebar **Battery**, your usual Difficulty band, **New Standard run**. Back on run setup goes straight back to the style screen.

**Song 1, play it for real**
- [ ] Simply Love's score, header and song bar are all there.
- [ ] Your hearts sit top left, bright: 4 of 4.
- [ ] A Miss, a Decent, a hit mine and a dropped hold each cost a heart.
- [ ] Clean play fills the thin green bar under the hearts (about 200 Fantastics), and a heart comes back when it's full.
- [ ] A Miss halves the green bar.
- [ ] Results: XP row, coins, hearts lost and healed.

**Map and shop**
- [ ] Each song offers Easy / Normal / Hard (sometimes an Elite). Hard and Elite show "N% chance a clear curses you" in the song details.
- [ ] Coins and power-ups (Beta 0.2): you start with one free common power-up, power-ups cost 15 / 35 / 65, and songs pay about a quarter more than Beta 0.1. A purchase most shops, and most of your 5 slots filled by the last boss of a Standard run.
- [ ] The shop opens after every song. Buy **Shield** or **Grip** if offered (or reroll for one).
- [ ] With Shield, the first heart you'd lose in a song is blocked (SHIELD shows under the hearts until then).
- [ ] With Grip, a dropped hold costs nothing.
- [ ] Pick Hard songs (F9 is fine) until a clear curses you: the results say "Cursed: ...". While cursed, shops don't offer Deals and no new curse lands.
- [ ] Brittle, if you get it: Greats cost a heart for 2 songs.
- [ ] Remove a curse in a shop: its effect is gone on the next song, and all of Simply Love's UI is still there.

**Level up**
- [ ] After about 40 XP the map opens LEVEL UP before the paths. Take +1 Max Heart: the top bar shows 5 max hearts.

**Bosses (stage 4 and 7 mini bosses, stage 10 boss): play these for real**
- [ ] The boss card is on the empty side, with the name, twist, attacks left and the counter meter.
- [ ] A gold INCOMING warning comes a measure before each attack.
- [ ] Each attack lasts about 6 to 8 seconds, and they keep coming until near the end of the song.
- [ ] Attacks visibly happen. Note which ones you saw: Hidden, Sudden, Drunk, Tornado, speed up / slow down 10%, Reverse, Hallway / Distant / Incoming, Mini, Blink, Invert, Wave, Bumpy, Beat, Dizzy, Receptor spin.
- [ ] The meter fills slowly (about 100 Fantastics), never blocks an attack, and cuts it by up to 30% ("15% shorter" on the banner). It empties after every attack.
- [ ] Every song throws attacks, more often the harder it is (the map's song details say "Attacks about every 18 s"). Calm attacks (Hidden, Drunk...) last longer than harsh ones (Reverse, Split...). Non-boss songs show a short card (HARD SONG, ELITE...) with the meter.
- [ ] Soft Step doesn't free Decents on boss songs (and The Perfectionist's Greats still cost).
- [ ] The gold INCOMING banner shows before each attack. If you can't see it, press Print Screen while an attack is on.
- [ ] Twists: Mirror Twins' chart is mirrored; Captain Swell's arrows sway all song; The Jester's chart is turned; The Perfectionist makes Greats cost a heart.
- [ ] After a boss song, back out (Back twice on the map, which lands on the style screen with Continue), pick Roguelike, and open Options on run setup: none of the attacks or twists stuck (Hidden, Mirror and so on are off, your speed is your own).

**End**
- [ ] Fail a song on purpose at some point (or run out of hearts): the run ends and the summary says RUN OVER.
- [ ] The summary shows the seed, your songs, the bosses beaten and your final power-ups.

## Run 2: Quick, Gauge, Full run (about 15 minutes)

- [ ] Setup says Gauge; the map and shop show the gauge bar.
- [ ] Song 1 starts the bar where the map said, and the next song starts where the last one ended.
- [ ] A Decent takes a little off the bar; the bar refills slowly.
- [ ] Play the boss for real: attacks work the same as on Battery.

## Run 3: Quick, Battery, Song Path (10 minutes, F9 is fine)

Pick **Song Path** on the style screen: run setup says SONG PATH and has no Loadout row.

- [ ] No shops, coins or power-ups; songs link straight to songs.
- [ ] Each clear heals 2 hearts; the mini boss adds 1 max heart.
- [ ] Bosses have no card and no attacks.
- [ ] Every stage offers at least 3 songs (4 with All folders and enough songs), with room for each song's label.
- [ ] Past the last song choice there's a REROLL SONGS · 1 left card. Start asks, a second Start swaps every song offered for others at the same meter. The card is gone afterwards, and the timer running out on the card plays a song rather than rerolling.
- [ ] Before this run, on run setup's Songs row, set **Charts** to Expert only: the song count drops, and every song the map offers is an Expert chart (the song details show the slot). Set it back to All charts afterwards.
- [ ] On the Songs screen, set one folder to a DDR scale and pick only that folder: the Charts row now reads DDR names (Challenge only, Expert+ (Expert, Challenge), Expert only). Hardest per song keeps each song's top chart.
- [ ] Turn on No Mines in your own options, then start a run: run setup's YOUR MODS shows "Off in runs: NoMines", run songs have mines, and after the run No Mines is back on in normal play.
- [ ] Text stays inside its boxes on every screen, including long song titles on the map (they shrink, then end in "…"), the folder rows' Max length and Charts values, and the setup help panel.

## Sounds

- [ ] Menus on every run screen make short 8-bit blips: moving, Start, Back, and a low buzz when something is refused.
- [ ] The shop: a coin sound for buying, a falling one for selling, a soft rise for Heal and Remove curse, a shuffle for Reroll, a dark sting for taking a deal.
- [ ] The map: taking a reward or a level reward chimes; a level up's panel opens with a fanfare; skipping a reward plays the coin sound; rerolls play the shuffle.
- [ ] Results open with coins for a clear, or a sting if a curse was cast on you (with a purple CURSED card under the timing).
- [ ] The run summary opens with a win or a lose jingle, then a sparkle if you earned an achievement.
- [ ] During a song, a soft two-beep plays when an attack is announced. It shouldn't cover the music.
- [ ] Tell me any sound that's too loud, too quiet, gets annoying, or doesn't fit.

## Afterwards

Close ITGmania, then send:
- the log: `C:\Games\ITGmania-Dev\Logs\log.txt`
- any screenshots (Print Screen saves them in `C:\Games\ITGmania-Dev\Screenshots`)
- the boxes that didn't tick, and anything that felt unfair or dull
