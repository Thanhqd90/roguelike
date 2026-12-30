local T, sandbox = ...
local R = sandbox()
local Shop, RunState, Powerups = R.Shop, R.RunState, R.Powerups
local test, eq, ok = T.test, T.eq, T.ok

local new_run = function(seed)
	local run = R.Run.New({ startPowerup = false, seed = seed or 2024, mode = "standard", lifebar = "battery", songListVersion = 1, songs = T.songPool() })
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
	eq(Shop.Price(p, Shop.BasePrices.common), 15)
	eq(Shop.Price(p, Shop.BasePrices.uncommon), 35)
	eq(Shop.Price(p, Shop.BasePrices.rare), 65)
	eq(Shop.Price(p, Shop.BasePrices.heal), 25)
	eq(Shop.Price(p, Shop.BasePrices.breakTime), 15)
end)

test("prices rise 15% after one boss", function()
	local _, p = new_run()
	p.bossesBeaten = 1
	eq(Shop.Price(p, Shop.BasePrices.uncommon), 40)  -- 40.25
	eq(Shop.Price(p, Shop.BasePrices.common), 17)  -- 17.25
	eq(Shop.Price(p, Shop.BasePrices.heal), 29)
	eq(Shop.Price(p, Shop.BasePrices.breakTime), 17)
	eq(Shop.Price(p, Shop.BasePrices.removeCurse), 46)
end)

