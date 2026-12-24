local T, sandbox = ...
local R = sandbox()
local Setup, Run, Seed = R.Setup, R.Run, R.Seed
local test, eq, ok = T.test, T.eq, T.ok

-- charts per meter like the Club Fantastic packs
local COUNTS = { [1] = 13, [2] = 7, [3] = 13, [4] = 13, [5] = 11, [6] = 11, [7] = 11,
	[8] = 12, [9] = 18, [10] = 14, [11] = 17, [12] = 11, [13] = 8, [14] = 1 }

local new = function(extra)
	local o = { pn = "P1", counts = COUNTS }
	for k, v in pairs(extra or {}) do o[k] = v end
	return Setup.New(o)
end

local saved_run = function()
	return Run.New({ seed = 12345, mode = "quick", lifebar = "battery",
		songListVersion = 1, songs = T.songPool() })
end

local press = function(state, ...)
	local action
	for i = 1, select("#", ...) do action = Setup.Input(state, (select(i, ...))) end
	return action
end

test("without a saved run the rows are the modes, band, songs, loadout, heat and seed", function()
	local s = new()
	T.same(Setup.Rows(s), { "quick", "standard", "lifebar", "band", "songs", "loadout", "heat", "seed", "options", "achievements", "collection" })
	eq(Setup.Row(s), "quick")
end)

test("a saved run adds no row (Continue is on the style screen), but a new run asks first", function()
	local s = new({ saved = saved_run() })
	T.same(Setup.Rows(s), { "quick", "standard", "lifebar", "band", "songs", "loadout", "heat", "seed", "options", "achievements", "collection" })
	eq(press(s, "Start"), nil)
	ok(s.message:find("ends your saved run"), s.message)
	eq(press(s, "Start").go, "new")
end)

test("a finished run, or another player's, isn't offered", function()
	local run = saved_run()
	run.players.P1.outcome = "lost"
	eq(Setup.Rows(new({ saved = run }))[1], "quick")
	eq(Setup.Rows(new({ saved = saved_run(), pn = "P2" }))[1], "quick")
end)

test("the Continue row shows the saved run's mode, stage, hearts and coins", function()
	local run = saved_run()
	run.players.P1.stage = 2
	local sum = Setup.SavedSummary(new({ saved = run }))
	eq(sum.mode, "Quick")
	eq(sum.stage, 2)
	eq(sum.stages, 5)
	eq(sum.hearts, R.RunState.Hearts(run.players.P1))
	eq(sum.maxHearts, R.RunState.MaxHearts(run.players.P1))
	eq(sum.coins, run.players.P1.coins)
	eq(sum.runCode, R.RunState.RunCode(run))
	eq(Setup.SavedSummary(new()), nil)
end)

test("Up and Down move through the rows and wrap", function()
	local s = new()
	press(s, "Down", "Down")
	eq(Setup.Row(s), "lifebar")
	press(s, "Down")
	eq(Setup.Row(s), "band")
	press(s, "Down")
	eq(Setup.Row(s), "songs")
	-- Start on Songs opens the folder screen
	T.same(press(s, "Start"), { go = "folders" })
	press(s, "Down")
	eq(Setup.Row(s), "loadout")
	press(s, "Down")
	eq(Setup.Row(s), "heat")
	press(s, "Down", "Down")
	eq(Setup.Row(s), "options")
	press(s, "Down")
	eq(Setup.Row(s), "achievements")
	press(s, "Down")
	eq(Setup.Row(s), "collection")
	press(s, "Down")
	eq(Setup.Row(s), "quick")
	press(s, "Up")
	eq(Setup.Row(s), "collection")
end)

test("Start on Options opens the options screen, which comes back to setup", function()
	local s = new()
	press(s, "Up", "Up", "Up")
	eq(Setup.Row(s), "options")
	T.same(press(s, "Start"), { go = "options" })
	-- Left and Right do nothing there
	local before = s.floor
	press(s, "Left", "Right")
	eq(s.floor, before)
	eq(s.seed, nil)
end)

