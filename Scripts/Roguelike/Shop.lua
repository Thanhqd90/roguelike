-- -----------------------------------------------------------------------
-- Roguelike: the shop
--
-- 2 power-up slots, Heal 2 hearts and Break Time always, Remove curse while
-- the player holds one, and a reroll that costs 10, then 15, then 20...
-- within one shop. Each shop draws from its own stream, keyed by its map
-- node, so rerolling here never changes any other shop.
--
-- About 1 shop in 3 also offers a deal: take a curse, get hearts or
-- coins. A curse taken in a deal can't be removed in the same shop.
--
-- The open shop is saved in player.shop, so a shop left by save-and-quit
-- reopens with the same stock, deal and reroll price.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Shop = {}

Shop.Slots = 2

Shop.BasePrices = {
	common = 15, uncommon = 35, rare = 65,
	heal = 25, breakTime = 15,
	-- not in the design doc; the Shop mock-up shows 46 after one boss
	removeCurse = 40,
}

-- Prices rise 15% after each boss, compounding, rounded to the nearest
-- coin (the Shop mock-up: 45 -> 52, 20 -> 23, 25 -> 29, 15 -> 17).
Shop.PriceRise = 1.15

Shop.RerollPrices = { 10, 15, 20 }  -- then +5 each time
Shop.RerollStep = 5

-- Rarity odds per slot, in percent. The rare share grows by RarePity points
-- for each shop without a rare; an elite win lifts it to EliteRare.
Shop.Odds = { common = 70, uncommon = 25, rare = 5 }
Shop.RarePity = 3
Shop.EliteRare = 20

