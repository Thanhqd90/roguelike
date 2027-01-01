# Start flow (proposal)

Status: approved (full main menu; title menu Play, Options, Change theme, Exit; Daily starts right away). Built, waiting on an in-game test: the title menu, the skipped screens (RoguelikeAfterProfile in Scripts/RoguelikeGame/Branches.lua), Change theme, the main menu (ScreenRoguelikeStyle, Scripts/Roguelike/StyleView.lua) and the slimmer run setup. Switch profile (profile select reached again after a profile is loaded) is the least certain part.

## The problem

Getting from the title screen to a run takes up to eight screens, most of them for normal Simply Love play:

| # | Screen | What it asks | Needed for a run? |
| --- | --- | --- | --- |
| 1 | Title menu | Dance Mode, Edit Mode, Options, Exit | Yes, but the wording is Simply Love's |
| 2 | Select Profile | Which profile | Yes: progress, saves and mods are per profile |
| 3 | Select Color | Theme color | No |
| 4 | Select Style | 1 player, 2 players, double | No: runs are single player |
| 5 | Select Play Mode | Casual, ITG, FA+ | No: runs always use ITG timing |
| 6 | Select Play Mode 2 | Regular, Marathon, Roguelike | No: this theme *is* the roguelike |
| 7 | Roguelike style | Continue, Roguelike, Song Path | Yes |
| 8 | Run setup | Mode, band, songs, seed, plus Options, Achievements, Collection | Yes, but it holds things that aren't run settings |

Normal Simply Love play is still in the theme, but players who want normal play (and normal score tracking) are expected to switch themes. So screens 3 to 6 can go.

## The essential flows

What a player does from the start menu, grouped by what it needs:

| Flow | Items | Needs a profile? |
| --- | --- | --- |
| **Play** | Continue a saved run · New Roguelike run · New Song Path run · Daily run | Yes |
| **Progress** | Achievements (with Lifetime and titles) · Collection | Yes |
| **Your settings** | Mods (speed, noteskin, Mini...) · Song folders | Mods yes; folders are the machine's |
| **Machine** | Options (sound, input, graphics) · Change theme · Exit | No |
| **Dropped** | Edit Mode · Casual/ITG/FA+ · Regular/Marathon · style · color | — |

Most of these need a profile, so the profile is picked once, early. Things that don't need one stay on the title menu.

## The proposed flow

```
Title menu ──► Select Profile ──► Main menu ──► Run setup ──► Map
 Play           (skipped when      Continue        Quick/Standard
 Options         there's only      Roguelike       Lifebar
 Change theme    one profile, or   Song Path       Difficulty
 Exit            if the operator   Daily run       Songs
                 turns it off)     Achievements    Loadout · Heat
                                   Collection      Seed
                                   Mods
                                   Switch profile
```

**From Start to the map in 4 presses:** Start (Play), Start (profile), Start (Roguelike), Start (Quick). With a saved run it's 3: Play, profile, Continue.

### Title menu

Four items, in the retro pixel style:
- **Play**
- **Options:** Simply Love's operator menu, unchanged.
- **Change theme:** a short list of installed themes; Start switches to one. It uses the same call Simply Love's System Options use.
- **Exit**

Edit Mode goes away (the operator menu can still reach it, if wanted).

### Select Profile

Simply Love's own profile screen, kept as it is. The second player can't join: runs are single player.

### Main menu (replaces the Roguelike style screen)

The roguelike's home screen: everything you do with your profile.
- **Continue** shows first when there's a saved run, with its mode, stage, hearts and coins, as the style screen shows today.
- **Roguelike** and **Song Path** each go to run setup for that kind of run.
- **Daily run** starts today's daily right away, at the band you last used. Its rules are fixed anyway.
- **Achievements**, **Collection** and **Mods** move here from run setup.
- **Which player:** Play runs a lua game command (RoguelikeStartPlay) with the player who pressed Start: that side is joined and the other unjoined, so either side can play. The metric that names Play's next screen is read when the title menu loads, so it must not join anyone (it once joined player 1 there, which left a player 2 start with both sides joined). If the game command didn't run, the profile load joins player 1.
- **Switch profile** goes back to profile select. Back goes to the title menu.

The top bar shows the profile and its worn title. A side panel describes the highlighted item, the same way run setup's panel does.

### Run setup

Run setup keeps only run settings: Quick, Standard or Endless, lifebar, difficulty, songs, loadout, heat and seed. Options, Achievements, Collection and Daily move to the main menu. That's 9 rows instead of 12 (Song Path has no loadout or heat).

## What changes in Simply Love's files

Two small, commented edits in metrics.ini:
- the title menu's choices
- where Select Profile goes next

Everything else is new roguelike screens and branch functions. Simply Love's normal flow stays in the files, unused, so upstream merges stay clean.

## Unconfirmed engine behavior (test first)

Skipping screens 3–6 means doing their jobs in code: join the player who pressed Start, set the single style, set ITG timing and the Regular play mode. Simply Love already does this when operators turn those screens off (`AutoSetStyle`, `PreferredStyle`), so it should work. Still, a small test build should confirm it before the new screens are built on top:
- a profile loads
- a song plays with ITG timing
- the run saves

## Open questions

1. Title menu items: Play, Options, Change theme, Exit. Anything to add or drop?
2. One main menu as above, or the smaller change of only skipping screens 3–6 and keeping today's style and setup screens?
3. Daily run from the main menu: start right away at your last band, or go through run setup to pick a band?
