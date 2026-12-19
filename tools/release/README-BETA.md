# Simply Love Roguelike: {{VERSION_NAME}}

Thanks for testing! This is a roguelike run mode for ITGmania, built on Simply Love. You play a short run of songs on one life pool: hearts carry over from song to song, coins buy power-ups in a shop after every song, and a boss waits at the end.

Build {{VERSION_NUMBER}} · {{COMMIT}} · {{DATE}}

## What you need

- ITGmania 1.3 or newer. This build was tested on Windows.
- A local profile. Runs, unlocks and history are saved to it; a guest can play, but nothing is kept.
- Songs: the starter list uses Club Fantastic Seasons 1 and 2, which come with ITGmania. You can also pick your own song folders.

## Install

1. Unzip this into the **Themes** folder inside your ITGmania folder (the one next to **Songs**). You should end up with `Themes\Simply Love Roguelike`.
2. Start ITGmania and go to **Options > System Options > Theme**. Pick **Simply Love Roguelike**.

Your normal Simply Love isn't changed. To go back, pick **Simply Love** in the same place.

## Start a run

1. Join with your profile and choose **1 Player**.
2. Pick **ITG** if it asks, then **Roguelike** (the third choice, after Regular and Marathon).
3. On run setup, check **Lifebar** (Battery or Gauge, see below), **Difficulty** (the meter range songs come from) and **Options** (your speed mod, noteskin and so on). Your mods stay the same for the whole run.
4. Pick **New Quick run** (4 songs, about 12 minutes) or **New Standard run** (6 songs, about 20 minutes).

Menus use the normal menu buttons: arrows to move, Start to choose, Back to go back.

## How a run works

- **Battery (hearts):** 10 hearts for the run. Every Miss, Decent, hit mine and dropped hold costs a heart. Run out and the run ends. Pays 10% more coins.
- **Gauge:** the normal ITG lifebar, carried from song to song. It refills at a quarter of the usual rate, and each boss makes losses drain more. The gentler choice. Shop heals count in hearts: 1 heart is 5% of the gauge.
- **Way Offs** are turned off in every run.
- **The map:** after each song you choose your next one. Hard songs pay more coins than Normal or Easy ones.
- **The shop:** after every song. Buy power-ups (5 slots, one of each), heal, or save your coins. Selling gives back half the price. If you reach the shop before a boss at 2 hearts or fewer (under 20% on Gauge), you get Second Wind first: a free heal of 4 hearts, or 50 coins to turn it down.
- **Bosses:** a boss throws attacks at you during its song (fading arrows, wobble, speed changes). A gold warning shows each one a measure ahead. A long run of Fantastics fills the counter meter, which blocks the next attack.
- **Quitting:** Back twice on the map saves and quits. Leaving during a song, or holding Start to give up, also saves the run, but continuing restarts that song and costs 2 hearts. If that would end your run, a red warning says so first.
- **Seeds:** the summary at the end shows the run's seed. A friend can type its 8 characters on run setup's Seed row and play the same map, as long as they pick the same run length, difficulty and songs.

## Not in this build yet

- Gauge runs are new in this build and the least tested. If the bar doesn't start where the map said, or doesn't carry over, please send your log.
- Only Quick and Standard runs. Long, Endless and Path come later.
- Prices, payouts and difficulty steps are first guesses, and so is the DDR rating conversion on the Songs screen. Tell us what feels off.
- A run saved in one beta build may not continue properly in the next. If Continue acts strangely after an update, start a new run.

## Reporting a problem

Please include:

1. **The build:** it's shown at the bottom right of run setup ({{VERSION_NAME}}).
2. **What you did and what happened,** and what you expected.
3. **Your log file,** copied before you restart the game, because each start overwrites it:
   - normal install: `%APPDATA%\ITGmania\Logs\log.txt` (paste that into File Explorer's address bar)
   - portable install: `Logs\log.txt` inside your ITGmania folder
4. A screenshot helps: press **Print Screen** in the game. It's saved in the Screenshots folder next to Logs.

Send reports to: TODO-FEEDBACK

Your roguelike saves are in your profile folder, under `Save\LocalProfiles\<your profile>\Roguelike\`. Deleting that folder resets your runs, unlocks and history.
