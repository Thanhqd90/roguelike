-- Tests for Scripts/Roguelike/Folders.lua and FoldersView.lua

local T, sandbox = ...
local R = sandbox()
local eq, ok, test = T.eq, T.ok, T.test
local Folders, FoldersView = R.Folders, R.FoldersView

local CF1, CF2, ITL, OTHER = "Club Fantastic Season 1", "Club Fantastic Season 2", "ITL Online 2026", "Zed Pack"
local INSTALLED = { CF1, CF2, ITL, OTHER }

local packs = function(choice) return table.concat(Folders.Packs(choice, INSTALLED), ",") end

test("the default is the starter list at 2:20, and names its version", function()
	local c = Folders.Default()
	eq(c.mode, "starter")
	eq(c.maxLength, 140)
	local spec = Folders.Spec(c, INSTALLED)
	eq(spec.version, R.SongPool.CurrentList)
	eq(table.concat(spec.packs, ","), CF1 .. "," .. CF2)
	eq(spec.maxLength, 140)
	eq(Folders.Summary(c, INSTALLED), "Starter list")
end)

test("the starter list at another length is the player's own (version 0)", function()
	local c = Folders.Default()
	c.maxLength = 180
	local spec = Folders.Spec(c, INSTALLED)
	eq(spec.version, 0)
	eq(table.concat(spec.packs, ","), CF1 .. "," .. CF2)
	eq(spec.maxLength, 180)
	c.maxLength = false
	eq(Folders.Spec(c, INSTALLED).maxLength, nil)
end)

test("all folders, with some left out", function()
	local c = Folders.Default()
	Folders.SetMode(c, "all")
	eq(packs(c), table.concat(INSTALLED, ","))
	eq(Folders.Summary(c, INSTALLED), "All folders")
	Folders.Toggle(c, ITL, INSTALLED)
	eq(packs(c), CF1 .. "," .. CF2 .. "," .. OTHER)
	eq(Folders.Summary(c, INSTALLED), "All but 1 folder")
	-- a folder installed later joins
	local more = { CF1, CF2, ITL, "New Pack", OTHER }
	eq(table.concat(Folders.Packs(c, more), ","), CF1 .. "," .. CF2 .. ",New Pack," .. OTHER)
	-- All again turns everything back on
	Folders.SetMode(c, "all")
	eq(Folders.Summary(c, INSTALLED), "All folders")
	eq(Folders.Spec(c, INSTALLED).version, 0)
end)

test("checking a folder from the starter list keeps the starter folders on", function()
	local c = Folders.Default()
	Folders.Toggle(c, ITL, INSTALLED)
	eq(c.mode, "pick")
	eq(packs(c), CF1 .. "," .. CF2 .. "," .. ITL)
	Folders.Toggle(c, CF1, INSTALLED)
	Folders.Toggle(c, CF2, INSTALLED)
	eq(packs(c), ITL)
	eq(Folders.Summary(c, INSTALLED), ITL)
	Folders.Toggle(c, OTHER, INSTALLED)
	eq(Folders.Summary(c, INSTALLED), "2 folders")
	-- a picked folder that's no longer installed is left out
	eq(table.concat(Folders.Packs(c, { CF1, ITL }), ","), ITL)
end)

test("a saved choice is checked before use", function()
	local c = Folders.Normalize({ mode = "weird", include = { [ITL] = true, bad = 3 }, maxLength = 999 })
	eq(c.mode, "starter")
	eq(c.include[ITL], true)
	eq(c.include.bad, nil)
	eq(c.maxLength, 140)
	eq(Folders.Normalize(nil).mode, "starter")
	eq(Folders.Normalize({ mode = "all", maxLength = false }).maxLength, false)
end)

test("length labels and cycling", function()
	eq(Folders.LengthLabel(140), "2:20")
	eq(Folders.LengthLabel(180), "3:00")
	eq(Folders.LengthLabel(false), "Any")
	local c = Folders.Default()
	Folders.CycleLength(c, 1)
	eq(c.maxLength, 180)
	Folders.CycleLength(c, 1)
	eq(c.maxLength, false)
	Folders.CycleLength(c, 1)
	eq(c.maxLength, 140)
	Folders.CycleLength(c, -1)
	eq(c.maxLength, false)
	eq(Folders.CountWithin({ 100, 140, 141, 200 }, 140), 2)
	eq(Folders.CountWithin({ 100, 140, 141, 200 }, nil), 4)
end)

