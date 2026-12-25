-- Songs-only runs: the branching map and the boss bands, and nothing else.
local T, sandbox = ...
local R = sandbox()
local Run, RunState, Map = R.Run, R.RunState, R.Map
local test, eq, ok = T.test, T.eq, T.ok

-- 20 charts a meter: a songs-only map of 4 a stage stays inside the band,
-- so it needs spares at the top meter for the rerolls
local POOL = T.songPool(20)

local new_run = function(seed, mode, extra)
	local o = { seed = seed or 314, mode = mode or "standard", lifebar = "battery", songListVersion = 1,
		bandFloor = 9, bandCeiling = 11, songs = POOL, elites = true, rules = "songs" }
	for k, v in pairs(extra or {}) do o[k] = v end
	local run = Run.New(o)
	return run, RunState.GetPlayer(run, "P1")
end

local result = function(player, t)
	t = t or {}
	return {
		score = t.score or 0.97, counts = t.counts or { W1 = 400, W2 = 20 },
		maxCombo = 120, endCombo = 120,
		life = t.life or (player.life - (t.lost or 0)), failed = t.failed,
	}
end

-- Walk the map taking the first choice each time.
local play_through = function(run, make)
	local player = RunState.GetPlayer(run, "P1")
	local reports = {}
	while not player.outcome do
		eq(#player.rewards, 0, "songs only never offers rewards")
		local node = assert(Run.Go(run, "P1", Run.Choices(run, "P1")[1]))
		ok(Map.IsSong(node), "every node is a song: " .. node.kind)
		reports[#reports + 1] = Run.SongFinished(run, "P1", make(player, node))
	end
	return reports
end

test("the map has no shops, elites or boss characters, and one song per stage", function()
	for seed = 1, 30 do
		for _, mode in ipairs({ "quick", "standard" }) do
			local run = new_run(seed, mode)
			for _, node in pairs(run.map.nodes) do
				ok(node.kind ~= "shop" and node.kind ~= "elite", node.kind)
				eq(node.boss, nil)
			end
			eq(run.map.missing, 0)
			local stages = RunState.Modes[mode].stages
			eq(run.map.nodes[run.map.stretches[#run.map.stretches].boss].stage, stages)
		end
	end
end)

test("no power-ups, coins, curses or loadout, even in Quick", function()
	local run, p = new_run(1, "quick", { loadout = "Tank" })
	eq(#run.powerupPool, 0)
	eq(#p.powerups, 0)
	eq(p.coins, 0)
	eq(run.loadout, "Standard")
	eq(p.maxLife, RunState.Lifebars.battery.start)
	ok(RunState.SongsOnly(run))
	ok(not RunState.SongsOnly(select(1, new_run(1, "quick", { rules = "full" }))))
end)

test("a cleared song heals by its label, a boss adds a max heart, and nothing else happens", function()
	local run, p = new_run()
	local reports = play_through(run, function(player, node)
		if not Map.IsBoss(node) then node.tier = "normal" end
		return result(player, { lost = node.stage == 1 and 3 or 0 })
	end)
	eq(p.outcome, "won")
	eq(#reports, 10)
	-- stage 1: 4 hearts, lost 3, a Normal song heals 2
	eq(reports[1].lost, 3)
	eq(reports[1].healed, 2)
	eq(reports[1].payout, nil)
	eq(reports[1].xp, nil)
	eq(reports[1].overflowed, nil, "3 of 4 after the heal: nothing to spare")
	-- stage 2: 3 of 4, a Normal heal of 2 has a heart to spare: 5 of 5
	ok(reports[2].overflowed)
	eq(reports[2].fired[2].text, "Full hearts: +1 heart max")
	-- stage 3 grows again, the mini boss's heal and win reach the cap of 8
	ok(reports[4].grew)
	eq(p.maxLife, 8)
	ok(not reports[7].grew, "at the cap")
	eq(reports[10].outcome, "won")
	eq(p.coins, 0)
	eq(p.coinsEarned, 0)
	eq(p.levelUps or 0, 0)
	eq(p.bossesBeaten, 3)
	local s = Run.Summary(run, "P1")
	eq(s.stagesCleared, 10)
	eq(s.rules, "songs")
end)

test("healing stops at max hearts, and a failed song ends the run", function()
	local run, p = new_run(2, "quick")
	Run.Go(run, "P1", Run.Choices(run, "P1")[1]).tier = "easy"
	local r = Run.SongFinished(run, "P1", result(p, { lost = 1 }))
	eq(r.healed, 1)
	eq(p.life, p.maxLife)
	eq(p.maxLife, 4, "an exact heal grows nothing")
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	r = Run.SongFinished(run, "P1", result(p, { life = 0, failed = true }))
	eq(r.outcome, "lost")
	eq(p.outcome, "lost")
end)

test("a heal with a heart to spare adds a max heart, up to the cap", function()
	local run, p = new_run(6, "quick")
	Run.Go(run, "P1", Run.Choices(run, "P1")[1]).tier = "hard"
	local r = Run.SongFinished(run, "P1", result(p, { lost = 1 }))
	ok(r.overflowed)
	eq(p.maxLife, 5)
	eq(p.life, 5, "the new heart arrives full")
	p.maxLife, p.life = 8, 8
	Run.Go(run, "P1", Run.Choices(run, "P1")[1]).tier = "hard"
	r = Run.SongFinished(run, "P1", result(p))
	eq(r.overflowed, nil, "no room past 8")
	eq(p.maxLife, 8)

	local g, gp = new_run(6, "quick", { lifebar = "gauge" })
	Run.Go(g, "P1", Run.Choices(g, "P1")[1]).tier = "normal"
	r = Run.SongFinished(g, "P1", result(gp))
	eq(gp.maxLife, 1050, "on Gauge, +5%")
	eq(r.fired[#r.fired].text, "Full hearts: +5% max")
end)

test("Easy heals 1 heart, Normal 2, Hard 3", function()
	for tier, heal in pairs({ easy = 1, normal = 2, hard = 3 }) do
		local run, p = new_run(5, "quick")
		p.life = 1
		Run.Go(run, "P1", Run.Choices(run, "P1")[1]).tier = tier
		eq(Run.SongFinished(run, "P1", result(p)).healed, heal, tier)
	end
end)

test("on Gauge, a Normal clear heals 10%, a Hard one 15%", function()
	local run, p = new_run(3, "quick", { lifebar = "gauge" })
	p.life = 600
	Run.Go(run, "P1", Run.Choices(run, "P1")[1]).tier = "normal"
	local r = Run.SongFinished(run, "P1", result(p))
	eq(r.healed, 100)
	eq(r.fired[1].text, "Song cleared: +10%")

	run, p = new_run(3, "quick", { lifebar = "gauge" })
	p.life = 600
	Run.Go(run, "P1", Run.Choices(run, "P1")[1]).tier = "hard"
	r = Run.SongFinished(run, "P1", result(p))
	eq(r.healed, 150)
	eq(r.fired[1].text, "Song cleared: +15%")
end)

test("boss songs have no twist or attacks", function()
	local run = new_run(4, "quick")
	local p = RunState.GetPlayer(run, "P1")
	repeat
		local node = Run.Go(run, "P1", Run.Choices(run, "P1")[1])
		if Map.IsBoss(node) then
			local mods = Run.SongMods(run, "P1")
			eq(mods.twist, nil)
			eq(mods.rate, 1)
			break
		end
		Run.SongFinished(run, "P1", result(p))
	until false
end)

test("the run code marks songs only, and reads back", function()
	local run = new_run(77, "standard")
	local code = RunState.RunCode(run)
	ok(code:find("-SBO1-", 1, true), code)
	local parsed = R.Seed.ParseRunCode(code)
	eq(parsed.rules, "songs")
	eq(parsed.mode, "standard")
	eq(R.Seed.ParseRunCode(RunState.RunCode(select(1, new_run(77, "standard", { rules = "full" })))).rules, nil)
	local _, why = R.Seed.ParseRunCode("7F3K-92QD-SBX1")
	ok(why and why:find("rules letter", 1, true), why)
end)

test("songs-only runs count only toward the Song Path goals", function()
	local run = new_run(5, "quick")
	play_through(run, function(player) return result(player) end)
	local progress = R.Achievements.NewProgress()
	local got = R.Achievements.Record(progress, run, "P1")
	ok(#got > 0)
	for _, id in ipairs(got) do eq(R.Achievements.ById[id].group, "songpath", id) end
	eq(progress.runs, 0, "not a full run")
	eq(progress.songPathRuns, 1)
	eq(run.heatUnlocked, nil)
end)

test("the results and summary show healing, not coins", function()
	local run, p = new_run(6, "quick")
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	local report = Run.SongFinished(run, "P1", result(p, { lost = 2 }))
	local v = R.ResultsView.Summary(run, "P1", report)
	ok(v.songsOnly)
	eq(v.firedLabel, "THIS SONG")
	eq(v.fired[1].text, "Song cleared: +2 hearts")
	eq(v.fired[1].kind, "heal")
	eq(v.xp, nil)
	eq(#R.ResultsView.PayoutRows(run, "P1", report), 0)
	play_through(run, function(player) return result(player) end)
	local s = R.SummaryView.Build(run, "P1")
	ok(s.songsOnly)
	ok(s.subtitle:find("Song Path", 1, true), s.subtitle)
	eq(s.tiles[1].label, "HEARTS HEALED")
	ok(s.bosses:find("Mini boss", 1, true), s.bosses)
	eq(R.SummaryView.NextRun(run, "retry").rules, "songs")
	local bar = R.MapView.TopBar(run, "P1")
	ok(bar.songsOnly)
	ok(bar.subtitle:find("Song Path", 1, true), bar.subtitle)
end)

-- -----------------------------------------------------------------------
-- the free reroll

local MapView = R.MapView

local offered = function(run)
	local out = {}
	for _, id in ipairs(Run.Choices(run, "P1")) do out[id] = Run.Song(run, "P1", id) end
	return out
end

test("one free reroll swaps every song offered for others at the same meters", function()
	local run, p = new_run(7, "standard")
	eq(Run.RerollsLeft(run, "P1"), 1)
	local before = offered(run)
	local out = assert(Run.RerollChoices(run, "P1", POOL))
	eq(#out, #Run.Choices(run, "P1"))
	local on_map = {}
	for _, n in pairs(run.map.nodes) do if n.song then on_map[Map.SongKey(n.song)] = true end end
	local seen = {}
	for id, old in pairs(before) do
		local new = Run.Song(run, "P1", id)
		eq(new.meter, old.meter, "same meter")
		ok(Map.SongKey(new) ~= Map.SongKey(old), "a different song")
		ok(not on_map[Map.SongKey(new)], "not a song already on the map")
		ok(not seen[Map.SongKey(new)], "no two choices get the same song")
		seen[Map.SongKey(new)] = true
	end
	eq(Run.RerollsLeft(run, "P1"), 0)
	eq(p.rerollsUsed, 1)
	local again, why = Run.RerollChoices(run, "P1", POOL)
	eq(again, nil)
	eq(why, "none left")
end)

test("the reroll is the same for a seed, and reaches boss songs", function()
	local a = new_run(11, "quick")
	local b = new_run(11, "quick")
	-- walk both to the stage before the first boss
	for _ = 1, 2 do
		for _, run in ipairs({ a, b }) do
			local player = RunState.GetPlayer(run, "P1")
			assert(Run.Go(run, "P1", Run.Choices(run, "P1")[1]))
			Run.SongFinished(run, "P1", result(player))
		end
	end
	local boss = Map.Node(a.map, Run.Choices(a, "P1")[1])
	eq(boss.kind, "miniboss")
	local old = Run.Song(a, "P1", boss.id)
	assert(Run.RerollChoices(a, "P1", POOL))
	assert(Run.RerollChoices(b, "P1", POOL))
	local new = Run.Song(a, "P1", boss.id)
	ok(Map.SongKey(new) ~= Map.SongKey(old), "the boss song changed")
	eq(new.meter, old.meter)
	eq(Map.SongKey(Run.Song(b, "P1", boss.id)), Map.SongKey(new))
end)

test("a reroll with nothing to swap to isn't used up; full runs get none", function()
	-- a pool with exactly the map's songs: nothing else at any meter
	local run = new_run(5, "quick")
	local only = {}
	for _, n in pairs(run.map.nodes) do if n.song then only[#only + 1] = n.song end end
	local out, why = Run.RerollChoices(run, "P1", only)
	eq(out, nil)
	eq(why, "no song")
	eq(Run.RerollsLeft(run, "P1"), 1)
	local full = Run.New({ seed = 5, mode = "quick", lifebar = "battery", songListVersion = 1,
		bandFloor = 9, bandCeiling = 11, songs = POOL })
	eq(Run.RerollsLeft(full, "P1"), 0)
	eq(select(2, Run.RerollChoices(full, "P1", POOL)), "none left")
end)

test("the map's reroll card sits after the choices and needs Start twice", function()
	local run, p = new_run(3, "standard")
	local view = MapView.New(run, "P1", POOL)
	local n = #MapView.Choices(run, "P1")
	eq(MapView.RerollCard(view, run, "P1").selected, false)
	for _ = 1, n + 2 do MapView.Input(view, run, "P1", "Down") end
	eq(view.index, n + 1, "Down stops on the card")
	eq(MapView.Highlighted(view, run, "P1"), nil)
	local card = MapView.RerollCard(view, run, "P1")
	eq(card.selected, true)
	eq(card.title, "REROLL SONGS \194\183 1 left")
	eq(MapView.RerollInfo(run, "P1").heading, "REROLL")
	local before = offered(run)
	eq(MapView.Input(view, run, "P1", "Start"), nil)
	eq(MapView.RerollCard(view, run, "P1").confirm, true)
	eq(p.rerollsUsed, nil, "the first Start only asks")
	local act = MapView.Input(view, run, "P1", "Start")
	eq(act.go, "save")
	eq(p.rerollsUsed, 1)
	ok(view.message:find("Rerolled"), view.message)
	eq(view.sound, "reroll")
	local changed = 0
	for id, old in pairs(before) do
		if Map.SongKey(Run.Song(run, "P1", id)) ~= Map.SongKey(old) then changed = changed + 1 end
	end
	eq(changed, n)
	-- the card is gone, the highlight is back on a song, and Start plays it
	eq(MapView.RerollCard(view, run, "P1"), nil)
	ok(view.index <= n)
	for _ = 1, n + 2 do MapView.Input(view, run, "P1", "Down") end
	eq(view.index, n)
	eq(MapView.Input(view, run, "P1", "Start").go, "play")
end)

test("moving off the card cancels the ask, and the timer plays a song instead", function()
	local run, p = new_run(3, "quick")
	local view = MapView.New(run, "P1", POOL)
	local n = #MapView.Choices(run, "P1")
	for _ = 1, n do MapView.Input(view, run, "P1", "Down") end
	MapView.Input(view, run, "P1", "Start")
	MapView.Input(view, run, "P1", "Up")
	MapView.Input(view, run, "P1", "Down")
	eq(MapView.Input(view, run, "P1", "Start"), nil, "asks again")
	eq(p.rerollsUsed, nil)
	local act = MapView.Tick(view, run, "P1", MapView.Seconds + 1)
	eq(act.go, "play")
	eq(p.rerollsUsed, nil)
end)

-- -----------------------------------------------------------------------
-- 3 or 4 songs a stage

local small_pool = function(per_meter)
	local pool = {}
	for _, song in ipairs(POOL) do
		local i = tonumber(song.id:match("%-(%d+)/Hard$"))
		if i <= per_meter then pool[#pool + 1] = song end
	end
	return pool
end

-- Walks the map taking choice k (cycling); returns the fewest songs
-- offered at once, leaving out the boss (the only way on before it).
local walk_offers = function(run, pick)
	local player = RunState.GetPlayer(run, "P1")
	local fewest, step = 99, 0
	while not player.outcome do
		local choices = Run.Choices(run, "P1")
		-- the stage before a boss leads only to the boss
		local boss = #choices == 1 and Map.IsBoss(Map.Node(run.map, choices[1]))
		if not boss and #choices < fewest then fewest = #choices end
		step = step + 1
		assert(Run.Go(run, "P1", choices[(pick + step) % #choices + 1]))
		Run.SongFinished(run, "P1", result(player))
	end
	return fewest
end

test("songs only always offers at least 3 songs, and 4 with a big pool", function()
	for seed = 1, 20 do
		for _, mode in ipairs({ "quick", "standard" }) do
			local run = new_run(seed, mode)
			eq(run.map.offer, 4, "the test pool has plenty of songs")
			eq(walk_offers(run, seed), 4)
			for c, ids in ipairs(run.map.columns) do
				local first = Map.Node(run.map, ids[1])
				if not Map.IsBoss(first) then
					eq(#ids, 4)
					-- top to bottom: Hard, Normal, Normal, Easy before any relabel
					local meters = {}
					for i, id in ipairs(ids) do meters[i] = Map.Node(run.map, id).meter end
					ok(meters[1] >= meters[2] and meters[2] >= meters[4], table.concat(meters, ","))
					-- every song leads to every song (or the boss) of the next column
					local nxt = run.map.columns[c + 1]
					for _, id in ipairs(ids) do eq(#Map.Node(run.map, id).next, #nxt) end
				end
			end
		end
	end
end)

test("with fewer songs, songs only offers 3; full runs keep their own layout", function()
	local pool = small_pool(6)  -- 6 songs a meter: 24 from 8 to 11, short of Standard's 47
	for seed = 1, 20 do
		local run = new_run(seed, "standard", { songs = pool })
		eq(run.map.offer, 3)
		eq(walk_offers(run, seed), 3)
	end
	local quick = new_run(1, "quick", { songs = pool })
	eq(quick.map.offer, 4, "a Quick run needs 21: 24 is enough")
	local full = Run.New({ seed = 1, mode = "standard", lifebar = "battery", songListVersion = 1,
		bandFloor = 9, bandCeiling = 11, songs = POOL })
	eq(full.map.offer, nil)
	eq(Map.SongsNeeded("standard", 4), 31)
	eq(Map.SongsNeeded("quick", 4), 14)
end)
