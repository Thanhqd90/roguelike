-- Endless: a run built a cycle at a time (mini boss, mini boss, final
-- boss), until the hearts run out.
local T, sandbox = ...
local R = sandbox()
local Run, RunState, Map, Curses, BossFight, Rewards, Save, Achievements, Setup, SummaryView =
	R.Run, R.RunState, R.Map, R.Curses, R.BossFight, R.Rewards, R.Save, R.Achievements, R.Setup, R.SummaryView
local test, eq, ok = T.test, T.eq, T.ok

local POOL = T.songPool()

local new_run = function(extra)
	local o = { seed = 4242, mode = "endless", lifebar = "battery", songListVersion = 1,
		bandFloor = 9, bandCeiling = 11, songs = POOL, elites = true, startPowerup = false }
	for k, v in pairs(extra or {}) do o[k] = v end
	return Run.New(o)
end

local result = function(life, extra)
	local r = { score = 0.95, counts = { W1 = 300, W2 = 40, W3 = 5 }, maxCombo = 120, endCombo = 120,
		life = life, failed = false }
	for k, v in pairs(extra or {}) do r[k] = v end
	return r
end

-- Play on, a song or a shop at a time, until stage `upto` is cleared,
-- extending the map the way the map screen does. Returns the reports of
-- the songs played.
local play_to = function(run, upto, pool)
	local p = RunState.GetPlayer(run, "P1")
	local reports = {}
	while not p.outcome do
		local here = p.position and Map.Node(run.map, p.position)
		if here and here.stage and here.stage >= upto and Map.IsSong(here) then break end
		Run.Extend(run, pool or POOL)
		T.passRewards(R, run, "P1")
		local pick
		for _, id in ipairs(Run.Choices(run, "P1")) do
			local n = Map.Node(run.map, id)
			if not pick and (Map.IsSong(n) or n.kind == "shop") then pick = id end
		end
		assert(pick, "no song or shop to go to")
		Run.Go(run, "P1", pick)
		local node = Map.Node(run.map, pick)
		if Map.IsSong(node) then
			RunState.StartSong(p)
			reports[#reports + 1] = Run.SongFinished(run, "P1", result(p.maxLife))
		end
	end
	return reports, p
end

-- Go on to the next song and fail it.
local fail_next = function(run)
	local p = RunState.GetPlayer(run, "P1")
	while true do
		Run.Extend(run, POOL)
		T.passRewards(R, run, "P1")
		local pick
		for _, id in ipairs(Run.Choices(run, "P1")) do
			local n = Map.Node(run.map, id)
			if not pick and (Map.IsSong(n) or n.kind == "shop") then pick = id end
		end
		Run.Go(run, "P1", pick)
		if Map.IsSong(Map.Node(run.map, pick)) then
			RunState.StartSong(p)
			return Run.SongFinished(run, "P1", result(0, { failed = true }))
		end
	end
end

local bosses = function(map)
	local out = {}
	for _, st in ipairs(map.stretches) do out[#out + 1] = map.nodes[st.boss] end
	return out
end

-- -----------------------------------------------------------------------
-- the map

test("the first cycle: 12 stages, mini bosses on 4 and 8 and a boss on 12, and no final boss", function()
	local run = new_run()
	local map = run.map
	ok(map.endless)
	eq(map.cycles, 1)
	eq(#map.stretches, 3)
	eq(map.missing, 0)
	local b = bosses(map)
	eq(b[1].kind, "miniboss"); eq(b[1].stage, 4)
	eq(b[2].kind, "miniboss"); eq(b[2].stage, 8)
	eq(b[3].kind, "boss"); eq(b[3].stage, 12)
	for _, node in ipairs(b) do
		ok(not Map.IsFinalBoss(map, node), node.id .. " doesn't end the run")
		eq(node.growth, nil)
		eq(node.twist2, nil)
	end
	-- an extra heart, like Standard
	eq(RunState.GetPlayer(run, "P1").maxLife, RunState.GetPlayer(new_run({ mode = "standard" }), "P1").maxLife)
	-- Quick and Standard maps don't know about cycles
	local std = new_run({ mode = "standard" }).map
	ok(not std.endless and not std.cycles and not std.gen)
	for _, node in pairs(std.nodes) do ok(node.cycle == nil and node.growth == nil, node.id) end
end)

test("Extend waits for the last stretch, then adds a cycle that the last boss leads into", function()
	local run = new_run()
	eq(Run.Extend(run, POOL), false, "not before the run starts")
	play_to(run, 8)
	eq(Run.Extend(run, POOL), false, "not in the second stretch")
	local p = RunState.GetPlayer(run, "P1")
	-- into the third stretch
	T.passRewards(R, run, "P1")
	local next_id = Run.Choices(run, "P1")[1]
	Run.Go(run, "P1", next_id)
	eq(Map.Node(run.map, next_id).stretch, 3)
	eq(Run.Extend(run, POOL), true)
	eq(Run.Extend(run, POOL), false, "only once per cycle")
	local map = run.map
	eq(map.cycles, 2)
	eq(#map.stretches, 6)
	eq(map.missing, 0)
	local final = map.nodes[map.stretches[3].boss]
	local first = map.columns[map.stretches[4].firstColumn]
	T.same(final.next, first)
	local b = bosses(map)
	eq(b[4].stage, 16); eq(b[5].stage, 20); eq(b[6].stage, 24)
	eq(b[6].kind, "boss")
	-- every node id stays unique and stages count on
	local seen = {}
	for _, ids in ipairs(map.columns) do
		for _, id in ipairs(ids) do ok(not seen[id], id); seen[id] = true end
	end
	ok(p.position)
end)

test("later bosses grow; a final boss gets a second twist from the second cycle, mini bosses from the third", function()
	local run = new_run()
	local map = run.map
	local o = { seed = run.seed, mode = run.mode, band = run.band, songs = POOL }
	Map.AddCycle(map, o)
	Map.AddCycle(map, o)
	local b = bosses(map)
	eq(#b, 9)
	eq(b[4].growth, 1); eq(b[6].growth, 1); eq(b[9].growth, 2)
	eq(b[4].twist2, nil, "a mini boss in cycle 2 has one twist")
	ok(b[6].twist2, "a final boss in cycle 2 has two")
	ok(b[7].twist2 and b[9].twist2, "cycle 3: all of them")
	for _, node in ipairs({ b[6], b[7], b[8], b[9] }) do
		local own = Curses.TwistFor(node.boss)
		local extra = Curses.Twists[node.twist2]
		ok(extra.id ~= own.id, node.id .. " twists differ")
		ok(not (own.turn and extra.turn), node.id .. " one turn")
		ok(not (own.rate and extra.rate), node.id .. " one rate")
	end
	-- the same seed grows the same way
	local again = new_run()
	Map.AddCycle(again.map, o)
	eq(again.map.nodes[b[6].id].twist2, b[6].twist2)
	eq(again.map.nodes[b[6].id].song.id, b[6].song.id)
end)

test("a cycle avoids the songs of the cycle before, and a small pool still fills every node", function()
	-- plenty of songs at each meter: none comes back right away
	local big = T.songPool(30)
	local run = new_run({ songs = big })
	local o = { seed = run.seed, mode = run.mode, band = run.band, songs = big }
	Map.AddCycle(run.map, o)
	local by_cycle = { {}, {} }
	for _, node in pairs(run.map.nodes) do
		if node.song then by_cycle[node.cycle][node.song.id] = true end
	end
	for id in pairs(by_cycle[2]) do ok(not by_cycle[1][id], id .. " repeats right away") end
	-- with few songs, songs repeat rather than go missing
	local small = T.songPool(6)
	local s = new_run({ songs = small })
	eq(s.map.missing, 0)
	local so = { seed = s.seed, mode = s.mode, band = s.band, songs = small }
	for _ = 1, 3 do Map.AddCycle(s.map, so) end
	eq(s.map.missing, 0)
	for _, node in pairs(s.map.nodes) do
		if node.meter then ok(node.song, node.id .. " has a song") end
		-- bosses keep the band's top meter, repeating songs if they must
		if node.boss then eq(node.meter, 11, node.id) end
	end
end)

-- -----------------------------------------------------------------------
-- bosses and curses

test("two twists merge: rates multiply, the rest add up, and the text names both", function()
	local node = { boss = "DJRewind", twist2 = "Blackout", kind = "boss" }
	local t = Curses.NodeTwist(node)
	eq(t.name, "Tempo + Blackout")
	eq(t.rate, 1.1)
	eq(t.hiddenFinalSeconds, 12)
	T.same(t.combined, { "Tempo", "Blackout" })
	ok(Curses.Text(t, "battery"):find("1.1x") and Curses.Text(t, "battery"):find("final 12 seconds"))
	-- one twist: just the boss's
	eq(Curses.NodeTwist({ boss = "Ghost" }), Curses.TwistFor("Ghost"))
	eq(Curses.NodeTwist({ kind = "song" }), nil)
end)

-- (a final boss's attacks are usually already as close as they can be,
-- so it's a mini boss that shows the extra attacks)
test("a grown boss has more HP to knock out and throws more attacks", function()
	local base = { id = "1-1-3", kind = "miniboss", boss = "Ghost", tier = "miniboss" }
	local grown = { id = "1-1-3", kind = "miniboss", boss = "Ghost", tier = "miniboss", growth = 2 }
	local a = BossFight.Plan(7, base, 300)
	local b = BossFight.Plan(7, grown, 300)
	eq(a.hpShare, BossFight.HPShare.miniboss)
	eq(b.hpShare, BossFight.HPShare.miniboss + 2 * BossFight.GrowthHP)
	ok(#b.attacks > #a.attacks, #b.attacks .. " vs " .. #a.attacks)
	grown.growth = 10
	eq(BossFight.Plan(7, grown, 300).hpShare, BossFight.GrowthHPMax)
end)

test("beating a final boss doesn't end the run: it pays its reward and curses until the next final", function()
	local run = new_run()
	local reports, p = play_to(run, 12)
	local last = reports[#reports]
	eq(Map.Node(run.map, last.node).kind, "boss")
	eq(last.outcome, nil)
	eq(p.outcome, nil)
	ok(last.wave and last.cursed, "a wave curse")
	eq(Curses.Get(last.cursed).duration, "boss", "one of the curses that last until a boss")
	local held
	for _, c in ipairs(p.curses) do if c.id == last.cursed then held = c end end
	ok(held and held.untilFinal, "held until the next final")
	ok(Curses.HeldText(last.cursed, held, "battery"):find("until the next final boss") or
		not Curses.Text(Curses.Get(last.cursed), "battery"):find("until the next boss"))
	-- a mini boss doesn't end it
	local r2 = play_to(run, 16)
	ok(not r2[#r2].cursesEnded or #r2[#r2].cursesEnded == 0 or r2[#r2].cursesEnded[1] ~= last.cursed)
	local still = false
	for _, c in ipairs(p.curses) do if c.id == last.cursed then still = true end end
	ok(still, "kept through a mini boss")
	-- the next final boss ends it and casts the next one
	local r3 = play_to(run, 24)
	local fin = r3[#r3]
	eq(Map.Node(run.map, fin.node).stage, 24)
	ok(fin.wave)
	local ended = false
	for _, id in ipairs(fin.cursesEnded) do if id == last.cursed then ended = true end end
	ok(ended or fin.cursed == last.cursed, "the old wave curse ended")
	eq(run.map.cycles >= 2, true)
end)

test("the run ends only when the hearts run out", function()
	local run = new_run()
	local _, p = play_to(run, 12)
	eq(p.outcome, nil)
	local r = fail_next(run)
	eq(r.outcome, "lost")
	local s = Run.Summary(run, "P1")
	eq(s.stagesCleared, 12)
end)

-- -----------------------------------------------------------------------
-- Song Path, saves, records and setup

test("Song Path Endless: no curses or twists, and bosses still grow max hearts", function()
	local run = new_run({ rules = "songs" })
	local reports, p = play_to(run, 12)
	eq(p.outcome, nil)
	eq(#p.curses, 0)
	local o = { seed = run.seed, mode = run.mode, band = run.band, songs = POOL }
	Map.AddCycle(run.map, o)
	for _, node in ipairs(bosses(run.map)) do eq(node.twist2, nil); eq(node.boss, nil) end
	ok(reports[#reports].grew or p.maxLife == RunState.Lifebars.battery.cap, "the boss grew max life")
end)

test("an extended Endless run saves and loads", function()
	local run = new_run()
	play_to(run, 9)
	Run.Extend(run, POOL)
	ok(run.map.cycles >= 2)
	local back = Save.Read(Save.Write(run))
	ok(back, "read back")
	eq(back.map.cycles, run.map.cycles)
	ok(back.map.endless)
	eq(#back.map.stretches, #run.map.stretches)
	eq(Save.Write(back), Save.Write(run))
end)

test("the profile keeps the best Endless run, by style, and Deep End takes 25 stages", function()
	local progress = Achievements.NewProgress()
	local run = new_run()
	play_to(run, 12)
	local p = RunState.GetPlayer(run, "P1")
	fail_next(run)
	local earned = Achievements.Record(progress, run, "P1", "d")
	eq(progress.endless.full, 12)
	ok(run.endlessBest.new)
	for _, id in ipairs(earned) do ok(id ~= "DeepEnd") end
	local view = SummaryView.Build(run, "P1")
	local tile
	for _, t in ipairs(view.tiles or view.stats or {}) do if t.label == "STAGES CLEARED" then tile = t end end
	if tile then eq(tile.value, "12") end
	-- Deep End
	local a = Achievements.ById.DeepEnd
	ok(a.check(run, p, { stagesCleared = 25 }))
	ok(not a.check(new_run({ mode = "standard" }), p, { stagesCleared = 25 }))
end)

test("run setup has an Endless row that starts an Endless run with no heat", function()
	local s = Setup.New({ counts = { [9] = 20, [10] = 20, [11] = 20 }, loadouts = { "Standard" }, heats = { quick = 3, standard = 3 } })
	while Setup.Row(s) ~= "endless" do Setup.Input(s, "Down") end
	local a = Setup.Input(s, "Start")
	eq(a.go, "new")
	eq(a.mode, "endless")
	eq(a.heat, 0)
	eq(Setup.ModeNames.endless, "Endless")
end)
