# Lifetime and Song Path achievements (proposal)

Status: approved and built (Scripts/Roguelike/Lifetime.lua, Titles.lua, the songpath group in Achievements.lua), with the Misses ladder and all seven Song Path goals. Lifetime counts start from zero (no fill from run history), and Combo Counter isn't built. Numbers are a first guess, to tune once we see real totals.

**Changed while building:** on the achievements screen, Up from the top row moves onto the page tabs, where Left and Right turn the page (Start wears titles, so it can't turn pages as on the collection screen). A tile shows WORN under the title being worn. On the summary, the worn title follows the run line ("Quick · Battery · 5 stages · Title: Metronome").

## The problem

- **Song Path earns nothing.** Its runs don't count toward any achievement, because the current goals are about shops, coins and power-ups, which Song Path doesn't have.
- **Nothing builds up over many sessions.** Every goal is earned in one run. Players who like a number that keeps growing (Pump It Up's "hit 10,000 Perfects" kind of goal) have nothing to aim for.
- **Titles are promised but don't exist.** Five achievements say they unlock a "Profile title", but there's nothing to wear yet.

## The idea

1. **Lifetime ladders** count everything you play, in **both modes**: Fantastics, notes hit, songs cleared, bosses beaten and so on. Each ladder has 4 tiers. Each tier earns a title.
2. **Song Path goals:** one-run goals that only make sense without shops or power-ups, such as no misses all run, or always taking the hardest song.
3. **Titles:** earned from tiers and achievements, worn on your profile, and shown on run setup, the map and the run summary.

None of this changes how a run plays. It adds no unlocks to the shops; every reward is a title.

## What counts

- **Lifetime ladders:** every song you finish in a Roguelike or Song Path run, including seeded runs, daily practice and retries. They count notes you actually played, so a seed can't be used to farm them. A song you quit partway doesn't count, since there are no results for it. Guests keep nothing.
- **Song Path goals:** normal Song Path runs only, the same as the Roguelike goals today: seeded runs and retries don't count, and the daily's first try does.
- The current 12 Roguelike achievements stay as they are.

## Lifetime ladders (both modes)

A run at meters 9–11 has about 450 notes a song, so a Quick run is about 2,300 notes and a Standard run about 4,500. A solid player gets roughly two thirds of those as Fantastics, so about 1,500 Fantastics a Quick run. The tiers below space out like this: tier I in your first run or two, tier II within a week of casual play, tier III after a month or so, and tier IV for the long haul.

| Ladder | I | II | III | IV |
| --- | --- | --- | --- | --- |
| **Fantastics** (W1) | 1,000 · *Sharp* | 10,000 · *Fantastic Feet* | 50,000 · *Razor* | 100,000 · *Metronome* |
| **Notes hit** (any judgment but Miss) | 5,000 · *Stepper* | 50,000 · *Marathoner* | 250,000 · *Iron Legs* | 500,000 · *Perpetual Motion* |
| **Songs cleared** | 10 · *Regular* | 50 · *Veteran* | 200 · *Lifer* | 500 · *Legend* |
| **Bosses beaten** (mini and final, both modes) | 5 · *Brawler* | 25 · *Boss Slayer* | 100 · *Nemesis* | 250 · *Final Form* |
| **Best combo** (in one song, not added up) | 250 · *Linked* | 500 · *Chained* | 1,000 · *Unbroken* | 2,000 · *Endless* |
| **Misses** (secret until tier I) | 1,000 · *Persistent* | 10,000 · *Never Gives Up* | — | — |

- **Misses** is there on purpose: it's a casual mode, and someone who keeps playing despite missing deserves a title too. It stays hidden as ??? until you earn tier I, so it's a surprise.
- In Song Path the bosses are simply the band's hardest songs. They still count toward Bosses beaten, so players who only play Song Path can climb every ladder.
- Each ladder is **one tile** on the screen that climbs from I to IV, with a bar toward the next tier and your total ("Fantastics 12,431 · next: 50,000").

## Song Path goals

| Goal | How to earn it | Title |
| --- | --- | --- |
| **Path Finder** | Win a Song Path run. | *Wayfarer* |
| **Long Way Round** | Win a Standard Song Path run. | *Pathmaker* |
| **Clean Path** | Win a Song Path run with no misses in any song. | *Spotless* |
| **Golden Path** | Win a Song Path run with every song at Full Excellent Combo or better. | *Golden* |
| **High Road** | Win a Song Path run taking the hardest song offered at every stage. | *Climber* |
| **No Second Guess** | Win a Song Path run without using its free reroll. | *Decisive* |
| **Steady Pace** *(secret)* | Win a Song Path run with every song between 90% and 95%. Hint: "Not too fast, not too slow." | *Even Keel* |

**Possible extra, needs an engine check first:** **Combo Counter**, a combo that carries from one song into the next whenever a song ends without a break (for example, a 1,000 combo across a run). The run summary would show the run's longest combo. This needs to know where the first combo break in each song came, which the results don't give us today. A small in-game test would tell whether we can read it during the song.

## Titles

- **Where they come from:**
  - every ladder tier
  - every Song Path goal
  - the five Roguelike achievements that already say "Profile title": Untouchable → *Untouchable*, Quad Squad → *Quad Squad*, Both Bars → *Ambidextrous*, Window Shopper → *Window Shopper*, By a Thread → *Hanging On*
- **Wearing one:** on the achievements screen, Start on an earned tile with a title puts it on ("Wearing: Metronome"). Start again takes it off. A new profile wears none.
- **Where it shows:**
  - run setup's top bar: "Player 1 · Tester · *Metronome*"
  - the map's top bar, next to the run name
  - the run summary, under RUN WON / RUN OVER
  - during songs, a name plate at the bottom of the side column ("Tester  METRONOME"), under the boss card and counter meter

  Normal Simply Love screens don't show it.
- Titles are kept per profile in `Roguelike/progress.json`, next to the rest of the progress.

## The achievements screen

Three tabs, the same way the collection screen has pages: **Roguelike** (today's 12), **Song Path** (7) and **Lifetime** (6 ladders). Start turns the page, as on the collection screen. On an earned tile with a title, Start wears that title instead, so the prompt bar would say which Start does there. The setup row says "N earned" over all three.

## What it needs

- Plain Lua: a `Lifetime.lua` (totals and tiers), Song Path checks in `Achievements.lua` (under their own group), and titles in progress, all tested outside the game.
- Engine side: the song results already give judgment counts and the best combo. Nothing new is needed during a song except for the optional Combo Counter.
- Screens: tabs on the achievements screen, and a title line on setup, the map and the summary.

## Open questions

1. Should lifetime counts start from zero, or count past runs from the run history (which has scores but not judgment counts, so it could only fill in Songs cleared and Bosses beaten)?
2. Should the Misses ladder exist at all?
3. Is Combo Counter worth an in-game test?
4. Any Song Path goals to add or drop?