test("a run keeps its folders, and its spec comes back from it", function()
	local spec = { version = 0, packs = { ITL }, maxLength = 180, scales = {} }
	local run = R.RunState.New({ seed = 1, mode = "quick", lifebar = "battery", songListVersion = 0,
		folders = spec.packs, maxLength = spec.maxLength })
	T.same(Folders.RunSpec(run), spec)
	eq(Folders.RunLabel(run), ITL .. " \194\183 up to 3:00")
	local starter = R.RunState.New({ seed = 1, mode = "quick", lifebar = "battery", songListVersion = 2 })
	T.same(Folders.RunSpec(starter), { version = 2, packs = { CF1, CF2 }, maxLength = 140, scales = {} })
	eq(Folders.RunLabel(starter), "Starter list \194\183 up to 2:20")
	ok(Folders.Key(Folders.RunSpec(run)) ~= Folders.Key(Folders.RunSpec(starter)))
end)

-- -----------------------------------------------------------------------
-- the screen

local LENGTHS = {
	[CF1] = { 100, 130, 150 },
	[CF2] = { 120 },
	[ITL] = { 125, 170, 200, 260 },
	[OTHER] = {},
}

local press = function(view, ...)
	local out
	for _, b in ipairs({ ... }) do out = FoldersView.Input(view, b) end
	return out
end

test("the screen lists length, charts, starter, all, then every folder", function()
	local v = FoldersView.New(Folders.Default(), INSTALLED, LENGTHS)
	T.same(FoldersView.Rows(v), { "length", "charts", "starter", "all",
		"folder:" .. CF1, "folder:" .. CF2, "folder:" .. ITL, "folder:" .. OTHER })
	local r = FoldersView.Row(v, 1)
	eq(r.value, "2:20")
	eq(FoldersView.Row(v, 2).value, "All charts")
	eq(FoldersView.Row(v, 3).on, true)
	eq(FoldersView.Row(v, 5).on, true)
	eq(FoldersView.Row(v, 5).desc, "2 songs")
	eq(FoldersView.Row(v, 7).on, false)
	eq(FoldersView.Row(v, 7).desc, "1 song")
	eq(FoldersView.Row(v, 8).desc, "No songs up to 2:20")
	eq(FoldersView.Total(v), 3)
	local text, warn = FoldersView.Status(v)
	eq(text, "Starter list: 3 songs up to 2:20.")
	eq(warn, false)
end)

test("length changes the counts; Start and Left/Right change it", function()
	local v = FoldersView.New(Folders.Default(), INSTALLED, LENGTHS)
	press(v, "Right")
	eq(v.choice.maxLength, 180)
	eq(FoldersView.Total(v), 4)
	press(v, "Start")
	eq(v.choice.maxLength, false)
	eq(FoldersView.Total(v), 4)
	press(v, "Left", "Left")
	eq(v.choice.maxLength, 140)
end)

test("picking one folder, then all but one, then back to the starter list", function()
	local v = FoldersView.New(Folders.Default(), INSTALLED, LENGTHS)
	-- check ITL: a pick of the starter folders and ITL
	press(v, "Down", "Down", "Down", "Down", "Down", "Down", "Start")
	eq(v.choice.mode, "pick")
	eq(FoldersView.Total(v), 4)
	-- uncheck both Club Fantastic packs: ITL only
	press(v, "Up", "Start", "Up", "Start")
	eq(Folders.Summary(v.choice, INSTALLED), ITL)
	-- All folders, then leave out Zed Pack
	press(v, "Up", "Start")
	eq(v.choice.mode, "all")
	press(v, "Down", "Down", "Down", "Down", "Start")  -- Zed Pack, the last row
	eq(Folders.Summary(v.choice, INSTALLED), "All but 1 folder")
	-- starter list again: Down wraps to the length row, then charts, then starter
	press(v, "Down", "Down", "Down", "Start")
	eq(v.choice.mode, "starter")
	-- Back leaves with the choice
	local a = press(v, "Back")
	eq(a.go, "back")
	eq(a.choice.mode, "starter")
end)

