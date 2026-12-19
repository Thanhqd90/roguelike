-- -----------------------------------------------------------------------
-- Roguelike: the shop
--
-- 2 power-up slots, Heal 2 hearts and Break Time always, Remove curse while
-- the player holds one, and a reroll that costs 10, then 15, then 20...
-- within one shop. Each shop draws from its own stream, keyed by its map
-- node, so rerolling here never changes any other shop.
--
-- The open shop is saved in player.shop, so a shop left by save-and-quit
-- reopens with the same stock and reroll price.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Shop = {}

Shop.Slots = 2

Shop.BasePrices = {
	common = 20, uncommon = 45, rare = 80,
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

Shop.BreakSeconds = 60
Shop.MaxBreakSeconds = 180

local floor = math.floor

-- -----------------------------------------------------------------------
-- Prices

-- The base price, raised after each boss and by the loadout (Tank: +20%).
Shop.Price = function(player, base)
	return floor(base * Shop.PriceRise ^ player.bossesBeaten * (100 + (player.priceUp or 0)) / 100 + 0.5)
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

-- Fill the power-up slots. A slot never repeats anything offered in this
-- shop or anything the player holds; if its rarity has nothing left, it
-- falls back to the other rarities, and stays empty if nothing is left.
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
		local first = Powerups.Rarities[stream:Weighted(weights)]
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
			if Powerups.Get(id).rarity == "rare" then shop.sawRare = true end
		else
			shop.offers[slot] = false
		end
	end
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
-- RunState.SecondWindLow), first offers a free choice: heal 4 hearts, or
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

Shop.BuyHeal = function(run, pn)
	local RunState = Roguelike.RunState
	local player = shop_of(run, pn)
	if player.life >= player.maxLife then return false, "full life" end
	if not RunState.SpendCoins(player, Shop.Price(player, Shop.BasePrices.heal)) then return false, "coins" end
	RunState.Heal(player, RunState.HeartAmounts.shopHeal)
	return bought(player)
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
	local player = shop_of(run, pn)
	if not RunState.HasCurse(player, curse) then return false, "no curse" end
	if not RunState.SpendCoins(player, Shop.Price(player, Shop.BasePrices.removeCurse)) then return false, "coins" end
	Roguelike.Curses.Remove(player, curse)
	return bought(player)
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