-- Deals: the chance a shop has one, and what each curse pays. A deal
-- pays hearts or coins at even odds (coins only for Tight Belt, and
-- coins when the hearts wouldn't fit); coins rise after each boss like
-- prices. Paying more than Remove curse costs is safe because a curse
-- taken here can't be removed in this shop.
Shop.DealChance = 1 / 3
Shop.Deals = {
	Hidden     = { hearts = 2, coins = 45 },
	Sudden     = { hearts = 2, coins = 45 },
	Drunk      = { hearts = 1, coins = 35 },
	Brittle    = { hearts = 2, coins = 55 },
	Shuffle    = { hearts = 1, coins = 35 },
	Tax        = { hearts = 1, coins = 30 },
	HeavyHeart = { coins = 45 },
	TightBelt  = { coins = 55 },
	Restless   = { hearts = 1, coins = 40 },
	Lingering  = { hearts = 1, coins = 40 },
	Ambush     = { hearts = 1, coins = 35 },
	Escalation = { coins = 45 },
}

-- Bargain: percent off every shop price.
Shop.BargainPercent = 20
Shop.BargainPlusPercent = 30   -- Bargain+

-- Upgrade, once per shop: a held power-up becomes its "+" version. The
-- price goes by its rarity, and rises after bosses like the rest.
Shop.UpgradePrices = { common = 40, uncommon = 55, rare = 70 }

Shop.BreakSeconds = 60
Shop.MaxBreakSeconds = 180

local floor = math.floor

-- -----------------------------------------------------------------------
-- Prices

-- The base price, raised after each boss and by the loadout (Tank: +20%).
-- A price after the rise per boss and the percent changes: a loadout's
-- priceUp, heat, the Tax curse and Bargain.
Shop.PricePercent = function(player)
	local RunState = Roguelike.RunState
	local pct = 100 + (player.priceUp or 0) + Roguelike.Heat.PriceUp(player)
	if RunState.HasCurse(player, "Tax") then pct = pct + Roguelike.Curses.TaxPercent end
	if RunState.HasPowerup(player, "Bargain") then
		pct = pct - (Roguelike.Powerups.IsPlus(player, "Bargain") and Shop.BargainPlusPercent or Shop.BargainPercent)
	end
	return pct
end

Shop.Price = function(player, base)
	return floor(base * Shop.PriceRise ^ player.bossesBeaten * Shop.PricePercent(player) / 100 + 0.5)
end

-- Hoard 3's sale price, rounded up.
Shop.SalePrice = function(price)
	return math.ceil(price * (100 - Roguelike.Themes.SalePercent) / 100)
end

Shop.PowerupPrice = function(player, id)
	return Shop.Price(player, Shop.BasePrices[Roguelike.Powerups.Get(id).rarity])
end

Shop.RerollPrice = function(shop)
	local n = shop.rerolls + 1
	return Shop.RerollPrices[n] or (Shop.RerollPrices[#Shop.RerollPrices] + Shop.RerollStep * (n - #Shop.RerollPrices))
end

-- The rare odds for this player's next shop.
Shop.RareOdds = function(player)
	if player.eliteRareBoost then return Shop.EliteRare end
	return Shop.Odds.rare + player.rarePity
end

-- -----------------------------------------------------------------------
-- Stock

-- Before the first boss, a shop only offers what the player can pay for
-- with the coins they have when the stock is rolled (walking in, or after
-- paying for a reroll): a rarity that costs more drops to the next one
-- down, and commons are offered even when they don't fit, so the shop is
-- never empty. Playtest: the first shop, after one song's pay, kept
-- showing uncommons and rares out of reach. From the first boss on, shops
-- roll as before, so a rare seen there is something to save up for.
Shop.Affordable = function(player, rarity)
	if player.bossesBeaten > 0 then return rarity end
	local order = { "rare", "uncommon", "common" }
	local start = 1
	for i, r in ipairs(order) do if r == rarity then start = i end end
	for i = start, #order - 1 do
		if Shop.Price(player, Shop.BasePrices[order[i]]) <= player.coins then return order[i] end
	end
	return "common"
end

-- Fill the power-up slots. A slot never repeats anything offered in this
-- shop or anything the player holds; if its rarity has nothing left, it
-- falls back to the other rarities, and stays empty if nothing is left.
-- Before the first boss the rarity first drops to one the player can pay
-- for (see Shop.Affordable).
local fill = function(run, pn, player, shop)
	local Powerups, RunState = Roguelike.Powerups, Roguelike.RunState
	local stream = RunState.Stream(run, pn, "shop", shop.node)
	local rare = shop.rareOdds
	local weights = { Shop.Odds.common, Shop.Odds.uncommon, rare }
	-- keep the three adding up to 100: the rare share comes out of common
	weights[1] = 100 - weights[2] - weights[3]

	local candidates = function(rarity)
		local list = {}
		for _, id in ipairs(run.powerupPool) do
			local p = Powerups.Get(id)
			if p.rarity == rarity and not shop.offered[id] and not RunState.HasPowerup(player, id) then
				list[#list + 1] = id
			end
		end
		return list
	end

	shop.offers = {}
	for slot = 1, Shop.Slots do
		local first = Shop.Affordable(player, Powerups.Rarities[stream:Weighted(weights)])
		local list = candidates(first)
		if #list == 0 then
			for _, r in ipairs({ "common", "uncommon", "rare" }) do
				list = candidates(r)
				if #list > 0 then break end
			end
		end
		if #list > 0 then
			local id = stream:Pick(list)
			shop.offers[slot] = { id = id, price = Shop.PowerupPrice(player, id), sold = false }
			shop.offered[id] = true
			Roguelike.Collection.See(player, "powerups", id)
			if Powerups.Get(id).rarity == "rare" then shop.sawRare = true end
		else
			shop.offers[slot] = false
		end
	end

	-- Hoard 3: one power-up on sale, from its own stream so the stock
	-- above is the same with or without it
	if Roguelike.Themes.HasSale(player) then
		local slots = {}
		for slot, offer in ipairs(shop.offers) do
			if offer then slots[#slots + 1] = slot end
		end
		if #slots > 0 then
			local sale = RunState.Stream(run, pn, "shop", "sale/" .. tostring(shop.node) .. "/" .. shop.rerolls)
			local offer = shop.offers[sale:Pick(slots)]
			offer.price = Shop.SalePrice(offer.price)
			offer.sale = true
		end
	end
end

-- The deal for a new shop, or nil. Drawn from the events stream, keyed by
-- the shop's node, so it never changes the shop's power-ups.
local make_deal = function(run, pn, player, node)
	local RunState, Curses = Roguelike.RunState, Roguelike.Curses
	local stream = RunState.Stream(run, pn, "events", "deal/" .. tostring(node))
	if not stream:Chance(Shop.DealChance) then return nil end
	-- one curse at a time
	if Curses.Any(player) then return nil end
	local options = {}
	for _, c in ipairs(Curses.List) do
		if Shop.Deals[c.id] and not RunState.HasCurse(player, c.id) then options[#options + 1] = c.id end
	end
	if #options == 0 then return nil end
	local id = stream:Pick(options)
	local pay = Shop.Deals[id]
	local reward = (pay.hearts and (not pay.coins or stream:Chance(0.5))) and "hearts" or "coins"
	if reward == "hearts" and pay.coins then
		local per = RunState.Lifebars[player.lifebar].perHeart
		if player.life + pay.hearts * per > player.maxLife then reward = "coins" end
	end
	local amount = reward == "hearts" and pay.hearts
		or floor(pay.coins * Shop.PriceRise ^ player.bossesBeaten + 0.5)
	return { curse = id, reward = reward, amount = amount, taken = false }
end

-- Open the shop at a map node. Reopening the same node keeps its state.
Shop.Open = function(run, pn, node)
	local player = Roguelike.RunState.GetPlayer(run, pn)
	if player.shop and player.shop.node == node then return player.shop end

	local shop = {
		node = node,
		rerolls = 0,
		offered = {},
		sawRare = false,
		rareOdds = Shop.RareOdds(player),
	}
	player.shop = shop
	player.eliteRareBoost = false
	fill(run, pn, player, shop)
	shop.deal = make_deal(run, pn, player, node)
	return shop
end

-- Leave the shop. A shop that never showed a rare raises the next one's
-- rare odds; one that did resets them.
Shop.Close = function(run, pn)
	local player = Roguelike.RunState.GetPlayer(run, pn)
	local shop = player.shop
	if not shop then return end
	if shop.sawRare then player.rarePity = 0 else player.rarePity = player.rarePity + Shop.RarePity end
	player.shop = nil
end

-- -----------------------------------------------------------------------
-- Second Wind: the shop just before a boss, to a player who's low (see
-- RunState.SecondWindLow), first offers a free choice: heal 2 hearts, or
-- take 50 coins. Desperate players get a lifeline; confident ones get paid
-- for refusing it. Once per shop, kept in player.secondWind[shop node].

Shop.SecondWindCoins = 50

Shop.SecondWindOffered = function(run, pn)
	local RunState, Map = Roguelike.RunState, Roguelike.Map
	local player = RunState.GetPlayer(run, pn)
	local shop = player.shop
	if not shop or not run.map then return false end
	if player.secondWind and player.secondWind[shop.node] then return false end
	local node = Map.Node(run.map, shop.node)
	if not node then return false end
	local before_boss = false
	for _, id in ipairs(node.next or {}) do
		local n = Map.Node(run.map, id)
		if n and Map.IsBoss(n) then before_boss = true end
	end
	return before_boss and RunState.SecondWindLow(player)
end

-- choice: "heal" or "coins". Returns true, or false and "not offered".
Shop.TakeSecondWind = function(run, pn, choice)
	local RunState = Roguelike.RunState
	if not Shop.SecondWindOffered(run, pn) then return false, "not offered" end
	local player = RunState.GetPlayer(run, pn)
	if choice == "heal" then
		RunState.Heal(player, RunState.HeartAmounts.secondWind)
	else
		player.coins = player.coins + Shop.SecondWindCoins
	end
	player.secondWind = player.secondWind or {}
	player.secondWind[player.shop.node] = choice == "heal" and "heal" or "coins"
	return true
end

-- -----------------------------------------------------------------------
-- Buying. Each returns true, or false and a reason:
--   "coins" not enough coins, "held" or "full" (power-up slots),
--   "sold" already bought, "empty" nothing in that slot,
--   "full life", "break full", "no curse"

local shop_of = function(run, pn)
	local player = Roguelike.RunState.GetPlayer(run, pn)
	assert(player.shop, "Shop: the player isn't in a shop")
	return player, player.shop
end

-- The power-up on offer in a shop slot that can still be bought, or nil.
Shop.Offer = function(player, slot)
	local offer = player.shop and player.shop.offers[slot]
	if not offer or offer.sold then return nil end
	return offer
end

-- -----------------------------------------------------------------------
-- Upgrade: once per shop, a held power-up becomes its "+" version
-- (Powerups.Plus), once each.

-- True when the player holds id and it isn't upgraded yet, with a shop open.
Shop.CanUpgrade = function(run, pn, id)
	local RunState, Powerups = Roguelike.RunState, Roguelike.Powerups
	local player = RunState.GetPlayer(run, pn)
	if not player.shop or not RunState.HasPowerup(player, id) then return false end
	return not Powerups.IsPlus(player, id)
end

-- True when some held power-up can be upgraded here (the card shows).
Shop.CanUpgradeAny = function(run, pn)
	local player = Roguelike.RunState.GetPlayer(run, pn)
	for _, e in ipairs(player.powerups) do
		if Shop.CanUpgrade(run, pn, e.id) then return true end
	end
	return false
end

-- What upgrading id costs: by its rarity, with the usual price changes.
-- Without id: the cheapest of the held power-ups that can be upgraded (the
-- card's "from" price), or the common price.
Shop.UpgradePrice = function(player, id)
	local Powerups = Roguelike.Powerups
	if id then return Shop.Price(player, Shop.UpgradePrices[Powerups.Get(id).rarity]) end
	local best
	for _, e in ipairs(player.powerups) do
		if not e.plus then
			local p = Shop.UpgradePrices[Powerups.Get(e.id).rarity]
			if not best or p < best then best = p end
		end
	end
	return Shop.Price(player, best or Shop.UpgradePrices.common)
end

-- Count a purchase (Window Shopper). Rerolls aren't purchases: they only
-- change what's on offer.
local bought = function(player)
	player.shopBuys = (player.shopBuys or 0) + 1
	return true
end

Shop.BuyPowerup = function(run, pn, slot)
	local RunState, Powerups = Roguelike.RunState, Roguelike.Powerups
	local player, shop = shop_of(run, pn)
	local offer = shop.offers[slot]
	if not offer then return false, "empty" end
	if offer.sold then return false, "sold" end
	local ok, reason = RunState.CanAddPowerup(player, offer.id)
	if not ok then return false, reason end
	if not RunState.SpendCoins(player, offer.price) then return false, "coins" end
	Powerups.Gain(player, offer.id, offer.price)
	offer.sold = true
	return bought(player)
end

-- The shop's heal in hearts, with Iron 2's extra heart (Themes.lua).
Shop.HealHearts = function(player)
	local n = Roguelike.RunState.HeartAmounts.shopHeal
	return n + Roguelike.Themes.HealBonus(player, n)
end

Shop.BuyHeal = function(run, pn)
	local RunState = Roguelike.RunState
	local player = shop_of(run, pn)
	if player.life >= player.maxLife then return false, "full life" end
	if not RunState.SpendCoins(player, Shop.Price(player, Shop.BasePrices.heal)) then return false, "coins" end
	RunState.Heal(player, Shop.HealHearts(player))
	return bought(player)
end

-- Upgrade a held power-up to its "+" version. Returns true, or false and
-- "upgraded" (once per shop), "no upgrade" (not held, or already "+") or
-- "coins". The upgrade's price is added to what it counts as paid, for
-- selling.
Shop.BuyUpgrade = function(run, pn, id)
	local RunState = Roguelike.RunState
	local player, shop = shop_of(run, pn)
	if shop.upgraded then return false, "upgraded" end
	if not Shop.CanUpgrade(run, pn, id) then return false, "no upgrade" end
	local price = Shop.UpgradePrice(player, id)
	if not RunState.SpendCoins(player, price) then return false, "coins" end
	assert(Roguelike.Powerups.MakePlus(player, id, price))
	shop.upgraded = id
	bought(player)
	return true, id
end

Shop.BuyBreak = function(run, pn)
	local player = shop_of(run, pn)
	if player.breakSeconds + Shop.BreakSeconds > Shop.MaxBreakSeconds then return false, "break full" end
	if not Roguelike.RunState.SpendCoins(player, Shop.Price(player, Shop.BasePrices.breakTime)) then return false, "coins" end
	player.breakSeconds = player.breakSeconds + Shop.BreakSeconds
	return bought(player)
end

Shop.BuyRemoveCurse = function(run, pn, curse)
	local RunState = Roguelike.RunState
	local player, shop = shop_of(run, pn)
	if not RunState.HasCurse(player, curse) then return false, "no curse" end
	if Shop.JustTaken(shop, curse) then return false, "just taken" end
	if not RunState.SpendCoins(player, Shop.Price(player, Shop.BasePrices.removeCurse)) then return false, "coins" end
	Roguelike.Curses.Remove(player, curse)
	return bought(player)
end

-- -----------------------------------------------------------------------
-- Deals. Taking one isn't a purchase (Window Shopper): nothing is paid.

-- True if the curse was taken in this shop's deal.
Shop.JustTaken = function(shop, curse)
	return shop ~= nil and shop.deal ~= nil and shop.deal.taken and shop.deal.curse == curse
end

-- Take the curse and the reward. Returns true, or false and "no deal" or
-- "taken".
Shop.TakeDeal = function(run, pn)
	local RunState = Roguelike.RunState
	local player, shop = shop_of(run, pn)
	local deal = shop.deal
	if not deal then return false, "no deal" end
	if deal.taken then return false, "taken" end
	Roguelike.Curses.Add(player, deal.curse)
	if deal.reward == "hearts" then
		RunState.Heal(player, deal.amount)
	else
		player.coins = player.coins + deal.amount
	end
	deal.taken = true
	return true
end

-- Replace both power-up slots. Never shows anything offered before in
-- this shop.
Shop.Reroll = function(run, pn)
	local player, shop = shop_of(run, pn)
	if not Roguelike.RunState.SpendCoins(player, Shop.RerollPrice(shop)) then return false, "coins" end
	shop.rerolls = shop.rerolls + 1
	fill(run, pn, player, shop)
	return true
end

Roguelike.Shop = Shop
return Shop
