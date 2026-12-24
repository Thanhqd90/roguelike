# Roguelike backlog

The work list for the improvement loop. **You** decide what goes in **Ready** and in what order; the loop only builds what's there. Everything else in this file is for the loop to report back to you.

To start the loop in a Claude Code session, type:

```
/loop Work through docs/backlog.md, following its "How the loop works" section.
```

To stop it, press Esc, or empty **Ready**: the loop ends itself when there's nothing left.

## How the loop works

Rules for Claude, each round:

1. Read this file, CLAUDE.md and the parts of docs/concept.md the item touches.
2. Take the **first** item in **Ready**. Never start an item that isn't in Ready, and never reorder Ready.
3. If the item needs a design decision CLAUDE.md, concept.md or the item itself doesn't settle (a new rule, a number to pick, which of two behaviors), don't guess: move it to **Waiting on you** with the question and a recommended answer, then go to the next Ready item.
4. Build it the CLAUDE.md way: plain-Lua logic in `Scripts/Roguelike/` with tests, a thin engine layer, small `-- Roguelike:` edits to Simply Love's own files, and pixel-style screens.
5. Check it:
   - `lua5.1 tests/run.lua`: every test passes.
   - `luac5.1 -p` on every changed Lua file.
   - `lua5.1 tools/standin/standin.lua` and `lua5.1 tools/standin/standin.lua 4:3`: both end in `SMOKE OK` and report `LAYOUT AUDIT: 0 issue(s)`.
   - If a check fails and the fix isn't clear in two tries, revert the item's changes, move it to **Waiting on you** with what went wrong, and go on.
6. Update docs/concept.md, tools/release/README-BETA.md and docs/playtest-mvp.md when the item changes what players see or the rules.
7. Commit on the `roguelike` branch, one commit per item, message ending with the Co-Authored-By line. Never push, never touch `itgmania-release`, and never touch the normal ITGmania install.
8. Move the item to **Done** with the commit id and one line on what changed. If it needs a look in the game, also add it to **Check in the game** with exact steps and what to look for.
9. When **Ready** is empty, stop the loop.

Things the loop never does on its own:
- Retune numbers you already settled (prices, hearts, payouts, attack lengths, timers) unless the item says to.
- Add features, modes or content that aren't in Ready. It may add a line under **Ideas** instead.
- Change anything under "Later" in docs/concept.md.
- Install anything, or send anything outside this computer.

## Ready


## Waiting on you

Questions the loop couldn't settle. Answer under the item (or move it back to Ready with the answer), and the loop picks it up.


## Check in the game

Things built but only checkable in ITGmania. Tick them during a playtest; anything that's wrong, tell Claude.

- [ ] Sound effects (commit 9592ed29): see the Sounds section of docs/playtest-mvp.md.

## Done

| Commit | Item |
|---|---|
| 5cb16752 | Quieter stand-in: the layout audit skips drop shadows and text under dimming overlays; both screen shapes report 0 issues. |
| 770ee047 | Map stats squeeze: long stat values like "10 (DDR 9)" step down a size to fit instead of squeezing. |
| 8e2bebd3 | Map: top-bar hearts at the mock-up's size; dashed links pass under node labels instead of through them. |
| 7fa59d05 | Shop: top-bar hearts at the mock-up's size; the line after the coins fits before "Shop closes". |

## Ideas

Suggestions from the loop. Not built: move one to Ready to approve it.

- **Gauge wording:** level-up rewards already say "Heal 15%" on Gauge, but the shop's "Heal 1 heart", power-up text (Mender, Vampire...) and Brittle's "Greats cost a heart" don't. Brittle is wrong on Gauge as well: there a Great costs 2%, not a heart's 5%. Showing percentages on Gauge runs would match the level-ups. Now that Gauge is the default, most players see this text.
- **Gauge in songs:** the in-song look for Gauge runs is Simply Love's own lifebar, so nothing in a song shows the run's pressure level. A small "Pressure II" tag by the lifebar could help; needs a mock-up.

## Later

Agreed for later; not for the loop until you move one to Ready.

- Background music for the map and shop (after hearing the sound effects).
- Screenshots in the README (after the MVP playtest).
- "New personal best" on the results screen (needs an engine check first).
- Long mode and Endless.
- Random encounters on Standard.
- Song sections from the density graph.
- Precision Lens power-up.
