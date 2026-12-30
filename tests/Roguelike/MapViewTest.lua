local T, sandbox = ...
local R = sandbox()
local MapView, Run, RunState, Map, Rewards = R.MapView, R.Run, R.RunState, R.Map, R.Rewards
local test, eq, ok = T.test, T.eq, T.ok

local POOL = T.songPool()

local new_run = function(mode, seed)
	local run = Run.New({ seed = seed or 314, mode = mode or "standard", lifebar = "battery",
		songListVersion = 1, bandFloor = 9, bandCeiling = 11, songs = POOL })
	return run, RunState.GetPlayer(run, "P1")
end

local clean = function(player)
	return { score = 0.97, counts = { W1 = 400, W2 = 20 }, maxCombo = 120, endCombo = 120, life = player.life }
end

local press = function(view, run, ...)
	local action
	for i = 1, select("#", ...) do action = MapView.Input(view, run, "P1", (select(i, ...))) end
	return action
end

local by_id = function(layout)
	local t = {}
	for _, n in ipairs(layout.nodes) do t[n.id] = n end
	return t
end

-- Take the highlighted path; play a clean song if it's one, and leave a
-- shop at once. Returns the action.
local step = function(view, run, player)
	local action = press(view, run, "Start")
	if action and action.go == "shop" then
		R.Shop.Close(run, "P1")
		MapView.Refresh(view, run, "P1")
	end
	if action and action.go == "play" then
		Run.SongFinished(run, "P1", clean(player))
		MapView.Refresh(view, run, "P1")
	end
	return action
end

test("a new run shows the first stretch, all of it ahead, with the start column to choose", function()
	local run = new_run("standard")
	local layout = MapView.Layout(run, "P1")
	local st = run.map.stretches[1]
	eq(layout.stretch, 1)
	-- Standard's first stretch (3 songs, then the mini boss) fills all 7 slots
	eq(st.bossColumn - st.firstColumn + 1, 7)
	local nodes = by_id(layout)
	for _, id in ipairs(run.map.start) do
		eq(nodes[id].state, "choice")
		eq(nodes[id].x, MapView.SlotX(1))
	end
	local boss = nodes[st.boss]
	eq(boss.x, MapView.SlotX(7))
	eq(boss.y, MapView.RowY[3])
	-- a mini boss: smaller than the final boss's 80
	eq(boss.size, 56)
	ok(boss.label:find("Mini boss", 1, true), boss.label)
end)

test("song nodes show their meter, other kinds their mark", function()
	local run = new_run("standard")
	for _, n in ipairs(MapView.Layout(run, "P1").nodes) do
		local node = run.map.nodes[n.id]
		if node.kind == "song" then
			eq(n.text, tostring(node.meter))
			eq(n.label, MapView.TierText(node.tier))
		elseif node.kind == "shop" then
			eq(n.text, nil)  -- drawn as a coin
			eq(n.label, "Shop")
		elseif node.kind == "miniboss" then
			eq(n.text, "MB")
		end
	end
end)

