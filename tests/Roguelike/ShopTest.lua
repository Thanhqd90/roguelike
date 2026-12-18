local T, sandbox = ...
local R = sandbox()
local Shop, RunState, Powerups = R.Shop, R.RunState, R.Powerups
local test, eq, ok = T.test, T.eq, T.ok

local new_run = function(seed)
	local run = R.Run.New({ seed = seed or 2024, mode = "standard", lifebar = "battery", songListVersion = 1, songs = T.songPool() })
	return run, RunState.GetPlayer(run, "P1")
end

local ids_of = function(shop)
	local t = {}
	for i, o in ipairs(shop.offers) do t[i] = o and o.id or "-" end
	return table.concat(t, ",")
end

-- -----------------------------------------------------------------------
-- prices

test("base prices before any boss", function()
	local _, p = new_run()
	eq(Shop.Price(p, Shop.BasePrices.common), 20)
	eq(Shop.Price(p, Shop.BasePrices.uncommon), 45)
	eq(Shop.Price(p, Shop.BasePrices.rare), 80)
	eq(Shop.Price(p, Shop.BasePrices.heal), 25)
	eq(Shop.Price(p, Shop.BasePrices.breakTime), 15)
end)

test("prices after one boss match the Shop mock-up", function()
	local _, p = new_run()
	p.bossesBeaten = 1
	eq(Shop.Price(p, Shop.BasePrices.uncommon), 52)
	eq(Shop.Price(p, Shop.BasePrices.common), 23)
	eq(Shop.Price(p, Shop.BasePrices.heal), 29)
	eq(Shop.Price(p, Shop.BasePrices.breakTime), 17)
	eq(Shop.Price(p, Shop.BasePrices.removeCurse), 46)
end)

test("prices compound after each boss", function()
	local _, p = new_run()
	p.bossesBeaten = 2
	eq(Shop.Price(p, Shop.BasePrices.rare), 106)  -- 80 x 1.3225 = 105.8
end)

test("rerolls cost 10, 15, 20, then 5 more each time", function()
	eq(Shop.RerollPrice({ rerolls = 0 }), 10)
	eq(Shop.RerollPrice({ rerolls = 1 }), 15)
	eq(Shop.RerollPrice({ rerolls = 2 }), 20)
	eq(Shop.RerollPrice({ rerolls = 3 }), 25)
end)

-- -----------------------------------------------------------------------
-- stock