test("no songs picked says so", function()
	local v = FoldersView.New(Folders.Default(), INSTALLED, LENGTHS)
	press(v, "Up", "Start")  -- Zed Pack, from the starter list
	press(v, "Up", "Up", "Up", "Start", "Down", "Start")  -- Club Fantastic 1 and 2 off
	-- now only Zed Pack, which has no songs
	eq(Folders.Summary(v.choice, INSTALLED), OTHER)
	local text, warn = FoldersView.Status(v)
	eq(warn, true)
	ok(text:find("Pick folders with songs"), text)
end)

test("the list scrolls to keep the highlight in view", function()
	local many = {}
	for i = 1, 30 do many[i] = ("Pack %02d"):format(i) end
	local v = FoldersView.New(Folders.Default(), many, {})
	for _ = 1, 15 do press(v, "Down") end
	eq(v.index, 16)
	eq(v.top, 16 - FoldersView.Visible + 1)
	press(v, "Up", "Up", "Up", "Up", "Up", "Up", "Up", "Up", "Up", "Up", "Up", "Up")
	eq(v.index, 4)
	eq(v.top, 4)
	press(v, "Up", "Up", "Up", "Up")  -- wraps to the bottom
	eq(v.index, 34)
	eq(v.top, 34 - FoldersView.Visible + 1)
end)

test("rating scales convert to ITG numbers", function()
	local SP = R.SongPool
	eq(SP.ToITG("itg", 15), 15)
	eq(SP.ToITG("ddr10", 6), 6)
	eq(SP.ToITG("ddr10", 9), 10)
	eq(SP.ToITG("ddr10", 10), 12)
	eq(SP.ToITG("ddr10", 11), 13)
	eq(SP.ToITG("ddr19", 10), 6)
	eq(SP.ToITG("ddr19", 15), 10)
	eq(SP.ToITG("ddr19", 19), 14)
	-- never decreasing
	for _, scale in ipairs({ "ddr10", "ddr19" }) do
		for m = 2, 22 do assert(SP.ToITG(scale, m) >= SP.ToITG(scale, m - 1), scale .. " " .. m) end
	end
end)

test("a folder's scale is kept, cycled, and used by the pool", function()
	local installed = { CF1, CF2, "Old DDR", ITL }
	local c = Folders.Default()
	eq(Folders.Scale(c, "Old DDR"), "itg")
	Folders.CycleScale(c, "Old DDR", 1)
	eq(Folders.Scale(c, "Old DDR"), "ddr10")
	Folders.CycleScale(c, "Old DDR", 1)
	eq(Folders.Scale(c, "Old DDR"), "ddr19")
	Folders.CycleScale(c, "Old DDR", 1)
	eq(Folders.Scale(c, "Old DDR"), "itg")
	eq(c.scales["Old DDR"], nil)
	Folders.CycleScale(c, "Old DDR", -1)
	eq(Folders.Scale(c, "Old DDR"), "ddr19")

	-- saved and loaded
	local n = Folders.Normalize({ mode = "pick", include = { ["Old DDR"] = true }, scales = { ["Old DDR"] = "ddr10", [ITL] = "nope" } })
	eq(n.scales["Old DDR"], "ddr10")
	eq(n.scales[ITL], nil)

	-- the spec only names scales of the packs it uses
	local spec = Folders.Spec(n, installed)
	T.same(spec.packs, { "Old DDR" })
	T.same(spec.scales, { ["Old DDR"] = "ddr10" })
	assert(Folders.Key(spec) ~= Folders.Key({ version = 0, packs = { "Old DDR" }, maxLength = 140, scales = {} }))

	-- a starter pack on a DDR scale makes the starter list version 0
	local st = Folders.Default()
	eq(Folders.Spec(st, installed).version, 2)
	Folders.CycleScale(st, CF1, 1)
	eq(Folders.Spec(st, installed).version, 0)

	-- the run keeps them
	local run = R.RunState.New({ seed = 1, mode = "quick", lifebar = "battery", songListVersion = 0,
		folders = spec.packs, maxLength = spec.maxLength, scales = spec.scales })
	T.same(Folders.RunSpec(run).scales, { ["Old DDR"] = "ddr10" })
	eq(Folders.RunLabel(run), "Old DDR (DDR 1-10) \194\183 up to 2:20")

	-- the pool converts meters and keeps the folder's own number
	local pool = R.SongPool.FromCharts({
		{ pack = "Old DDR", folder = "A", difficulty = "Hard", meter = 9, length = 100 },
		{ pack = ITL, folder = "B", difficulty = "Hard", meter = 9, length = 100 },
	}, 140, spec.scales)
	local by = {}
	for _, s in ipairs(pool) do by[s.pack] = s end
	eq(by["Old DDR"].meter, 10)
	eq(by["Old DDR"].rawMeter, 9)
	eq(by["Old DDR"].scale, "ddr10")
	eq(by[ITL].meter, 9)
	eq(by[ITL].rawMeter, nil)
end)

