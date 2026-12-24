-- The collection: what a profile has come across, and the screen that shows it.
local T, sandbox = ...
local R = sandbox()
local Collection, CollectionView, Run, RunState, Map, Shop, Curses, Events, Achievements, Powerups =
	R.Collection, R.CollectionView, R.Run, R.RunState, R.Map, R.Shop, R.Curses, R.Events, R.Achievements, R.Powerups
local test, eq, ok = T.test, T.eq, T.ok

local POOL = T.songPool(20)

local new_run = function(extra)
	local o = { seed = 4242, mode = "quick", lifebar = "battery", songListVersion = 1,
		bandFloor = 9, bandCeiling = 11, songs = POOL }
	for k, v in pairs(extra or {}) do o[k] = v end
	local run = Run.New(o)
	return run, RunState.GetPlayer(run, "P1")
end

local result = function(p)
	return { score = 0.97, counts = { W1 = 400, W2 = 20 }, maxCombo = 120, endCombo = 120,
		life = p.life, failed = false }
end

-- Play the whole run, taking the first song on offer (or walking through
-- a shop when there's no song).
local play_through = function(run)
	local p = RunState.GetPlayer(run, "P1")
	local guard = 0
	while not p.outcome do
		guard = guard + 1
		assert(guard < 40, "the run never ends")
		T.passRewards(R, run, "P1")
		local pick
		for _, id in ipairs(Run.Choices(run, "P1")) do
			if not pick and Map.IsSong(Map.Node(run.map, id)) then pick = id end
		end
		local choices = Run.Choices(run, "P1")
		local node = assert(Run.Go(run, "P1", pick or choices[1]))
		if Map.IsSong(node) then
			RunState.StartSong(p)
			Run.SongFinished(run, "P1", result(p))
		end
	end
	return p
end

local count_keys = function(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

-- -----------------------------------------------------------------------
-- during a run

test("See and Took mark entries once, and flag something new", function()
	local p = {}
	Collection.See(p, "bosses", "Static")
	ok(p.seen.bosses.Static and p.seenNew)
	p.seenNew = nil
	Collection.See(p, "bosses", "Static")
	eq(p.seenNew, nil, "seeing it again isn't new")
	Collection.See(p, "events", nil)
	eq(p.seenNew, nil, "nil is ignored")
	Collection.Took(p, "Grip")
	ok(p.seen.powerups.Grip and p.seen.taken.Grip and p.seenNew)
	T.raises(function() Collection.See(p, "hats", "x") end)
end)

test("shops, rewards, events, curses and bosses all fill it in", function()
	local run, p = new_run()
	local shop_node
	for _, n in pairs(run.map.nodes) do if n.kind == "shop" and not shop_node then shop_node = n end end
	local shop = Shop.Open(run, "P1", shop_node.id)
	for _, o in ipairs(shop.offers) do
		if o then ok(p.seen.powerups[o.id], "shop offer " .. o.id) end
	end

	local reward = R.Rewards.Offer(run, "P1", "elite", "test")
	for _, id in ipairs(reward.choices) do ok(p.seen.powerups[id], "reward " .. id) end

	Curses.Add(p, Curses.List[1].id)
	ok(p.seen.curses[Curses.List[1].id])

	shop_node.kind, shop_node.event = "event", "Merchant"
	Events.Open(run, "P1", shop_node.id)
	ok(p.seen.events.Merchant)
	p.rewards = {} -- opened by hand, away from the player: drop it

	Powerups.Gain(p, "Grip")
	ok(p.seen.taken.Grip)

	play_through(run)
	local bosses = 0
	for _, n in pairs(run.map.nodes) do if n.boss and p.seen.bosses[n.boss] then bosses = bosses + 1 end end
	eq(bosses, 2, "Quick reaches both of its bosses")
end)

-- -----------------------------------------------------------------------
-- the profile

test("Merge only adds, clears the new flag, and says when anything was new", function()
	local run, p = new_run()
	local progress = Achievements.NewProgress()
	Collection.See(p, "events", "Merchant")
	ok(Collection.Pending(run))
	eq(Collection.Merge(progress, run), true)
	eq(Collection.Pending(run), false)
	eq(Collection.Merge(progress, run), false, "nothing new the second time")
	ok(progress.collection.seen.events.Merchant)
	-- a later run that never saw it doesn't take it away
	local run2 = new_run({ seed = 5 })
	Collection.Merge(progress, run2)
	ok(progress.collection.seen.events.Merchant)
end)

test("Record adds the counts once per run, and wins only when the run is won", function()
	local run, p = new_run()
	Powerups.Gain(p, "Grip")
	play_through(run)
	local progress = Achievements.NewProgress()
	eq(Collection.Record(progress, run, "P1"), true)
	eq(Collection.Record(progress, run, "P1"), false, "only once")
	local c = progress.collection
	eq(c.taken.Grip, 1)
	eq(c.wins.Grip, p.outcome == "won" and 1 or nil)
	local met = count_keys(c.met)
	ok(met >= 1 and met <= 2, "bosses met: " .. met)
	for id, n in pairs(c.beaten) do ok(n <= (c.met[id] or 0), id .. " beaten no more than met") end

	-- a second run adds to the counts
	local run2 = new_run({ seed = 99 })
	Powerups.Gain(RunState.GetPlayer(run2, "P1"), "Grip")
	RunState.GetPlayer(run2, "P1").outcome = "lost"
	Collection.Record(progress, run2, "P1")
	eq(c.taken.Grip, 2)
end)

test("seeded runs count; Song Path adds nothing", function()
	local progress = Achievements.NewProgress()
	local run = new_run({ seeded = true })
	Collection.See(RunState.GetPlayer(run, "P1"), "events", "Merchant")
	RunState.GetPlayer(run, "P1").outcome = "lost"
	eq(Collection.Record(progress, run, "P1"), true)

	local songs = new_run({ rules = "songs", seed = 3 })
	local sp = RunState.GetPlayer(songs, "P1")
	Collection.See(sp, "events", "BloodBank")
	sp.outcome = "won"
	eq(Collection.Record(progress, songs, "P1"), false)
	eq(progress.collection.seen.events.BloodBank, nil)
end)

test("Count gives seen and total for a kind, or all four", function()
	local progress = Achievements.NewProgress()
	local seen, total = Collection.Count(progress)
	eq(seen, 0)
	eq(total, #Powerups.List + #Curses.Bosses + #Events.Ids + #Curses.List)
	Collection.Of(progress).seen.bosses.Static = true
	Collection.Of(progress).seen.bosses.NotABoss = true
	eq(select(1, Collection.Count(progress, "bosses")), 1, "only real entries count")
end)

test("bosses list the ones that come any time before the final-only ones", function()
	local ids = Collection.Entries("bosses")
	local seen_final = false
	for _, id in ipairs(ids) do
		local final = R.Curses.BossById[id].final == true
		ok(not (seen_final and not final), id)
		seen_final = seen_final or final
	end
	ok(seen_final)
end)

-- -----------------------------------------------------------------------
-- the screen

test("tiles hide what hasn't been seen, and the heading counts it", function()
	local progress = Achievements.NewProgress()
	local view = CollectionView.New()
	local tiles = CollectionView.Tiles(view, progress)
	eq(#tiles, #Powerups.List)
	for _, t in ipairs(tiles) do
		ok(not t.seen and (t.name == "???" or t.name == "Locked"), t.id)
	end
	Collection.Of(progress).seen.powerups.Grip = true
	local grip
	for _, t in ipairs(CollectionView.Tiles(view, progress)) do if t.id == "Grip" then grip = t end end
	eq(grip.name, Powerups.Get("Grip").name)
	eq(CollectionView.Heading(progress):match("^1 of "), "1 of ")
	local tabs = CollectionView.Tabs(view, progress)
	eq(#tabs, 4)
	ok(tabs[1].current and tabs[1].seen == 1 and tabs[1].total == #Powerups.List)
end)

test("a locked power-up names the achievement that unlocks it", function()
	local progress = Achievements.NewProgress()
	local view = CollectionView.New()
	for i, t in ipairs(CollectionView.Tiles(view, progress)) do
		if t.id == "Phoenix" then view.index = i end
	end
	local d = CollectionView.Detail(view, progress)
	eq(d.label, "LOCKED")
	ok(d.text:find("Mini Menace", 1, true), d.text)
end)

test("every tile of every page has a panel, seen or not", function()
	for _, seen in ipairs({ false, true }) do
		local progress = Achievements.NewProgress()
		local c = Collection.Of(progress)
		if seen then
			for _, k in ipairs(Collection.Kinds) do
				for _, id in ipairs(Collection.Entries(k)) do c.seen[k][id] = true end
			end
			c.met.Static, c.beaten.Static = 2, 1
		end
		local view = CollectionView.New()
		for page = 1, #CollectionView.Pages do
			view.page = page
			for i = 1, #Collection.Entries(CollectionView.Pages[page].kind) do
				view.index = i
				local d = CollectionView.Detail(view, progress, "gauge")
				ok(d.label and d.text and d.text ~= "", page .. "/" .. i)
				if seen then ok(d.stats, page .. "/" .. i .. " stats") end
			end
		end
	end
end)

test("arrows move around the grid, Start turns the page, Back leaves", function()
	local view = CollectionView.New()
	local n = #Collection.Entries("powerups")
	CollectionView.Input(view, "Left")
	eq(view.index, 1)
	CollectionView.Input(view, "Down")
	eq(view.index, 1 + CollectionView.Columns)
	CollectionView.Input(view, "Up")
	CollectionView.Input(view, "Up")
	eq(view.index, 1)
	-- Down from the row above a partial last row lands on the last tile
	for _ = 1, 10 do CollectionView.Input(view, "Down") end
	eq(view.index, n - (n - 1) % CollectionView.Columns)
	view.index = n - (n - 1) % CollectionView.Columns - 1
	CollectionView.Input(view, "Down")
	eq(view.index, n)
	-- Start goes through the pages and back to the first, keeping the index on the page
	view.index = n
	for p = 2, #CollectionView.Pages do
		CollectionView.Input(view, "Start")
		eq(view.page, p)
		ok(view.index <= #Collection.Entries(CollectionView.Pages[p].kind))
	end
	CollectionView.Input(view, "Start")
	eq(view.page, 1)
	eq(CollectionView.Input(view, "Back").go, "back")
end)
