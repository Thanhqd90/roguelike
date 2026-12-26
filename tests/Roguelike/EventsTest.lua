-- Events: the "?" nodes beside some shops.
local T, sandbox = ...
local R = sandbox()
local Events, Powerups, Run, RunState, Shop, Rewards, BossFight, Map, MapView =
	R.Events, R.Powerups, R.Run, R.RunState, R.Shop, R.Rewards, R.BossFight, R.Map, R.MapView
local test, eq, ok = T.test, T.eq, T.ok

local POOL = T.songPool()

local new_run = function(extra)
	local o = { seed = 777, mode = "standard", lifebar = "battery", songListVersion = 1,
		bandFloor = 9, bandCeiling = 11, songs = POOL }
	for k, v in pairs(extra or {}) do o[k] = v end
	if o.startPowerup == nil then o.startPowerup = false end
	local run = Run.New(o)
	local p = RunState.GetPlayer(run, "P1")
	T.passRewards(R, run, "P1")
	return run, p
end

-- a shop node turned into the event wanted, opened for the player
local open = function(run, event)
	local node
	for _, n in pairs(run.map.nodes) do if n.kind == "shop" and not node then node = n end end
	node.kind, node.event = "event", event
	return Events.Open(run, "P1", node.id), node
end

local option = function(reward, id)
	for i, o in ipairs(reward.options) do if o.id == id then return o, i end end
end

local result = function(life, extra)
	local r = { score = 0.93, counts = { W1 = 300, W2 = 40, W3 = 5 }, maxCombo = 120, endCombo = 120,
		life = life, failed = false }
	for k, v in pairs(extra or {}) do r[k] = v end
	return r
end

-- go to the first song choice and finish it
local play = function(run, p, r)
	T.passRewards(R, run, "P1")
	local node
	for _, id in ipairs(Run.Choices(run, "P1")) do
		if Map.Node(run.map, id).kind == "song" then node = id break end
	end
	Run.Go(run, "P1", node)
	RunState.StartSong(p)
	return Run.SongFinished(run, "P1", r or result(p.life)), node
end

-- -----------------------------------------------------------------------
-- every event