test("Left and Right on a folder row change its scale", function()
	local installed = { CF1, CF2, ITL }
	local view = R.FoldersView.New(Folders.Default(), installed, {})
	-- rows: length, charts, starter, all, CF1, CF2, ITL
	for _ = 1, 6 do R.FoldersView.Input(view, "Down") end
	eq(R.FoldersView.Row(view, 7).label, ITL)
	eq(R.FoldersView.Row(view, 7).scale, "ITG")
	R.FoldersView.Input(view, "Right")
	eq(R.FoldersView.Row(view, 7).scale, "DDR 1-10")
	R.FoldersView.Input(view, "Left")
	R.FoldersView.Input(view, "Left")
	eq(R.FoldersView.Row(view, 7).scale, "DDR 1-19")
	-- the choice it leaves with carries the scale; checking is unchanged
	eq(view.choice.mode, "starter")
	local out = R.FoldersView.Input(view, "Back")
	eq(out.choice.scales[ITL], "ddr19")
	-- the mode rows have no scale
	eq(R.FoldersView.Row(view, 3).scale, nil)
end)

-- -----------------------------------------------------------------------
-- chart sets

local chart = function(folder, difficulty, meter)
	return { pack = ITL, folder = folder, difficulty = difficulty, meter = meter, length = 120 }
end

test("a chart set keeps only its slots in the pool", function()
	local charts = {
		chart("Song A", "Hard", 10), chart("Song A", "Challenge", 11),
		chart("Song B", "Medium", 8), chart("Song B", "Hard", 10),
		chart("Song C", "Challenge", 12), chart("Song C", "Edit", 11),
	}
	local diffs = function(pool)
		local out = {}
		for i, s in ipairs(pool) do out[i] = s.folder .. " " .. s.difficulty end
		return out
	end
	T.same(diffs(R.SongPool.FromCharts(charts)),
		{ "Song A Challenge", "Song A Hard", "Song B Hard", "Song B Medium", "Song C Challenge" })
	T.same(diffs(R.SongPool.FromCharts(charts, nil, nil, "expert")), { "Song A Challenge", "Song C Challenge" })
	T.same(diffs(R.SongPool.FromCharts(charts, nil, nil, "hardexpert")),
		{ "Song A Challenge", "Song A Hard", "Song B Hard", "Song C Challenge" })
	T.same(diffs(R.SongPool.FromCharts(charts, nil, nil, "hard")), { "Song A Hard", "Song B Hard" })
	T.same(diffs(R.SongPool.FromCharts(charts, nil, nil, "medium")),
		{ "Song A Challenge", "Song A Hard", "Song B Hard", "Song B Medium", "Song C Challenge" })
	-- Edit stays out whatever the set
	eq(R.SongPool.ChartAllowed("all", "Edit"), false)
end)

test("hardest per song keeps each song's top chart", function()
	local charts = {
		chart("Song A", "Hard", 10), chart("Song A", "Challenge", 11),
		chart("Song B", "Medium", 8), chart("Song B", "Hard", 10),
		chart("Song C", "Challenge", 12), chart("Song C", "Edit", 13),
		chart("Song D", "Easy", 4),
	}
	local out = {}
	for i, song in ipairs(R.SongPool.FromCharts(charts, nil, nil, "hardest")) do
		out[i] = song.folder .. " " .. song.difficulty
	end
	-- Edit never counts as the top slot
	T.same(out, { "Song A Challenge", "Song B Hard", "Song C Challenge", "Song D Easy" })
end)

