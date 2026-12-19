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
- If a rule ever has to differ per song, `[LifeMeterBattery]` metrics are read every time a battery meter is built (`LifeMeterBattery::Load`), not once at startup, so a metric can be a Lua call. Confirmed: with `MinScoreToKeepLife=TapNoteScore_W5` and `MinesSubtractLives=0`, 9 Decents and 1 hit mine cost nothing.

## What a Decent costs on Gauge

- The run's rule: a Decent takes 2% of the bar (`LifePercentChangeW4=-0.02`). Simply Love's ITG mode uses 0.
- **Not yet confirmed:** whether `[LifeMeterBar]` reads `LifePercentChangeW4` each time a bar is built, like the battery's metrics, so a Lua call can return -0.02 only during a run. Test this before building on it.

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
