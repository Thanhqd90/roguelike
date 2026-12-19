-- Songs-only runs: the branching map and the boss bands, and nothing else.
local T, sandbox = ...
local R = sandbox()
local Run, RunState, Map = R.Run, R.RunState, R.Map
local test, eq, ok = T.test, T.eq, T.ok

local POOL = T.songPool()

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

test("a cleared song heals 2 hearts, a boss adds a max heart, and nothing else happens", function()
	local run, p = new_run()
	local reports = play_through(run, function(player, node)
		return result(player, { lost = node.stage == 1 and 3 or 0 })
	end)
	eq(p.outcome, "won")
	eq(#reports, 10)
	-- stage 1: 4 hearts, lost 3, healed 2
	eq(reports[1].lost, 3)
	eq(reports[1].healed, 2)
	eq(reports[1].payout, nil)
	eq(reports[1].xp, nil)
	-- the two mini bosses each add a max heart; the final boss ends the run
	eq(p.maxLife, 4 + 2)
	ok(reports[4].grew)
	ok(reports[7].grew)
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
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	local r = Run.SongFinished(run, "P1", result(p, { lost = 1 }))
	eq(r.healed, 1)
	eq(p.life, p.maxLife)
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	r = Run.SongFinished(run, "P1", result(p, { life = 0, failed = true }))
	eq(r.outcome, "lost")
	eq(p.outcome, "lost")
end)

test("on Gauge, a clear heals 10% and a boss adds 5% max", function()
	local run, p = new_run(3, "quick", { lifebar = "gauge" })
	p.life = 600
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	local r = Run.SongFinished(run, "P1", result(p))
	eq(r.healed, 100)
	eq(r.fired[1].text, "Song cleared: +10%")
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

test("songs-only runs don't count toward achievements", function()
	local run = new_run(5, "quick")
	play_through(run, function(player) return result(player) end)
	local got, why = R.Achievements.Record(R.Achievements.NewProgress(), run, "P1")
	eq(#got, 0)
	eq(why, "songs only")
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
	ok(s.subtitle:find("Songs only", 1, true), s.subtitle)
	eq(s.tiles[1].label, "HEARTS HEALED")
	ok(s.bosses:find("Mini boss", 1, true), s.bosses)
	eq(R.SummaryView.NextRun(run, "retry").rules, "songs")
	local bar = R.MapView.TopBar(run, "P1")
	ok(bar.songsOnly)
	ok(bar.subtitle:find("Songs only", 1, true), bar.subtitle)
end)
