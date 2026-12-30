local T, sandbox = ...
local R = sandbox()
local Run, RunState, Powerups, Map, Save = R.Run, R.RunState, R.Powerups, R.Map, R.Save
local test, eq, ok = T.test, T.eq, T.ok

local POOL = T.songPool()

local new_run = function(seed, mode, extra)
	local o = { seed = seed or 314, mode = mode or "standard", lifebar = "battery", songListVersion = 1,
		bandFloor = 9, bandCeiling = 11, songs = POOL, elites = true }
	for k, v in pairs(extra or {}) do o[k] = v end
	if o.startPowerup == nil then o.startPowerup = false end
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
		T.passRewards(R, run, pn)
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
	eq(#run.powerupPool, 26)
	eq(#p.powerups, 0)
	eq(run.map.missing, 0)
end)

test("Quick starts with 30 coins and a common power-up", function()
	local _, p = new_run(1, "quick", { startPowerup = true })
	eq(p.coins, 30)
	eq(#p.powerups, 1)
	eq(Powerups.Get(p.powerups[1].id).rarity, "common")
	eq(p.powerups[1].paid, 0)
end)

test("Standard starts with a free common power-up too; Song Path with none", function()
	local _, p = new_run(1, "standard", { startPowerup = true })
	eq(#p.powerups, 1)
	eq(Powerups.Get(p.powerups[1].id).rarity, "common")
	eq(p.powerups[1].paid, 0)
	local _, sp = new_run(1, "standard", { startPowerup = true, rules = "songs" })
	eq(#sp.powerups, 0)
end)

test("Go only moves to a next node", function()
	local run = new_run()
	local first = Run.Choices(run, "P1")
	eq(select(2, Run.Go(run, "P1", run.map.stretches[1].boss)), "not next")
	ok(Run.Go(run, "P1", first[1]))
	eq(Run.Node(run, "P1").id, first[1])
end)

test("a clean Standard run is won after 10 songs", function()
	local run, p = new_run()
	local reports = play_through(run, "P1", function(player) return result(player) end)
	eq(p.outcome, "won")
	eq(#reports, 10)
	eq(reports[10].outcome, "won")
	eq(p.bossesBeaten, 3)
	ok(p.levelUps >= 2, "levels gained: " .. p.levelUps)
	local s = Run.Summary(run, "P1")
	eq(s.stagesCleared, 10)
	eq(#s.bossesBeaten, 3)
	ok(s.bossesBeaten[1].mini)
	ok(s.bossesBeaten[2].mini)
	ok(not s.bossesBeaten[3].mini)
	-- every song paid and earned XP; coins held include skipped rewards
	for _, h in ipairs(s.songs) do ok(h.coins > 0); ok(h.xp > 0) end
	for _, r in ipairs(reports) do ok(r.xp and r.xp.gained > 0) end
	ok(p.coins >= s.coinsEarned)
end)

test("a song's coins follow the payout rules", function()
	local run, p = new_run()
	local node = Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	-- 97%, FEC, on Battery, Hard: 18 x 1.5 x (1 + 0.3 + 0.1) = 37.8
	node.tier = "hard"
	local r = Run.SongFinished(run, "P1", result(p, { meter = 9 }))
	eq(r.plate, "fec")
	eq(r.payout.bonusPercent, 40)
	eq(r.payout.coins, 37)
	eq(p.coins, 37)
	eq(p.history[1].coins, 37)
	eq(p.history[1].stage, node.stage)
end)

test("life comes from the engine, and running out loses the run", function()
	local run, p = new_run()
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	local r = Run.SongFinished(run, "P1", result(p, { lost = 2, counts = { W1 = 400, Miss = 2 } }))
	eq(p.life, 3)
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

test("Phoenix replays a run-ending fail at 2 hearts, once", function()
	local run, p = new_run()
	Powerups.Gain(p, "Phoenix", 0)
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	local r = Run.SongFinished(run, "P1", result(p, { life = 0, failed = true }))
	ok(r.replay)
	eq(p.life, 2)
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
	local r = Run.SongFinished(run, "P1", result(p, { lost = 3, maxCombo = 250, meter = 9 }))
	eq(r.healed, 2)
	eq(p.life, 4)
	-- 40 + 29 = 69 saved -> +10 (capped)
	eq(r.interest, 10)
	eq(p.coins, 79)
	eq(p.history[1].coins, 39)
end)

test("beating the mini boss earns big XP and offers an uncommon reward", function()
	local run, p = new_run()
	local reports = {}
	repeat
		T.passRewards(R, run, "P1")
		local node = Run.Go(run, "P1", Run.Choices(run, "P1")[1])
		if Map.IsSong(node) then reports[#reports + 1] = Run.SongFinished(run, "P1", result(p, { lost = node.kind == "miniboss" and 2 or 0 })) end
	until node.kind == "miniboss"
	local last = reports[#reports]
	local mini = false
	for _, part in ipairs(last.xp.parts) do if part[1] == "Mini boss" then mini = part[2] end end
	eq(mini, 20)
	-- a level up (if any) comes first, then the boss's reward
	local kinds = {}
	for _, r in ipairs(p.rewards) do kinds[#kinds + 1] = r.kind end
	eq(kinds[#kinds], "miniboss")
	if last.levelUp then eq(kinds[1], "level") end
	eq(select(2, Run.Go(run, "P1", Run.Choices(run, "P1")[1])), "reward waiting")
	eq(RunState.Band(run, p), 9, "the band stays the same after a boss")
	-- Standard: the mini boss opened a 6th slot, and the results say so
	eq(RunState.Slots(p), 6)
	local said = false
	for _, f in ipairs(last.fired) do if f.id == "Slot" then said = f.text end end
	eq(said, "New slot: you can hold 6 power-ups")
	eq(p.history[#p.history].slot, 6)
end)

test("a Quick mini boss opens no slot", function()
	local run, p = new_run(314, "quick")
	repeat
		T.passRewards(R, run, "P1")
		local node = Run.Go(run, "P1", Run.Choices(run, "P1")[1])
		if Map.IsSong(node) then Run.SongFinished(run, "P1", result(p, {})) end
	until node.kind == "miniboss"
	eq(RunState.Slots(p), 5)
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

test("Shield on Battery: the first heart lost in a song is blocked", function()
	local run, p = new_run()
	Powerups.Gain(p, "Shield", 0)
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	eq(Run.SongMods(run, "P1").shield, 1)
	-- the engine side: the meter had a spare life, and SongResult took it off
	local res = R.SongResult.FromStats({ percent = 0.95, counts = { W1 = 300, Miss = 2 }, lives = 3, startLives = 4, shield = 1,
		rules = RunState.LifeRules("battery", {}) })
	eq(res.life, 3, "2 Misses cost 1 heart")
	eq(res.shielded, true)
	local r = Run.SongFinished(run, "P1", res)
	eq(p.life, 3)
	local seen = false
	for _, f in ipairs(r.fired) do if f.id == "Shield" then seen = true end end
	ok(seen, "the results show the Shield")
end)

test("Shield on Battery: a clean song doesn't use it", function()
	local res = R.SongResult.FromStats({ percent = 0.99, counts = { W1 = 300 }, lives = 5, startLives = 4, shield = 1 })
	eq(res.life, 4)
	eq(res.shielded, nil)
end)

test("Shield on Gauge gives back the first 5% lost after the song", function()
	local run, p = new_run(314, "standard", { lifebar = "gauge" })
	Powerups.Gain(p, "Shield", 0)
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	eq(Run.SongMods(run, "P1").shield, 0, "no spare life on Gauge")
	p.life = 800
	Run.SongFinished(run, "P1", result(p, { lost = 120 }))
	eq(p.life, 730)
end)

test("Brittle makes Greats cost a heart; Soft Step cancels it", function()
	local run, p = new_run()
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	R.Curses.Add(p, "Brittle")
	local mods = Run.SongMods(run, "P1")
	eq(mods.brittle, true)
	eq(mods.lifeRules.W3, 1)
	Powerups.Gain(p, "SoftStep", 0)
	mods = Run.SongMods(run, "P1")
	eq(mods.brittle, false)
	eq(mods.softStep, false)
	eq(mods.lifeRules.W3, 0)
	eq(mods.lifeRules.W4, 1)
	R.Curses.Remove(p, "Brittle")
	eq(Run.SongMods(run, "P1").lifeRules.W4, 0, "Soft Step alone frees Decents")
end)

test("Grip frees dropped holds", function()
	local run, p = new_run()
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	Powerups.Gain(p, "Grip", 0)
	eq(Run.SongMods(run, "P1").lifeRules.LetGo, 0)
	eq(R.SongResult.ExpectedLives(4, { W1 = 10 }, 3, Run.SongMods(run, "P1").lifeRules), 4)
end)

test("Heavy Heart stops power-ups healing until the boss", function()
	local run, p = new_run()
	Powerups.Gain(p, "Mender", 0)
	R.Curses.Add(p, "HeavyHeart")
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	local r = Run.SongFinished(run, "P1", result(p, { lost = 2 }))
	eq(r.healed, 0)
	eq(p.life, 3)
end)

test("clearing Hard songs and elites can curse, one curse at a time", function()
	local cursed, runs = 0, 0
	for seed = 1, 60 do
		local run, p = new_run(seed)
		while not p.outcome do
			T.passRewards(R, run, "P1")
			-- the riskiest choice: an elite, else a Hard song
			local choices, pick = Run.Choices(run, "P1"), nil
			for _, id in ipairs(choices) do
				local n = run.map.nodes[id]
				if n.kind == "elite" or (n.tier == "hard" and not pick) then pick = id end
			end
			local node = Run.Go(run, "P1", pick or choices[1])
			if Map.IsSong(node) then
				local before = #p.curses
				local r = Run.SongFinished(run, "P1", result(p))
				ok(#p.curses <= 1, "never two curses")
				if r.cursed then
					cursed = cursed + 1
					eq(before - #r.cursesEnded, 0, "only when none was held (or the last one just ended)")
					ok(node.kind == "elite" or node.tier == "hard", "only Hard songs and elites")
				end
			end
		end
		runs = runs + 1
	end
	ok(cursed > 0, "some runs got cursed")
end)

test("armed power-ups work once per stretch and recharge after the boss", function()
	local run, p = new_run()
	Powerups.Gain(p, "MineSweeper", 20)
	local armed_on = {}
	while not p.outcome do
		T.passRewards(R, run, "P1")
		local node = Run.Go(run, "P1", Run.Choices(run, "P1")[1])
		if Map.IsSong(node) then
			if Powerups.Arm(p, "MineSweeper", true) then armed_on[#armed_on + 1] = node.stage end
			eq(Run.SongMods(run, "P1").noMines, p.armed.MineSweeper == true)
			Run.SongFinished(run, "P1", result(p))
		end
	end
	-- stage 1 (stretch 1), then recharged after each mini boss: stages 5 and 8
	T.same(armed_on, { 1, 5, 8 })
end)

test("used on the boss song, it's ready again straight after", function()
	local run, p = new_run()
	Powerups.Gain(p, "MineSweeper", 20)
	repeat
		T.passRewards(R, run, "P1")
		local node = Run.Go(run, "P1", Run.Choices(run, "P1")[1])
		if Map.IsSong(node) then
			if node.kind == "miniboss" then ok(Powerups.Arm(p, "MineSweeper", true)) end
			Run.SongFinished(run, "P1", result(p))
		end
	until node.kind == "miniboss"
	ok(Powerups.CanArm(p, "MineSweeper"))
end)

test("curses and armed power-ups combine in the song's mods", function()
	local run, p = new_run()
	R.Curses.Add(p, "Drunk")
	Powerups.Gain(p, "MineSweeper", 20)
	Powerups.Arm(p, "MineSweeper", true)
	local mods = Run.SongMods(run, "P1")
	ok(mods.drunk and mods.noMines)
	eq(mods.shuffle, false)
	eq(mods.hidden, false)
end)

test("a boss song carries its twist; other songs don't", function()
	for _, boss in ipairs(R.Curses.BossIds) do
		local run, p = new_run(1, "standard", { bosses = { boss } })
		p.position = run.map.columns[1][1]
		eq(Run.SongMods(run, "P1").twist, nil)

		p.position = run.map.stretches[1].boss
		local mods = Run.SongMods(run, "P1")
		eq(mods.twist, R.Curses.TwistFor(boss).id)
		if boss == "Ghost" then eq(mods.hiddenFinalSeconds, 12) end
		if boss == "Tornado" then eq(mods.halfHeal, true) end
		if boss == "DJRewind" then T.near(mods.rate, 1.1, 1e-9) end
		if boss == "Perfectionist" then eq(mods.brittle, true); eq(mods.lifeRules.W3, 1) end
		if boss == "MirrorTwins" then eq(mods.turn, "Mirror") end
		if boss == "CaptainSwell" then eq(mods.tipsy, 0.5) end
		if boss == "Jester" then
			ok(mods.turn == "Left" or mods.turn == "Right")
			eq(Run.SongMods(run, "P1").turn, mods.turn, "the seed picks the same turn every time")
		end
	end
end)

test("the version 1 bosses are dealt out by default", function()
	local run = new_run()
	local a = run.map.nodes[run.map.stretches[1].boss].boss
	local b = run.map.nodes[run.map.stretches[2].boss].boss
	ok(a ~= b, "no boss twice in a run")
	local valid = {}
	for _, id in ipairs(R.Curses.BossIds) do valid[id] = true end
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

test("continuing after an interrupted song costs 1 heart and can end the run", function()
	local run, p = new_run()
	RunState.StartSong(p)
	ok(Run.Resume(run, "P1"))
	eq(p.life, 4)
	RunState.Damage(p, 3)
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

test("Drain on Battery: half the healing after the boss song, rounded up", function()
	local plain = boss_report("Ghost")
	local report = boss_report("Tornado")
	ok(plain.healed >= 1, "Vampire heals after other bosses: " .. tostring(plain.healed))
	eq(report.healed, math.ceil(plain.healed / 2))
	local drained = false
	for _, f in ipairs(report.fired) do
		if f.id == "Drain" then drained = true end
	end
	eq(drained, report.healed < plain.healed, "Drain shows as fired when it took something")
end)

test("other bosses still heal after the song", function()
	local report = boss_report("Ghost")
	ok(report.healed > 0, "healed " .. tostring(report.healed))
end)

test("Soft Step sits out boss songs, so The Perfectionist's Brittle still bites", function()
	local run, p = new_run(1, "standard", { bosses = { "Perfectionist" } })
	Powerups.Gain(p, "SoftStep", 0)
	p.position = run.map.columns[1][1]
	eq(Run.SongMods(run, "P1").lifeRules.W4, 0, "Decents free on a normal song")
	p.position = run.map.stretches[1].boss
	local mods = Run.SongMods(run, "P1")
	eq(mods.softStep, false)
	eq(mods.brittle, true)
	eq(mods.lifeRules.W3, 1)
	eq(mods.lifeRules.W4, 1)
end)

test("a picked final boss: the run keeps it and its final fight is that boss; Song Path ignores it", function()
	local Curses = R.Curses
	local pick = Curses.BossIds[#Curses.BossIds]
	local run = R.Run.New({ seed = 77, mode = "standard", lifebar = "gauge", songListVersion = 1,
		songs = T.songPool(), finalBoss = pick })
	eq(run.finalBoss, pick)
	for _, node in pairs(run.map.nodes) do
		if node.kind == "boss" then eq(node.boss, pick) end
		if node.kind == "miniboss" then ok(node.boss ~= pick, "mini bosses are others") end
	end
	local songs = R.Run.New({ seed = 77, mode = "quick", lifebar = "gauge", songListVersion = 1,
		songs = T.songPool(), rules = "songs", finalBoss = pick })
	eq(songs.finalBoss, nil)
	ok(not pcall(R.Run.New, { seed = 1, mode = "quick", lifebar = "gauge", songListVersion = 1,
		songs = T.songPool(), finalBoss = "Nobody" }), "an unknown boss is refused")
end)

test("a knocked-out mini boss: a rare reward, KNOCKED OUT on the results, K.O. on the summary and in the collection", function()
	local run, p = new_run()
	local report
	repeat
		T.passRewards(R, run, "P1")
		local node = Run.Go(run, "P1", Run.Choices(run, "P1")[1])
		if Map.IsSong(node) then
			local r = result(p)
			-- a knockout only counts on a boss
			r.knockout = true
			report = Run.SongFinished(run, "P1", r)
			if node.kind ~= "miniboss" then ok(not report.knockout, "not a boss: no knockout") end
		end
	until node.kind == "miniboss"
	ok(report.knockout)
	eq(p.history[#p.history].knockout, true)
	local reward = p.rewards[#p.rewards]
	eq(reward.kind, "miniboss")
	ok(reward.knockout)
	for _, id in ipairs(reward.choices) do eq(R.Powerups.Get(id).rarity, "rare") end
	eq(R.ResultsView.Summary(run, "P1", report).heading, "MINI BOSS \194\183 KNOCKED OUT")
	local bosses = Run.Summary(run, "P1").bossesBeaten
	ok(bosses[1].knockout)
	local progress = {}
	p.outcome = "lost"
	ok(R.Collection.Record(progress, run, "P1"))
	eq(R.Collection.Of(progress).knockouts[bosses[1].id], 1)
	eq(R.Collection.Of(progress).beaten[bosses[1].id], 1)
end)

test("a mini boss beaten without a knockout: an uncommon reward, BEATEN", function()
	local run, p = new_run()
	local report
	repeat
		T.passRewards(R, run, "P1")
		local node = Run.Go(run, "P1", Run.Choices(run, "P1")[1])
		if Map.IsSong(node) then report = Run.SongFinished(run, "P1", result(p)) end
	until node.kind == "miniboss"
	ok(not report.knockout)
	ok(not p.rewards[#p.rewards].knockout)
	eq(R.ResultsView.Summary(run, "P1", report).heading, "MINI BOSS \194\183 BEATEN")
end)

test("Lifeline: the song's mods carry it, Heavy Heart takes it away, and the results say what it healed", function()
	local run, p = new_run()
	Powerups.Gain(p, "Lifeline", 0)
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	T.same(Run.SongMods(run, "P1").lifeline, { heal = 2 })
	RunState.AddCurse(p, "HeavyHeart", 2)
	eq(Run.SongMods(run, "P1").lifeline, nil)
	RunState.RemoveCurse(p, "HeavyHeart")
	-- the engine side: 4 hearts, 3 Misses (3 hearts), Lifeline +2 at the last one
	local res = R.SongResult.FromStats({ percent = 0.9, counts = { W1 = 300, Miss = 3 }, lives = 3, startLives = 4,
		lifeline = 2, rules = RunState.LifeRules("battery", {}) })
	eq(res.life, 3)
	eq(res.lifeline, 2)
	local r = Run.SongFinished(run, "P1", res)
	local line
	for _, f in ipairs(r.fired) do if f.id == "Lifeline" then line = f.text end end
	eq(line, "Lifeline: +2 hearts in the song")
end)

test("the Sudden curse moves Sudden's line out too", function()
	local run, p = new_run()
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	eq(Run.SongMods(run, "P1").suddenOffset, nil)
	RunState.AddCurse(p, "Sudden", 2)
	eq(Run.SongMods(run, "P1").suddenOffset, R.BossFight.SuddenOffset)
end)

test("auras reach the song's mods on elites and final bosses, and take an effect slot", function()
	local run, p = new_run()
	local elite, mini, final
	for id, node in pairs(run.map.nodes) do
		if node.kind == "elite" then elite = id end
		if node.kind == "miniboss" then mini = id end
		if node.kind == "boss" then final = id end
	end
	ok(elite, "the map has an elite")
	local mods_at = function(id) p.position = id; return Run.SongMods(run, "P1") end
	local saved = p.position
	local em = mods_at(elite)
	ok(em.aura and R.Curses.Auras[em.aura.id], "the elite's aura")
	eq(R.BossFight.OtherEffects(em), 1)
	eq(mods_at(mini).aura, nil)
	eq(mods_at(final).aura, R.Curses.NodeAura(run.map.nodes[final], run.seed))
	p.position = saved
end)

test("the run history keeps each song's attack log and boss", function()
	local run, p = new_run()
	Run.Go(run, "P1", Run.Choices(run, "P1")[1])
	local log = { { kind = "Brake", clean = false, taps = 30, w1 = 10, off = 12, miss = 2, paired = true } }
	local res = result(p)
	res.attackLog = log
	Run.SongFinished(run, "P1", res)
	T.same(p.history[#p.history].attacks, log)
	local songs = R.SummaryView.HistorySongs(run, "P1")
	T.same(songs[#songs].attacks, log)
	-- a song with no attacks keeps none
	local run2, p2 = new_run()
	Run.Go(run2, "P1", Run.Choices(run2, "P1")[1])
	res = result(p2)
	res.attackLog = {}
	Run.SongFinished(run2, "P1", res)
	eq(p2.history[#p2.history].attacks, nil)
end)
