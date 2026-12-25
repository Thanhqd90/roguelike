# Events (proposal)

Status: approved and built (Scripts/Roguelike/Events.lua), with all ten events, Boss Scout kept, and the achievements left for later. "Changed while building" at the end lists where the build differs from the proposal.

## The problem

Every node on the map says exactly what it is: a song at a known meter, a shop, a rest stop or a boss. Choices are about risk and reward, and that works, but nothing on a run ever surprises you. In Slay the Spire the "?" rooms are where stories come from: the odd deal you took, the gamble that paid off, the curse you regretted. Our runs have no moments like that yet.

## The idea

A new map node, the **event**, drawn as a **?**. Stepping on it opens a small scene with a title, one line of flavor and 2 or 3 choices. One choice is always "Leave", which does nothing, so an event never forces anything on you.

- **Where:** beside some shops, in the spot rest stops use today. The column after a song is then one of: shop alone, shop or rest, shop or **?**. Never in the column before a boss, so Second Wind's shop stays where it is, the same rule rest stops follow.
- **How often:** about 1 shop column in 4 has a **?** and about 1 in 4 a rest stop (rest stops are 1 in 3 today). A Standard run would see 1 or 2 events; a Quick run, about half of them see one.
- **What you see on the map:** only "?" and "An event". What's inside stays hidden until you step on it. Scout (which shows more of the map) reveals the event's name, not its choices.
- **Seeds:** the event and its numbers come from the events stream, keyed by the node, so everyone on a seed meets the same event at the same place. What you pick never changes later songs, shops or rewards.
- **No repeats:** the same event doesn't show up twice in a run.
- **Song Path:** no events, as it has no shops, coins or curses.
- **Gauge:** "1 heart" means 5% on Gauge, as rest stops already do (2 hearts = 10%).
- **Caps:** anything that pays % or coins goes through the normal pools and caps (power-ups ×2 combined, 4× base).

Events are built only from things the game already has: curses, power-ups, rewards, hearts, coins, XP, song rate and boss attacks. None needs new engine work during a song.

## The events

Ten to start. Numbers are a first guess, to tune after playtesting. Prices follow the shop's prices, so they rise 15% after each boss like everything else.

| Event | Flavor | Choices |
| --- | --- | --- |
| **Lost and Found** | A box of things other players dropped. | Take a random common power-up · Leave |
| **Wandering Merchant** | A traveler with a cart, in a hurry. | Buy one of 2 power-ups at half price · Leave |
| **Cursed Shrine** | A glowing stone hums at you. | Take a curse (named) and get an uncommon power-up · Leave |
| **Double or Nothing** | A bookie leans in. | Bet 20 coins: get 50 back if the next song is 95% or better · Leave |
| **Speed Trap** | The next song's tape is running fast. | Play the next song at 1.1× rate for +40% pay · Leave |
| **Blood Bank** | A clinic that pays for donations. | Lose 1 max heart, gain 60 coins · Lose 1 heart (not max), gain 25 coins · Leave |
| **Practice Room** | An empty studio with a mirror. | Gain 25 XP · Heal 1 heart |
| **Tinker's Bench** | A workbench covered in parts. | Swap a power-up you hold for a random one of the same theme · Leave |
| **Boss Scout** | Someone who has watched the next boss fight. | Pay 30 coins: the next boss throws 1 fewer attack · Leave |
| **Mystery Box** | A locked box with a coin slot. | Pay 25 coins: a random power-up (60% common, 30% uncommon, 10% rare) · Leave |

How each one fits:

- **Lost and Found** and **Practice Room** are gentle: a small gift for walking in. Practice Room has no "Leave"; both of its choices help.
- **Wandering Merchant** and **Mystery Box** are shops in disguise: a cheap power-up, or a gamble on rarity. Full slots work like rewards today: you can sell one to make room.
- **Cursed Shrine** is a shop deal that pays a power-up instead of hearts or coins. It follows the one-curse rule: if you already hold a curse, it offers coins for leaving the stone alone instead (+15).
- **Double or Nothing** and **Speed Trap** bet on your next song. Both show on that song's results ("Bet won: +50", "Speed Trap: +40%"). Speed Trap uses the same 1.1× rate as The Conductor's twist; it doesn't apply to boss songs, so it never stacks with a boss.
- **Blood Bank** trades safety for coins. Max hearts can't drop below 2; it shows the choice greyed out when they would.
- **Tinker's Bench** feeds the build themes: turn a stray Hoard power-up into a different Hoard power-up and complete the set. Greyed out when you hold no power-ups, or when the theme has nothing else you could get.
- **Boss Scout** is the one event that touches a boss. It takes away one attack and never the twist, in line with "don't turn off or reduce the twist". If you'd rather bosses stay untouched, swap it for **Scout's Map** (show 4 columns of song details until the next boss).

## Heat

- Heat 3 (curses twice as often) also makes Cursed Shrine's curse last 1 song longer.
- Otherwise events are the same at every heat, so heat stays about songs, shops and bosses.

## Achievements (optional)

- **Curious:** visit 10 events across all runs. Unlocks nothing; it's a reason to step on the "?".
- **High Roller:** win Double or Nothing 3 times.

## What building it takes

- `Scripts/Roguelike/Events.lua` (new, plain Lua): the event list, drawing an event for a node from the events stream, what each choice does, and greying out choices that can't be taken.
- `Map.lua`: the event node beside some shops (sharing the rest stop's spot), and no repeats.
- `MapView.lua` and the map overlay: the "?" node, the event panel (built like the reward panel: title, flavor line, 2 or 3 choice cards) and the details line.
- Results: rows for Double or Nothing and Speed Trap.
- Tests for every event, plus stand-in snapshots of the panel at both screen shapes.
- A short sound for opening an event, from the 8-bit sound script.

About the size of the build themes work, a little less. Old run codes would give different maps, as with any map change.

## Decisions

1. **Placement and frequency:** beside shops, about 1 column in 4; rest stops drop to 1 in 4.
2. **Which events:** all ten.
3. **Boss Scout:** kept (one fewer attack, twist untouched).
4. **Achievements:** not yet.

## Changed while building

Later (0.2): **random encounters.** Standard runs also hide 2 of the events in songs, opened once the song is cleared (Map.Encounters; see the concept's map section).

| Proposal | Built | Why |
| --- | --- | --- |
| Scout reveals an event's name | Events stay hidden until you step on them | The Scout power-up isn't in the game (the map's detail range has no Scout), so nothing reveals them |
| Tinker's Bench swaps for a random power-up | It offers up to 2 of your power-ups, and each card names what you'd get | Picking blind felt like a coin flip; seeing the swap keeps it a choice |
| Mystery Box gives the power-up | Paying opens it, then the prize shows as a card you take or leave (leaving pays nothing) | Full slots then work like any reward: sell one to make room |
| Blood Bank on Gauge | "1 heart" is 5% of the gauge, for max life and life | Same as rest stops and curses |