test("Start on a mode starts a Gauge run in the band, with a random seed", function()
	local s = new()
	T.same(press(s, "Start"), { go = "new", mode = "quick", lifebar = "gauge",
		bandFloor = 9, bandCeiling = 11, loadout = "Standard", heat = 0 })
	local a = press(s, "Down", "Start")
	eq(a.mode, "standard")
end)

test("Left and Right move the band's low end; Start switches to the high end", function()
	local s = new()
	press(s, "Down", "Down", "Down")
	eq(Setup.BandLabel(s), "9\226\128\14711")
	eq(Setup.BandCount(s), 18 + 14 + 17)
	eq(s.bandEnd, "low")
	press(s, "Right")
	T.same({ Setup.Band(s) }, { 10, 11 })
	-- the low end pushes the high end to keep 2 meters
	press(s, "Right")
	T.same({ Setup.Band(s) }, { 11, 12 })
	-- Start switches ends, and starts nothing
	eq(press(s, "Start"), nil)
	eq(s.bandEnd, "high")
	press(s, "Right", "Right")
	T.same({ Setup.Band(s) }, { 11, 14 })
	-- the top meter is 14
	press(s, "Right")
	T.same({ Setup.Band(s) }, { 11, 14 })
	press(s, "Start")
	eq(s.bandEnd, "low")
	press(s, "Left")
	T.same({ Setup.Band(s) }, { 10, 14 })
	-- 5 meters at most: the high end follows down
	press(s, "Left")
	T.same({ Setup.Band(s) }, { 9, 13 })
	for _ = 1, 20 do press(s, "Left") end
	T.same({ Setup.Band(s) }, { 1, 5 })
	-- Left and Right do nothing on other rows
	press(s, "Up", "Right")
	T.same({ Setup.Band(s) }, { 1, 5 })
end)

test("the high end can't pass below the low end, and the band stays inside the meters", function()
	local s = new({ floor = 1, ceiling = 2 })
	press(s, "Down", "Down", "Down", "Start")
	eq(s.bandEnd, "high")
	press(s, "Left")
	T.same({ Setup.Band(s) }, { 1, 2 })
	-- high end up to 6 drags the low end to keep at most 5 meters
	press(s, "Right", "Right", "Right", "Right")
	T.same({ Setup.Band(s) }, { 2, 6 })
	local t = new({ floor = 13, ceiling = 14 })
	press(t, "Down", "Down", "Down", "Right")
	T.same({ Setup.Band(t) }, { 13, 14 })
end)

test("a new run gets the band's low and high ends", function()
	local s = new()
	press(s, "Down", "Down", "Down", "Start", "Right", "Up", "Up", "Up")
	local a = press(s, "Start")
	eq(a.bandFloor, 9)
	eq(a.bandCeiling, 12)
end)

test("a band with too few charts can't start, and says why", function()
	local s = new({ floor = 12 })
	eq(Setup.BandCount(s), 11 + 8 + 1)
	eq(press(s, "Start"), nil)
	ok(s.message:find("Only 20 charts"), s.message)
	-- moving clears the message
	press(s, "Down")
	eq(s.message, nil)
end)

test("the starting band is kept inside the meters there are, at its width", function()
	T.same({ Setup.Band(new({ floor = 40 })) }, { 12, 14 })
	T.same({ Setup.Band(new({ floor = 0 })) }, { 1, 3 })
	T.same({ Setup.Band(new({ counts = {} })) }, { 1, 3 })
	T.same({ Setup.Band(new({ floor = 8, ceiling = 12 })) }, { 8, 12 })
	T.same({ Setup.Band(new({ floor = 12, ceiling = 13 })) }, { 12, 13 })
	-- too wide or too narrow becomes 5 or 2
	T.same({ Setup.Band(new({ floor = 2, ceiling = 12 })) }, { 2, 6 })
	T.same({ Setup.Band(new({ floor = 7, ceiling = 7 })) }, { 7, 8 })
end)

