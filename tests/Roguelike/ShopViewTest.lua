local T, sandbox = ...
local R = sandbox()
local ShopView, Shop, Run, RunState, Powerups = R.ShopView, R.Shop, R.Run, R.RunState, R.Powerups
local test, eq, ok = T.test, T.eq, T.ok

local POOL = T.songPool()

-- A Standard run, standing in the first shop with some coins.
local at_shop = function(coins, seed)
	local run = Run.New({ startPowerup = false, seed = seed or 21, mode = "standard", lifebar = "battery",
		songListVersion = 1, bandFloor = 9, bandCeiling = 11, songs = POOL })
	local player = RunState.GetPlayer(run, "P1")
	Run.Go(run, "P1", run.map.start[1])
	Run.SongFinished(run, "P1", { score = 0.97, counts = { W1 = 400 }, maxCombo = 400, endCombo = 400, life = player.life })
	assert(Run.Go(run, "P1", Run.Choices(run, "P1")[1]))
	player.coins = coins or 200
	local view = ShopView.New(run, "P1")
	return run, player, view
end

local press = function(view, run, ...)
	local action
	for i = 1, select("#", ...) do action = ShopView.Input(view, run, "P1", (select(i, ...))) end
	return action
end

local kinds = function(items)
	local t = {}
	for i, it in ipairs(items) do t[i] = it.kind end
	return table.concat(t, ",")
end

local index_of = function(run, kind)
	for i, it in ipairs(ShopView.Items(run, "P1")) do if it.kind == kind then return i end end
end

test("the row: 2 power-ups, Heal, Remove for a curse, Reroll and Leave", function()
	local run, player = at_shop()
	player.shop.deal = nil  -- this shop has one; see the deal tests
	eq(kinds(ShopView.Items(run, "P1")), "powerup,powerup,heal,reroll,leave")
	R.Curses.Add(player, "Hidden")
	local items = ShopView.Items(run, "P1")
	eq(kinds(items), "powerup,powerup,heal,curse,reroll,leave")
	eq(items[4].name, "Remove Hidden")
	eq(items[3].name, "Heal 1 heart")
	eq(items[5].price, 10)
	eq(items[5].next, 15)
	eq(items[1].price, Shop.PowerupPrice(player, items[1].id))
end)

test("Start buys a power-up at once, and the coins go", function()
	local run, player, view = at_shop(200)
	local it = ShopView.Items(run, "P1")[1]
	T.same(press(view, run, "Start"), { go = "save" })
	ok(RunState.HasPowerup(player, it.id))
	eq(player.coins, 200 - it.price)
	ok(view.message:find("You bought"))
	eq(view.sound, "buy")
	view.sound = nil
	eq(ShopView.Items(run, "P1")[1].sold, true)
	eq(press(view, run, "Start"), nil)
	eq(view.warn, true)
	eq(view.sound, nil)  -- a refusal has no event sound; the screen buzzes
end)

