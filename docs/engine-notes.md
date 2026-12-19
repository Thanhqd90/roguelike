# Engine notes

What ITGmania does that the roguelike depends on, confirmed in the game with a temporary test (December 2026) and in ITGmania's source (`release` branch).

## Battery lives and the lifebar

- The gameplay screen builds each player's life meter in `ScreenGameplay::Init`, from `m_PlayerOptions.GetStage().m_LifeType`, with the starting lives from `GetStage().m_BatteryLives`.
- Just before that, `GameState::BeginStage()` copies each player's **Preferred** options over Stage, Song and Current. Anything set on those levels earlier (on song select, or while the gameplay underlay loads) is lost.
- So set the life type and lives on **Preferred** before going to gameplay, then put Preferred back in the gameplay screen's OnCommand, after the meter exists. Confirmed: "Battery, 5 of 5 lives" at the start of the song.
- The profile never stores life type, drain type or battery lives (`PlayerOptions::GetSavedPrefsString` leaves them out), so setting them on Preferred for a moment doesn't leak into the profile.
- Simply Love copies the Preferred options string into `SL[pn].PlayerOptionsString` while ScreenGameplay loads and puts it back on the next song select. After restoring Preferred, update that copy too, or the battery comes back on song select.
- Set the starting lives in OnCommand with `LifeMeterBattery:ChangeLives(n)` on `SCREENMAN:GetTopScreen():GetLifeMeter(player)`. Make the meter hold the run's maximum hearts (BatteryLives), then subtract down to the current hearts. Confirmed: set to 3 of 5, and each Miss took exactly one.
- `GetTotalLives` reads the Song level's BatteryLives, not the Stage level's. These match as long as Preferred is set before `BeginStage`.

## What costs a life on Battery

The run's rule: every Miss, Decent, hit mine and dropped hold or roll costs 1 life (`RunState.SongLifeRules`).

- That is `_fallback`'s `[LifeMeterBattery]` default (`MinScoreToKeepLife=TapNoteScore_W3`, `MinesSubtractLives=1`, `LetGoSubtractLives=1`), and Simply Love never uses Battery outside a run, so no metric needs changing.
- **Built, not yet confirmed:** Brittle, Soft Step and Grip change what costs a life per song. metrics.ini's `[LifeMeterBattery]` values call `RoguelikeBatteryRule`, which returns the song's value while `Gameplay.batteryRules` is set (Prepare to SongStarted) and _fallback's default otherwise. The log line `[Roguelike] battery rules: ... the metric now reads ...` shows whether the engine sees the Lua call's value. Shield sets BatteryLives one above max hearts and starts the meter one life up.
- If a rule ever has to differ per song, `[LifeMeterBattery]` metrics are read every time a battery meter is built (`LifeMeterBattery::Load`), not once at startup, so a metric can be a Lua call. Confirmed: with `MinScoreToKeepLife=TapNoteScore_W5` and `MinesSubtractLives=0`, 9 Decents and 1 hit mine cost nothing.

## What a Decent costs on Gauge

- The run's rule: a Decent takes 2% of the bar (`LifePercentChangeW4=-0.02`). Simply Love's ITG mode uses 0.
- **Built, not yet confirmed:** Gauge runs change Simply Love's `SL.Metrics[game mode]` LifePercentChange values (which metrics.ini reads) and call `THEME:ReloadMetrics()` just before the gameplay screen, then put Simply Love's values back and reload again when the next run screen loads (`Gameplay.RestoreGauge`). The first Gauge run's log shows whether the bar picked them up: `[Roguelike] gauge song started: ... the engine reads Miss ..., Decent ...`.

## Way Offs

- `PlayerOptions:DisableTimingWindow("TimingWindow_W5")` on the Stage, Song and Current levels in the gameplay OnCommand turns Way Offs off for that song. Across five test songs no Way Off was judged.
- Don't disable it on Preferred: disabled timing windows **are** saved to the profile.

## Gauge (normal lifebar)

- `Player:SetLife(x)` on `SCREENMAN:GetTopScreen():GetChild("PlayerP1")` in OnCommand sets the starting level. Confirmed: 50% became 30%.