test("starting a new run over a saved one needs a second Start", function()
	local s = new({ saved = saved_run() })
	press(s, "Down")
	eq(press(s, "Start"), nil)
	ok(s.message:find("ends your saved run"))
	eq(press(s, "Start").go, "new")
end)

test("Back or moving away cancels the second Start", function()
	local s = new({ saved = saved_run() })
	press(s, "Down", "Start", "Back")
	eq(s.confirm, nil)
	eq(press(s, "Start"), nil)
	press(s, "Down", "Up")
	eq(press(s, "Start"), nil)
end)

test("a blocked setup refuses to start and says why", function()
	local s = new({ blocked = "Runs are for one player." })
	eq(press(s, "Start"), nil)
	eq(s.message, "Runs are for one player.")
end)

test("Back goes straight back to the style screen", function()
	local s = new()
	T.same(press(s, "Back"), { go = "back" })
end)

test("Back first cancels a new run waiting for its second Start", function()
	local s = new({ saved = saved_run() })
	press(s, "Start")
	eq(press(s, "Back"), nil)
	eq(s.confirm, nil)
	eq(s.message, nil)
	T.same(press(s, "Back"), { go = "back" })
end)

test("a seed is entered on a pad, slot by slot", function()
	local s = new()
	press(s, "Up", "Up", "Up", "Up")
	eq(Setup.Row(s), "seed")
	eq(Setup.SeedLabel(s), "Random")
	press(s, "Start")
	ok(s.editing)
	eq(Setup.SeedLabel(s), "2222-2222")
	-- Up goes to the next character, Down wraps back past the first
	press(s, "Up", "Up", "Right", "Down", "Right", "Right", "Right", "Right", "Right", "Right", "Right", "Up")
	eq(s.editing.slot, 8)
	eq(Setup.SeedLabel(s), "4Z22-2223")
	-- Left stops at the first slot
	for _ = 1, 10 do press(s, "Left") end
	eq(s.editing.slot, 1)
	press(s, "Start")
	eq(s.editing, nil)
	eq(s.seed, "4Z222223")
	eq(Setup.SeedLabel(s), "4Z22-2223")
	ok(Seed.Parse(s.seed))
end)

test("the entered seed goes with the new run", function()
	local s = new()
	press(s, "Up", "Up", "Up", "Up", "Start", "Up", "Start")
	eq(s.seed, "32222222")
	press(s, "Down", "Down", "Down", "Down")
	eq(Setup.Row(s), "quick")
	eq(press(s, "Start").seed, "32222222")
end)

test("editing starts from the current seed, and Back keeps the seed", function()
	local s = new()
	press(s, "Up", "Up", "Up", "Up", "Start", "Up", "Start", "Start")
	eq(Setup.SeedLabel(s), "3222-2222")
	-- change a character, then back out: the seed stays as it was
	press(s, "Up", "Up", "Up", "Back")
	eq(s.editing, nil)
	eq(s.seed, "32222222")
	ok(s.message:find("unchanged"))
	-- Back from entering a seed doesn't leave the screen
	eq(s.confirm, nil)
end)

test("Left or Right on the Seed row goes back to a random seed", function()
	local s = new()
	press(s, "Up", "Up", "Up", "Up", "Start", "Up", "Start")
	eq(s.seed, "32222222")
	press(s, "Right")
	eq(s.seed, nil)
	eq(Setup.SeedLabel(s), "Random")
	ok(s.message:find("random"))
end)

