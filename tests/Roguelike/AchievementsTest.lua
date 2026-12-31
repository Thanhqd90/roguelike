local T, sandbox = ...
local R = sandbox()
local Achievements, Run, RunState, Map = R.Achievements, R.Run, R.RunState, R.Map
local test, eq, ok = T.test, T.eq, T.ok

local POOL = T.songPool()

local new_run = function(mode, extra)
	local o = { seed = 99, mode = mode or "quick", lifebar = "battery", songListVersion = 1,
		bandFloor = 9, bandCeiling = 11, songs = POOL }
	for k, v in pairs(extra or {}) do o[k] = v end
	local run = Run.New(o)
	return run, RunState.GetPlayer(run, "P1")
end

-- make(player, n, node) gives song n's result
local play = function(run, make)
	local player = RunState.GetPlayer(run, "P1")
	local n = 0
	while not player.outcome do
		T.passRewards(R, run, "P1")
		local node = Run.Go(run, "P1", Run.Choices(run, "P1")[1])
		if Map.IsSong(node) then
			n = n + 1
			RunState.StartSong(player)
			Run.SongFinished(run, "P1", make(player, n, node))
		end
	end
end

local result = function(player, t)
	t = t or {}
	return { score = t.score or 0.97, counts = t.counts or { W1 = 400, W2 = 20 }, maxCombo = 420,
		endCombo = 420, life = t.life or player.life, failed = t.failed }
end

local QUAD = { W1 = 500 }
local FEC = { W1 = 400, W2 = 20 }

local has = function(list, id)
	for _, x in ipairs(list) do if x == id then return true end end
	return false
end

test("a clean Quick win earns First Steps and Untouchable, and records the boss", function()
	local run = new_run("quick")
	play(run, function(p) return result(p) end)
	local progress = Achievements.NewProgress()
	local got = Achievements.Record(progress, run, "P1", "2026-12-19 10:00")
	ok(has(got, "FirstSteps"))
	ok(has(got, "Untouchable"))
	ok(has(got, "PrecisionRun"), "every song FEC")
	ok(not has(got, "Champion"), "Champion needs Standard")
	ok(has(got, "MiniMenace"), "Quick has a mini boss on stage 3")
	eq(progress.runs, 1)
	eq(progress.wins.battery, 1)
	eq(progress.earned.FirstSteps, "2026-12-19 10:00")
	ok(progress.new.FirstSteps)
	local n, total = Achievements.Progress(progress, "BossHunter")
	eq(n, 2, "Quick has 2 bosses")
	eq(total, 5)
end)

test("an achievement is earned once", function()
	local progress = Achievements.NewProgress()
	local run = new_run("quick")
	play(run, function(p) return result(p) end)
	Achievements.Record(progress, run, "P1")
	local run2 = new_run("quick", { seed = 100 })
	play(run2, function(p) return result(p) end)
	local got = Achievements.Record(progress, run2, "P1")
	ok(not has(got, "FirstSteps"))
	eq(progress.runs, 2)
end)

test("a Standard win earns Champion and Mini Menace", function()
	local run = new_run("standard")
	play(run, function(p) return result(p) end)
	local got = Achievements.Record(Achievements.NewProgress(), run, "P1")
	ok(has(got, "Champion"))
	ok(has(got, "MiniMenace"))
end)

