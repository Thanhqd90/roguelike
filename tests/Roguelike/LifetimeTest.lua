-- Lifetime ladders, titles, the Song Path goals and the achievements pages.
local T, sandbox = ...
local R = sandbox()
local Lifetime, Titles, Achievements, View, Run, RunState, Map =
	R.Lifetime, R.Titles, R.Achievements, R.AchievementsView, R.Run, R.RunState, R.Map
local test, eq, ok = T.test, T.eq, T.ok

local POOL = T.songPool(20)

local new_run = function(rules, extra)
	local o = { seed = 909, mode = "quick", lifebar = "battery", songListVersion = 1,
		bandFloor = 9, bandCeiling = 11, songs = POOL, rules = rules }
	for k, v in pairs(extra or {}) do o[k] = v end
	local run = Run.New(o)
	return run, RunState.GetPlayer(run, "P1")
end

local result = function(p, t)
	t = t or {}
	return { score = t.score or 0.97, counts = t.counts or { W1 = 400, W2 = 20 }, maxCombo = t.maxCombo or 420,
		endCombo = 420, life = p.life, failed = false }
end

-- Play the run to its end. pick(choices) chooses the node (default the
-- first song); make(p) gives the result.
local play = function(run, pick, make)
	local p = RunState.GetPlayer(run, "P1")
	local guard = 0
	while not p.outcome do
		guard = guard + 1
		assert(guard < 40, "the run never ends")
		T.passRewards(R, run, "P1")
		local songs, all = {}, Run.Choices(run, "P1")
		for _, id in ipairs(all) do
			if Map.IsSong(Map.Node(run.map, id)) then songs[#songs + 1] = id end
		end
		local id = #songs > 0 and (pick and pick(run, songs) or songs[1]) or all[1]
		local node = assert(Run.Go(run, "P1", id))
		if Map.IsSong(node) then
			RunState.StartSong(p)
			Run.SongFinished(run, "P1", make and make(p) or result(p))
		end
	end
	return p
end

local by_meter = function(highest)
	return function(run, songs)
		table.sort(songs, function(a, b)
			local ma, mb = Map.Node(run.map, a).meter, Map.Node(run.map, b).meter
			if highest then return ma > mb end
			return ma < mb
		end)
		return songs[1]
	end
end

local has = function(list, id)
	for _, v in ipairs(list) do if v == id then return true end end
	return false
end

-- -----------------------------------------------------------------------
-- ladders

test("a finished song adds its judgments; only cleared songs and bosses count as cleared", function()
	local p = {}
	Lifetime.AddSong(p, { counts = { W1 = 300, W2 = 50, W3 = 10, W4 = 2, Miss = 4 }, maxCombo = 120, cleared = true })
	Lifetime.AddSong(p, { counts = { W1 = 100, Miss = 30 }, maxCombo = 80, cleared = false, boss = true })
	Lifetime.AddSong(p, { counts = { W1 = 10 }, maxCombo = 10, cleared = true, boss = true })
	local n = p.lifetimeNew
	eq(n.fantastics, 410)
	eq(n.notes, 472)
	eq(n.misses, 34)
	eq(n.cleared, 2)
	eq(n.bosses, 1, "a failed boss isn't beaten")
	eq(n.bestCombo, 120)
end)

test("Merge adds the totals once, keeps the best combo, and clears the run's numbers", function()
	local run, p = new_run()
	local progress = Achievements.NewProgress()
	Lifetime.Of(progress).bestCombo = 500
	Lifetime.AddSong(p, { counts = { W1 = 1000 }, maxCombo = 300, cleared = true })
	ok(Lifetime.Pending(run))
	eq(Lifetime.Merge(progress, run), true)
	eq(Lifetime.Pending(run), false)
	eq(Lifetime.Merge(progress, run), false, "nothing twice")
	eq(progress.lifetime.fantastics, 1000)
	eq(progress.lifetime.bestCombo, 500, "the best, not a sum")
	eq(Lifetime.Tier(progress, "Fantastics"), 1)
end)

test("tiers: reached, the next goal, and each announced once", function()
	local progress = Achievements.NewProgress()
	local l = Lifetime.Of(progress)
	local tier, value, goal = Lifetime.Tier(progress, "Fantastics")
	eq(tier, 0) eq(value, 0) eq(goal, 1000)
	l.fantastics, l.cleared = 12000, 9
	tier, value, goal = Lifetime.Tier(progress, "Fantastics")
	eq(tier, 2) eq(goal, 50000)
	local shown = Lifetime.Announce(progress)
	eq(#shown, 2, "both Fantastics tiers at once")
	eq(shown[2].ladder, "Fantastics") eq(shown[2].tier, 2)
	eq(#Lifetime.Announce(progress), 0, "only once")
	l.cleared = 10
	shown = Lifetime.Announce(progress)
	eq(#shown, 1) eq(shown[1].ladder, "Cleared")
	l.fantastics = 100000
	eq(select(3, Lifetime.Tier(progress, "Fantastics")), nil, "no tier past the top")
	local got, total = Lifetime.Count(progress)
	eq(got, 5) eq(total, 22)
	eq(Lifetime.Number(1234567), "1,234,567") eq(Lifetime.Number(950), "950")
	eq(Lifetime.Roman(3), "III")
end)

test("every song of a full run or a Song Path run adds to the totals, seeded ones too", function()
	for _, rules in ipairs({ "full", "songs" }) do
		local run = new_run(rules, { seeded = true })
		local p = play(run)
		local progress = Achievements.NewProgress()
		Lifetime.Merge(progress, run)
		eq(progress.lifetime.cleared, #p.history, rules)
		eq(progress.lifetime.fantastics, 400 * #p.history, rules)
		eq(progress.lifetime.notes, 420 * #p.history, rules)
		eq(progress.lifetime.bosses, 2, rules .. ": Quick's two bosses")
		eq(progress.lifetime.bestCombo, 420)
	end
end)

-- -----------------------------------------------------------------------
-- titles

test("titles come from achievements and tiers, and one is worn at a time", function()
	local progress = Achievements.NewProgress()
	eq(Titles.Worn(progress), nil)
	eq(select(2, Titles.Toggle(progress, "Untouchable")), "not earned")
	progress.earned.Untouchable = "d"
	ok(Titles.Toggle(progress, "Untouchable"))
	eq(Titles.Worn(progress), "Untouchable")
	eq(Titles.Append("Player 1 \194\183 Tester", progress), "Player 1 \194\183 Tester \194\183 Untouchable")
	Lifetime.Of(progress).fantastics = 10000
	eq(Titles.ForTile(progress, "Fantastics"), "Fantastics:2", "the highest tier reached")
	ok(Titles.Toggle(progress, "Fantastics:2"))
	eq(Titles.Worn(progress), "Fantastic Feet")
	eq(select(2, Titles.Toggle(progress, "Fantastics:2")), "off")
	eq(Titles.Worn(progress), nil)
	-- a title no longer earned isn't shown
	progress.title = "Fantastics:4"
	eq(Titles.Worn(progress), nil)
	eq(Titles.ForTile(progress, "FirstSteps"), nil, "no title to give")
	eq(Titles.Append("x", nil), "x")
	-- every title has an id that finds it again
	for _, t in ipairs(Titles.All()) do eq(Titles.Get(t.id).text, t.text) end
end)

-- -----------------------------------------------------------------------
-- Song Path goals

test("a clean Song Path win earns Path Finder, Clean Path, Golden Path and No Second Guess", function()
	local run = new_run("songs")
	play(run)
	local got = Achievements.Record(Achievements.NewProgress(), run, "P1")
	for _, id in ipairs({ "PathFinder", "CleanPath", "GoldenPath", "NoSecondGuess" }) do ok(has(got, id), id) end
	ok(not has(got, "LongWayRound"), "Quick isn't Standard")
	ok(not has(got, "SteadyPace"), "97% is too high")
	ok(not has(got, "FirstSteps"), "no full-run goals")
end)

test("a miss, a lower plate or the free reroll each cost their goal", function()
	local run, p = new_run("songs")
	p.rerollsUsed = 1
	local n = 0
	play(run, nil, function(pl)
		n = n + 1
		if n == 2 then return result(pl, { counts = { W1 = 300, W3 = 30, Miss = 1 } }) end
		return result(pl)
	end)
	local got = Achievements.Record(Achievements.NewProgress(), run, "P1")
	ok(has(got, "PathFinder"))
	ok(not has(got, "CleanPath"), "a miss")
	ok(not has(got, "GoldenPath"), "a Great")
	ok(not has(got, "NoSecondGuess"), "rerolled")
end)

test("High Road: the hardest song at every stage, not an easier one", function()
	local run = new_run("songs", { seed = 31 })
	play(run, by_meter(true))
	ok(has(Achievements.Record(Achievements.NewProgress(), run, "P1"), "HighRoad"))
	local run2, p2 = new_run("songs", { seed = 31 })
	play(run2, by_meter(false))
	ok(p2.tookEasier)
	ok(not has(Achievements.Record(Achievements.NewProgress(), run2, "P1"), "HighRoad"))
end)

test("Steady Pace takes every song from 90% to 95%; Long Way Round a Standard win", function()
	local run = new_run("songs", { mode = "standard" })
	play(run, nil, function(pl) return result(pl, { score = 0.93 }) end)
	local got = Achievements.Record(Achievements.NewProgress(), run, "P1")
	ok(has(got, "SteadyPace"))
	ok(has(got, "LongWayRound"))
end)

test("Song Path goals need a normal Song Path run", function()
	local full = new_run("full")
	play(full)
	local got = Achievements.Record(Achievements.NewProgress(), full, "P1")
	ok(not has(got, "PathFinder"), "a full run")
	local seeded = new_run("songs", { seeded = true })
	play(seeded)
	eq(#Achievements.Record(Achievements.NewProgress(), seeded, "P1"), 0)
end)

-- -----------------------------------------------------------------------
-- the achievements screen

test("three pages: Up from the top row reaches the tabs, Left and Right turn them", function()
	local progress = Achievements.NewProgress()
	local v = View.New()
	eq(#View.Tiles(progress, 1), 16)
	eq(#View.Tiles(progress, 2), 7)
	eq(#View.Tiles(progress, 3), 6)
	v.index = 9
	View.Input(v, "Up", progress)
	eq(v.index, 3) eq(v.onTabs, false)
	View.Input(v, "Up", progress)
	ok(v.onTabs)
	View.Input(v, "Right", progress)
	eq(v.page, 2)
	View.Input(v, "Right", progress)
	View.Input(v, "Right", progress)
	eq(v.page, 3, "stops at the last")
	View.Input(v, "Down", progress)
	eq(v.onTabs, false)
	ok(v.index <= 6)
	local tabs = View.Tabs(v, progress)
	eq(tabs[3].total, 22) ok(tabs[3].current)
	eq(tabs[2].total, 6)
end)

test("ladder tiles show their tier; Misses stays secret until its first", function()
	local progress = Achievements.NewProgress()
	local tiles = View.Tiles(progress, 3)
	eq(tiles[6].name, "???")
	ok(tiles[6].secret)
	Lifetime.Of(progress).misses = 1200
	Lifetime.Of(progress).fantastics = 12431
	tiles = View.Tiles(progress, 3)
	eq(tiles[6].name, "Misses")
	eq(tiles[1].tier, 2)
	local d = View.Detail({ page = 3, index = 1 }, progress)
	ok(d.goal:find("12,431 Fantastics hit", 1, true), d.goal)
	ok(d.goal:find("50,000", 1, true))
	eq(d.progress.n, 2) eq(d.progress.total, 4) eq(d.progress.text, "Tier II")
	eq(d.unlocks, "Tier III: Razor")
	eq(d.title.title, "Fantastic Feet")
end)

test("Start wears an earned tile's title, and says no without one", function()
	local progress = Achievements.NewProgress()
	local v = View.New()
	eq(View.Input(v, "Start", progress).deny, true)
	progress.earned.PathFinder = "d"
	v.page, v.index = 2, 1
	eq(View.Input(v, "Start", progress).wear, "PathFinder")
	Titles.Toggle(progress, "PathFinder")
	local d = View.Detail(v, progress)
	ok(d.title.wearing)
	ok(d.title.text:find("Wearing Wayfarer", 1, true), d.title.text)
	v.index = 2
	d = View.Detail(v, progress)
	eq(d.title, nil, "not earned: the Unlocks line names it")
	eq(View.Input(v, "Back", progress).go, "back")
end)

test("every tile of every page has a panel", function()
	for _, earned in ipairs({ false, true }) do
		local progress = Achievements.NewProgress()
		if earned then
			for _, a in ipairs(Achievements.List) do progress.earned[a.id] = "d" end
			for _, l in ipairs(Lifetime.Ladders) do Lifetime.Of(progress)[l.stat] = 10000000 end
		end
		for page = 1, #View.Pages do
			for i = 1, #View.Tiles(progress, page) do
				local d = View.Detail({ page = page, index = i }, progress)
				ok(d.name and d.goal, page .. "/" .. i)
			end
		end
	end
end)