test("a keyboard can type the seed straight in", function()
	local s = new()
	eq(Setup.Type(s, "7"), false)  -- only while entering a seed
	press(s, "Up", "Up", "Up", "Up", "Start")
	for c in ("7f3k92qd"):gmatch(".") do ok(Setup.Type(s, c)) end
	eq(Setup.Type(s, "1"), false)  -- 1, 0, I and O aren't seed characters
	eq(Setup.Type(s, "ab"), false)
	press(s, "Start")
	eq(s.seed, "7F3K92QD")
end)

test("refusals are marked as warnings, seed changes aren't", function()
	local s = new({ floor = 12 })
	press(s, "Start")
	eq(s.warn, true)
	press(s, "Up", "Up", "Up", "Up", "Start", "Start")
	eq(s.warn, false)
end)

test("typing on the Seed row starts entering a seed", function()
	local s = new()
	eq(Setup.Type(s, "7"), false)  -- not on the Seed row
	press(s, "Up", "Up", "Up", "Up")
	ok(Setup.Type(s, "k"))
	ok(s.editing)
	eq(s.editing.slot, 2)
	eq(Setup.SeedLabel(s), "K222-2222")
end)

test("Backspace steps back a slot while entering a seed", function()
	local s = new()
	eq(Setup.Backspace(s), false)
	press(s, "Up", "Up", "Up", "Up", "Start")
	eq(Setup.Backspace(s), false)  -- already on the first slot
	for c in ("ABC"):gmatch(".") do Setup.Type(s, c) end
	ok(Setup.Backspace(s))
	eq(s.editing.slot, 3)
	Setup.Type(s, "Z")
	press(s, "Start")
	eq(s.seed, "ABZ22222")
end)