test("a setlist run earns nothing and leaves heat alone", function()
	local ids = {}
	for i, m in ipairs({ 9, 10, 11, 10, 11 }) do ids[i] = string.format("Test Pack/Song %02d-%02d/Hard", m, i) end
	local run = new_run("quick", { setlist = ids, seeded = true })
	T.same(run.setlist[1], { ids[1] }, "kept as stages of one")
	play(run, function(p) return result(p) end)
	local progress = Achievements.NewProgress()
	local got, why = Achievements.Record(progress, run, "P1")
	eq(#got, 0)
	eq(why, "seeded")
	eq(progress.runs, 0)
end)

test("a Long win earns Long Hauler; a Standard win doesn't", function()
	local run = new_run("long")
	play(run, function(p) return result(p) end)
	local got = Achievements.Record(Achievements.NewProgress(), run, "P1")
	ok(has(got, "LongHauler"))
	ok(not has(got, "Champion"), "Champion stays Standard's")
	local std = new_run("standard")
	play(std, function(p) return result(p) end)
	ok(not has(Achievements.Record(Achievements.NewProgress(), std, "P1"), "LongHauler"))
	local lost = new_run("long", { seed = 77 })
	play(lost, function(p, n) if n == 2 then return result(p, { life = 0, failed = true, counts = { W1 = 100, Miss = 50 } }) end return result(p) end)
	ok(not has(Achievements.Record(Achievements.NewProgress(), lost, "P1"), "LongHauler"), "a lost Long run")
end)

test("losing a heart rules out Untouchable, and so does an interrupted song", function()
	local run = new_run("quick")
	play(run, function(p, n) return result(p, { life = n == 2 and p.life - 1 or p.life }) end)
	ok(not has(Achievements.Record(Achievements.NewProgress(), run, "P1"), "Untouchable"))

	local run2, p2 = new_run("quick")
	p2.songInProgress = true
	Run.Resume(run2, "P1")
	p2.life = p2.maxLife
	play(run2, function(p) return result(p) end)
	ok(not has(Achievements.Record(Achievements.NewProgress(), run2, "P1"), "Untouchable"))
end)

test("Clutch: a boss beaten at 1 heart", function()
	local run = new_run("quick")
	play(run, function(p, n, node)
		if node.kind == "boss" then return result(p, { life = 1 }) end
		return result(p)
	end)
	ok(has(Achievements.Record(Achievements.NewProgress(), run, "P1"), "Clutch"))
	local run2 = new_run("quick")
	play(run2, function(p, n, node)
		if node.kind == "boss" then return result(p, { life = 2 }) end
		return result(p)
	end)
	ok(not has(Achievements.Record(Achievements.NewProgress(), run2, "P1"), "Clutch"))
end)

test("Quad Squad: 3 quads, even in a lost run", function()
	local run, player = new_run("quick")
	play(run, function(p, n)
		if n <= 3 then return result(p, { counts = QUAD, score = 1 }) end
		return result(p, { life = 0, failed = true, counts = { W1 = 100, Miss = 50 } })
	end)
	eq(player.outcome, "lost")
	local got = Achievements.Record(Achievements.NewProgress(), run, "P1")
	ok(has(got, "QuadSquad"))
	ok(has(got, "FirstSteps"))
	ok(not has(got, "PrecisionRun"))
end)

test("Hoarder: 300 coins at the end", function()
	local run, player = new_run("quick")
	play(run, function(p) return result(p) end)
	player.coins = 300
	ok(has(Achievements.Record(Achievements.NewProgress(), run, "P1"), "Hoarder"))
	local run2, p2 = new_run("quick")
	play(run2, function(p) return result(p) end)
	p2.coins = 299
	ok(not has(Achievements.Record(Achievements.NewProgress(), run2, "P1"), "Hoarder"))
end)

test("Boss Hunter and Both Bars count across runs", function()
	local progress = Achievements.NewProgress()
	progress.bosses = { Ghost = true, Tornado = true, DJRewind = true }
	progress.wins.gauge = 1
	local run = new_run("quick")
	-- make sure both bosses are ones still missing
	run.map.nodes[run.map.stretches[1].boss].boss = "Jester"
	run.map.nodes[run.map.stretches[2].boss].boss = "MirrorTwins"
	play(run, function(p) return result(p) end)
	local got = Achievements.Record(progress, run, "P1")
	ok(has(got, "BossHunter"))
	ok(has(got, "BothBars"))
end)

test("seeded runs and retries don't count", function()
	local run = new_run("quick", { seeded = true })
	ok(run.seeded)
	play(run, function(p) return result(p) end)
	local progress = Achievements.NewProgress()
	local got, why = Achievements.Record(progress, run, "P1")
	eq(#got, 0)
	eq(why, "seeded")
	eq(progress.runs, 0)
end)

test("a progress record from an old or broken file is filled in", function()
	local p = Achievements.Normalize({ earned = { FirstSteps = "x" }, wins = "nope" })
	eq(p.earned.FirstSteps, "x")
	eq(p.wins.battery, 0)
	eq(p.runs, 0)
	eq(Achievements.EarnedCount(p), 1)
	local back = R.Save.Decode(R.Save.Encode(p))
	eq(back.earned.FirstSteps, "x")
end)

-- -----------------------------------------------------------------------
-- Unlocks and secrets

test("a new profile's power-up pool is the base 20", function()
	local pool = Achievements.PowerupPool(nil)
	eq(#pool, 20)
	ok(not has(pool, "Phoenix") and not has(pool, "Interest"), "unlockables aren't in it")
	eq(#Achievements.PowerupPool(Achievements.NewProgress()), 20)
end)

test("achievements add their power-ups to the pool", function()
	local progress = Achievements.NewProgress()
	progress.earned.FirstSteps = "2026-12-19"
	local pool = Achievements.PowerupPool(progress)
	eq(#pool, 23)
	ok(has(pool, "Shield") and has(pool, "SoftStep") and has(pool, "DifficultyDial"), "First Steps' three")
	progress.earned.MiniMenace, progress.earned.Clutch, progress.earned.Hoarder = "x", "x", "x"
	eq(#Achievements.PowerupPool(progress), #R.Powerups.List)
end)

test("every power-up is in the base pool or unlocked by exactly one achievement", function()
	local seen = {}
	for _, id in ipairs(Achievements.BasePool) do seen[id] = (seen[id] or 0) + 1 end
	for _, a in ipairs(Achievements.List) do
		for _, id in ipairs(a.powerups or {}) do seen[id] = (seen[id] or 0) + 1 end
	end
	for _, p in ipairs(R.Powerups.List) do eq(seen[p.id], 1, p.id) end
end)

test("a run only offers its pool", function()
	local run, player = new_run("quick", { powerupPool = Achievements.PowerupPool(nil) })
	for _, p in ipairs(player.powerups) do ok(has(Achievements.BasePool, p.id), p.id .. " is in the base pool") end
	eq(#run.powerupPool, 20)
end)

test("Window Shopper: win without buying anything in a shop", function()
	local progress = Achievements.NewProgress()
	local run, player = new_run()
	play(run, function(p) return result(p, { counts = FEC }) end)
	local earned = Achievements.Record(progress, run, "P1", "d")
	ok(has(earned, "WindowShopper"), "earned")

	-- rerolling is only looking; a heal is a purchase
	local shopper = function(buy)
		local run2, player2 = new_run()
		local Shop = R.Shop
		while not player2.outcome do
			T.passRewards(R, run2, "P1")
			local node = Run.Go(run2, "P1", Run.Choices(run2, "P1")[1])
			if node.kind == "shop" then
				Shop.Open(run2, "P1", node)
				player2.coins = 500
				player2.life = player2.maxLife - 2
				assert(Shop.Reroll(run2, "P1"))
				if buy then assert(Shop.BuyHeal(run2, "P1")) end
				Shop.Close(run2, "P1")
			elseif Map.IsSong(node) then
				RunState.StartSong(player2)
				Run.SongFinished(run2, "P1", result(player2, { counts = FEC }))
			end
		end
		return has(Achievements.Record(Achievements.NewProgress(), run2, "P1", "d"), "WindowShopper")
	end
	ok(shopper(false), "rerolls only")
	ok(not shopper(true), "bought a heal")
end)

test("By a Thread: beat the final boss with exactly 1 heart", function()
	local run, player = new_run()
	local per = RunState.Lifebars.battery.perHeart
	play(run, function(p, n, node)
		if Map.IsFinalBoss(run.map, node) then
			return result(p, { counts = FEC, life = per })
		end
		return result(p, { counts = FEC })
	end)
	eq(player.outcome, "won")
	ok(has(Achievements.Record(Achievements.NewProgress(), run, "P1", "d"), "ByAThread"), "earned")
end)

test("secrets don't count toward the earned total", function()
	local progress = Achievements.NewProgress()
	progress.earned.WindowShopper = "d"
	eq(Achievements.EarnedCount(progress), 0)
	eq(Achievements.GroupGoals.roguelike, 15)
	eq(Achievements.GroupSecrets.roguelike, 2)
	eq(Achievements.GroupGoals.songpath, 6)
	eq(Achievements.GroupSecrets.songpath, 1)
	eq(Achievements.Goals, 21)
	eq(Achievements.Secrets, 3)
end)

test("boss HP goals: Heavy Hitter, Sweep and Riposte", function()
	local A = Achievements
	local get = function(id) for _, a in ipairs(A.List) do if a.id == id then return a end end end
	local run = { mode = "standard" }
	local player = { history = {
		{ kind = "miniboss", knockout = true, parried = 4, cleared = true },
		{ kind = "song", cleared = true },
		{ kind = "miniboss", knockout = true, parried = 9, cleared = true },
		{ kind = "boss", knockout = true, parried = 10, cleared = true },
	} }
	local s = { outcome = "won", bossesBeaten = { { knockout = true }, { knockout = true }, { knockout = true } } }
	ok(get("HeavyHitter").check(run, player, s))
	ok(get("Sweep").check(run, player, s))
	ok(get("Riposte").check(run, player, s))
	-- one boss not knocked out: no Sweep; Quick doesn't count for it
	s.bossesBeaten[2].knockout = nil
	ok(not get("Sweep").check(run, player, s))
	s.bossesBeaten[2].knockout = true
	ok(not get("Sweep").check({ mode = "quick" }, player, s))
	-- only mini bosses knocked out, 9 parries at most
	player.history[4] = { kind = "boss", parried = 9, cleared = true }
	ok(not get("HeavyHitter").check(run, player, s))
	ok(not get("Riposte").check(run, player, s))
	-- each gives a title
	for _, id in ipairs({ "HeavyHitter", "Sweep", "Riposte" }) do ok(get(id).title, id) end
end)
