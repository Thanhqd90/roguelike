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
	local run = new_run("quick")
	local layout = MapView.Layout(run, "P1")
	local st = run.map.stretches[1]
	eq(layout.stretch, 1)
	-- Quick's one stretch fills all 7 slots
	eq(st.bossColumn - st.firstColumn + 1, 7)
	local nodes = by_id(layout)
	for _, id in ipairs(run.map.start) do
		eq(nodes[id].state, "choice")
		eq(nodes[id].x, MapView.SlotX(1))
	end
	local boss = nodes[st.boss]
	eq(boss.x, MapView.SlotX(7))
	eq(boss.y, MapView.RowY[3])
	eq(boss.size, 80)
	eq(boss.label, "Boss")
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
	local run, player = new_run("standard", 7)
	local view = MapView.New(run, "P1")
	step(view, run, player)
	local choices = MapView.Choices(run, "P1")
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

	MapView.Refresh(view, run, "P1")
	coins = player.coins
	T.same(MapView.Tick(view, run, "P1", 61), { go = "save" })
	eq(player.coins, coins + R.Payout.SkipReward)
	eq(MapView.Mode(run, "P1"), "map")
end)

test("a full build can't take a reward and says so", function()
	local run, player = new_run("standard")
	for i = 1, 5 do player.powerups[i] = { id = R.Powerups.List[i].id, paid = 0 } end
	Rewards.Offer(run, "P1", "boss", "x")
	local view = MapView.New(run, "P1")
	-- pick a choice the player doesn't hold
	local choices = Rewards.Current(player).choices
	press(view, run, "Start")
	ok(view.message:find("full") or view.message:find("already"), view.message)
	eq(view.warn, true)
	eq(#player.rewards, 1)
	eq(#choices, 3)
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
	eq(card.heading, "MINI BOSS \194\183 STAGE 3")
	ok(card.line:find(":"), card.line)
	local final = MapView.BossCard(run, 2)
	eq(final.heading, "BOSS \194\183 STAGE 6")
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
	eq(bar.subtitle, "Stage 0 of 4 cleared \194\183 Battery \194\183 Level 1")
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
