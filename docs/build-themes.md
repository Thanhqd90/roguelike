# Build themes (proposal)

Status: approved and built (Scripts/Roguelike/Themes.lua). "Changed while building" at the end lists where the build differs from the proposal.

## The problem

Today each power-up is a separate bonus. The best shop pick is usually "whatever is strongest" and doesn't depend on what you already hold, so runs don't develop an identity. In Slay the Spire and Balatro, the fun comes from noticing that two things work together and building toward it.

## The idea

Every power-up belongs to one of five **themes**. Holding 2 or 3 power-ups from the same theme switches on a **theme bonus**, on top of what the power-ups do themselves. With 5 slots you can complete one theme (3) and half of another (2), or spread out and get no bonus.

- The shop card shows the theme and what buying it would do: `IRON 1 → 2: heals +1`.
- The build bar on the map and shop shows active bonuses: `IRON 2/3 · STORM 3/3`.
- Selling a power-up can drop a bonus; the sell prompt says so.
- Theme bonuses that pay coins or % go into the same pools as power-ups, under the existing caps (power-ups ×2 combined, 4× base). Nothing explodes.
- On Gauge, "1 heart" in a bonus means the usual Gauge amount, as power-ups already do.
- Shops stay fully random. Bonuses don't change what shops offer.
- The new power-ups are in the pool from the start.

The `type` field on power-ups (Survival, Chart, Scoring, Selection, Attacks) is replaced by the theme.

### What the bonuses aim for

Shops are random and a Quick run has 5 songs, so most runs will reach a 2-bonus and only some a 3-bonus:

- **2-bonus:** felt every song, useful on its own, never needed for winning.
- **3-bonus:** a real payoff that changes how you play the rest of the run.
- Each bonus works without the theme's rarest power-up, and makes the theme's other power-ups better.
- Nothing that brings back what playtesting removed: no full blocks of attacks, no counter meter that fills too easily.
- Nothing switches off or weakens boss twists.

## The five themes

### IRON: don't lose hearts
| Power-up | Rarity | Status |
|---|---|---|
| Extra Life | common | existing |
| Grip | common | existing |
| Soft Step | uncommon | existing |
| Mender | uncommon | existing |
| Shield | rare | existing |
| Phoenix | rare | existing |

- **2:** heals restore 1 more heart: rest stops, the shop's heal, Full Combo Heal and Vampire. Mender stays at 1 a song, so Iron can't make every song free.
- **3:** the first heart you'd lose in each song is blocked (with Shield, the first two).

### FLOW: play clean
| Power-up | Rarity | Status |
|---|---|---|
| Full Combo Heal | common | existing |
| Vampire | uncommon | existing |
| Streak Fever | uncommon | existing |
| Plate Upgrade | rare | existing |
| **Clean Sweep** | common | **new:** a song with no Misses pays +20% |

- **2:** a song at 96% or more pays +10%.
- **3:** +1% pay for every 20 max combo, up to +30%. Rewards long combos even without a Full Combo.

### STORM: feed on attacks
| Power-up | Rarity | Status |
|---|---|---|
| Steady Eyes | common | existing |
| Charged Up | uncommon | existing |
| Thrill Seeker | uncommon | existing |
| **Lightning Rod** | common | **new:** +2 coins for each attack the counter meter at least halves |
| **Storm Chaser** | uncommon | **new:** Hard songs and elites throw 1 more attack and pay +20% |

- **2:** after the 3rd attack in a song, heal 1 heart (once per song).
- **3:** boss and elite songs pay +25%.

### HOARD: grow your coins
| Power-up | Rarity | Status |
|---|---|---|
| Interest | common | existing |
| Bargain | common | existing |
| Grade Insurance | uncommon | existing |
| **Piggy Bank** | uncommon | **new:** sells for its price plus every coin of interest earned while you held it |

- **2:** +3 coins after every song.
- **3:** each shop marks one power-up as a Deal at half price (picked from the shop stream, so seeds stay the same).

### TINKER: bend the songs
| Power-up | Rarity | Status |
|---|---|---|
| Mine Sweeper | common | existing |
| Reroll | common | existing |
| Difficulty Dial | uncommon | existing |
| Calm Waters | rare | existing |
| **Spare Parts** | uncommon | **new:** used-up one-time power-ups (Reroll, Phoenix, Grade Insurance) come back after each boss |

- **2:** one free song swap per stretch (between bosses), like Reroll: same meter, a different song.
- **3:** song swaps (Reroll and the Tinker 2 free swap) show 2 songs at the same meter to choose from, instead of 1 random one.

## What changed from the first draft

| Bonus | Was | Now | Why |
|---|---|---|---|
| Iron 2 | +1 max heart | heals +1, except Mender | +1 max heart is just Extra Life again; leaving Mender out keeps it from healing 2 every song |
| Flow 2 | combo goals 25% easier | 96%+ pays +10% | the old one did nothing without Streak Fever or Vampire, and was hard to see |
| Flow 3 | Full Combo pays +25% | +1% per 20 combo, up to +30% | Full Combos are rare under attacks; this pays something every song |
| Storm 2 | counter meter fills 25% faster | heal 1 after the 3rd attack | playtesting found the meter already fills too easily |
| Storm 3 | +1 coin per attack | bosses and elites +25% | a few coins didn't feel like a payoff; this rewards taking elites |
| Storm Chaser | rare, +15% | uncommon, +20% | a power-up that makes songs harder should be easy to find and worth it |
| Hoard 2 | interest cap +5 | +3 coins a song | the old one did nothing without Interest |
| Tinker 2 | Mine Sweeper and Dial twice | free swap per stretch | Mine Sweeper is an on/off toggle, so "twice" made no sense |
| Tinker 3 | one extra song choice per stage | pick from 2 songs when swapping | the map is made at the start of the run, so it can't grow choices mid-run; boss twists stay as they are |

## Builds this makes possible

- **Iron + Tinker:** a safe build for players who just want to finish: big heals, and swaps away from songs you don't like.
- **Flow + Hoard:** the strong player's build: clean songs pay well, coins snowball into rares.
- **Storm + Flow:** for players who like attacks: take every Hard song and elite and get paid for it.
- **Storm Chaser + Calm Waters:** they pull against each other. That's fine; the shop text makes it clear.

## Size of the work

- A plain-Lua `Themes.lua` module (theme lists, counts, bonuses) with tests, wired into payout, life rules, shop and map logic, all of which already exist in plain Lua.
- Five new power-ups, each with tests.
- UI: a theme chip on shop and reward cards, the build bar line, and the sell warning. The stand-in covers all three screens.
- Docs: concept.md power-up tables and the README for testers.
- Old seeds keep their maps, but their shops and rewards change, because five new power-ups join the pool. Hoard 3's Deal uses its own draw, so it doesn't shift anything else.

## Changed while building

| What | Proposal | Built | Why |
|---|---|---|---|
| Iron 3 | the first heart lost each song is blocked | the first heart lost each song comes back after it | blocking it mid-song needs the engine's life meter to hold a second spare life, which isn't tested in the game yet; coming back after the song is plain Lua, but it can't stop a fail mid-song |
| Storm 2 | heal 1 after the 3rd attack | a song with 3 or more attacks heals 1 after it | the same reason: healing after the song needs no engine change |
| Lightning Rod | attacks the counter meter at least halves | attacks that arrive with the meter at least half full | the meter cuts at most 30% off an attack, so "halves" could never happen |
| Hoard 3 | a Deal at half price | a sale at half price | shops already have curse "deals" |