test("too few coins: nothing is bought, and the panel says how many are missing", function()
	local run, player, view = at_shop(3)
	local d = ShopView.Detail(view, run, "P1")
	ok(d.after:find("Need"), d.after)
	eq(d.buttonOff, true)
	eq(press(view, run, "Start"), nil)
	eq(view.message, "Not enough coins.")
	eq(#player.powerups, 0)
	eq(player.coins, 3)
end)

test("buying with full slots moves to your power-ups to sell one", function()
	local run, player, view = at_shop(500)
	local offered = {}
	for _, it in ipairs(ShopView.Items(run, "P1")) do if it.id then offered[it.id] = true end end
	local n = 0
	for _, p in ipairs(Powerups.List) do
		if n < 5 and not offered[p.id] and p.id ~= "GlassCannon" and p.id ~= "ExtraLife" then
			Powerups.Gain(player, p.id, 20); n = n + 1
		end
	end
	eq(#player.powerups, 5)
	eq(press(view, run, "Start"), nil)
	eq(view.row, "held")
	eq(view.warn, true)
	-- sell asks twice
	local first = player.powerups[1].id
	eq(press(view, run, "Start"), nil)
	ok(view.message:find("again"))
	ok(RunState.HasPowerup(player, first))
	local coins = player.coins
	local pick = ShopView.Items(run, "P1")[1]
	T.same(press(view, run, "Start"), { go = "save" })
	ok(not RunState.HasPowerup(player, first))
	-- half of 20 back, and the pick bought with it (a swap)
	eq(player.coins, coins + 10 - pick.price)
	eq(view.sound, "buy")
	eq(view.row, "shop")
	eq(#player.powerups, 5)
end)

test("moving away cancels a sell", function()
	local run, player, view = at_shop()
	Powerups.Gain(player, "Interest", 20)
	Powerups.Gain(player, "Vampire", 45)
	press(view, run, "Down", "Start", "Right", "Start")
	ok(RunState.HasPowerup(player, "Interest"))
	ok(RunState.HasPowerup(player, "Vampire"))
	eq(view.confirmSell, "Vampire")
end)

test("Down does nothing with no power-ups to sell; the cursor stays on the row", function()
	local run, player, view = at_shop()
	press(view, run, "Down")
	eq(view.row, "shop")
	press(view, run, "Left", "Left", "Left")
	eq(view.index, 1)
	press(view, run, "Right", "Right", "Right", "Right", "Right", "Right", "Right")
	eq(view.index, #ShopView.Items(run, "P1"))
end)

test("Heal heals 1 heart, and is refused at full hearts", function()
	local run, player, view = at_shop(200)
	view.index = index_of(run, "heal")
	eq(ShopView.Detail(view, run, "P1").buttonOff, true)
	eq(press(view, run, "Start"), nil)
	eq(view.message, "Your hearts are already full.")
	RunState.Damage(player, 3)
	local life = player.life
	T.same(press(view, run, "Start"), { go = "save" })
	eq(player.life, life + 1)
	eq(view.message, "You heal 1 heart.")
	eq(view.sound, "heal")
end)

test("two or more curses share one Remove a curse card", function()
	local run, player = at_shop(200)
	player.shop.deal = nil
	R.Curses.Add(player, "Hidden")
	R.Curses.Add(player, "Drunk")
	R.Curses.Add(player, "Shuffle")
	local items = ShopView.Items(run, "P1")
	local i = index_of(run, "curses")
	ok(i, "one shared card")
	eq(index_of(run, "curse"), nil, "no card per curse")
	eq(items[i].count, 3)
	eq(items[i].name, "Remove a curse")
	eq(items[i].price, Shop.Price(player, Shop.BasePrices.removeCurse))
end)

test("the curse pick: Start opens it, Left and Right go round, Start lifts the one shown", function()
	local run, player, view = at_shop(200)
	player.shop.deal = nil
	R.Curses.Add(player, "Hidden")
	R.Curses.Add(player, "Drunk")
	R.Curses.Add(player, "Shuffle")
	view.index = index_of(run, "curses")
	eq(press(view, run, "Start"), nil)
	eq(view.cursePick, 1)
	eq(player.coins, 200, "opening the pick is free")
	local d = ShopView.Detail(view, run, "P1")
	eq(d.title, "Remove Hidden")
	eq(d.tag, "CURSED \194\183 1 OF 3")
	eq(d.button, "REMOVE")
	press(view, run, "Left")
	eq(ShopView.Detail(view, run, "P1").title, "Remove Shuffle", "Left wraps to the last")
	press(view, run, "Right", "Right")
	eq(ShopView.Detail(view, run, "P1").title, "Remove Drunk")
	eq(view.index, index_of(run, "curses"), "the row doesn't move")
	T.same(press(view, run, "Start"), { go = "save" })
	ok(not RunState.HasCurse(player, "Drunk"))
	ok(RunState.HasCurse(player, "Hidden") and RunState.HasCurse(player, "Shuffle"))
	eq(player.coins, 200 - Shop.Price(player, Shop.BasePrices.removeCurse))
	eq(view.cursePick, nil)
	eq(view.sound, "heal")
	-- two left: still the shared card; one more lifted leaves a plain card
	ok(index_of(run, "curses"))
	press(view, run, "Start", "Start")
	eq(index_of(run, "curses"), nil)
	local single = ShopView.Items(run, "P1")[index_of(run, "curse")]
	eq(single.name, "Remove Shuffle")
end)

test("the curse pick: Up or Back cancels without paying; no coins, no pick", function()
	local run, player, view = at_shop(200)
	player.shop.deal = nil
	R.Curses.Add(player, "Hidden")
	R.Curses.Add(player, "Drunk")
	view.index = index_of(run, "curses")
	press(view, run, "Start", "Up")
	eq(view.cursePick, nil)
	eq(view.row, "shop")
	press(view, run, "Start", "Back")
	eq(view.cursePick, nil)
	eq(view.confirm, nil, "Back only cancels the pick, it doesn't ask to quit")
	ok(RunState.HasCurse(player, "Hidden") and RunState.HasCurse(player, "Drunk"))
	eq(player.coins, 200)
	player.coins = 5
	eq(press(view, run, "Start"), nil)
	eq(view.cursePick, nil)
	ok(view.warn)
	eq(ShopView.Detail(view, run, "P1").buttonOff, true)
end)

test("a curse just taken in the deal doesn't count toward the shared card", function()
	local run, player = at_shop(200)
	R.Curses.Add(player, "Hidden")
	player.shop.deal = { curse = "Drunk", reward = "coins", amount = 30, taken = false }
	ok(Shop.TakeDeal(run, "P1"))
	eq(index_of(run, "curses"), nil)
	eq(ShopView.Items(run, "P1")[index_of(run, "curse")].curse, "Hidden")
end)

test("removing a curse lifts it, and its card goes", function()
	local run, player, view = at_shop(200)
	R.Curses.Add(player, "Drunk")
	view.index = index_of(run, "curse")
	T.same(press(view, run, "Start"), { go = "save" })
	ok(not RunState.HasCurse(player, "Drunk"))
	eq(index_of(run, "curse"), nil)
	eq(view.sound, "heal")
end)

test("Reroll replaces the power-ups and costs more each time", function()
	local run, player, view = at_shop(200)
	local before = ShopView.Items(run, "P1")[1].id
	view.index = index_of(run, "reroll")
	T.same(press(view, run, "Start"), { go = "save" })
	eq(player.coins, 190)
	eq(view.sound, "reroll")
	ok(ShopView.Items(run, "P1")[1].id ~= before)
	eq(ShopView.Items(run, "P1")[view.index].price, 15)
end)

test("Leave closes the shop and goes back to the map", function()
	local run, player, view = at_shop()
	view.index = index_of(run, "leave")
	T.same(press(view, run, "Start"), { go = "leave" })
	eq(player.shop, nil)
	eq(R.MapView.Mode(run, "P1"), "map")
end)

test("the timer closes the shop with nothing bought", function()
	local run, player, view = at_shop(200)
	eq(ShopView.Tick(view, run, "P1", 30), nil)
	T.same(ShopView.Tick(view, run, "P1", 31), { go = "leave" })
	eq(player.shop, nil)
	eq(player.coins, 200)
end)

test("Back asks first, then quits with the shop still open, and it reopens the same", function()
	local run, player, view = at_shop(200)
	local stock = ShopView.Items(run, "P1")[1].id
	eq(press(view, run, "Back"), nil)
	ok(view.message:find("Back again"))
	T.same(press(view, run, "Back"), { go = "quit" })
	ok(player.shop)
	local again = ShopView.New(run, "P1")
	eq(ShopView.Items(run, "P1")[1].id, stock)
	eq(again.row, "shop")
end)

test("the top bar shows the price rise after a boss", function()
	local run, player = at_shop()
	eq(ShopView.TopBar(run, "P1").line, "Power-ups 0/5")
	player.bossesBeaten = 1
	eq(ShopView.TopBar(run, "P1").line, "Power-ups 0/5 \194\183 prices +15%")
end)

-- -----------------------------------------------------------------------
-- Second Wind

-- A Standard run walked to the shop before the mini boss (after song 3),
-- with life set before the shop opens.
local before_boss = function(lifebar, life)
	local run = Run.New({ startPowerup = false, seed = 21, mode = "standard", lifebar = lifebar or "battery",
		songListVersion = 1, bandFloor = 9, bandCeiling = 11, songs = POOL })
	local player = RunState.GetPlayer(run, "P1")
	Run.Go(run, "P1", run.map.start[1])
	for i = 1, 3 do
		Run.SongFinished(run, "P1", { score = 0.97, counts = { W1 = 400 }, maxCombo = 400, endCombo = 400, life = player.life })
		T.passRewards(R, run, "P1")
		assert(Run.Go(run, "P1", Run.Choices(run, "P1")[1]))
		if i < 3 then
			Shop.Open(run, "P1", player.position)
			Shop.Close(run, "P1")
			assert(Run.Go(run, "P1", Run.Choices(run, "P1")[1]))
		end
	end
	player.life = life
	return run, player
end

test("the shop before a boss offers Second Wind when you're low", function()
	local run, player = before_boss("battery", 1)
	local coins = player.coins
	local view = ShopView.New(run, "P1")
	eq(view.wind, 1)
	local panel = ShopView.SecondWind(view, run, "P1")
	eq(panel.title, "SECOND WIND")
	ok(panel.text:find("1 heart", 1, true), panel.text)
	eq(panel.choices[1].label, "Heal 2 hearts")
	eq(panel.choices[2].label, "Take 50 coins")
	-- the shop's time stands still until it's answered
	eq(ShopView.Tick(view, run, "P1", 100), nil)
	eq(view.timer, ShopView.Seconds)
	-- the shop's buttons don't reach the shop meanwhile
	press(view, run, "Right")
	eq(view.wind, 2)
	press(view, run, "Left")
	T.same(press(view, run, "Start"), { go = "save" })
	eq(player.life, 3)
	eq(player.coins, coins)
	eq(view.wind, nil)
	-- once per shop, even reopened
	eq(Shop.SecondWindOffered(run, "P1"), false)
	eq(ShopView.New(run, "P1").wind, nil)
end)

test("turning Second Wind down pays 50 coins", function()
	local run, player = before_boss("battery", 1)
	local coins = player.coins
	local view = ShopView.New(run, "P1")
	press(view, run, "Right", "Start")
	eq(player.life, 1)
	eq(player.coins, coins + 50)
	eq(player.secondWind[player.shop.node], "coins")
end)

test("no Second Wind above 1 heart, or in a shop that isn't before a boss", function()
	local run = before_boss("battery", 2)
	eq(ShopView.New(run, "P1").wind, nil)
	local run2, player2 = at_shop(50)
	player2.life = 1
	eq(Shop.SecondWindOffered(run2, "P1"), false)
	eq(Shop.TakeSecondWind(run2, "P1", "heal"), false)
end)

test("on Gauge, Second Wind comes under 20% and heals 10%", function()
	local run = before_boss("gauge", 200)
	eq(Shop.SecondWindOffered(run, "P1"), false)
	local run2, player2 = before_boss("gauge", 190)
	local view = ShopView.New(run2, "P1")
	local panel = ShopView.SecondWind(view, run2, "P1")
	ok(panel.text:find("19%", 1, true), panel.text)
	eq(panel.choices[1].detail, "+10% of the gauge")
	press(view, run2, "Start")
	eq(player2.life, 290)
end)

-- -----------------------------------------------------------------------
-- deals

-- the first shop, with this deal in it (the test sets it)
local at_deal = function(curse, reward, amount)
	local run, player, view = at_shop(100)
	player.shop.deal = { curse = curse, reward = reward, amount = amount, taken = false }
	return run, player, view
end

test("deal: a card after the services, with the curse and the reward", function()
	local run, player, view = at_deal("Hidden", "hearts", 4)
	local items = ShopView.Items(run, "P1")
	eq(kinds(items), "powerup,powerup,heal,deal,reroll,leave")
	eq(items[4].name, "Hidden for 3 songs")
	eq(items[4].reward, "+4 hearts")
	eq(items[4].price, nil)
	view.index = 4
	local d = ShopView.Detail(view, run, "P1")
	eq(d.title, "Deal: Hidden")
	eq(d.button, "TAKE DEAL")
	ok(d.text:find("Arrows fade out near the receptors for 3 songs.", 1, true), d.text)
	ok(d.text:find("+4 hearts", 1, true), d.text)
end)

test("deal: names and rewards for each kind", function()
	eq(ShopView.DealName(R.Curses.Get("Shuffle")), "Shuffle until boss")
	eq(ShopView.DealName(R.Curses.Get("Drunk")), "Drunk for 2 songs")
	local _, player = at_shop()
	eq(ShopView.DealReward(player, { reward = "coins", amount = 55 }), "+55 coins")
	player.lifebar = "gauge"
	eq(ShopView.DealReward(player, { reward = "hearts", amount = 4 }), "+20% gauge")
end)

test("deal: Start takes it once; the curse can't be removed in this shop", function()
	local run, player, view = at_deal("Drunk", "coins", 35)
	view.index = index_of(run, "deal")
	local coins = player.coins
	eq(press(view, run, "Start").go, "save")
	eq(player.coins, coins + 35)
	ok(RunState.HasCurse(player, "Drunk"))
	ok(view.message:find("Deal taken", 1, true), view.message)
	eq(view.sound, "curse")
	-- no Remove Drunk card here, and the deal shows as taken
	eq(index_of(run, "curse"), nil)
	local it = ShopView.Items(run, "P1")[index_of(run, "deal")]
	ok(it.sold)
	view.index = index_of(run, "deal")
	eq(ShopView.Detail(view, run, "P1").buttonOff, true)
	eq(press(view, run, "Start"), nil)
	eq(player.coins, coins + 35)
end)

test("the shop's top bar carries the curse chip", function()
	local run, player = at_shop()
	eq(ShopView.TopBar(run, "P1").curse, nil)
	player.curses = { { id = "Brittle", songsLeft = 2 } }
	eq(ShopView.TopBar(run, "P1").curse.text, "Brittle \194\183 2 left")
end)

-- fills the 5 slots with power-ups the shop doesn't offer
local fill_slots = function(run, player)
	local offered = {}
	for _, it in ipairs(ShopView.Items(run, "P1")) do if it.id then offered[it.id] = true end end
	local n = 0
	for _, p in ipairs(Powerups.List) do
		if n < 5 and not offered[p.id] and p.id ~= "GlassCannon" and p.id ~= "ExtraLife" then
			Powerups.Gain(player, p.id, 20); n = n + 1
		end
	end
end

test("with full slots, selling one buys the pick: a swap", function()
	local run, player, view = at_shop(500)
	fill_slots(run, player)
	local pick = ShopView.Items(run, "P1")[1]
	press(view, run, "Start")
	eq(view.row, "held")
	ok(view.message:find(pick.name, 1, true))
	local first = player.powerups[1].id
	ok(ShopView.Detail(view, run, "P1").after:find("then buys " .. pick.name, 1, true))
	press(view, run, "Start", "Start")
	ok(not RunState.HasPowerup(player, first))
	ok(RunState.HasPowerup(player, pick.id))
	eq(#player.powerups, 5)
	eq(view.message, ("Sold %s, bought %s."):format(Powerups.Get(first).name, pick.name))
	eq(view.row, "shop")
	eq(view.swapFor, nil)
end)

test("a swap is forgotten back on the shop row, and short coins only sell", function()
	local run, player, view = at_shop(500)
	fill_slots(run, player)
	press(view, run, "Start", "Up")
	eq(view.swapFor, nil)
	-- a plain sell from the held row buys nothing
	press(view, run, "Down", "Start", "Start")
	eq(#player.powerups, 4)

	run, player, view = at_shop(0)
	fill_slots(run, player)
	local pick = ShopView.Items(run, "P1")[1]
	press(view, run, "Start")
	ok(ShopView.Detail(view, run, "P1").afterWarn)
	press(view, run, "Start", "Start")
	eq(#player.powerups, 4)
	ok(not RunState.HasPowerup(player, pick.id))
	eq(view.warn, true)
end)

test("the Upgrade card: pick a power-up, see its + version, Start twice", function()
	local run, player, view = at_shop(200)
	local has_card = function()
		for i, it in ipairs(ShopView.Items(run, "P1")) do if it.kind == "upgrade" then return i, it end end
	end
	eq(has_card(), nil, "nothing held, no card")
	Powerups.Gain(player, "Mender", 35)
	Powerups.Gain(player, "Grip", 15)
	local at, card = has_card()
	ok(at)
	eq(card.name, "Upgrade a power-up")
	eq(card.price, 40, "from the cheapest")
	view.index = at
	press(view, run, "Start")
	eq(view.row, "held")
	eq(view.upgrade, true)
	eq(ShopView.Held(run, "P1")[view.heldIndex].id, "Mender", "starts on the first one")
	eq(ShopView.Detail(view, run, "P1").after, "Becomes Mender+")
	ok(ShopView.Detail(view, run, "P1").text:find("2 if it had no Misses", 1, true))
	press(view, run, "Start")
	ok(not Powerups.IsPlus(player, "Mender"), "asks twice")
	eq(view.message, "Press Start again to make Mender into Mender+ for 55 coins.")
	T.same(press(view, run, "Start"), { go = "save" })
	ok(Powerups.IsPlus(player, "Mender"))
	eq(player.coins, 145)
	eq(view.row, "shop")
	eq(view.message, "Mender became Mender+.")
	eq(ShopView.Held(run, "P1")[1].name, "Mender+")
	eq(ShopView.Held(run, "P1")[1].short, "MND+")
	local _, done = has_card()
	eq(done.sold, true)
	press(view, run, "Start")
	eq(view.row, "shop")
	eq(view.message, "You already upgraded in this shop.")
end)

test("upgrading refuses a + power-up, and Up forgets it", function()
	local run, player, view = at_shop(200)
	Powerups.Gain(player, "Mender", 35)
	Powerups.Gain(player, "Grip", 15)
	Powerups.MakePlus(player, "Mender", 0)
	for i, it in ipairs(ShopView.Items(run, "P1")) do if it.kind == "upgrade" then view.index = i end end
	press(view, run, "Start")
	eq(ShopView.Held(run, "P1")[view.heldIndex].id, "Grip", "starts on one that can")
	press(view, run, "Left")
	eq(ShopView.Held(run, "P1")[view.heldIndex].id, "Mender")
	eq(ShopView.Detail(view, run, "P1").after, "Already upgraded")
	press(view, run, "Start")
	eq(view.message, "Mender+ is already upgraded.")
	press(view, run, "Up")
	eq(view.upgrade, nil)
	-- a plain trip down sells again
	press(view, run, "Down")
	ok(ShopView.Detail(view, run, "P1").after:find("Sells for"))
end)
