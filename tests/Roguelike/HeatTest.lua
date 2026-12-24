local T, sandbox = ...
local R = sandbox()
local Heat, Run, RunState, Shop, Curses, BossFight, Rewards, Achievements, Map, Setup =
	R.Heat, R.Run, R.RunState, R.Shop, R.Curses, R.BossFight, R.Rewards, R.Achievements, R.Map, R.Setup
local test, eq, ok = T.test, T.eq, T.ok

local POOL = T.songPool()

local new_run = function(heat, extra)
	local o = { seed = 99, mode = "quick", lifebar = "battery", songListVersion = 1,
		bandFloor = 9, bandCeiling = 11, songs = POOL, heat = heat }
	for k, v in pairs(extra or {}) do o[k] = v end
	local run = Run.New(o)
	return run, RunState.GetPlayer(run, "P1")
end

local play = function(run, make)
	local player = RunState.GetPlayer(run, "P1")
	while not player.outcome do
		T.passRewards(R, run, "P1")
		local node = Run.Go(run, "P1", Run.Choices(run, "P1")[1])
		if Map.IsSong(node) then
			RunState.StartSong(player)
			Run.SongFinished(run, "P1", make(player))
		end
	end
end

local clean = function(p)
	return { score = 0.97, counts = { W1 = 400, W2 = 20 }, maxCombo = 420, endCombo = 420, life = p.life }
end
local fail = function(p)
	return { score = 0.5, counts = { W1 = 100, Miss = 50 }, maxCombo = 10, endCombo = 0, life = 0, failed = true }
end

-- -----------------------------------------------------------------------
-- the run

test("a run keeps its heat, and so does its player; Song Path has none", function()
	local run, player = new_run(3)
	eq(run.heat, 3)
	eq(player.heat, 3)
	eq(new_run(nil).heat, 0, "default 0")
	eq(new_run(4, { rules = "songs" }).heat, 0, "Song Path has no heat")
	ok(not pcall(new_run, 6), "above the top")
	ok(not pcall(new_run, 1.5), "whole numbers only")
	eq(Heat.Of({}), 0, "a run saved before heat counts as 0")
end)

test("Heat 1: shops cost 15% more", function()
	local _, cold = new_run(0)
	local _, hot = new_run(1)
	eq(Shop.PricePercent(hot), Shop.PricePercent(cold) + 15)
	eq(Shop.Price(hot, 100), 115)
end)