test("every event opens first in the queue with 1 to 3 cards, and most can be left", function()
	for _, id in ipairs(Events.Ids) do
		local run, p = new_run()
		p.coins = 200
		local reward = open(run, id)
		eq(Rewards.Current(p), reward, id)
		eq(reward.kind, "event")
		ok(#reward.options >= 1 and #reward.options <= 3, id .. " " .. #reward.options)
		for i, o in ipairs(reward.options) do
			ok(o.name and o.text, id .. " option " .. i)
			eq(reward.choices[i], o.powerup or o.id)
		end
		if id ~= "PracticeRoom" then ok(option(reward, "Leave"), id .. " can be left") end
		-- Leave (or the first choice) closes it
		local _, i = option(reward, "Leave")
		local done, _, line = Rewards.Take(run, "P1", i or 1)
		ok(done and line, id)
		ok(Rewards.Current(p) == nil or Rewards.Current(p).kind ~= "event", id .. " closed")
	end
end)

test("the same seed offers the same event choices", function()
	for _, id in ipairs({ "LostAndFound", "Merchant", "Shrine", "TinkersBench", "MysteryBox" }) do
		local a, pa = new_run()
		local b, pb = new_run()
		Powerups.Gain(pa, "Grip", 0)
		Powerups.Gain(pb, "Grip", 0)
		T.same(open(a, id).choices, open(b, id).choices, id)
	end
end)

test("an event can't be skipped, and its coins rise after each boss like prices", function()
	local run, p = new_run()
	open(run, "SpeedTrap")
	T.raises(function() Rewards.Skip(run, "P1") end)
	eq(Events.Coins(p, 20), 20)
	p.bossesBeaten = 1
	eq(Events.Coins(p, 20), 23)
	eq(Events.Coins(p, 30), Shop.Price({ bossesBeaten = 1, curses = {}, powerups = {} }, 30))
end)

-- -----------------------------------------------------------------------
-- power-ups from events

test("Lost and Found gives a free common power-up, and full slots sell one for it", function()
	local run, p = new_run()
	local reward = open(run, "LostAndFound")
	local id = reward.options[1].powerup
	eq(Powerups.Get(id).rarity, "common")
	eq(reward.options[1].label, "FREE")
	ok(Rewards.Take(run, "P1", 1))
	ok(RunState.HasPowerup(p, id))
	eq(Powerups.SellValue(p, id), RunState.FreeSellPrice)

	-- full slots: "full", then sell one to take it
	local run2, p2 = new_run()
	for _, pid in ipairs({ "Grip", "Mender", "Shield", "Interest", "Bargain" }) do Powerups.Gain(p2, pid, 20) end
	local r2 = open(run2, "LostAndFound")
	local ok1, why = Rewards.Take(run2, "P1", 1)
	eq(ok1, false)
	eq(why, "full")
	local took, refund = Rewards.Take(run2, "P1", 1, "Grip")
	ok(took)
	eq(refund, 10)
	ok(RunState.HasPowerup(p2, r2.options[1].powerup))
	ok(not RunState.HasPowerup(p2, "Grip"))
end)

test("the Merchant sells 2 power-ups at half price, and only when you can pay", function()
	local run, p = new_run()
	p.coins = 5
	local reward = open(run, "Merchant")
	eq(#reward.options, 3)
	for i = 1, 2 do
		local o = reward.options[i]
		eq(o.price, Shop.SalePrice(Shop.PowerupPrice(p, o.powerup)))
		ok(o.disabled, "5 coins can't pay " .. o.price)
	end
	ok(reward.choices[1] ~= reward.choices[2])
	local refused, why = Rewards.Take(run, "P1", 1)
	eq(refused, false)
	ok(why:find("coins"), why)

	local run2, p2 = new_run()
	p2.coins = 200
	local r2 = open(run2, "Merchant")
	local o = r2.options[2]
	ok(Rewards.Take(run2, "P1", 2))
	eq(p2.coins, 200 - o.price)
	ok(RunState.HasPowerup(p2, o.powerup))
	-- it sells for half what was paid, like a shop buy
	eq(Powerups.SellValue(p2, o.powerup), math.ceil(o.price / 2))
end)

test("the Merchant checks the price after selling for room", function()
	local run, p = new_run()
	for _, pid in ipairs({ "Grip", "Mender", "Shield", "Interest", "Bargain" }) do Powerups.Gain(p, pid, 0) end
	p.coins = 200
	local reward = open(run, "Merchant")
	local o = reward.options[1]
	p.coins = o.price - 5   -- short, but the 10 from selling a free one covers it
	ok(Rewards.Take(run, "P1", 1, "Grip"))
	eq(p.coins, o.price - 5 + 10 - o.price)
	local run2, p2 = new_run()
	for _, pid in ipairs({ "Grip", "Mender", "Shield", "Interest", "Bargain" }) do Powerups.Gain(p2, pid, 0) end
	p2.coins = 200
	local r2 = open(run2, "Merchant")
	p2.coins = 0
	local refused, why = Rewards.Take(run2, "P1", 1, "Grip")
	eq(refused, false)
	eq(why, "coins")
	ok(RunState.HasPowerup(p2, "Grip"), "nothing sold when the price can't be paid")
end)

test("the Cursed Shrine trades a curse for an uncommon power-up; cursed, you walk away with coins", function()
	local run, p = new_run()
	local reward = open(run, "Shrine")
	local o = reward.options[1]
	ok(o.curse and o.powerup)
	eq(Powerups.Get(o.powerup).rarity, "uncommon")
	ok(Rewards.Take(run, "P1", 1))
	ok(RunState.HasCurse(p, o.curse))
	ok(RunState.HasPowerup(p, o.powerup))

	-- while cursed: only Walk away, which pays
	local before = p.coins
	local r2 = open(run, "Shrine")
	eq(#r2.options, 1)
	eq(r2.options[1].id, "WalkAway")
	ok(Rewards.Take(run, "P1", 1))
	eq(p.coins, before + Events.ShrineWalkCoins)
end)

test("at Heat 3 the Shrine's counted curse lasts a song longer", function()
	for seed = 1, 40 do
		local run, p = new_run({ seed = seed, heat = 3 })
		local reward = open(run, "Shrine")
		local curse = R.Curses.Get(reward.options[1].curse)
		if type(curse.duration) == "number" then
			Rewards.Take(run, "P1", 1)
			eq(p.curses[1].songsLeft, curse.duration + Events.ShrineHeatSongs)
			return
		end
	end
	error("no seed gave a counted curse")
end)

test("the Mystery Box charges, then offers its prize; leaving it pays nothing", function()
	local run, p = new_run()
	p.coins = 100
	local reward = open(run, "MysteryBox")
	local o = reward.options[1]
	ok(Rewards.Take(run, "P1", 1))
	eq(p.coins, 100 - o.price)
	local gift = Rewards.Current(p)
	eq(gift.kind, "gift")
	T.same(gift.choices, { o.prize })
	Rewards.Skip(run, "P1")
	eq(p.coins, 100 - o.price, "no skip coins")
	ok(not RunState.HasPowerup(p, o.prize))
	-- the odds add up to 100
	eq(Events.BoxOdds.common + Events.BoxOdds.uncommon + Events.BoxOdds.rare, 100)
end)

test("Tinker's Bench swaps a held power-up for another of its theme", function()
	local run, p = new_run()
	local none = open(run, "TinkersBench")
	eq(#none.options, 1, "nothing held: only Leave")
	Rewards.Take(run, "P1", 1)
	Powerups.Gain(p, "Grip", 20)
	Powerups.Gain(p, "Interest", 0)
	local reward = open(run, "TinkersBench")
	local o = reward.options[1]
	eq(o.id, "Swap")
	eq(Powerups.Get(o.swapIn).theme, Powerups.Get(o.swapOut).theme)
	ok(Rewards.Take(run, "P1", 1))
	ok(not RunState.HasPowerup(p, o.swapOut))
	ok(RunState.HasPowerup(p, o.swapIn))
	eq(#p.powerups, 2)
end)

test("swapping a Piggy Bank pays out what it saved", function()
	for seed = 1, 60 do
		local run, p = new_run({ seed = seed })
		Powerups.Gain(p, "PiggyBank", 45)
		p.piggy = 12
		local before = p.coins
		local reward = open(run, "TinkersBench")
		if reward.options[1].swapOut == "PiggyBank" then
			local _, _, line = Rewards.Take(run, "P1", 1)
			eq(p.coins, before + 12)
			ok(line:find("12"), line)
			eq(p.piggy, nil)
			return
		end
	end
	error("no seed offered the Piggy Bank swap")
end)

-- -----------------------------------------------------------------------
-- events that wait for a song

test("Double or Nothing pays back on 95% or better, and loses otherwise", function()
	local run, p = new_run()
	p.coins = 50
	local reward = open(run, "DoubleOrNothing")
	local o = reward.options[1]
	eq(o.stake, Events.BetStake)
	ok(Rewards.Take(run, "P1", 1))
	eq(p.coins, 50 - o.stake)
	local report = play(run, p, result(p.life, { score = 0.96 }))
	ok((report.extraCoins or 0) >= o.win)
	local chip = false
	for _, f in ipairs(report.fired) do if f.id == "Bet" then chip = f.text end end
	eq(chip, "Bet won: +" .. o.win)
	eq(p.bet, nil)

	local run2, p2 = new_run()
	p2.coins = 50
	open(run2, "DoubleOrNothing")
	Rewards.Take(run2, "P1", 1)
	local r2 = play(run2, p2, result(p2.life, { score = 0.90 }))
	local lost = false
	for _, f in ipairs(r2.fired) do if f.id == "Bet" then lost = f.text end end
	eq(lost, "Bet lost: -" .. o.stake)
	eq(p2.bet, nil)
	-- too poor to bet
	local run3, p3 = new_run()
	p3.coins = 3
	ok(open(run3, "DoubleOrNothing").options[1].disabled)
end)

test("Speed Trap plays the next song at 1.1x for +40%, then ends", function()
	local run, p = new_run()
	open(run, "SpeedTrap")
	ok(Rewards.Take(run, "P1", 1))
	local node
	for _, id in ipairs(Run.Choices(run, "P1")) do
		if Map.Node(run.map, id).kind == "song" then node = id break end
	end
	Run.Go(run, "P1", node)
	eq(Run.SongMods(run, "P1").rate, Events.SpeedRate)
	RunState.StartSong(p)
	local report = Run.SongFinished(run, "P1", result(p.life))
	local named = false
	for _, n in ipairs(report.bonusNames) do if n == "Speed Trap" then named = true end end
	ok(named, "on the Bonuses row")
	ok(report.payout.bonusPercent >= Events.SpeedPercent)
	eq(p.speedTrap, nil)
	-- the map's song info says so beforehand
	local run2, p2 = new_run()
	open(run2, "SpeedTrap")
	Rewards.Take(run2, "P1", 1)
	local info = MapView.Info(run2, "P1", Run.Choices(run2, "P1")[1])
	ok(info.foot:find("Speed Trap"), info.foot)
end)

test("Boss Scout takes one attack off the next boss only, and is spent there", function()
	local run, p = new_run()
	p.coins = 100
	local reward = open(run, "BossScout")
	ok(Rewards.Take(run, "P1", 1))
	eq(p.coins, 100 - reward.options[1].price)
	eq(p.bossScout, 1)
	local tweaks = BossFight.Tweaks(p)
	eq(tweaks.scout, 1)
	local tempo = { toSeconds = function(b) return b * 60 / 150 end, toBeat = function(s) return s * 150 / 60 end }
	local boss = Map.Node(run.map, run.map.stretches[1].boss)
	local with = #BossFight.Plan(1, boss, 400, tempo, tweaks).attacks
	local without = #BossFight.Plan(1, boss, 400, tempo, BossFight.Tweaks(nil)).attacks
	eq(with, without - 1)
	-- a regular song is untouched
	local song
	for _, n in pairs(run.map.nodes) do if n.kind == "song" and not song then song = n end end
	eq(#BossFight.Plan(1, song, 400, tempo, tweaks).attacks, #BossFight.Plan(1, song, 400, tempo, BossFight.Tweaks(nil)).attacks)
	-- the boss's info says so
	ok(MapView.Info(run, "P1", boss.id).foot:find("Boss Scout"))
end)

-- -----------------------------------------------------------------------
-- hearts and XP

test("the Blood Bank buys max life or life, never the last of either", function()
	local run, p = new_run()
	local before = p.coins
	local reward = open(run, "BloodBank")
	local o, i = option(reward, "GiveMax")
	local max_before = p.maxLife
	ok(Rewards.Take(run, "P1", i))
	eq(p.maxLife, max_before - 1)
	eq(p.coins, before + o.coins)
	ok(p.life <= p.maxLife)
	-- at 2 max hearts: can't give a max heart
	p.maxLife, p.life = 2, 1
	local r2 = open(run, "BloodBank")
	ok(option(r2, "GiveMax").disabled)
	ok(option(r2, "GiveHeart").disabled, "1 heart left can't be given")
	Rewards.Take(run, "P1", 3)
	-- Gauge words it as a share of the gauge
	local g, gp = new_run({ lifebar = "gauge" })
	local r3 = open(g, "BloodBank")
	ok(option(r3, "GiveMax").text:find("5%%"), option(r3, "GiveMax").text)
	local _, gi = option(r3, "GiveHeart")
	local life = gp.life
	Rewards.Take(g, "P1", gi)
	eq(gp.life, life - RunState.Lifebars.gauge.perHeart)
end)

test("the Practice Room gives XP (a level up queues after it) or a heart", function()
	local run, p = new_run()
	p.xp = R.Levels.Needed(R.Levels.Level(p)) - 5
	open(run, "PracticeRoom")
	local done, _, line = Rewards.Take(run, "P1", 1)
	ok(done)
	ok(line:find("level up"), line)
	eq(Rewards.Current(p).kind, "level")

	local run2, p2 = new_run()
	p2.life = p2.maxLife - 1
	open(run2, "PracticeRoom")
	Rewards.Take(run2, "P1", 2)
	eq(p2.life, p2.maxLife)
end)

-- -----------------------------------------------------------------------
-- on the map

test("an event node opens on arrival and shows as ? on the map", function()
	for seed = 1, 200 do
		local run, p = new_run({ seed = seed })
		local first = run.map.columns[2]
		local ev
		for _, id in ipairs(first) do if Map.Node(run.map, id).kind == "event" then ev = id end end
		if ev then
			local view = MapView.New(run, "P1", POOL)
			local info = MapView.Info(run, "P1", ev)
			eq(info.heading, "EVENT")
			eq(info.title, "An event", "what's inside stays hidden")
			local face
			for _, n in ipairs(MapView.Layout(run, "P1").nodes) do if n.id == ev then face = n end end
			eq(face.text, "?")
			eq(face.label, "Event")
			-- get there: play a song that leads to it, then go to the event
			local from
			for _, id in ipairs(run.map.columns[1]) do
				for _, n in ipairs(Map.Node(run.map, id).next) do if n == ev then from = id end end
			end
			Run.Go(run, "P1", from)
			RunState.StartSong(p)
			Run.SongFinished(run, "P1", result(p.life))
			T.passRewards(R, run, "P1")
			ok(Run.Go(run, "P1", ev))
			local reward = Rewards.Current(p)
			eq(reward.kind, "event")
			eq(reward.event, Map.Node(run.map, ev).event)
			local panel = MapView.Reward(view, run, "P1")
			eq(panel.heading, "EVENT: " .. Events.Get(reward.event).name:upper())
			eq(panel.sub, Events.Get(reward.event).flavor)
			eq(panel.noSkip, true)
			eq(#panel.choices, #reward.options)
			-- out of time: the map leaves the event (or takes Practice Room's first)
			view.timer = 0.01
			eq(MapView.Tick(view, run, "P1", 1).go, "save")
			ok(not (Rewards.Current(p) and Rewards.Current(p).kind == "event"))
			return
		end
	end
	error("no seed put an event in the first shop column")
end)

test("the event panel greys out what you can't take and says why", function()
	local run, p = new_run()
	p.coins = 0
	open(run, "BossScout")
	local view = MapView.New(run, "P1", POOL)
	local panel = MapView.Reward(view, run, "P1")
	eq(panel.choices[1].disabled, true)
	ok(panel.choices[1].text:find("You need"), panel.choices[1].text)
	eq(panel.choices[2].rarity, "leave")
	eq(MapView.Input(view, run, "P1", "Start"), nil)
	ok(view.warn)
	eq(Rewards.Current(p).kind, "event", "still open")
	MapView.Input(view, run, "P1", "Right")
	eq(MapView.Input(view, run, "P1", "Start").go, "save")
	eq(Rewards.Current(p), nil)
	eq(view.message, "You leave.")
end)

test("full slots at an event go to the sell list, and back", function()
	local run, p = new_run()
	for _, pid in ipairs({ "Grip", "Mender", "Shield", "Interest", "Bargain" }) do Powerups.Gain(p, pid, 20) end
	local reward = open(run, "LostAndFound")
	local view = MapView.New(run, "P1", POOL)
	eq(MapView.Input(view, run, "P1", "Start"), nil)
	ok(view.swap, "the sell list opens")
	local swap = MapView.Swap(view, run, "P1")
	ok(swap.sub:find(Powerups.Get(reward.options[1].powerup).name), swap.sub)
	eq(MapView.Input(view, run, "P1", "Start").go, "save")
	ok(RunState.HasPowerup(p, reward.options[1].powerup))
	ok(not RunState.HasPowerup(p, "Grip"))
end)

test("an open event saves and loads", function()
	local run, p = new_run()
	p.coins = 99
	open(run, "Merchant")
	local text = R.Save.Write(run)
	local back = assert(R.Save.Read(text))
	local r = RunState.GetPlayer(back, "P1").rewards[1]
	eq(r.kind, "event")
	eq(r.event, "Merchant")
	T.same(r.choices, RunState.GetPlayer(run, "P1").rewards[1].choices)
end)

-- -----------------------------------------------------------------------
-- random encounters: songs hiding an event (Map.Encounters)

local encounters = function(run)
	local out = {}
	for _, n in pairs(run.map.nodes) do if n.encounter then out[#out + 1] = n end end
	return out
end

test("Standard hides 2 encounters on plain songs, never the first song, a boss's eve or an event twice", function()
	for seed = 1, 40 do
		local run = new_run({ seed = seed })
		local found = encounters(run)
		eq(#found, Map.Encounters.standard, "seed " .. seed)
		local seen = {}
		for _, n in pairs(run.map.nodes) do
			local e = n.event or n.encounter
			if e then ok(not seen[e], "seed " .. seed .. ": " .. e .. " twice"); seen[e] = true end
		end
		local stages = {}
		for _, n in ipairs(found) do
			eq(n.kind, "song", "seed " .. seed)
			ok(n.stage > 1, "seed " .. seed .. " stage " .. n.stage)
			ok(n.stage ~= run.map.stretches[n.stretch].bossStage - 1, "seed " .. seed .. " before a boss")
			ok(not stages[n.stage], "seed " .. seed .. ": two on stage " .. n.stage)
			stages[n.stage] = true
			ok(Events.Info[n.encounter], n.encounter)
		end
	end
end)

test("Long hides 3 encounters", function()
	for seed = 1, 20 do
		local run = new_run({ seed = seed, mode = "long" })
		eq(#encounters(run), Map.Encounters.long, "seed " .. seed)
	end
	eq(Map.Encounters.long, 3)
end)

test("encounters leave the rest of a seed's map alone, and Quick and Song Path have none", function()
	local saved = Map.Encounters.standard
	Map.Encounters.standard = 0
	local plain = new_run({ seed = 31 })
	Map.Encounters.standard = saved
	local run = new_run({ seed = 31 })
	for id, n in pairs(run.map.nodes) do
		local o = plain.map.nodes[id]
		ok(o, id)
		eq(n.kind, o.kind, id)
		eq(n.meter, o.meter, id)
		eq(n.event, o.event, id)
		eq(n.song and n.song.id, o.song and o.song.id, id)
	end
	eq(#encounters(new_run({ seed = 31, mode = "quick" })), 0)
	eq(#encounters(new_run({ seed = 31, rules = "songs" })), 0)
end)

test("clearing an encounter song opens its event first; failing it doesn't", function()
	local run, p = new_run({ seed = 5 })
	local target = encounters(run)[1]
	-- walk to the encounter's stage, then play the encounter song
	while true do
		T.passRewards(R, run, "P1")
		local choices, pick = Run.Choices(run, "P1"), nil
		for _, id in ipairs(choices) do if id == target.id then pick = id end end
		if not pick then
			for _, id in ipairs(choices) do
				local n = Map.Node(run.map, id)
				if not pick and (n.kind == "song" or n.kind == "shop") and not n.encounter then pick = id end
			end
		end
		pick = pick or choices[1]
		Run.Go(run, "P1", pick)
		local node = Map.Node(run.map, pick)
		if Map.IsSong(node) then
			RunState.StartSong(p)
			local r = Run.SongFinished(run, "P1", result(p.life))
			if pick == target.id then
				eq(r.encounter, target.encounter)
				eq(p.history[#p.history].encounter, target.encounter)
				local reward = Rewards.Current(p)
				eq(reward.kind, "event")
				eq(reward.event, target.encounter)
				eq(reward.encounter, true)
				eq(MapView.Reward({ rewardIndex = 1 }, run, "P1").heading:sub(1, 11), "ENCOUNTER: ")
				break
			end
			ok(r.encounter == nil)
		end
	end
	-- the same song failed: no encounter, the run is over
	local run2, p2 = new_run({ seed = 5 })
	p2.position = nil
	local node = Map.Node(run2.map, target.id)
	-- stand the player on it directly
	p2.position = target.id
	RunState.StartSong(p2)
	local r = Run.SongFinished(run2, "P1", result(0, { failed = true }))
	ok(r.encounter == nil)
	ok(Rewards.Current(p2) == nil)
	eq(node.encounter, target.encounter)
end)
