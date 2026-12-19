# MVP playtest

One session before the friends' beta. It checks what was built or fixed since the last real run. Tick each box, and write down anything that looks wrong as you go.

Before you start: restart ITGmania (it doesn't reload scripts while running). F9 skips a song in this dev copy: hold it during a song to clear it with a good score.

## Run 1: Standard, Battery, Full run (about 30 minutes)

On run setup: Lifebar **Battery**, Rules **Full run**, your usual Difficulty band, **New Standard run**.

**Song 1, play it for real**
- [ ] Simply Love's score, header and song bar are all there.
- [ ] Your hearts sit top left, bright: 4 of 4.
- [ ] A Miss, a Decent, a hit mine and a dropped hold each cost a heart.
- [ ] Clean play fills the thin green bar under the hearts (about 200 Fantastics), and a heart comes back when it's full.
- [ ] A Miss halves the green bar.
- [ ] Results: XP row, coins, hearts lost and healed.

**Map and shop**
- [ ] Each song offers Easy / Normal / Hard (sometimes an Elite). Hard and Elite show "N% chance a clear curses you" in the song details.
- [ ] Coins feel tighter: roughly one purchase per shop, saving up for a rare.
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
- [ ] After a boss song, back out to run setup (Back twice on the map) and open Options: none of the attacks or twists stuck (Hidden, Mirror and so on are off, your speed is your own).

**End**
- [ ] Fail a song on purpose at some point (or run out of hearts): the run ends and the summary says RUN OVER.
- [ ] The summary shows the seed, your songs, the bosses beaten and your final power-ups.

## Run 2: Quick, Gauge, Full run (about 15 minutes)

- [ ] Setup says Gauge; the map and shop show the gauge bar.
- [ ] Song 1 starts the bar where the map said, and the next song starts where the last one ended.
- [ ] A Decent takes a little off the bar; the bar refills slowly.
- [ ] Play the boss for real: attacks work the same as on Battery.

## Run 3: Quick, Battery, Songs only (10 minutes, F9 is fine)

- [ ] No shops, coins or power-ups; songs link straight to songs.
- [ ] Each clear heals 2 hearts; the mini boss adds 1 max heart.
- [ ] Bosses have no card and no attacks.

## Afterwards

Close ITGmania, then send:
- the log: `C:\Games\ITGmania-Dev\Logs\log.txt`
- any screenshots (Print Screen saves them in `C:\Games\ITGmania-Dev\Screenshots`)
- the boxes that didn't tick, and anything that felt unfair or dull