test("every link joins two nodes on the map", function()
	local run = new_run("standard")
	local layout = MapView.Layout(run, "P1")
	local nodes = by_id(layout)
	ok(#layout.links > 0)
	for _, l in ipairs(layout.links) do
		ok(nodes[l.from] and nodes[l.to])
		eq(l.x1, nodes[l.from].x)
		eq(l.y2, nodes[l.to].y)
		ok(l.x2 > l.x1, "links go left to right")
	end
end)

test("segments: fully linked columns share a rail; other links stay straight", function()
	local L = function(from, to, x1, y1, x2, y2, state)
		return { from = from, to = to, x1 = x1, y1 = y1, x2 = x2, y2 = y2, state = state or "ahead" }
	end
	-- 2 nodes to 3, every pair linked: 2 + 3 short lines and a rail in pieces
	local layout = { links = {
		L("a", "x", 80, 200, 200, 100), L("a", "y", 80, 200, 200, 300), L("a", "z", 80, 200, 200, 400),
		L("b", "x", 80, 300, 200, 100), L("b", "y", 80, 300, 200, 300), L("b", "z", 80, 300, 200, 400),
		-- a lone link between other columns stays one straight line
		L("z", "m", 200, 400, 320, 300),
	} }
	local segs = MapView.Segments(layout)
	local rail, stubs, straight = 0, 0, 0
	for _, sg in ipairs(segs) do
		if sg.x1 == 140 and sg.x2 == 140 then rail = rail + 1
		elseif sg.y1 == sg.y2 and (sg.x1 == 140 or sg.x2 == 140) then stubs = stubs + 1
		elseif sg.x1 == 200 and sg.x2 == 320 then straight = straight + 1 end
	end
	eq(stubs, 5)
	eq(rail, 3)  -- 100-200, 200-300, 300-400
	eq(straight, 1)
	eq(#segs, 9)
	-- not every pair linked: straight lines
	segs = MapView.Segments({ links = { L("a", "x", 80, 200, 200, 100), L("b", "y", 80, 300, 200, 300) } })
	eq(#segs, 2)
	ok(segs[1].x1 == 80 and segs[1].x2 == 200)
end)

test("segments: the route to a choice is marked, and passed links stay dim", function()
	local L = function(from, to, y1, y2, state)
		return { from = from, to = to, x1 = 80, y1 = y1, x2 = 200, y2 = y2, state = state }
	end
	-- here (y 200) to choices x (100) and z (400); b was passed
	local segs = MapView.Segments({ links = {
		L("here", "x", 200, 100, "choice"), L("here", "z", 200, 400, "choice"),
		L("b", "x", 300, 100, "past"), L("b", "z", 300, 400, "past"),
	} })
	local find = function(x1, y1, x2, y2)
		for _, sg in ipairs(segs) do
			if sg.x1 == x1 and sg.y1 == y1 and sg.x2 == x2 and sg.y2 == y2 then return sg end
		end
	end
	local here_stub = find(80, 200, 140, 200)
	ok(here_stub.choices.x and here_stub.choices.z)
	eq(here_stub.state, "ahead")
	local b_stub = find(80, 300, 140, 300)
	eq(b_stub.state, "past")
	eq(next(b_stub.choices), nil)
	-- the rail from here up to x carries only the route to x
	local up = find(140, 100, 140, 200)
	ok(up.choices.x and not up.choices.z)
	-- from 300 down to 400 the rail carries here's route to z and b's
	local down = find(140, 300, 140, 400)
	ok(down.choices.z and not down.choices.x)
	eq(down.state, "ahead")
	-- every link on a real map is drawn
	local run = new_run("standard")
	ok(#MapView.Segments(MapView.Layout(run, "P1")) > 0)
end)

test("a song quit mid-way must be played on continue: no skipping past it", function()
	local run, player = new_run("standard")
	local view = MapView.New(run, "P1")
	-- go to a song and start it, then quit and continue
	local first = MapView.Choices(run, "P1")[1]
	assert(R.Run.Go(run, "P1", first))
	R.RunState.StartSong(player)
	ok(R.Run.Resume(run, "P1"))
	T.same(MapView.Choices(run, "P1"), { first })
	ok(MapView.PendingReplay(run, "P1"))
	-- Start plays it again (the map screen refreshes as it opens); the next
	-- column can't be reached until it has a result
	MapView.Refresh(view, run, "P1")
	local action = press(view, run, "Start")
	eq(action and action.go, "play")
	local next_id = R.Map.Next(run.map, first)[1]
	local moved, reason = R.Run.Go(run, "P1", next_id)
	eq(moved, nil)
	eq(reason, "song to replay")
	R.RunState.StartSong(player)
	Run.SongFinished(run, "P1", clean(player))
	ok(not MapView.PendingReplay(run, "P1"))
	eq(player.restart, nil)
	T.same(MapView.Choices(run, "P1")[1] ~= first, true)
	ok(R.Run.Go(run, "P1", next_id))
end)

test("moving marks here, the path behind, and passed nodes", function()
	local run, player = new_run("quick")
	local view = MapView.New(run, "P1")
	step(view, run, player)
	local first = player.position
	step(view, run, player)  -- the shop
	local nodes = by_id(MapView.Layout(run, "P1"))
	eq(nodes[first].state, "visited")
	eq(nodes[first].text, "X")
	eq(nodes[player.position].state, "here")
	eq(nodes[player.position].label, "You are here")
	for _, id in ipairs(run.map.columns[run.map.nodes[first].column]) do
		if id ~= first then eq(nodes[id].state, "passed") end
	end
	for _, id in ipairs(Run.Choices(run, "P1")) do eq(nodes[id].state, "choice") end
end)

test("after a mini boss, the next stretch shows with the boss and path behind it", function()
	local run, player = new_run("standard")
	local view = MapView.New(run, "P1")
	for _ = 1, 20 do
		if run.map.nodes[player.position or run.map.start[1]].kind == "miniboss" and player.position then break end
		if MapView.Mode(run, "P1") == "reward" then press(view, run, "Down", "Start") else step(view, run, player) end
	end
	eq(run.map.nodes[player.position].kind, "miniboss")
	if MapView.Mode(run, "P1") == "reward" then press(view, run, "Down", "Start") end
	local layout = MapView.Layout(run, "P1")
	eq(layout.stretch, 2)
	local nodes = by_id(layout)
	-- Standard's stretches have 5 columns, on slots 3 to 7; the mini boss is on slot 2
	eq(nodes[player.position].x, MapView.SlotX(2))
	eq(nodes[player.position].state, "here")
	local behind = 0
	for _, n in ipairs(layout.nodes) do
		if n.x == MapView.SlotX(1) then
			behind = behind + 1
			eq(n.state, "visited")
		end
	end
	eq(behind, 1)
	for _, id in ipairs(run.map.columns[run.map.stretches[2].firstColumn]) do
		eq(nodes[id].x, MapView.SlotX(3))
	end
end)

test("the highlight starts on the middle choice and stays on the choices", function()
	local run = new_run("quick")
	local view = MapView.New(run, "P1")
	local n = #Run.Choices(run, "P1")
	eq(view.index, math.floor((n + 1) / 2))
	press(view, run, "Left", "Left", "Left", "Left")
	eq(view.index, 1)
	press(view, run, "Right", "Right", "Right", "Right")
	eq(view.index, n)
end)

test("Up and Down move through the choices top to bottom, and neither takes one", function()
	local run, player = new_run("quick")
	local view = MapView.New(run, "P1")
	local choices = MapView.Choices(run, "P1")
	ok(#choices >= 2, "needs two choices")
	for i = 2, #choices do
		ok(run.map.nodes[choices[i - 1]].row <= run.map.nodes[choices[i]].row, "choices aren't top to bottom")
	end
	eq(press(view, run, "Up", "Up", "Up", "Up"), nil)
	eq(MapView.Highlighted(view, run, "P1"), choices[1])
	eq(press(view, run, "Down"), nil)
	eq(MapView.Highlighted(view, run, "P1"), choices[2])
	eq(player.position, nil)
end)

test("Start on a song asks the screen to play it", function()
	local run, player = new_run("quick")
	local view = MapView.New(run, "P1")
	local id = MapView.Highlighted(view, run, "P1")
	T.same(press(view, run, "Start"), { go = "play" })
	eq(player.position, id)
	ok(Run.Song(run, "P1"))
end)

test("Start does what Up does", function()
	local run = new_run("quick")
	T.same(press(MapView.New(run, "P1"), run, "Start"), { go = "play" })
end)

test("after a song the shop is the only choice, and taking it opens the shop", function()
	-- a seed whose first shop has no rest stop beside it
	local run, player, view, choices
	for seed = 1, 50 do
		run, player = new_run("standard", seed)
		view = MapView.New(run, "P1")
		step(view, run, player)
		choices = MapView.Choices(run, "P1")
		if #choices == 1 then break end
	end
	eq(#choices, 1)
	eq(run.map.nodes[choices[1]].kind, "shop")
	eq(MapView.Highlighted(view, run, "P1"), choices[1])
	T.same(press(view, run, "Start"), { go = "shop" })
	eq(player.position, choices[1])
	eq(player.shop.node, choices[1])
	-- an open shop (say, after a save and quit) sends the map back to it
	eq(MapView.Mode(run, "P1"), "shop")
	T.same(press(view, run, "Left"), { go = "shop" })
	eq(MapView.Tick(view, run, "P1", 100), nil)
	R.Shop.Close(run, "P1")
	eq(MapView.Mode(run, "P1"), "map")
end)

test("Back asks first, then saves and quits", function()
	local run = new_run("quick")
	local view = MapView.New(run, "P1")
	eq(press(view, run, "Back"), nil)
	ok(view.message:find("Back again"))
	T.same(press(view, run, "Back"), { go = "quit" })
	-- anything else in between cancels it
	press(view, run, "Back", "Left")
	eq(press(view, run, "Back"), nil)
end)

test("the timer takes the highlighted path", function()
	local run, player = new_run("quick")
	local view = MapView.New(run, "P1")
	local id = MapView.Highlighted(view, run, "P1")
	eq(MapView.Tick(view, run, "P1", MapView.Seconds - 1), nil)
	T.same(MapView.Tick(view, run, "P1", 2), { go = "play" })
	eq(player.position, id)
	eq(view.timer, MapView.Seconds)
end)

test("a waiting reward takes over: Start takes a card, Down then Start skips, the timer skips", function()
	local run, player = new_run("standard")
	local view = MapView.New(run, "P1")
	Rewards.Offer(run, "P1", "miniboss", "x")
	Rewards.Offer(run, "P1", "elite", "y")
	Rewards.Offer(run, "P1", "elite", "z")
	MapView.Refresh(view, run, "P1")
	eq(MapView.Mode(run, "P1"), "reward")
	local panel = MapView.Reward(view, run, "P1")
	eq(panel.heading, "MINI BOSS REWARD")
	eq(#panel.choices, 3)

	press(view, run, "Right")
	local id = panel.choices[2].id
	T.same(press(view, run, "Start"), { go = "save" })
	ok(RunState.HasPowerup(player, id))
	eq(view.sound, "powerup")
	view.sound = nil

	-- Down moves to Skip and Up comes back to the card it left
	MapView.Refresh(view, run, "P1")
	press(view, run, "Right", "Down")
	eq(MapView.Reward(view, run, "P1").skip, true)
	eq(MapView.Reward(view, run, "P1").index, nil)
	press(view, run, "Left")
	eq(MapView.Reward(view, run, "P1").skip, true)
	press(view, run, "Up")
	eq(MapView.Reward(view, run, "P1").index, 2)
	local coins = player.coins
	T.same(press(view, run, "Down", "Start"), { go = "save" })
	eq(player.coins, coins + R.Payout.SkipReward)
	eq(view.sound, "buy")

	MapView.Refresh(view, run, "P1")
	coins = player.coins
	T.same(MapView.Tick(view, run, "P1", 61), { go = "save" })
	eq(player.coins, coins + R.Payout.SkipReward)
	eq(MapView.Mode(run, "P1"), "map")
end)

test("a full build sells a power-up to take a reward", function()
	local run, player = new_run("standard")
	for i = 1, 5 do player.powerups[i] = { id = R.Powerups.List[i].id, paid = i == 2 and 45 or 0 } end
	local held = {}
	for _, e in ipairs(player.powerups) do held[e.id] = true end
	Rewards.Offer(run, "P1", "boss", "x")
	local view = MapView.New(run, "P1")
	-- move to a choice the player doesn't hold
	local choices = Rewards.Current(player).choices
	local pick
	for i, id in ipairs(choices) do if not held[id] then pick = i; break end end
	ok(pick, "a choice the player doesn't hold")
	for _ = 2, pick do press(view, run, "Right") end
	eq(view.rewardIndex, pick)

	-- Start with full slots: choose what to sell
	press(view, run, "Start")
	local swap = MapView.Swap(view, run, "P1")
	ok(swap, "the sell list opens")
	eq(MapView.Reward(view, run, "P1"), nil, "the cards step aside")
	eq(#swap.items, 5)
	eq(swap.items[2].price, 23, "half its price, rounded up")
	eq(swap.items[1].price, R.RunState.FreeSellPrice, "a free one sells for the free price")
	ok(swap.sub:find(R.Powerups.Get(choices[pick]).name, 1, true))

	-- Back goes back to the cards; Start opens the list again
	press(view, run, "Back")
	eq(MapView.Swap(view, run, "P1"), nil)
	ok(MapView.Reward(view, run, "P1"))
	eq(view.confirm, nil, "Back here doesn't start quitting")
	press(view, run, "Start")
	ok(MapView.Swap(view, run, "P1"))

	-- sell the second one and take the reward
	press(view, run, "Right")
	local coins = player.coins
	local sold = player.powerups[2].id
	press(view, run, "Start")
	eq(#player.rewards, 0)
	eq(#player.powerups, 5)
	ok(R.RunState.HasPowerup(player, choices[pick]))
	ok(not R.RunState.HasPowerup(player, sold))
	eq(player.coins, coins + 23)
	ok(view.message:find("Sold"), view.message)
	eq(MapView.Swap(view, run, "P1"), nil)
end)

test("a reward the player already holds says so", function()
	local run, player = new_run("standard")
	Rewards.Offer(run, "P1", "boss", "x")
	local id = Rewards.Current(player).choices[1]
	R.Powerups.Gain(player, id, 0)
	local view = MapView.New(run, "P1")
	press(view, run, "Start")
	ok(view.message:find("already"), view.message)
	eq(view.warn, true)
	eq(#player.rewards, 1)
end)

test("the timer skips a reward even while choosing what to sell", function()
	local run, player = new_run("standard")
	for i = 1, 5 do player.powerups[i] = { id = R.Powerups.List[i].id, paid = 0 } end
	Rewards.Offer(run, "P1", "boss", "x")
	local view = MapView.New(run, "P1")
	view.swap = { choice = 1, index = 1 }
	local coins = player.coins
	MapView.Tick(view, run, "P1", MapView.Seconds + 1)
	eq(#player.rewards, 0)
	eq(view.swap, nil)
	eq(player.coins, coins + R.Payout.SkipReward)
	eq(#player.powerups, 5)
end)

test("Phoenix leaves the same song to play again", function()
	local run, player = new_run("quick")
	R.Powerups.Gain(player, "Phoenix", 0)
	local view = MapView.New(run, "P1")
	press(view, run, "Start")
	local here = player.position
	Run.SongFinished(run, "P1", { score = 0.5, counts = { Miss = 50 }, maxCombo = 3, endCombo = 0, life = 0, failed = true })
	MapView.Refresh(view, run, "P1")
	ok(MapView.PendingReplay(run, "P1"))
	T.same(MapView.Choices(run, "P1"), { here })
	eq(by_id(MapView.Layout(run, "P1"))[here].label, "Play again")
	T.same(press(view, run, "Start"), { go = "play" })
	eq(player.position, here)
end)

test("a lost run is over: no choices, and Start or Back ends it", function()
	local run, player = new_run("quick")
	local view = MapView.New(run, "P1")
	press(view, run, "Start")
	Run.SongFinished(run, "P1", { score = 0.5, counts = { Miss = 50 }, maxCombo = 3, endCombo = 0, life = 0, failed = true })
	eq(MapView.Mode(run, "P1"), "over")
	eq(#MapView.Choices(run, "P1"), 0)
	eq(MapView.Tick(view, run, "P1", 100), nil)
	eq(press(view, run, "Up"), nil)
	T.same(press(view, run, "Back"), { go = "end" })
	T.same(press(view, run, "Start"), { go = "end" })
end)

test("the song panel shows details in range and hides them beyond", function()
	local run = new_run("standard")
	local near = run.map.start[1]
	local info = MapView.Info(run, "P1", near)
	local tier = run.map.nodes[near].tier
	local bonus = R.Payout.TierBonusPercent[tier]
	eq(info.heading, "STAGE 1 \194\183 " .. tier:upper() .. (bonus > 0 and (" \194\183 +" .. bonus .. "%") or ""))
	eq(info.title, run.map.nodes[near].song.title)
	eq(info.stats[2][2], tostring(run.map.nodes[near].song.meter))
	eq(info.stats[4][2], "1:50")
	-- the subtitle ends with the chart's slot, Expert for the engine's Challenge
	run.map.nodes[near].song.difficulty = "Challenge"
	local sub = MapView.Info(run, "P1", near).subtitle
	ok(sub:find("Expert$"), sub)
	run.map.nodes[near].song.difficulty = "Hard"
	sub = MapView.Info(run, "P1", near).subtitle
	ok(sub:find("Hard$"), sub)
	local far = run.map.stretches[1].boss
	local finfo = MapView.Info(run, "P1", far)
	eq(finfo.title, "Unknown song")
	eq(finfo.stats[1][2], "?")
	ok(finfo.foot, "a boss shows its twist even far away")
end)

test("the shop panel says what it does", function()
	local run = new_run("standard")
	for id, node in pairs(run.map.nodes) do
		if node.kind == "shop" then eq(MapView.Info(run, "P1", id).title, "Shop") end
	end
end)

test("the boss card names the boss and its twist", function()
	local run = new_run("standard")
	local card = MapView.BossCard(run, 1)
	eq(card.heading, "MINI BOSS \194\183 STAGE 4")
	ok(card.line:find(":"), card.line)
	eq(MapView.BossCard(run, 2).heading, "MINI BOSS \194\183 STAGE 7")
	local final = MapView.BossCard(run, 3)
	eq(final.heading, "BOSS \194\183 STAGE 10")
	ok(final.line:find("^Final song"), final.line)
end)

test("the curse line lists curses and how long they last", function()
	local run, player = new_run("standard")
	eq(MapView.CurseLine(run, "P1"), nil)
	RunState.AddCurse(player, "Hidden", 2)
	RunState.AddCurse(player, "Shuffle", "boss")
	eq(MapView.CurseLine(run, "P1"), "Curse: Hidden \194\183 2 songs left, Shuffle \194\183 until the boss")
end)

test("the top bar shows the mode, progress, hearts, coins and build", function()
	local run, player = new_run("quick")
	local bar = MapView.TopBar(run, "P1")
	eq(bar.title, "QUICK RUN")
	-- the hearts show the lifebar, so the line doesn't name it
	eq(bar.subtitle, "Stage 0 of 5 cleared \194\183 Level 1 (0/40 XP)")
	-- Gauge names its pressure
	local grun = Run.New({ seed = 314, mode = "quick", lifebar = "gauge", songListVersion = 1, bandFloor = 9, bandCeiling = 11, songs = POOL })
	ok(MapView.TopBar(grun, "P1").subtitle:find("\194\183 Pressure I \194\183", 1, true))
	eq(bar.hearts, RunState.Hearts(player))
	eq(bar.coins, player.coins)
	eq(#bar.powerups, #player.powerups)
	eq(bar.slots, 5)
	ok(bar.powerups[1].short)
end)

test("the dev shortcut clears the highlighted song without playing it", function()
	local run, player = new_run("quick")
	local view = MapView.New(run, "P1")
	local id = MapView.Highlighted(view, run, "P1")
	local life = player.life
	T.same(MapView.DevFinish(view, run, "P1"), { go = "save" })
	eq(player.position, id)
	eq(player.life, life)
	eq(player.songInProgress, false)
	eq(#player.history, 1)
	eq(player.history[1].cleared, true)
	eq(player.history[1].plate, "fc")
	ok(player.coins > 0)
	ok(view.message:find("Dev: cleared"), view.message)
	-- now the shop is highlighted: not a song
	eq(MapView.DevFinish(view, run, "P1"), nil)
	eq(view.warn, true)
	eq(#player.history, 1)
end)

test("the dev shortcut can play a whole run to the end", function()
	local run, player = new_run("standard")
	local view = MapView.New(run, "P1")
	for _ = 1, 40 do
		local mode = MapView.Mode(run, "P1")
		if mode == "over" then break end
		if mode == "reward" then
			press(view, run, "Down", "Start")
		elseif not MapView.DevFinish(view, run, "P1") then
			if press(view, run, "Start").go == "shop" then R.Shop.Close(run, "P1") end
		end
	end
	eq(player.outcome, "won")
	eq(#player.history, R.RunState.Modes.standard.stages)
end)

-- -----------------------------------------------------------------------
-- before a song

-- A run whose start column's songs have a same-song chart one meter up and
-- down, holding the given power-ups.
local prep_run = function(ids, mode)
	local pool = T.songPool()
	local run, player = new_run(mode or "standard")
	-- give every start song a group and same-group charts one meter away
	for _, id in ipairs(run.map.start) do
		local node = Map.Node(run.map, id)
		local g = "Group " .. id
		node.song.group = g
		-- the pool record too, as in the game, so a swap counts it as used
		for _, song in ipairs(pool) do if song.id == node.song.id then song.group = g end end
		pool[#pool + 1] = { id = g .. "/Easy", group = g, title = node.song.title, meter = node.song.meter - 1 }
		pool[#pool + 1] = { id = g .. "/Challenge", group = g, title = node.song.title, meter = node.song.meter + 1 }
	end
	player.powerups = {}
	for _, id in ipairs(ids) do R.Powerups.Gain(player, id, 0) end
	local view = MapView.New(run, "P1", pool)
	return run, player, view, pool
end

local row_ids = function(view, run)
	local t = {}
	for i, r in ipairs(MapView.PrepRows(view, run, "P1")) do t[i] = r.id end
	return table.concat(t, ",")
end

test("Start on a song opens the panel when an armable power-up is held", function()
	local run, player, view = prep_run({ "MineSweeper", "Vampire" })
	local id = MapView.Highlighted(view, run, "P1")
	eq(press(view, run, "Start"), nil)
	ok(view.prep)
	eq(view.prep.node, id)
	eq(row_ids(view, run), "MineSweeper,play")
	-- it opens on Play: a second Start plays
	eq(view.prep.index, 2)
	eq(player.position, nil, "nothing committed yet")
	press(view, run, "Up", "Start")
	ok(player.armed.MineSweeper)
	eq(MapView.PrepRows(view, run, "P1")[1].state, "Armed")
	local action = press(view, run, "Down", "Start")
	eq(action.go, "play")
	eq(player.position, id)
	eq(view.prep, nil)
	ok(Run.SongMods(run, "P1").noMines)
end)

test("without armable power-ups Start plays straight away", function()
	local run, player, view = prep_run({ "Vampire" })
	eq(press(view, run, "Start").go, "play")
end)

test("Back puts everything away and closes the panel", function()
	local run, player, view = prep_run({ "MineSweeper", "DifficultyDial" })
	press(view, run, "Start", "Up", "Start", "Up", "Start")
	ok(player.armed.MineSweeper or player.armed.DifficultyDial)
	eq(press(view, run, "Back"), nil)
	eq(view.prep, nil)
	eq(next(player.armed), nil)
	eq(view.confirm, nil, "Back in the panel isn't the first Back of save and quit")
	eq(player.position, nil)
end)

test("the Difficulty Dial picks the same song's chart one meter down, then up", function()
	local run, player, view = prep_run({ "DifficultyDial" })
	local id = MapView.Highlighted(view, run, "P1")
	local base = Map.Node(run.map, id).song
	press(view, run, "Start", "Up", "Start")
	eq(player.armed.DifficultyDial, "down")
	local song = Run.Song(run, "P1", id)
	eq(song.meter, base.meter - 1)
	eq(song.group, base.group)
	eq(MapView.PrepRows(view, run, "P1")[2].state, song.title)
	press(view, run, "Start")
	eq(player.armed.DifficultyDial, "up")
	eq(Run.Song(run, "P1", id).meter, base.meter + 1)
	press(view, run, "Start")
	eq(player.armed.DifficultyDial, nil)
	eq(Run.Song(run, "P1", id).id, base.id)
	-- dialed up, played and cleared: pays the dial's +50% and records the chart
	press(view, run, "Start", "Start")
	local action = press(view, run, "Down", "Start")
	eq(action.go, "play")
	local r = Run.SongFinished(run, "P1", { score = 0.97, counts = { W1 = 400 }, maxCombo = 400,
		endCombo = 400, life = player.life, meter = base.meter + 1 })
	local fired = {}
	for _, f in ipairs(r.fired) do fired[f.id] = true end
	ok(fired.DifficultyDial)
	eq(player.history[1].meter, base.meter + 1)
	eq(player.history[1].song, base.group .. "/Challenge")
	eq(player.dialSong, nil)
	ok(player.spent.DifficultyDial)
end)

test("the dial falls back to another song at the target meter", function()
	local run, player, view, pool = prep_run({ "DifficultyDial" })
	local id = MapView.Highlighted(view, run, "P1")
	local base = Map.Node(run.map, id).song
	base.group = nil
	local song = Run.SetDial(run, "P1", pool, id, "up")
	ok(song)
	eq(song.meter, base.meter + 1)
	ok(song.id ~= base.id)
	-- the same choice every time for the seed
	Run.SetDial(run, "P1", pool, id, false)
	eq(Run.SetDial(run, "P1", pool, id, "up").id, song.id)
end)

test("Reroll swaps the chosen song before entering it", function()
	local run, player, view, pool = prep_run({ "Reroll" })
	local id = MapView.Highlighted(view, run, "P1")
	local before = Run.Song(run, "P1", id)
	-- spare charts at its meter, in case the map used every test chart there
	for i = 1, 3 do pool[#pool + 1] = { id = "Spare/" .. i, title = "Spare " .. i, meter = before.meter } end
	press(view, run, "Start", "Up", "Start")
	eq(Run.Song(run, "P1", id).id, before.id, "first Start only asks")
	local action = press(view, run, "Start")
	eq(action.go, "save")
	local after = Run.Song(run, "P1", id)
	ok(after.id ~= before.id)
	eq(after.meter, before.meter)
	ok(not RunState.HasPowerup(player, "Reroll"))
	eq(row_ids(view, run), "play")
	eq(press(view, run, "Start").go, "play")
	eq(player.position, id)
end)

test("Reroll and the dial don't work on boss songs", function()
	local run, player = new_run("quick")
	local boss = run.map.stretches[1].boss
	ok(not Run.CanChangeSong(run, boss))
	R.Powerups.Gain(player, "Reroll", 0)
	R.Powerups.Gain(player, "DifficultyDial", 0)
	local _, why = Run.UseReroll(run, "P1", T.songPool(), boss)
	eq(why, "boss")
	_, why = Run.SetDial(run, "P1", T.songPool(), boss, "down")
	eq(why, "boss")
	local view = MapView.New(run, "P1", T.songPool())
	view.prep = { node = boss, index = 1 }
	local rows = MapView.PrepRows(view, run, "P1")
	for _, r in ipairs(rows) do
		if r.id ~= "play" then eq(r.state, "Not on bosses"); ok(r.dim) end
	end
end)

test("a power-up used this stretch shows as recharging", function()
	local run, player, view = prep_run({ "MineSweeper" })
	player.spent.MineSweeper = true
	press(view, run, "Start")
	local row = MapView.PrepRows(view, run, "P1")[1]
	eq(row.state, "Recharging")
	ok(row.dim)
	press(view, run, "Up", "Start")
	ok(view.warn)
	eq(player.armed.MineSweeper, nil)
end)

test("the timer plays the song from the panel, and skips the panel from the map", function()
	local run, player, view = prep_run({ "MineSweeper" })
	press(view, run, "Start", "Up", "Start")
	local action = MapView.Tick(view, run, "P1", MapView.Seconds + 1)
	eq(action.go, "play")
	ok(player.armed.MineSweeper)
	local run2, player2, view2 = prep_run({ "MineSweeper" })
	eq(MapView.Tick(view2, run2, "P1", MapView.Seconds + 1).go, "play")
	eq(view2.prep, nil)
end)

-- a run whose first shop column has a rest stop; returns the rest stop's id
local run_at_rest_choice = function(lifebar)
	for seed = 1, 200 do
		local run, player = new_run("standard", seed)
		if lifebar then run.lifebar, player.lifebar = lifebar, lifebar end
		local view = MapView.New(run, "P1")
		step(view, run, player)
		local choices = MapView.Choices(run, "P1")
		for i, id in ipairs(choices) do
			if run.map.nodes[id].kind == "rest" and #player.rewards == 0 then
				view.index = i
				return run, player, view, id
			end
		end
	end
	error("no seed with a rest stop after the first song")
end

test("a rest stop: no song and no shop, pick a heal or a level-up reward", function()
	local run, player, view, id = run_at_rest_choice()
	local info = MapView.Info(run, "P1", id)
	eq(info.heading, "REST STOP")
	eq(info.foot, "Heal 2 hearts, or pick a level-up reward.")
	eq(by_id(MapView.Layout(run, "P1"))[id].text, "Zz")
	T.same(press(view, run, "Start"), { go = "save" })
	eq(player.position, id)
	eq(player.shop, nil, "a rest stop is not a shop")
	eq(MapView.Mode(run, "P1"), "reward")
	local panel = MapView.Reward(view, run, "P1")
	eq(panel.heading, "REST STOP")
	eq(#panel.choices, 2)
	eq(panel.choices[1].text, "Heal 2 hearts, up to your max.")
	eq(panel.noSkip, true)
	-- no Skip to move to
	press(view, run, "Down")
	eq(MapView.Reward(view, run, "P1").skip, false)
	-- Rest heals
	player.life = 1
	press(view, run, "Start")
	eq(player.life, 3)
	eq(#player.rewards, 0)
	eq(MapView.Mode(run, "P1"), "map")
	ok(#MapView.Choices(run, "P1") >= 1, "then on to the next songs")
end)

test("a rest stop's Train gives a level-up reward without spending XP; Gauge says 10%", function()
	local run, player, view, id = run_at_rest_choice()
	press(view, run, "Start")
	local xp, ups = player.xp, player.levelUps
	press(view, run, "Right", "Start")
	local panel = MapView.Reward(view, run, "P1")
	eq(panel.heading, "REST STOP: TRAINING")
	eq(#panel.choices, 3)
	press(view, run, "Start")
	eq(#player.rewards, 0)
	eq(player.xp, xp)
	eq(player.levelUps, ups)
	-- the same seed trains with the same choices
	local run2, player2, view2 = run_at_rest_choice()
	press(view2, run2, "Start", "Right", "Start")
	T.same(Rewards.Current(player2).choices, panel.choices[1] and (function()
		local ids = {}
		for i, c in ipairs(panel.choices) do ids[i] = c.id end
		return ids
	end)())

	local grun, gplayer, gview, gid = run_at_rest_choice("gauge")
	eq(MapView.Info(grun, "P1", gid).foot, "Heal 10%, or pick a level-up reward.")
end)

test("the song details' attack estimate follows the player's curses", function()
	local run, player = new_run("standard", 5)
	local normal, hard
	for _, id in ipairs(MapView.Choices(run, "P1")) do
		local node = run.map.nodes[id]
		if node.tier == "normal" then normal = id elseif node.tier == "hard" then hard = id end
	end
	ok(normal, "a Normal song to look at")
	eq(MapView.Info(run, "P1", normal).attackEvery, 24)
	R.Curses.Add(player, "Restless")
	local info = MapView.Info(run, "P1", normal)
	eq(info.attackEvery, 19)
	ok(info.foot:find("Attacks about every 19 s%."), info.foot)
	R.Curses.Remove(player, "Restless")
	R.Curses.Add(player, "Escalation")
	ok(MapView.Info(run, "P1", normal).foot:find("Attacks about every 24 s, strong ones%."), "Escalation on a Normal song")
	if hard then
		ok(not MapView.Info(run, "P1", hard).foot:find("strong ones"), "Hard songs throw strong ones anyway")
	end
end)

-- -----------------------------------------------------------------------
-- build themes: Tinker's free swap, and picking from 2 (Themes.lua)

test("Tinker 2 adds a free swap row, which recharges after a boss", function()
	local run, player, view, pool = prep_run({ "MineSweeper", "CalmWaters" })
	local id = MapView.Highlighted(view, run, "P1")
	local before = Run.Song(run, "P1", id)
	-- prep_run's groups hide the map's own copy of the song; take it out
	for i = #pool, 1, -1 do if pool[i].id == before.id then table.remove(pool, i) end end
	for i = 1, 3 do pool[#pool + 1] = { id = "Spare/" .. i, title = "Spare " .. i, meter = before.meter } end
	press(view, run, "Start")
	eq(row_ids(view, run), "MineSweeper,Swap,play")
	press(view, run, "Up", "Start")
	eq(Run.Song(run, "P1", id).id, before.id, "first Start only asks")
	local action = press(view, run, "Start")
	eq(action.go, "save")
	ok(Run.Song(run, "P1", id).id ~= before.id)
	local rows = MapView.PrepRows(view, run, "P1")
	eq(rows[2].state, "Recharging")
	ok(rows[2].dim)
end)

test("Tinker 3: swapping shows 2 songs to pick from, and Keep or Back leaves the song", function()
	local run, player, view, pool = prep_run({ "MineSweeper", "CalmWaters", "SpareParts" })
	local id = MapView.Highlighted(view, run, "P1")
	local before = Run.Song(run, "P1", id)
	for i = 1, 3 do pool[#pool + 1] = { id = "Spare/" .. i, title = "Spare " .. i, meter = before.meter } end
	press(view, run, "Start", "Up", "Start", "Start")
	eq(row_ids(view, run), "pick,pick,keep")
	local rows = MapView.PrepRows(view, run, "P1")
	ok(rows[1].state ~= rows[2].state, "two different songs")
	eq(rows[3].state, before.title)
	press(view, run, "Back")
	eq(Run.Song(run, "P1", id).id, before.id, "Back keeps the song")
	eq(Run.SwapsLeft(run, "P1"), 1, "and the swap isn't used")
	ok(view.prep, "the panel stays open")
	-- again, and take the second song
	press(view, run, "Up", "Start", "Start")
	local second = MapView.PrepRows(view, run, "P1")[2].state
	local action = press(view, run, "Down", "Start")
	eq(action.go, "save")
	eq(Run.Song(run, "P1", id).title, second)
	eq(Run.SwapsLeft(run, "P1"), 0)
end)

test("after a song is chosen, Start within the moment asks for the options", function()
	local view = {}
	eq(MapView.OptionsWindow(view), nil)
	eq(MapView.OptionsInput(view, "Start"), nil, "nothing while it isn't open")
	MapView.OpenOptionsWindow(view)
	eq(MapView.OptionsWindow(view), MapView.OptionsSeconds)
	eq(MapView.OptionsInput(view, "Down"), nil)
	eq(MapView.OptionsInput(view, "Back"), nil, "Back doesn't cancel the song")
	eq(MapView.OptionsTick(view, 0.5), nil)
	T.same(MapView.OptionsInput(view, "Start"), { go = "options" })
	eq(MapView.OptionsWindow(view), nil)
	eq(MapView.OptionsTick(view, 5), nil, "closed: no song from the tick")
end)

test("without a second Start, the song plays when the moment is over", function()
	local view = { message = "Power-ups put away.", warn = true }
	MapView.OpenOptionsWindow(view)
	eq(view.message, nil)
	eq(MapView.OptionsTick(view, MapView.OptionsSeconds - 0.1), nil)
	T.same(MapView.OptionsTick(view, 0.2), { go = "song" })
	eq(MapView.OptionsWindow(view), nil)
end)

test("the top bar's curse chip: name and time left, or how many more", function()
	local run, p = new_run()
	eq(MapView.CurseChip(run, "P1"), nil)
	eq(MapView.TopBar(run, "P1").curse, nil)
	p.curses = { { id = "Hidden", songsLeft = 2 } }
	T.same(MapView.CurseChip(run, "P1"), { label = "CURSED", text = "Hidden \194\183 2 left" })
	eq(MapView.TopBar(run, "P1").curse.text, "Hidden \194\183 2 left")
	p.curses = { { id = "Tax", untilBoss = true } }
	eq(MapView.CurseChip(run, "P1").text, "Tax \194\183 until boss")
	p.curses = { { id = "Hidden", songsLeft = 1 }, { id = "Drunk", songsLeft = 2 }, { id = "Shuffle", untilBoss = true } }
	eq(MapView.CurseChip(run, "P1").text, "Hidden +2")
end)

test("a new run's first map says what it starts with, once", function()
	local run, p = new_run()
	p.powerups = {}
	R.Powerups.Gain(p, "Grip", 0)
	local view = MapView.New(run, "P1")
	eq(view.message, "You start with Grip: " .. R.Powerups.Text("Grip", p.lifebar))
	eq(MapView.New(run, "P1").message, nil)

	run, p = new_run()
	p.powerups = {}
	R.Powerups.Gain(p, "PlateUpgrade", 0)
	R.Powerups.Gain(p, "Grip", 0)
	eq(MapView.New(run, "P1").message, "You start with Plate Upgrade and Grip.")

	run, p = new_run()
	p.powerups = {}
	eq(MapView.New(run, "P1").message, nil)
end)

test("on Song Path, a song's label says what it heals, not a coin bonus", function()
	eq(MapView.TierText("hard"), "Hard +30%")
	local run = Run.New({ seed = 7, mode = "standard", lifebar = "battery", rules = "songs",
		songListVersion = 1, bandFloor = 9, bandCeiling = 11, songs = POOL })
	eq(MapView.TierText("easy", run, "P1"), "Easy +1")
	eq(MapView.TierText("hard", run, "P1"), "Hard +3")
	local g = Run.New({ seed = 7, mode = "standard", lifebar = "gauge", rules = "songs",
		songListVersion = 1, bandFloor = 9, bandCeiling = 11, songs = POOL })
	eq(MapView.TierText("normal", g, "P1"), "Normal +10%")
end)

test("the map names auras: an elite's in its details, a final boss's on the boss card", function()
	local run = Run.New({ seed = 314, mode = "standard", lifebar = "battery", songListVersion = 1,
		bandFloor = 9, bandCeiling = 11, songs = POOL, elites = true })
	local found
	for id, node in pairs(run.map.nodes) do
		if node.kind == "elite" then
			local info = MapView.Info(run, "P1", id)
			local aura = R.Curses.NodeAura(node, run.seed)
			eq(info.aura, aura.id)
			ok(info.foot:find("Aura: " .. aura.name, 1, true), info.foot)
			found = true
		end
	end
	ok(found, "the map has an elite")
	local final = run.map.nodes[run.map.stretches[3].boss]
	local aura = R.Curses.NodeAura(final, run.seed)
	local line = MapView.BossCard(run, 3).line
	if aura then ok(line:find("Aura: " .. aura.name, 1, true), line) else ok(not line:find("Aura"), line) end
	ok(not MapView.BossCard(run, 1).line:find("Aura"), "mini bosses have none")
end)