test("prices compound after each boss", function()
	local _, p = new_run()
	p.bossesBeaten = 2
	eq(Shop.Price(p, Shop.BasePrices.rare), 86)  -- 65 x 1.3225 = 85.96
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
	for _ = 1, 13 do Shop.Reroll(run, "P1") end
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
	local run = R.Run.New({ startPowerup = false, seed = 5, mode = "standard", lifebar = "battery", songListVersion = 1,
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
		local run, p = new_run(seed)
		p.coins = 500  -- early shops only offer what fits
		for _, o in ipairs(Shop.Open(run, "P1", "1-2-3").offers) do
			slots = slots + 1
			if Powerups.Get(o.id).rarity == "rare" then rares = rares + 1 end
		end
	end
	T.near(rares / slots, 0.05, 0.03)
end)

test("before the first boss, a shop only offers what the coins cover", function()
	local seen = { common = 0, uncommon = 0, rare = 0 }
	for seed = 1, 300 do
		local run, p = new_run(seed)
		p.coins = 40   -- an uncommon (35) fits, a rare (65) doesn't
		for _, o in ipairs(Shop.Open(run, "P1", "1-2-3").offers) do
			local r = Powerups.Get(o.id).rarity
			seen[r] = seen[r] + 1
			ok(o.price <= 40, o.id .. " costs " .. o.price)
		end
	end
	eq(seen.rare, 0, "no rares")
	ok(seen.uncommon > 0, "uncommons still come")
end)

test("too few coins for anything: commons are offered anyway", function()
	for seed = 1, 100 do
		local run, p = new_run(seed)
		p.coins = 6
		for _, o in ipairs(Shop.Open(run, "P1", "1-2-3").offers) do
			eq(Powerups.Get(o.id).rarity, "common", o.id)
		end
	end
end)

test("the rarity drop goes by the prices paid: Bargain lets an uncommon in sooner", function()
	local _, p = new_run()
	p.coins = 30
	eq(Shop.Affordable(p, "uncommon"), "common", "35 > 30")
	eq(Shop.Affordable(p, "rare"), "common")
	p.powerups[#p.powerups + 1] = { id = "Bargain" }
	eq(Shop.Affordable(p, "uncommon"), "uncommon", "28 with Bargain")
	eq(Shop.Affordable(p, "rare"), "uncommon", "a rare drops one step at a time")
end)

test("from the first boss on, shops roll as before, whatever the coins", function()
	local _, p = new_run()
	p.coins, p.bossesBeaten = 0, 1
	eq(Shop.Affordable(p, "rare"), "rare")
	local rares = 0
	for seed = 1, 400 do
		local run, q = new_run(seed)
		q.coins, q.bossesBeaten = 0, 1
		for _, o in ipairs(Shop.Open(run, "P1", "1-2-3").offers) do
			if Powerups.Get(o.id).rarity == "rare" then rares = rares + 1 end
		end
	end
	ok(rares > 0, "rares appear with 0 coins after a boss")
end)

test("a reroll before the first boss fits the coins left after paying for it", function()
	for seed = 1, 100 do
		local run, p = new_run(seed)
		p.coins = 45
		Shop.Open(run, "P1", "1-2-3")
		ok(Shop.Reroll(run, "P1"))   -- 10 paid, 35 left
		for _, o in ipairs(p.shop.offers) do ok(o.price <= 35, o.id) end
	end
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
	RunState.Damage(p, 1)
	ok(Shop.BuyHeal(run, "P1"))
	eq(p.life, 5, "heals 1 heart")
	eq(p.coins, 75)
	eq(select(2, Shop.BuyHeal(run, "P1")), "full life", "never past max")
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

-- -----------------------------------------------------------------------
-- deals

-- the first of nodes 1..n with a deal, for a run of this seed
local find_deal = function(seed, want, life)
	for i = 1, 60 do
		local run, p = new_run(seed)
		if life then p.life = life end
		local shop = Shop.Open(run, "P1", "deal-" .. i)
		if shop.deal and (not want or want(shop.deal)) then return run, p, shop, "deal-" .. i end
	end
end

test("deals: about 1 shop in 3 has one, the same every time for a seed", function()
	local with = 0
	for i = 1, 300 do
		local run = new_run(7)
		if Shop.Open(run, "P1", "n" .. i).deal then with = with + 1 end
	end
	ok(with > 70 and with < 130, "deals in 300 shops: " .. with)
	local a, b = new_run(7), new_run(7)
	local da, db = Shop.Open(a, "P1", "n5").deal, Shop.Open(b, "P1", "n5").deal
	eq(da and (da.curse .. da.reward .. da.amount), db and (db.curse .. db.reward .. db.amount))
end)

test("deals: a deal never changes the shop's power-ups", function()
	for seed = 1, 20 do
		local run = new_run(seed)
		local shop = Shop.Open(run, "P1", "1-2-3")
		local run2 = new_run(seed)
		local p2 = RunState.GetPlayer(run2, "P1")
		-- the same shop with the events stream used up first
		RunState.Stream(run2, "P1", "events", "deal/1-2-3"):Next()
		eq(ids_of(Shop.Open(run2, "P1", "1-2-3")), ids_of(shop))
	end
end)

test("deals: taking one adds the curse and pays", function()
	local run, p, shop = find_deal(3, function(d) return d.reward == "coins" end)
	ok(shop, "found a coins deal")
	local coins = p.coins
	ok(Shop.TakeDeal(run, "P1"))
	ok(RunState.HasCurse(p, shop.deal.curse))
	eq(p.coins, coins + shop.deal.amount)
	eq(select(2, Shop.TakeDeal(run, "P1")), "taken")
	-- not a purchase
	eq(p.shopBuys or 0, 0)
end)

test("deals: a hearts deal heals", function()
	local run, p, shop = find_deal(5, function(d) return d.reward == "hearts" end, 2)
	ok(shop, "found a hearts deal")
	ok(Shop.TakeDeal(run, "P1"))
	eq(p.life, 2 + shop.deal.amount)
end)

test("deals: a curse taken here can't be removed here, but can be at the next shop", function()
	local run, p, shop, node = find_deal(11)
	p.coins = 500
	Shop.TakeDeal(run, "P1")
	eq(select(2, Shop.BuyRemoveCurse(run, "P1", shop.deal.curse)), "just taken")
	local curse = shop.deal.curse
	Shop.Close(run, "P1")
	Shop.Open(run, "P1", "later")
	ok(Shop.BuyRemoveCurse(run, "P1", curse))
	ok(not RunState.HasCurse(p, curse))
end)

test("deals: never a curse already held; none when all are held; Tight Belt pays coins", function()
	for i = 1, 60 do
		local run, p = new_run(13)
		R.Curses.Add(p, "Hidden")
		local d = Shop.Open(run, "P1", "h" .. i).deal
		ok(not d or d.curse ~= "Hidden", "offered a held curse")
		if d and d.curse == "TightBelt" then eq(d.reward, "coins") end
	end
	for i = 1, 30 do
		local run, p = new_run(13)
		for _, c in ipairs(R.Curses.List) do R.Curses.Add(p, c.id) end
		eq(Shop.Open(run, "P1", "a" .. i).deal, nil)
	end
end)

test("deals: hearts that wouldn't fit pay coins instead", function()
	for i = 1, 60 do
		local run, p = new_run(17)
		-- full life: a hearts deal can't fit
		local d = Shop.Open(run, "P1", "f" .. i).deal
		if d then eq(d.reward, "coins") end
	end
end)

test("deals: coins rise after each boss like prices", function()
	local run, p = new_run(19)
	p.bossesBeaten = 1
	for i = 1, 60 do
		local d = Shop.Open(run, "P1", "b" .. i).deal
		if d and d.reward == "coins" then
			eq(d.amount, math.floor(Shop.Deals[d.curse].coins * 1.15 + 0.5))
			return
		end
		Shop.Close(run, "P1")
	end
	error("no coins deal found")
end)

-- -----------------------------------------------------------------------
-- Upgrade

local upgrade_shop = function(coins)
	local run, p = new_run()
	Shop.Open(run, "P1", "n1")
	p.coins = coins or 200
	return run, p
end

test("Upgrade makes a held power-up its + version, in the same slot", function()
	local run, p = upgrade_shop()
	Powerups.Gain(p, "Mender", 35)
	Powerups.Gain(p, "Grip", 15)
	ok(Shop.CanUpgrade(run, "P1", "Grip"))
	eq(Shop.UpgradePrice(p, "Grip"), 40, "a common")
	eq(Shop.UpgradePrice(p, "Mender"), 55, "an uncommon")
	local ok_, got = Shop.BuyUpgrade(run, "P1", "Grip")
	ok(ok_)
	eq(got, "Grip")
	eq(p.coins, 160)
	eq(p.powerups[2].id, "Grip")
	eq(p.powerups[2].plus, true)
	eq(p.powerups[2].paid, 55, "paid for the common plus the upgrade")
	ok(Powerups.IsPlus(p, "Grip"))
	eq(p.shop.upgraded, "Grip")
	eq(Shop.CanUpgrade(run, "P1", "Grip"), false, "once each")
end)

test("Upgrade is once per shop, priced by rarity, and needs the coins", function()
	local run, p = upgrade_shop(39)
	Powerups.Gain(p, "Grip", 0)
	Powerups.Gain(p, "Interest", 0)
	Powerups.Gain(p, "Shield", 0)
	eq(Shop.UpgradePrice(p), 40, "the card shows the cheapest")
	eq(Shop.UpgradePrice(p, "Shield"), 70, "a rare")
	eq(select(2, Shop.BuyUpgrade(run, "P1", "Grip")), "coins")
	eq(p.coins, 39)
	p.coins = 200
	eq(select(2, Shop.BuyUpgrade(run, "P1", "Mender")), "no upgrade", "not held")
	ok(Shop.BuyUpgrade(run, "P1", "Shield"))
	eq(p.coins, 130)
	eq(select(2, Shop.BuyUpgrade(run, "P1", "Interest")), "upgraded")
	p.bossesBeaten = 1
	eq(Shop.UpgradePrice(p, "Grip"), 46)
end)

test("Upgrade has nothing to offer once every held power-up is +", function()
	local run, p = upgrade_shop()
	eq(Shop.CanUpgradeAny(run, "P1"), false, "nothing held")
	Powerups.Gain(p, "Interest", 0)
	ok(Shop.CanUpgradeAny(run, "P1"))
	Powerups.MakePlus(p, "Interest", 0)
	eq(Shop.CanUpgradeAny(run, "P1"), false)
end)

test("Bargain+ takes 30% off", function()
	local run, p = upgrade_shop()
	Powerups.Gain(p, "Bargain", 0)
	eq(Shop.PricePercent(p), 80)
	Powerups.MakePlus(p, "Bargain", 0)
	eq(Shop.PricePercent(p), 70)
end)