test("Heat 2: every song throws 1 more attack", function()
	local _, cold = new_run(1)
	local _, hot = new_run(2)
	local node = { id = "3-1", kind = "song", tier = "normal" }
	local a = BossFight.Plan(7, node, 400, nil, BossFight.Tweaks(cold))
	local b = BossFight.Plan(7, node, 400, nil, BossFight.Tweaks(hot))
	eq(#b.attacks, #a.attacks + 1)
	T.same(BossFight.TweakNames(hot).hurts, { "Heat 2" })
	T.same(BossFight.TweakNames(cold).hurts, {}, "Heat 1 changes no attacks")
end)

test("Heat 3: Hard songs and elites curse twice as often", function()
	local hard = { kind = "song", tier = "hard" }
	local elite = { kind = "elite" }
	eq(Curses.ChanceFor(hard, 2), Curses.CastChance.hard)
	eq(Curses.ChanceFor(hard, 3), Curses.CastChance.hard * 2)
	eq(Curses.ChanceFor(elite, 3), math.min(1, Curses.CastChance.elite * 2))
	eq(Curses.ChanceFor({ kind = "song", tier = "easy" }, 5), 0, "Easy songs still never curse")
end)

test("Heat 4: start 1 heart lower, or at 90% on Gauge; the maximum stays", function()
	local _, b = new_run(4)
	eq(b.life, RunState.Lifebars.battery.start - 1)
	eq(b.maxLife, RunState.Lifebars.battery.start)
	local _, g = new_run(4, { lifebar = "gauge" })
	eq(g.life, 900)
	eq(g.maxLife, 1000)
	local _, tank = new_run(4, { loadout = "Tank" })
	eq(tank.life, tank.maxLife - 1, "a loadout's hearts first, then the heat")
	local _, cool = new_run(3)
	eq(cool.life, cool.maxLife)
end)

test("Heat 5: bosses' attacks last longer, and rest stops heal 1 heart", function()
	local _, cold = new_run(4)
	local _, hot = new_run(5)
	local boss = { id = "9-1", kind = "boss", boss = "Ghost" }
	local a = BossFight.Plan(3, boss, 400, nil, BossFight.Tweaks(cold))
	local b = BossFight.Plan(3, boss, 400, nil, BossFight.Tweaks(hot))
	-- the average planned length (a longer plan can fit one attack fewer)
	local span = function(p)
		local total = 0
		for _, x in ipairs(p.attacks) do total = total + x.seconds end
		return total / #p.attacks
	end
	ok(span(b) > span(a) * 1.15, ("boss attacks %.2f s against %.2f s on average"):format(span(b), span(a)))
	-- a regular song's attacks don't change
	local song = { id = "3-1", kind = "song", tier = "hard" }
	eq(span(BossFight.Plan(3, song, 400, nil, BossFight.Tweaks(hot))),
		span(BossFight.Plan(3, song, 400, nil, BossFight.Tweaks(cold))))

	eq(Heat.RestHealFor(cold), RunState.HeartAmounts.restHeal)
	eq(Heat.RestHealFor(hot), 1)
	local run, player = new_run(5)
	T.passRewards(R, run, "P1")
	player.life = 1
	Rewards.OfferRest(run, "P1", "2-4")
	Rewards.Take(run, "P1", 1)
	eq(player.life, 2, "rested 1 heart")
end)

test("Describe: the level's own rule in full, the rest in a few words", function()
	eq(Heat.Describe(0, "battery"), "")
	eq(Heat.Describe(1, "battery"), "Shops cost 15% more.")
	eq(Heat.Describe(4, "gauge"), "Start at 90%. Also: shops +15%, +1 attack a song, twice the curses.")
	eq(Heat.Label(0), "")
	eq(Heat.Label(3), "Heat 3")
end)

-- -----------------------------------------------------------------------
-- unlocking

test("a win at the highest heat unlocks the next, per mode, up to 5", function()
	local progress = Achievements.NewProgress()
	local won = { mode = "quick", heat = 0 }
	eq(Heat.Record(progress, won, true), 1)
	eq(Heat.Unlocked(progress, "quick"), 1)
	eq(Heat.Unlocked(progress, "standard"), 0, "Standard has its own ladder")
	eq(Heat.Record(progress, { mode = "quick", heat = 0 }, true), nil, "a win below the top unlocks nothing")
	eq(Heat.Record(progress, { mode = "quick", heat = 1 }, false), nil, "a loss unlocks nothing")
	progress.heat.quick = 5
	eq(Heat.Record(progress, { mode = "quick", heat = 5 }, true), nil, "5 is the top")
	eq(Heat.Record(progress, { mode = "standard", heat = 0, rules = "songs" }, true), nil, "Song Path has no heat")
	eq(Heat.For(progress, "quick", 3), 3)
	eq(Heat.For(progress, "standard", 3), 0)
	eq(Heat.Unlocked({ heat = { quick = 9 } }, "quick"), 5, "a bad file can't go past the top")
end)

test("a won run's achievements record unlocks the next heat; a seeded run doesn't", function()
	local progress = Achievements.NewProgress()
	local run = new_run(0)
	play(run, clean)
	Achievements.Record(progress, run, "P1")
	eq(run.heatUnlocked, 1)
	eq(progress.heat.quick, 1)

	local lost = new_run(1, { seed = 5 })
	play(lost, fail)
	Achievements.Record(progress, lost, "P1")
	eq(lost.heatUnlocked, nil)

	local seeded = new_run(1, { seeded = true })
	play(seeded, clean)
	Achievements.Record(progress, seeded, "P1")
	eq(seeded.heatUnlocked, nil)
	eq(progress.heat.quick, 1)
end)

-- -----------------------------------------------------------------------
-- setup

local COUNTS = { [9] = 18, [10] = 14, [11] = 17 }
local new_setup = function(extra)
	local o = { pn = "P1", counts = COUNTS }
	for k, v in pairs(extra or {}) do o[k] = v end
	return Setup.New(o)
end
local row_index = function(s, id)
	for i, r in ipairs(Setup.Rows(s)) do if r == id then return i end end
end

test("setup: a Heat row under Loadout, none for Song Path", function()
	local s = new_setup()
	eq(Setup.Rows(s)[row_index(s, "loadout") + 1], "heat")
	eq(row_index(new_setup({ rules = "songs" }), "heat"), nil)
end)

test("setup: heat starts at the highest unlocked, and each mode plays at most its own", function()
	local s = new_setup({ heats = { quick = 3, standard = 1 } })
	eq(s.heat, 3)
	eq(Setup.HeatFor(s, "quick"), 3)
	eq(Setup.HeatFor(s, "standard"), 1)
	s.index = row_index(s, "heat")
	Setup.Input(s, "Right")
	eq(s.heat, 0, "Right past the top goes round to 0")
	Setup.Input(s, "Left")
	eq(s.heat, 3)
	Setup.Input(s, "Left")
	eq(s.heat, 2)
	s.index = row_index(s, "quick")
	local action = Setup.Input(s, "Start")
	eq(action.go, "new")
	eq(action.heat, 2)
	eq(new_setup({ heats = { quick = 3 }, heat = 1 }).heat, 1, "the last run's heat")
	eq(new_setup({ rules = "songs", heats = { quick = 3 } }).heat, 3)
	eq(Setup.HeatFor(new_setup({ rules = "songs", heats = { quick = 3 } }), "quick"), 0, "Song Path plays without")
	local none = new_setup()
	none.index = row_index(none, "heat")
	Setup.Input(none, "Right")
	eq(none.heat, 0, "nothing unlocked: nothing to choose")
end)
