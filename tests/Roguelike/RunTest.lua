local T, sandbox = ...
local R = sandbox()
local Run, RunState, Powerups, Map, Save = R.Run, R.RunState, R.Powerups, R.Map, R.Save
local test, eq, ok = T.test, T.eq, T.ok

local POOL = T.songPool()

local new_run = function(seed, mode, extra)
	local o = { seed = seed or 314, mode = mode or "standard", lifebar = "battery", songListVersion = 1,
		bandFloor = 9, bandCeiling = 11, songs = POOL, elites = true }
	for k, v in pairs(extra or {}) do o[k] = v end
	local run = Run.New(o)
	return run, RunState.GetPlayer(run, "P1")
end

-- A clean result: no life lost unless lost is given.
local result = function(player, t)
	t = t or {}
	return {
		score = t.score or 0.97,
		counts = t.counts or { W1 = 400, W2 = 20 },
		maxCombo = t.maxCombo or 120,
		endCombo = t.endCombo or 120,
		life = t.life or (player.life - (t.lost or 0)),
		failed = t.failed,
		meter = t.meter,
	}
end

-- Walk the map taking the first choice each time, playing every song with
-- the given result. Returns the reports.
local play_through = function(run, pn, make)
	local player = RunState.GetPlayer(run, pn)
	local reports = {}
	while not player.outcome do
		while R.Rewards.Current(player) do R.Rewards.Skip(run, pn) end
		local node = assert(Run.Go(run, pn, Run.Choices(run, pn)[1]))
		if Map.IsSong(node) then
			reports[#reports + 1] = Run.SongFinished(run, pn, make(player, node))
		end
	end
	return reports
end

-- -----------------------------------------------------------------------

test("a new Standard run has its map, the full power-up pool and no power-ups", function()
	local run, p = new_run()
	ok(run.map and #run.map.columns > 0)
	eq(#run.powerupPool, 16)
	eq(#p.powerups, 0)
	eq(run.map.missing, 0)
end)

test("Quick starts with 30 coins and a common power-up", function()
	local _, p = new_run(1, "quick")
	eq(p.coins, 30)
	eq(#p.powerups, 1)
	eq(Powerups.Get(p.powerups[1].id).rarity, "common")
	eq(p.powerups[1].paid, 0)
end)

test("Go only moves to a next node", function()
	local run = new_run()
	local first = Run.Choices(run, "P1")
	eq(select(2, Run.Go(run, "P1", run.map.stretches[1].boss)), "not next")
	ok(Run.Go(run, "P1", first[1]))
	eq(Run.Node(run, "P1").id, first[1])
end)

test("a clean Standard run is won after 6 songs", function()
	local run, p = new_run()
	local reports = play_through(run, "P1", function(player) return result(player) end)
	eq(p.outcome, "won")
	eq(#reports, 6)
	eq(reports[6].outcome, "won")
	eq(p.bossesBeaten, 2)
	eq(p.maxLife, 14, "two level ups of 2 hearts")
	local s = Run.Summary(run, "P1")
	eq(s.stagesCleared, 6)
	eq(#s.bossesBeaten, 2)
	ok(s.bossesBeaten[1].mini)
	-- every song paid, and coins held = coins earned + 10 per skipped reward
	for _, h in ipairs(s.songs) do ok(h.coins > 0) end
	eq((p.coins - s.coinsEarned) % 10, 0)
	ok(p.coins >= s.coinsEarned)
end)

test("a song's coins follow the payout rules", function()
	local run, p = new_run()
	local node = Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	-- 97%, FEC, on Battery, Hard: 28 x 1.5 x (1 + 0.3 + 0.1) = 58.8
	node.tier = "hard"
	local r = Run.SongFinished(run, "P1", result(p, { meter = 9 }))
	eq(r.plate, "fec")
	eq(r.payout.bonusPercent, 40)
	eq(r.payout.coins, 58)
	eq(p.coins, 58)
	eq(p.history[1].coins, 58)
	eq(p.history[1].stage, node.stage)
end)

test("life comes from the engine, and running out loses the run", function()
	local run, p = new_run()
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	local r = Run.SongFinished(run, "P1", result(p, { lost = 2, counts = { W1 = 400, Miss = 2 } }))
	eq(p.life, 8)
	eq(r.lost, 2)
	eq(r.plate, "fewbreaks")

	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	r = Run.SongFinished(run, "P1", result(p, { life = 0, failed = true }))
	eq(r.outcome, "lost")
	eq(Run.Outcome(run, "P1"), "lost")
	eq(select(2, Run.Go(run, "P1", Run.Choices(run, "P1")[1])), "run over")
	eq(r.payout, nil, "a failed song pays nothing")
end)

test("Phoenix replays a run-ending fail at 4 hearts, once", function()
	local run, p = new_run()
	Powerups.Gain(p, "Phoenix", 0)
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	local r = Run.SongFinished(run, "P1", result(p, { life = 0, failed = true }))
	ok(r.replay)
	eq(p.life, 4)
	eq(p.outcome, nil)
	ok(not RunState.HasPowerup(p, "Phoenix"))
	-- the same node is played again
	r = Run.SongFinished(run, "P1", result(p))
	ok(r.cleared)
	eq(#p.history, 2)
end)

test("heals and interest are paid after the song", function()
	local run, p = new_run()
	Powerups.Gain(p, "Vampire", 0)
	Powerups.Gain(p, "Interest", 0)
	p.coins = 40
	Run.Go(run, "P1", Run.Choices(run, "P1")[1]).tier = "easy"
	local r = Run.SongFinished(run, "P1", result(p, { lost = 5, maxCombo = 250, meter = 9 }))
	eq(r.healed, 4)
	eq(p.life, 9)
	-- 40 + 46 = 86 saved -> +5 (capped)
	eq(r.interest, 5)
	eq(p.coins, 91)
	eq(p.history[1].coins, 51)
end)

test("beating the mini boss levels up and offers an uncommon reward", function()
	local run, p = new_run()
	local reports = {}
	repeat
		while R.Rewards.Current(p) do R.Rewards.Skip(run, "P1") end
		local node = Run.Go(run, "P1", Run.Choices(run, "P1")[1])
		if Map.IsSong(node) then reports[#reports + 1] = Run.SongFinished(run, "P1", result(p, { lost = node.kind == "miniboss" and 2 or 0 })) end
	until node.kind == "miniboss"
	local last = reports[#reports]
	ok(last.levelUp)
	eq(p.maxLife, 12)
	eq(p.life, 10, "8 of 10 becomes 10 of 12")
	eq(R.Rewards.Current(p).kind, "miniboss")
	eq(select(2, Run.Go(run, "P1", Run.Choices(run, "P1")[1])), "reward waiting")
	eq(RunState.Band(run, p), 10, "the band rose by 1")
end)

test("an elite win offers a reward and boosts the next shop's rare odds", function()
	-- find a seed whose map has an elite in the first stretch
	for seed = 1, 200 do
		local run, p = new_run(seed)
		local elite
		for _, node in pairs(run.map.nodes) do
			if node.kind == "elite" and node.stretch == 1 then elite = node end
		end
		if elite then
			p.position = nil
			-- jump straight to it for the test
			p.position = elite.id
			Run.SongFinished(run, "P1", result(p))
			eq(R.Rewards.Current(p).kind, "elite")
			ok(p.eliteRareBoost)
			return
		end
	end
	error("no seed had an elite in stretch 1")
end)

test("Blindfold: a clear with it armed queues a rare reward", function()
	local run, p = new_run()
	Powerups.Gain(p, "Blindfold", 45)
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	Powerups.Arm(p, "Blindfold", true)
	Run.SongFinished(run, "P1", result(p))
	eq(R.Rewards.Current(p).kind, "blindfold")
	eq(p.armed.Blindfold, nil, "armed choices last one song")
end)

test("armed power-ups work once per stretch and recharge after the boss", function()
	local run, p = new_run()
	Powerups.Gain(p, "MineSweeper", 20)
	local armed_on = {}
	while not p.outcome do
		while R.Rewards.Current(p) do R.Rewards.Skip(run, "P1") end
		local node = Run.Go(run, "P1", Run.Choices(run, "P1")[1])
		if Map.IsSong(node) then
			if Powerups.Arm(p, "MineSweeper", true) then armed_on[#armed_on + 1] = node.stage end
			eq(Run.SongMods(run, "P1").noMines, p.armed.MineSweeper == true)
			Run.SongFinished(run, "P1", result(p))
		end
	end
	-- stage 1 (stretch 1), then recharged after the mini boss: stage 4
	T.same(armed_on, { 1, 4 })
end)

test("used on the boss song, it's ready again straight after", function()
	local run, p = new_run()
	Powerups.Gain(p, "Blindfold", 45)
	repeat
		while R.Rewards.Current(p) do R.Rewards.Skip(run, "P1") end
		local node = Run.Go(run, "P1", Run.Choices(run, "P1")[1])
		if Map.IsSong(node) then
			if node.kind == "miniboss" then ok(Powerups.Arm(p, "Blindfold", true)) end
			Run.SongFinished(run, "P1", result(p))
		end
	until node.kind == "miniboss"
	ok(Powerups.CanArm(p, "Blindfold"))
end)

test("curses and armed power-ups combine in the song's mods", function()
	local run, p = new_run()
	R.Curses.Add(p, "Drunk")
	Powerups.Gain(p, "Blindfold", 45)
	Powerups.Arm(p, "Blindfold", true)
	local mods = Run.SongMods(run, "P1")
	ok(mods.drunk and mods.hidden and mods.sudden)
	eq(mods.shuffle, false)
end)

test("a boss song carries its twist; other songs don't", function()
	for _, boss in ipairs({ "Ghost", "Tornado", "DJRewind" }) do
		local run, p = new_run(1, "standard", { bosses = { boss } })
		Powerups.Gain(p, "SpeedDemon", 45)
		p.position = run.map.columns[1][1]
		eq(Run.SongMods(run, "P1").twist, nil)

		p.position = run.map.stretches[1].boss
		local mods = Run.SongMods(run, "P1")
		eq(mods.twist, R.Curses.TwistFor(boss).id)
		if boss == "Ghost" then eq(mods.hiddenFinalSeconds, 12) end
		if boss == "Tornado" then eq(mods.noRefill, true) end
		if boss == "DJRewind" then T.near(mods.rate, 1.32, 1e-9, "Tempo stacks with Speed Demon") end
	end
end)

test("the version 1 bosses are dealt out by default", function()
	local run = new_run()
	local a = run.map.nodes[run.map.stretches[1].boss].boss
	local b = run.map.nodes[run.map.stretches[2].boss].boss
	ok(a ~= b, "no boss twice in a run")
	local valid = { Ghost = true, Tornado = true, DJRewind = true }
	ok(valid[a] and valid[b])
end)

test("curses count down after each song", function()
	local run, p = new_run()
	RunState.AddCurse(p, "Hidden", 2)
	RunState.AddCurse(p, "Shuffle", "boss")
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	Run.SongFinished(run, "P1", result(p))
	ok(RunState.HasCurse(p, "Hidden"))
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	local r = Run.SongFinished(run, "P1", result(p))
	T.same(r.cursesEnded, { "Hidden" })
	ok(RunState.HasCurse(p, "Shuffle"), "lasts until the boss")
end)

test("Reroll swaps the song for another at the same meter, once", function()
	local run, p = new_run()
	Powerups.Gain(p, "Reroll", 20)
	local node = Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	local before = Run.Song(run, "P1")
	local after = Run.UseReroll(run, "P1", POOL)
	ok(after)
	ok(after.id ~= before.id)
	eq(after.meter, before.meter)
	eq(Run.Song(run, "P1").id, after.id)
	eq(node.song.id, before.id, "the shared map is unchanged")
	ok(not RunState.HasPowerup(p, "Reroll"))
	eq(select(2, Run.UseReroll(run, "P1", POOL)), "not held")
end)

test("holding Scout lets the player see further", function()
	local run, p = new_run()
	local far = run.map.columns[4][1]
	eq(Run.Visibility(run, "P1", far).details, false)
	Powerups.Gain(p, "Scout", 45)
	eq(Run.Visibility(run, "P1", far).details, true)
end)

test("continuing after an interrupted song costs 2 hearts and can end the run", function()
	local run, p = new_run()
	RunState.StartSong(p)
	ok(Run.Resume(run, "P1"))
	eq(p.life, 8)
	RunState.Damage(p, 6)
	RunState.StartSong(p)
	Run.Resume(run, "P1")
	eq(Run.Outcome(run, "P1"), "lost")
end)

test("a run saved and loaded mid-way plays on exactly the same", function()
	local make = function(player, node)
		return result(player, { lost = (node.stage % 2), score = 0.9 + node.stage / 100 })
	end
	local run, p = new_run(2718)
	p.coins = 200
	-- play two songs and open a shop
	for _ = 1, 3 do
		local node = Run.Go(run, "P1", Run.Choices(run, "P1")[1])
		if Map.IsSong(node) then Run.SongFinished(run, "P1", make(p, node)) end
	end

	local loaded = assert(Save.Read(Save.Write(run)))
	T.same(loaded, run)

	local a = play_through(run, "P1", make)
	local b = play_through(loaded, "P1", make)
	T.same(b, a)
	T.same(loaded, run)
end)

test("two runs on one seed are identical", function()
	local make = function(player) return result(player) end
	local a = new_run(555)
	local b = new_run(555)
	play_through(a, "P1", make)
	play_through(b, "P1", make)
	T.same(a, b)
end)

-- -----------------------------------------------------------------------
-- Difficulty Dial down and the Drain twist

test("a song dialed down pays one tier less", function()
	local bonus = function(dial)
		local run, player = new_run(77)
		local node = assert(Run.Go(run, "P1", Run.Choices(run, "P1")[1]))
		player.armed.DifficultyDial = dial
		local report = Run.SongFinished(run, "P1", result(player))
		return report, node
	end
	local plain, node = bonus(nil)
	local dialed = bonus("down")
	local P = R.Payout
	eq(plain.payout.bonusPercent - dialed.payout.bonusPercent,
		P.TierBonusPercent[node.tier] - P.TierBonusPercent[P.TierDown[node.tier]])
	local found = false
	for _, f in ipairs(dialed.fired) do if f.id == "DifficultyDial" then found = true end end
	ok(found, "the dial shows as fired")
	eq(P.TierDown.hard, "normal")
	eq(P.TierDown.easy, "easy")
end)

-- The final boss's report for a Quick run whose boss is bossId, with a
-- heart lost on every song and Vampire held (it heals from max combo).
local boss_report = function(bossId, lifebar)
	for seed = 1, 200 do
		local run, player = new_run(seed, "quick", { lifebar = lifebar or "battery" })
		local per = RunState.Lifebars[player.lifebar].perHeart
		local boss
		for _, n in pairs(run.map.nodes) do if Map.IsFinalBoss(run.map, n) then boss = n end end
		if boss.boss == bossId then
			player.powerups = {}
			RunState.AddPowerup(player, "Vampire")
			local reports = play_through(run, "P1", function(p) return result(p, { lost = per }) end)
			return reports[#reports], player
		end
	end
	error("no seed with boss " .. bossId)
end

test("Drain on Battery: no healing after the boss song", function()
	local report = boss_report("Tornado")
	eq(report.healed, 0)
	local drained = false
	for _, f in ipairs(report.fired) do
		ok(f.id ~= "Vampire", "Vampire doesn't fire")
		if f.id == "Drain" then drained = true end
	end
	ok(drained, "Drain shows as fired")
end)

test("other bosses still heal after the song", function()
	local report = boss_report("Ghost")
	ok(report.healed > 0, "healed " .. tostring(report.healed))
end)
