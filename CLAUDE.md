# Simply Love Roguelike

A roguelike run mode added to the Simply Love theme for ITGmania. The full design is in `docs/concept.md`; read it before making design decisions. Version 1 scope is in its "Version 1" section; anything listed under "Later" is out of scope unless I ask.

## Repo setup

- This is a fork of Simply-Love/Simply-Love-SM5. `upstream` points to the original repo.
- Work only on the `roguelike` branch. Never commit to `itgmania-release`; it mirrors upstream.
- The repo lives at `C:\Games\ITGmania-Dev\Themes\Simply Love Roguelike`, inside a portable dev copy of ITGmania. My normal ITGmania install is separate and must never be touched.

## How to build

- Keep the roguelike's run logic (run state, seeded random streams, map generation, shop, payout math, save/load) in plain Lua that doesn't call the engine, so it can be tested outside ITGmania. Put it under `Scripts/Roguelike/`.
- Screens and engine calls are a thin layer on top of that logic.
- Write tests for the plain-Lua logic and run them with a standalone Lua interpreter before asking me to test in the game. Tests live in `tests/Roguelike/` (outside `Scripts/`, so ITGmania never loads them); run them with `lua5.1 tests/run.lua` (Lua 5.1.5 is installed at `%LOCALAPPDATA%\Programs\Lua51`). Add new modules and test files to the lists at the top of `tests/run.lua`.
- After changing a screen, also run the stand-in engine: `lua5.1 tools/standin/standin.lua` and `lua5.1 tools/standin/standin.lua 4:3`. Both should end in `SMOKE OK` and report `LAYOUT AUDIT: 0 issue(s)`. To see screens, set `STANDIN_SNAP` to a folder before running it, then run `node tools/standin/render.js <folder>`: it draws each screen as a 1280x720 PNG to compare with docs/ui/mockups/.
- `docs/backlog.md` is the work list for the improvement loop. Its "How the loop works" section has the loop's rules.
- Change as little of Simply Love's existing code as possible, so upstream updates merge cleanly. Prefer new files over edits to existing ones, and keep any needed edits small and commented with `-- Roguelike:`.
- Follow Simply Love's existing code style and file layout.

## Testing in the game

- You can't run ITGmania. When something needs in-game testing, tell me exactly what to do and what to look for, and ask me for the log from `C:\Games\ITGmania-Dev\Logs` if something breaks.
- Some engine behavior is unconfirmed (for example, setting battery lives or the gauge's starting level before a song). Build a small test for these first and let me confirm before building on top of them.

## Key rules to keep in mind

- Way Offs are off in every run. Decents stay.
- Pausing or quitting mid-song saves and exits; the song restarts on continue and costs 1 heart.
- One of each power-up; 5 slots (Standard, Long and Endless open one more per mini boss beaten, up to 7); selling returns half the price, rounded up.
- Payout order: base from score, times plate, times percentage bonuses added together, times power-up multipliers (capped at x2 combined), capped at 4x base, rounded down.
- Seeds must be deterministic: separate random streams for map, shop, rewards and events.

## UI

Roguelike screens use the retro pixel style in docs/ui/ui-spec.md. For each screen, look at its PNG in docs/ui/mockups/ first, then read its .dc.html source for exact sizes, colors and text. Rebuild screens as StepMania actors scaled to _screen.w and _screen.h; don't ship the HTML. Normal Simply Love screens keep their own look.