test("the mods panel reads Simply Love's saved mods and the options string", function()
	local lines = Setup.ModLines({ SpeedModType = "M", SpeedMod = 650, Mini = "10%",
		JudgmentGraphic = "Love 2x6 (doubleres).png", BackgroundFilter = "Darker", VisualDelay = "-5ms" },
		"M650, 50% Reverse, Mirror, *2 Hidden, Hallway, NoMines, 10% Mini, Overhead", "cel")
	local got = {}
	for _, l in ipairs(lines) do got[l[1]] = l[2] end
	eq(got.Speed, "M650")
	eq(got.Mini, "10%")
	eq(got.Noteskin, "cel")
	eq(got.Judgment, "Love")
	eq(got.Scroll, "Reverse")
	eq(got.Perspective, "Hallway")
	eq(got.Filter, "Darker")
	eq(got["Visual delay"], "-5ms")
	eq(got.Other, "Mirror, Hidden")
	-- notes-removing mods get their own line: runs turn them off
	eq(got["Off in runs"], "NoMines")
	eq(#lines, 10)
	eq(lines[1][1], "Speed")
end)

test("runs turn off mods that take notes out, but not No Fakes", function()
	local off = {}
	for _, m in ipairs(Setup.RunOffMods) do off[m] = true end
	ok(off.NoMines and off.Little and off.NoHolds and off.NoRolls and off.NoJumps)
	ok(not off.NoFakes)
	local lines = Setup.ModLines({ SpeedModType = "M", SpeedMod = 600 }, "M600, NoFakes, Overhead", "cel")
	eq(#lines, 9)
	eq(lines[9][2], "NoFakes")
end)

test("the mods panel: X and C speeds, defaults and nothing extra", function()
	local get = function(active, s)
		local out = {}
		for _, l in ipairs(Setup.ModLines(active, s, "metal")) do out[l[1]] = l[2] end
		return out
	end
	eq(get({ SpeedModType = "X", SpeedMod = 1.5 }, "1.5x").Speed, "1.5x")
	eq(get({ SpeedModType = "C", SpeedMod = 600 }, "C600").Speed, "C600")
	local plain = get({ SpeedModType = "M", SpeedMod = 500, JudgmentGraphic = "None" }, "M500, Overhead")
	eq(plain.Scroll, "Standard")
	eq(plain.Perspective, "Overhead")
	eq(plain.Other, "None")
	eq(plain.Judgment, "None")
	eq(get({}, "").Speed, "?")
end)

test("Start on Collection opens the collection screen", function()
	local s = new()
	press(s, "Up")
	eq(Setup.Row(s), "collection")
	T.same(press(s, "Start"), { go = "collection" })
end)

test("Start on Achievements opens the achievements screen", function()
	local s = new()
	press(s, "Up", "Up")
	eq(Setup.Row(s), "achievements")
	T.same(press(s, "Start"), { go = "achievements" })
end)

test("Left and Right pick among the unlocked loadouts, and a new run takes it", function()
	local s = new({ loadouts = { "Standard", "Tank", "Precision" } })
	press(s, "Down", "Down", "Down", "Down", "Down")
	eq(Setup.Row(s), "loadout")
	eq(Setup.Loadout(s), "Standard")
	press(s, "Right")
	eq(Setup.Loadout(s), "Tank")
	press(s, "Left", "Left")
	eq(Setup.Loadout(s), "Precision")
	press(s, "Up", "Up", "Up", "Up")
	eq(press(s, "Start").loadout, "Precision")
end)

test("with only Standard, Left and Right do nothing; a kept loadout is picked again", function()
	local s = new()
	press(s, "Down", "Down", "Down", "Down", "Down", "Right")
	eq(Setup.Loadout(s), "Standard")
	local kept = new({ loadouts = { "Standard", "Tank" }, loadout = "Tank" })
	eq(Setup.Loadout(kept), "Tank")
	-- a loadout that's no longer unlocked falls back to Standard
	eq(Setup.Loadout(new({ loadout = "Tank" })), "Standard")
end)

test("the Lifebar row switches between Gauge and Battery, and a new run takes it", function()
	local s = new()
	eq(s.lifebar, "gauge")
	press(s, "Down", "Down")
	eq(Setup.Row(s), "lifebar")
	press(s, "Right")
	eq(s.lifebar, "battery")
	press(s, "Start")
	eq(s.lifebar, "gauge")
	press(s, "Left")
	eq(s.lifebar, "battery")
	press(s, "Up", "Up")
	eq(press(s, "Start").lifebar, "battery")
	-- a kept choice starts on Battery; anything unknown starts on Gauge
	eq(new({ lifebar = "battery" }).lifebar, "battery")
	eq(new({ lifebar = "nope" }).lifebar, "gauge")
end)

test("the Continue row says a Gauge run's life as a percentage", function()
	local run = R.RunState.New({ seed = 1, mode = "quick", lifebar = "gauge", songListVersion = 1 })
	run.players.P1.life = 730
	local sum = Setup.SavedSummary(new({ saved = run }))
	eq(sum.lifebar, "gauge")
	eq(sum.life, "73% gauge")
	local b = saved_run()
	eq(Setup.SavedSummary(new({ saved = b })).life, math.floor(R.RunState.Hearts(b.players.P1)) .. " hearts")
end)

test("Song Path setup hides the loadout and starts a Song Path run", function()
	local s = new({ rules = "songs", loadouts = { "Standard", "Tank" }, loadout = "Tank" })
	eq(s.rules, "songs")
	for _, row in ipairs(Setup.Rows(s)) do ok(row ~= "loadout" and row ~= "rules") end
	local a = press(s, "Start")
	eq(a.rules, "songs")
	eq(a.loadout, "Standard", "Song Path always uses the Standard loadout")
	-- Roguelike setup keeps the loadout row, and its runs have no rules field
	local t = new({ rules = "full", loadouts = { "Standard", "Tank" }, loadout = "Tank" })
	local has = false
	for _, row in ipairs(Setup.Rows(t)) do if row == "loadout" then has = true end end
	ok(has)
	local b = press(t, "Start")
	eq(b.rules, nil)
	eq(b.loadout, "Tank")
	eq(Setup.RulesNames.full, "Roguelike")
	eq(Setup.RulesNames.songs, "Song Path")
end)