test("a shop offers 2 different power-ups the player doesn't hold", function()
	for seed = 1, 40 do
		local run, p = new_run(seed)
		Powerups.Gain(p, "Interest", 0)
		local shop = Shop.Open(run, "P1", "1-2-3")
		eq(#shop.offers, 2)
		ok(shop.offers[1].id ~= shop.offers[2].id, "seed " .. seed)
		for _, o in ipairs(shop.offers) do ok(o.id ~= "Interest", "offered a held power-up") end
	end
end)

test("rerolls never show anything already offered in that shop", function()
	local run, p = new_run()
	p.coins = 1000
	local shop = Shop.Open(run, "P1", "1-2-3")
	local seen = {}
	for _, o in ipairs(shop.offers) do seen[o.id] = true end
	for _ = 1, 4 do
		ok(Shop.Reroll(run, "P1"))
		for _, o in ipairs(shop.offers) do
			if o then
				ok(not seen[o.id], o.id .. " was offered twice")
				seen[o.id] = true
			end
		end
	end
	eq(p.coins, 1000 - 10 - 15 - 20 - 25)
end)

test("a shop runs out rather than repeat", function()
	local run, p = new_run()
	p.coins = 10000
	local shop = Shop.Open(run, "P1", "1-2-3")
	for _ = 1, 10 do Shop.Reroll(run, "P1") end
	eq(shop.offers[1], false)
	eq(shop.offers[2], false)
end)

test("the same shop on the same seed has the same stock", function()
	local a = new_run(77)
	local b = new_run(77)
	eq(ids_of(Shop.Open(a, "P1", "1-2-3")), ids_of(Shop.Open(b, "P1", "1-2-3")))
end)

test("rerolling one shop doesn't change another", function()
	local a, pa = new_run(77)
	local b = new_run(77)
	pa.coins = 100
	Shop.Open(a, "P1", "1-2-3")
	Shop.Reroll(a, "P1")
	Shop.Reroll(a, "P1")
	Shop.Close(a, "P1")
	Shop.Open(b, "P1", "1-2-3")
	Shop.Close(b, "P1")
	eq(ids_of(Shop.Open(a, "P1", "2-2-3")), ids_of(Shop.Open(b, "P1", "2-2-3")))
end)

test("reopening a shop keeps its stock and reroll count", function()
	local run, p = new_run()
	p.coins = 100
	local shop = Shop.Open(run, "P1", "1-2-3")
	Shop.Reroll(run, "P1")
	local stock = ids_of(shop)
	local again = Shop.Open(run, "P1", "1-2-3")
	eq(ids_of(again), stock)
	eq(again.rerolls, 1)
end)

test("only power-ups in the run's pool are offered", function()
	local run = R.Run.New({ seed = 5, mode = "standard", lifebar = "battery", songListVersion = 1,
		songs = T.songPool(), powerupPool = { "Interest", "Vampire", "Phoenix" } })
	local p = RunState.GetPlayer(run, "P1")
	p.coins = 1000
	local seen = {}
	local shop = Shop.Open(run, "P1", "1-2-3")
	for _ = 1, 3 do
		for _, o in ipairs(shop.offers) do if o then seen[o.id] = true end end
		Shop.Reroll(run, "P1")
	end
	local n = 0
	for id in pairs(seen) do
		ok(id == "Interest" or id == "Vampire" or id == "Phoenix", id)
		n = n + 1
	end
	eq(n, 3)
end)

-- -----------------------------------------------------------------------
-- rare odds

test("rare odds: 5%, +3 per shop without a rare, back to 5% after one", function()
	local run, p = new_run()
	eq(Shop.RareOdds(p), 5)
	local shop = Shop.Open(run, "P1", "1-2-3")
	shop.sawRare = false
	Shop.Close(run, "P1")
	eq(Shop.RareOdds(p), 8)
	shop = Shop.Open(run, "P1", "1-4-3")
	shop.sawRare = false
	Shop.Close(run, "P1")
	eq(Shop.RareOdds(p), 11)
	shop = Shop.Open(run, "P1", "2-2-3")
	shop.sawRare = true
	Shop.Close(run, "P1")
	eq(Shop.RareOdds(p), 5)
end)

test("an elite win lifts the next shop's rare odds to 20%, once", function()
	local run, p = new_run()
	p.eliteRareBoost = true
	eq(Shop.RareOdds(p), 20)
	eq(Shop.Open(run, "P1", "1-2-3").rareOdds, 20)
	Shop.Close(run, "P1")
	ok(Shop.RareOdds(p) < 20)
end)

test("rares show up about as often as the odds say", function()
	local rares, slots = 0, 0
	for seed = 1, 400 do
		local run = new_run(seed)
		for _, o in ipairs(Shop.Open(run, "P1", "1-2-3").offers) do
			slots = slots + 1
			if Powerups.Get(o.id).rarity == "rare" then rares = rares + 1 end
		end
	end
	T.near(rares / slots, 0.05, 0.03)
end)

-- -----------------------------------------------------------------------
-- buying

test("buying a power-up spends coins and adds it at the price paid", function()
	local run, p = new_run()
	local shop = Shop.Open(run, "P1", "1-2-3")
	local offer = shop.offers[1]
	p.coins = offer.price
	ok(Shop.BuyPowerup(run, "P1", 1))
	eq(p.coins, 0)
	eq(p.powerups[1].id, offer.id)
	eq(p.powerups[1].paid, offer.price)
	local bought, reason = Shop.BuyPowerup(run, "P1", 1)
	eq(bought, false)
	eq(reason, "sold")
end)

test("buying without enough coins changes nothing", function()
	local run, p = new_run()
	Shop.Open(run, "P1", "1-2-3")
	p.coins = 5
	local bought, reason = Shop.BuyPowerup(run, "P1", 2)
	eq(bought, false)
	eq(reason, "coins")
	eq(#p.powerups, 0)
	eq(p.coins, 5)
end)

test("buying a sixth power-up is refused as full", function()
	local run, p = new_run()
	local shop = Shop.Open(run, "P1", "1-2-3")
	local skip = { [shop.offers[1].id] = true, [shop.offers[2].id] = true }
	for _, entry in ipairs(Powerups.List) do
		if #p.powerups < 5 and not skip[entry.id] then Powerups.Gain(p, entry.id, 0) end
	end
	p.coins = 500
	local bought, reason = Shop.BuyPowerup(run, "P1", 1)
	eq(bought, false)
	eq(reason, "full")
end)

test("Heal only when missing life", function()
	local run, p = new_run()
	Shop.Open(run, "P1", "1-2-3")
	p.coins = 100
	local bought, reason = Shop.BuyHeal(run, "P1")
	eq(reason, "full life")
	RunState.Damage(p, 3)
	ok(Shop.BuyHeal(run, "P1"))
	eq(p.life, 9, "heals 2 hearts")
	eq(p.coins, 75)
	ok(Shop.BuyHeal(run, "P1"))
	eq(p.life, 10, "never past max")
end)

test("Break Time banks 60 seconds a time, up to 3 minutes", function()
	local run, p = new_run()
	Shop.Open(run, "P1", "1-2-3")
	p.coins = 100
	for _ = 1, 3 do ok(Shop.BuyBreak(run, "P1")) end
	eq(p.breakSeconds, 180)
	local bought, reason = Shop.BuyBreak(run, "P1")
	eq(reason, "break full")
	eq(p.coins, 55)
end)

test("Remove curse only for a curse the player holds", function()
	local run, p = new_run()
	Shop.Open(run, "P1", "1-2-3")
	p.coins = 100
	eq(select(2, Shop.BuyRemoveCurse(run, "P1", "Hidden")), "no curse")
	RunState.AddCurse(p, "Hidden", 3)
	ok(Shop.BuyRemoveCurse(run, "P1", "Hidden"))
	ok(not RunState.HasCurse(p, "Hidden"))
	eq(p.coins, 60)
end)