## Ending a song

- Failing and backing out don't send OffCommand to the gameplay underlay, so anything that must happen at the end of a song (restoring options, recording results) needs a fallback, for example on the next screen.
- `JudgmentMessageCommand` gives each judgment as it happens (`params.TapNoteScore`, `params.HoldNoteScore`, `params.Player`).

## Loading scripts

- ITGmania loads a theme's `Scripts/` folder and its subfolders only one level deep: `Scripts/Roguelike/*.lua` loads, `Scripts/Roguelike/Game/*.lua` doesn't. That's why the engine layer lives in `Scripts/RoguelikeGame/`, beside the plain-Lua logic in `Scripts/Roguelike/`.
- Subfolders load before the root files, each folder in alphabetical order. Modules only look each other up when called, so the order between them doesn't matter.

## Run song mods (not yet confirmed)

Built 2026-12-19, waiting for an in-game check. What the code does (Scripts/RoguelikeGame/Gameplay.lua):

- **Mods at the start of a song:** NoMines (Mine Sweeper), the Hidden, Sudden, Drunk and Shuffle curses, and the boss twists' Mirror, Left, Right and Tipsy are set on the Preferred level in `Gameplay.Prepare`, beside the life type, and the player's own values go back on Preferred in the gameplay OnCommand. This relies on the same copy that carries the battery in: ScreenGameplay copies Preferred into the per-song levels before it loads the notes. NoMines and Shuffle change the notes as they load, so they can't be set any later.
- **Song rate:** Speed Demon (1.2x) and the Tempo twist (1.1x) set `MusicRate` on every song options level, the same call that already holds run songs at 1x.
- **Mid-song Hidden (Blackout):** an update function on the gameplay underlay watches `GAMESTATE:GetSongPosition():GetMusicSeconds()` and, 12 seconds (times the rate) before `Song:GetLastSecond()`, sets `Hidden(1, 2)` on the player's Song level. The Current level should ease toward it, as attacks do.
- **Boss attacks:** the same update function reads `GetSongPosition():GetSongBeat()` and asks `BossFight.Update` what changes at that beat. Mid-song mods themselves are long proven (ITG's 2005 marathon courses threw attacks, and ITGmania keeps that system); what's unchecked is only this code's use of them. An attack sets its mods on the Song level, easing over half a second (the approach speed is in the option's own units per second, so it's set from the size of the change), and puts the values it found back when it ends: Hidden, Sudden, Drunk, Tornado, the speed burst (1.5 times the player's own CMod, MMod or XMod, whichever is set; with an M-mod, check that the engine still treats it as one mid-song), Reverse (flipped from the player's own), and Tilt and Skew for Hallway (-1, 0), Distant (1, 0) and Incoming (-1, 1). `JudgmentMessageCommand` on the underlay feeds tap judgments to the counter meter. The log shows `[Roguelike] boss attacks (beats): ...` for the plan and `[Roguelike] boss attack start/end/block: ...` as they happen.
- **To check:** the log line `[Roguelike] song mods: ...` before each run song lists what was applied, and `[Roguelike] Blackout: Hidden on at ...` marks Blackout. In the song, look for no mines, the arrows fading near the receptors (Hidden) or near the top (Sudden), and the speed. After the song, the options screen and profile must not show NoMines, Hidden, Sudden, Drunk or Shuffle unless the player set them.

## Loading actors from a function

- `return LoadActor("../relative/path.lua")` fails inside a file's top-level `if` when it's a tail call: LoadActor finds the caller's folder from the call stack, and a tail call removes that frame. The error drops the whole layer it's in (all of ScreenGameplay's underlay). Seen in the game: Simply Love's score, header and lifebar, and every roguelike actor, vanished during run songs.
- Fix: keep the result in a local before returning it, and use a full path from `THEME:GetCurrentThemeDirectory()`. The lifebar file also wraps the hearts in `pcall`, so a broken hearts file falls back to Simply Love's lifebar instead of taking the underlay down.