test("chart set names follow the folders' rating scales", function()
	eq(Folders.Naming({ "A", "B" }, {}), "itg")
	eq(Folders.Naming({ "A", "B" }, { A = "ddr10", B = "ddr19" }), "ddr")
	eq(Folders.Naming({ "A", "B" }, { A = "ddr10" }), "both")
	eq(Folders.ChartsLabel("expert"), "Expert only")
	eq(Folders.ChartsLabel("expert", "ddr"), "Challenge only")
	eq(Folders.ChartsLabel("hard", "ddr"), "Expert only")
	eq(Folders.ChartsLabel("hardexpert", "ddr"), "Expert+ (Expert, Challenge)")
	eq(Folders.ChartsLabel("expert", "both"), "Expert / DDR Challenge")
	eq(Folders.ChartsLabel("hardest", "ddr"), "Hardest per song")
	eq(Folders.ChartsLabel(nil, "ddr"), "All charts")
	-- a choice of DDR folders only uses DDR names; the starter list is ITG
	local c = Folders.Default()
	eq(Folders.ChoiceNaming(c, INSTALLED), "itg")
	c.mode, c.include = "pick", { [ITL] = true }
	c.scales = { [ITL] = "ddr10" }
	eq(Folders.ChoiceNaming(c, INSTALLED), "ddr")
	local run = R.RunState.New({ seed = 1, mode = "quick", lifebar = "battery", songListVersion = 0,
		folders = { ITL }, scales = { [ITL] = "ddr10" }, maxLength = 180, charts = "expert" })
	ok(Folders.RunLabel(run):find("Challenge only", 1, true) ~= nil, Folders.RunLabel(run))
end)

test("the chart set is kept, cycled, and goes into the spec and the run", function()
	local c = Folders.Default()
	eq(c.charts, "all")
	eq(Folders.Spec(c, INSTALLED).version, 2)
	eq(Folders.Spec(c, INSTALLED).charts, nil)
	Folders.CycleCharts(c, 1)
	eq(c.charts, "expert")
	-- the starter list with fewer charts is the player's own (version 0)
	local spec = Folders.Spec(c, INSTALLED)
	eq(spec.version, 0)
	eq(spec.charts, "expert")
	ok(Folders.Key(spec) ~= Folders.Key(Folders.Spec(Folders.Default(), INSTALLED)))
	Folders.CycleCharts(c, -2)
	eq(c.charts, "hardest")
	-- a saved choice with an unknown set falls back to all
	eq(Folders.Normalize({ charts = "nonsense" }).charts, "all")
	eq(Folders.Normalize({ charts = "hard" }).charts, "hard")
	-- the run keeps it, and its spec and label come back with it
	local run = R.RunState.New({ seed = 1, mode = "quick", lifebar = "battery", songListVersion = 0,
		folders = { ITL }, maxLength = 180, charts = "expert" })
	eq(run.charts, "expert")
	eq(Folders.RunSpec(run).charts, "expert")
	eq(Folders.RunLabel(run), ITL .. " \194\183 up to 3:00 \194\183 Expert only")
	local plain = R.RunState.New({ seed = 1, mode = "quick", lifebar = "battery", songListVersion = 0,
		folders = { ITL }, maxLength = 180, charts = "all" })
	eq(plain.charts, nil)
end)

test("the Charts row cycles and counts songs with an allowed chart", function()
	local lengths = {
		[CF1] = { { length = 100, slots = { Hard = true, Challenge = true } }, { length = 110, slots = { Hard = true } } },
		[CF2] = { { length = 120, slots = { Medium = true } } },
	}
	local v = FoldersView.New(Folders.Default(), INSTALLED, lengths)
	eq(FoldersView.Total(v), 3)
	press(v, "Down", "Right")
	eq(FoldersView.Row(v, 2).value, "Expert only")
	eq(FoldersView.Total(v), 1)
	eq(FoldersView.Row(v, 6).desc, "No Expert only songs")
	local text = FoldersView.Status(v)
	ok(text:find("Expert only"), text)
	press(v, "Start")
	eq(v.choice.charts, "hardexpert")
	eq(FoldersView.Total(v), 2)
	eq(press(v, "Back").choice.charts, "hardexpert")
end)
