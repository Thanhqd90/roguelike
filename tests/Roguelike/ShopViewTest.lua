local T, sandbox = ...
local R = sandbox()
local ShopView, Shop, Run, RunState, Powerups = R.ShopView, R.Shop, R.Run, R.RunState, R.Powerups
local test, eq, ok = T.test, T.eq, T.ok

local POOL = T.songPool()

-- A Standard run, standing in the first shop with some coins.
local at_shop = function(coins, seed)
	local run = Run.New({ seed = seed or 21, mode = "standard", lifebar = "battery",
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

test("the row: 2 power-ups, Heal, a Remove per curse, Reroll and Leave", function()
	local run, player = at_shop()
	eq(kinds(ShopView.Items(run, "P1")), "powerup,powerup,heal,reroll,leave")
	R.Curses.Add(player, "Hidden")
	local items = ShopView.Items(run, "P1")
	eq(kinds(items), "powerup,powerup,heal,curse,reroll,leave")
	eq(items[4].name, "Remove Hidden")
	eq(items[3].name, "Heal 2 hearts")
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
	eq(ShopView.Items(run, "P1")[1].sold, true)
	eq(press(view, run, "Start"), nil)
	eq(view.warn, true)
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
	T.same(press(view, run, "Start"), { go = "save" })
	ok(not RunState.HasPowerup(player, first))
	eq(player.coins, coins + 10)  -- half of 20
	-- back up, and now the buy goes through
	press(view, run, "Up")
	eq(view.row, "shop")
	T.same(press(view, run, "Start"), { go = "save" })
	eq(#player.powerups, 5)
end)

test("moving away cancels a sell", function()
	local run, player, view = at_shop()
	Powerups.Gain(player, "Interest", 20)
	Powerups.Gain(player, "Scout", 45)
	press(view, run, "Down", "Start", "Right", "Start")
	ok(RunState.HasPowerup(player, "Interest"))
	ok(RunState.HasPowerup(player, "Scout"))
	eq(view.confirmSell, "Scout")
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

test("Heal heals 2 hearts, and is refused at full hearts", function()
	local run, player, view = at_shop(200)
	view.index = index_of(run, "heal")
	eq(ShopView.Detail(view, run, "P1").buttonOff, true)
	eq(press(view, run, "Start"), nil)
	eq(view.message, "Your hearts are already full.")
	RunState.Damage(player, 3)
	local life = player.life
	T.same(press(view, run, "Start"), { go = "save" })
	eq(player.life, life + 2)
	eq(view.message, "You heal 2 hearts.")
end)

test("removing a curse lifts it, and its card goes", function()
	local run, player, view = at_shop(200)
	R.Curses.Add(player, "Drunk")
	view.index = index_of(run, "curse")
	T.same(press(view, run, "Start"), { go = "save" })
	ok(not RunState.HasCurse(player, "Drunk"))
	eq(index_of(run, "curse"), nil)
end)

test("Reroll replaces the power-ups and costs more each time", function()
	local run, player, view = at_shop(200)
	local before = ShopView.Items(run, "P1")[1].id
	view.index = index_of(run, "reroll")
	T.same(press(view, run, "Start"), { go = "save" })
	eq(player.coins, 190)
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

-- A Standard run walked to the shop before the mini boss (after song 2),
-- with life set before the shop opens.
local before_boss = function(lifebar, life)
	local run = Run.New({ seed = 21, mode = "standard", lifebar = lifebar or "battery",
		songListVersion = 1, bandFloor = 9, bandCeiling = 11, songs = POOL })
	local player = RunState.GetPlayer(run, "P1")
	Run.Go(run, "P1", run.map.start[1])
	for _ = 1, 2 do
		Run.SongFinished(run, "P1", { score = 0.97, counts = { W1 = 400 }, maxCombo = 400, endCombo = 400, life = player.life })
		assert(Run.Go(run, "P1", Run.Choices(run, "P1")[1]))
		if _ == 1 then
			Shop.Open(run, "P1", player.position)
			Shop.Close(run, "P1")
			assert(Run.Go(run, "P1", Run.Choices(run, "P1")[1]))
		end
	end
	player.life = life
	return run, player
end

test("the shop before a boss offers Second Wind when you're low", function()
	local run, player = before_boss("battery", 2)
	local coins = player.coins
	local view = ShopView.New(run, "P1")
	eq(view.wind, 1)
	local panel = ShopView.SecondWind(view, run, "P1")
	eq(panel.title, "SECOND WIND")
	ok(panel.text:find("2 hearts", 1, true), panel.text)
	eq(panel.choices[1].label, "Heal 4 hearts")
	eq(panel.choices[2].label, "Take 50 coins")
	-- the shop's time stands still until it's answered
	eq(ShopView.Tick(view, run, "P1", 100), nil)
	eq(view.timer, ShopView.Seconds)
	-- the shop's buttons don't reach the shop meanwhile
	press(view, run, "Right")
	eq(view.wind, 2)
	press(view, run, "Left")
	T.same(press(view, run, "Start"), { go = "save" })
	eq(player.life, 6)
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

test("no Second Wind above 2 hearts, or in a shop that isn't before a boss", function()
	local run = before_boss("battery", 3)
	eq(ShopView.New(run, "P1").wind, nil)
	local run2, player2 = at_shop(50)
	player2.life = 1
	eq(Shop.SecondWindOffered(run2, "P1"), false)
	eq(Shop.TakeSecondWind(run2, "P1", "heal"), false)
end)

test("on Gauge, Second Wind comes under 20% and heals 20%", function()
	local run = before_boss("gauge", 200)
	eq(Shop.SecondWindOffered(run, "P1"), false)
	local run2, player2 = before_boss("gauge", 190)
	local view = ShopView.New(run2, "P1")
	local panel = ShopView.SecondWind(view, run2, "P1")
	ok(panel.text:find("19%", 1, true), panel.text)
	eq(panel.choices[1].detail, "+20% of the gauge")
	press(view, run2, "Start")
	eq(player2.life, 390)
end)
