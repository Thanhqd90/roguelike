local T, sandbox = ...
local R = sandbox()
local SummaryView, Run, RunState, Map, Seed = R.SummaryView, R.Run, R.RunState, R.Map, R.Seed
local test, eq, ok = T.test, T.eq, T.ok

local POOL = T.songPool()

local new_run = function(mode, seed)
	local run = Run.New({ seed = seed or 77, mode = mode or "quick", lifebar = "battery",
		songListVersion = 1, bandFloor = 9, bandCeiling = 11, songs = POOL })
	return run, RunState.GetPlayer(run, "P1")
end

-- Play to the end, taking the first choice; make(player, n) gives song n's result.
local play = function(run, make)
	local player = RunState.GetPlayer(run, "P1")
	local n = 0
	while not player.outcome do
		T.passRewards(R, run, "P1")
		local node = Run.Go(run, "P1", Run.Choices(run, "P1")[1])
		if Map.IsSong(node) then
			n = n + 1
			Run.SongFinished(run, "P1", make(player, n))
		end
	end
end

local clean = function(score)
	return function(player)
		return { score = score or 0.97, counts = { W1 = 400, W2 = 20 }, maxCombo = 420,
			endCombo = 420, life = player.life }
	end
end

test("a won Quick run", function()
	local run, player = new_run("quick")
	play(run, clean(0.9742))
	local v = SummaryView.Build(run, "P1")
	ok(v.won)
	eq(v.title, "RUN WON!")
	eq(v.kicker, "RUN COMPLETE")
	eq(v.subtitle, "Quick \194\183 Battery \194\183 5 stages")
	eq(v.seed, Seed.Format(Seed.Encode(77)))
	eq(v.runCode, RunState.RunCode(run))
	eq(#v.rows, 5)
	eq(v.tiles[3].value, "97.42%")
	eq(v.tiles[4].value, "5 of 5")
	eq(v.tiles[2].value, ("%d/%d"):format(player.life, player.maxLife))
	eq(v.rows[3].prefix, R.Curses.BossById[player.history[3].boss].name .. ": ")
	eq(v.rows[5].prefix, R.Curses.BossById[player.history[5].boss].name .. ": ")
	local leveled = false
	for _, r in ipairs(v.rows) do if r.hearts:find("level up", 1, true) then leveled = true end end
	ok(leveled, "a song that levelled up says so")
	eq(v.rows[1].plate, "Full Excellent Combo")
	ok(v.bosses:find("Bosses beaten: ", 1, true))
	eq(v.endedBy, nil)
end)

test("the song table adds up to coins earned", function()
	local run = new_run("standard")
	play(run, clean())
	local v = SummaryView.Build(run, "P1")
	local sum = 0
	for _, r in ipairs(v.rows) do sum = sum + tonumber(r.earned) end
	eq(v.total.earned, tostring(sum))
	eq(v.tiles[1].value, tostring(sum))
	eq(#v.rows, 10)
	local p = RunState.GetPlayer(run, "P1")
	eq(v.rows[4].prefix, R.Curses.BossById[p.history[4].boss].name .. ": ")
	eq(v.rows[7].prefix, R.Curses.BossById[p.history[7].boss].name .. ": ")
	ok(v.bosses:find("(mini)", 1, true))
end)

test("a lost run says where it ended", function()
	local run, player = new_run("quick")
	play(run, function(p, n)
		if n == 2 then
			return { score = 0.5, counts = { W1 = 100, Miss = 300 }, maxCombo = 20,
				endCombo = 0, life = 0, failed = true }
		end
		return clean()(p)
	end)
	eq(player.outcome, "lost")
	local v = SummaryView.Build(run, "P1")
	ok(not v.won)
	eq(v.title, "RUN OVER")
	eq(v.kicker, ("RUN ENDED \194\183 STAGE %d"):format(player.history[2].stage))
	eq(v.rows[2].plate, "Failed")
	ok(v.rows[2].failed)
	ok(v.endedBy:find(player.history[2].title, 1, true))
	eq(v.tiles[4].value, "1 of 5")
end)

test("hearts lost show as a negative number", function()
	local run = new_run("quick")
	play(run, function(p, n)
		return { score = 0.95, counts = { W1 = 400, Miss = 3 }, maxCombo = 200,
			endCombo = 200, life = p.life - 3 }
	end)
	local v = SummaryView.Build(run, "P1")
	eq(v.rows[1].hearts, "-3")
	eq(v.rows[1].heartsSign, -3)
end)

test("history keeps the newest run first and caps its length", function()
	local run = new_run("quick")
	play(run, clean())
	local e = SummaryView.HistoryEntry(run, "P1", "2026-12-18 21:40")
	eq(e.outcome, "won")
	eq(e.date, "2026-12-18 21:40")
	eq(e.runCode, RunState.RunCode(run))
	local h = {}
	for i = 1, SummaryView.HistoryMax + 5 do h = SummaryView.AddToHistory(h, { n = i }) end
	eq(#h, SummaryView.HistoryMax)
	eq(h[1].n, SummaryView.HistoryMax + 5)
	local h2 = SummaryView.AddToHistory(nil, e)
	eq(#h2, 1)
	-- the entry survives a save round trip
	local back = R.Save.Decode(R.Save.Encode(h2))
	eq(back[1].runCode, e.runCode)
	-- each song, briefly, for tuning
	local songs = RunState.GetPlayer(run, "P1").history
	eq(#back[1].songs, #songs)
	eq(back[1].songs[1].meter, songs[1].meter)
	eq(back[1].songs[1].kind, songs[1].kind)
	eq(back[1].songs[1].lost, songs[1].lost)
	eq(back[1].songs[1].title, nil, "no titles: the history stays small")
	eq(back[1].band.floor, run.band.floor)
end)

test("menu: a 2 by 2 grid (Retry, New Run / View Map, Main Menu); Back goes to the main menu", function()
	local view = SummaryView.New()
	eq(SummaryView.Selected(view), "retry")
	SummaryView.Input(view, "Right")
	eq(SummaryView.Selected(view), "new")
	SummaryView.Input(view, "Down")
	eq(SummaryView.Selected(view), "menu")
	SummaryView.Input(view, "Left")
	eq(SummaryView.Selected(view), "map")
	eq(SummaryView.Input(view, "Start").go, "map")
	SummaryView.Input(view, "Up")
	eq(SummaryView.Selected(view), "retry")
	SummaryView.Input(view, "Up")
	eq(SummaryView.Selected(view), "map", "Up from the top row wraps")
	for _, id in ipairs(SummaryView.Choices) do ok(SummaryView.ChoiceNames[id] and SummaryView.ChoiceHelp[id], id) end
	eq(SummaryView.Input(view, "Back").go, "menu")
	eq(SummaryView.Input(view, "Select"), nil)
end)

test("looking back at a finished run's map: Left and Right turn the stretches, Start goes back", function()
	local run, player = new_run("standard")
	play(run, clean())
	local MapView = R.MapView
	local view = MapView.New(run, "P1")
	MapView.StartViewing(view, run, "P1")
	local last = #run.map.stretches
	eq(view.stretch, last)
	eq(MapView.Layout(run, "P1", view.stretch).stretch, last)
	MapView.Input(view, run, "P1", "Left")
	eq(view.stretch, last - 1)
	eq(view.message, ("Stretch %d of %d \194\183 your path is marked"):format(last - 1, last))
	local layout = MapView.Layout(run, "P1", view.stretch)
	eq(layout.stretch, last - 1)
	-- the path through it shows as visited, the rest as passed
	local visited = 0
	for _, n in ipairs(layout.nodes) do
		ok(n.state == "visited" or n.state == "passed", n.state)
		if n.state == "visited" then visited = visited + 1 end
	end
	ok(visited > 0)
	for _ = 1, 5 do MapView.Input(view, run, "P1", "Left") end
	eq(view.stretch, 1)
	T.same(MapView.Input(view, run, "P1", "Start"), { go = "end" })
end)

test("retry keeps the seed, new run doesn't", function()
	local run = new_run("standard", 1234)
	local r = SummaryView.NextRun(run, "retry")
	eq(r.seed, Seed.Encode(1234))
	eq(r.mode, "standard")
	eq(r.lifebar, "battery")
	eq(r.bandFloor, 9)
	eq(r.bandCeiling, 11)
	eq(SummaryView.NextRun(run, "new").seed, nil)
end)

test("the final build lists Thick Skin and Focus after the power-ups", function()
	local run, player = new_run("quick")
	play(run, clean())
	player.thickSkin, player.focus = 2, 1
	local v = SummaryView.Build(run, "P1")
	local n = #player.powerups
	eq(#v.build, n + 2)
	T.same(v.build[n + 1], { name = "Thick Skin x2", rarity = "level" })
	T.same(v.build[n + 2], { name = "Focus", rarity = "level" })
	player.thickSkin, player.focus = 0, 0
	eq(#SummaryView.Build(run, "P1").build, n)
end)

test("the summary lists the packs the songs came from, with how many each gave", function()
	-- two packs: the second half of the pool moved to another pack
	local pool = {}
	for i, rec in ipairs(T.songPool()) do
		if i % 2 == 0 then
			rec.pack = "Other Pack"
			rec.id = rec.id:gsub("^Test Pack/", "Other Pack/")
		end
		pool[i] = rec
	end
	local run = Run.New({ seed = 77, mode = "quick", lifebar = "battery", songListVersion = 1,
		bandFloor = 9, bandCeiling = 11, songs = pool })
	play(run, clean())
	local v = SummaryView.Build(run, "P1")
	local total, names = 0, {}
	for _, p in ipairs(v.packs) do
		total = total + p.songs
		names[p.name] = true
		ok(p.songs > 0)
	end
	eq(total, #RunState.GetPlayer(run, "P1").history, "every song counted once")
	for name in pairs(names) do ok(name == "Test Pack" or name == "Other Pack", name) end
	eq(v.packs[1].name, RunState.GetPlayer(run, "P1").history[1].pack, "in the order first played")
	T.same(SummaryView.PackNames(run, "P1")[1], v.packs[1].name)
end)

test("a run saved before songs kept their pack gets it from the chart id", function()
	local run = new_run()
	play(run, clean())
	for _, h in ipairs(RunState.GetPlayer(run, "P1").history) do h.pack = nil end
	local v = SummaryView.Build(run, "P1")
	eq(#v.packs, 1)
	eq(v.packs[1].name, "Test Pack")
	eq(v.packs[1].songs, #RunState.GetPlayer(run, "P1").history)
end)

test("boss HP on the summary: knockouts of bosses fought, and parries", function()
	local run = new_run("quick")
	-- every song parries 3; only the final boss is knocked out
	play(run, function(player)
		local p = RunState.GetPlayer(run, "P1")
		local node = Map.Node(run.map, p.position)
		return { score = 0.97, counts = { W1 = 400, W2 = 20 }, maxCombo = 420, endCombo = 420, life = player.life,
			parried = 3, knockout = node.kind == "boss" }
	end)
	local v = SummaryView.Build(run, "P1")
	-- Quick: a mini boss and the final boss; parries count on bosses only
	eq(v.fights, "Knocked out 1 of 2 \194\183 6 parries")
	ok(v.bosses:find("K.O.", 1, true))
	-- no boss HP data (older saves, Song Path): no line
	local run2 = new_run("quick", 78)
	play(run2, clean())
	eq(SummaryView.Build(run2, "P1").fights, nil)
end)
