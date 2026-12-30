-- -----------------------------------------------------------------------
-- Roguelike: the shop screen's logic. What the screen shows (the row of
-- items, the details panel, the player's power-ups) and what each button
-- press does. The screen draws what these functions return and acts on
-- the actions Input returns. The buying itself is in Shop.lua.
--
-- Two rows:
--   shop   the 2 power-ups, then the services (Heal, Upgrade, Remove
--          curse, and the deal when there is one), then Reroll and
--          Leave shop. One curse that can be lifted gets its own Remove
--          card; two or more share one "Remove a curse" card, whose Start
--          opens a pick: Left and Right go through the curses in the
--          details panel, Start lifts the one shown, Up or Back cancels.
--          So the row never grows past one curse card.
--   held   the player's own power-ups, to sell
-- Left and Right move along a row, Down and Up move between the rows.
-- Start buys at once (Start is a deliberate press); selling asks for a
-- second Start, because it can't be undone. Back asks first, then saves
-- and quits; the shop stays open and reopens on Continue. When the timer
-- runs out the shop closes and nothing is bought.
--
-- Break Time isn't offered yet: its break screen doesn't exist.
--
-- An event that has its own sound (buying, healing, a reroll...) sets
-- view.sound to its name; the screen plays it and clears it. Other
-- presses get the plain menu sounds.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local ShopView = {}

ShopView.Seconds = 45

local DOT = "\194\183"
local max, min = math.max, math.min

local player_of = function(run, pn) return Roguelike.RunState.GetPlayer(run, pn) end

local say = function(view, text, warn)
	view.message, view.warn = text, warn or false
end

local plural = function(n, word) return n .. " " .. word .. (n == 1 and "" or "s") end

-- -----------------------------------------------------------------------
-- what's shown

-- The curses held that can be lifted here (not one just taken in this
-- shop's deal), in the order they were taken: list of curse ids.
ShopView.Removable = function(run, pn)
	local player = player_of(run, pn)
	local out = {}
	for _, c in ipairs(player.curses) do
		if not Roguelike.Shop.JustTaken(player.shop, c.id) then out[#out + 1] = c.id end
	end
	return out
end

-- The row of items. Each item: { kind = "powerup" | "heal" | "upgrade" | "curse" |
-- "curses" | "deal" | "reroll" | "leave", group = "powerups" | "services" |
-- "actions", name, price (nil for leave and deal), and by kind: slot, id,
-- short, rarity, sold, empty (powerup); curse (curse id); count (curses:
-- how many can be lifted); reward (deal:
-- "+2 hearts"), sold (deal: taken); next (reroll: the price after) }
ShopView.Items = function(run, pn)
	local Shop, Powerups, RunState = Roguelike.Shop, Roguelike.Powerups, Roguelike.RunState
	local player = player_of(run, pn)
	local shop = player.shop
	local items = {}
	for slot = 1, Roguelike.Shop.Slots do
		local offer = shop and shop.offers[slot]
		if offer then
			local p = Powerups.Get(offer.id)
			items[#items + 1] = { kind = "powerup", group = "powerups", slot = slot, id = p.id,
				name = p.name, short = p.short, rarity = p.rarity, price = offer.price, sold = offer.sold, sale = offer.sale }
		else
			items[#items + 1] = { kind = "powerup", group = "powerups", slot = slot, empty = true, name = "Sold out" }
		end
	end
	items[#items + 1] = { kind = "heal", group = "services",
		name = "Heal " .. RunState.HeartText(player.lifebar, Shop.HealHearts(player)),
		price = Shop.Price(player, Shop.BasePrices.heal) }
	-- Upgrade: while a held power-up can become its "+" version, or once
	-- used here; the price is the cheapest one's
	if shop and (shop.upgraded or Shop.CanUpgradeAny(run, pn)) then
		items[#items + 1] = { kind = "upgrade", group = "services", name = "Upgrade a power-up",
			price = Shop.UpgradePrice(player), sold = shop.upgraded and true or nil }
	end
	-- a curse taken in this shop's deal can't be removed here
	local removable = ShopView.Removable(run, pn)
	local remove_price = Shop.Price(player, Shop.BasePrices.removeCurse)
	if #removable == 1 then
		items[#items + 1] = { kind = "curse", group = "services", curse = removable[1],
			name = "Remove " .. Roguelike.Curses.Get(removable[1]).name, price = remove_price }
	elseif #removable > 1 then
		items[#items + 1] = { kind = "curses", group = "services", name = "Remove a curse",
			count = #removable, price = remove_price }
	end
	if shop and shop.deal then
		local c = Roguelike.Curses.Get(shop.deal.curse)
		items[#items + 1] = { kind = "deal", group = "services", curse = c.id,
			name = ShopView.DealName(c), reward = ShopView.DealReward(player, shop.deal),
			sold = shop.deal.taken }
	end
	if shop then
		local price = Shop.RerollPrice(shop)
		shop.rerolls = shop.rerolls + 1
		local next_price = Shop.RerollPrice(shop)
		shop.rerolls = shop.rerolls - 1
		items[#items + 1] = { kind = "reroll", group = "actions", name = "New power-ups",
			price = price, next = next_price }
	end
	items[#items + 1] = { kind = "leave", group = "actions", name = "Leave shop" }
	return items
end

-- "Hidden for 3 songs", "Shuffle until boss"
ShopView.DealName = function(curse)
	if curse.duration == "boss" then return curse.name .. " until boss" end
	return curse.name .. " for " .. plural(curse.duration, "song")
end

-- "+2 hearts", "+10% gauge", "+45 coins"
ShopView.DealReward = function(player, deal)
	if deal.reward == "coins" then return "+" .. deal.amount .. " coins" end
	if player.lifebar == "gauge" then
		return "+" .. (deal.amount * Roguelike.RunState.Lifebars.gauge.perHeart / 10) .. "% gauge"
	end
	return "+" .. plural(deal.amount, "heart")
end

-- The player's power-ups, to sell: list of { id, name, short, rarity, sell }.
ShopView.Held = function(run, pn)
	local Powerups, RunState = Roguelike.Powerups, Roguelike.RunState
	local out = {}
	for i, entry in ipairs(player_of(run, pn).powerups) do
		local p = Powerups.Get(entry.id)
		out[i] = { id = p.id, name = Powerups.Name(p.id, entry.plus), short = Powerups.Short(p.id, entry.plus), rarity = p.rarity, plus = entry.plus,
			sell = Powerups.SellValue(player_of(run, pn), entry.id) }
	end
	return out
end

-- The top bar: { hearts, maxHearts, coins, line = "Power-ups 3/5 ·
-- prices +15%", gauge = { life, max } on Gauge runs (see MapView.Gauge) }
ShopView.TopBar = function(run, pn)
	local RunState = Roguelike.RunState
	local player = player_of(run, pn)
	local line = ("Power-ups %d/%d"):format(#player.powerups, RunState.Slots(player))
	if player.bossesBeaten > 0 then
		local rise = math.floor((Roguelike.Shop.PriceRise ^ player.bossesBeaten - 1) * 100 + 0.5)
		line = line .. " " .. DOT .. " prices +" .. rise .. "%"
	end
	return { hearts = RunState.Hearts(player), maxHearts = RunState.MaxHearts(player),
		coins = player.coins, line = line, gauge = Roguelike.MapView.Gauge(player),
		curse = Roguelike.MapView.CurseChip(run, pn) }
end

-- The highlighted item or held power-up, or nil.
ShopView.Selected = function(view, run, pn)
	if view.row == "held" then return ShopView.Held(run, pn)[view.heldIndex] end
	return ShopView.Items(run, pn)[view.index]
end

-- The details panel for the highlighted thing: {
--   title, tag ("UNCOMMON · IRON"), text, price (or nil), after
--   ("33 left after buying"), afterWarn, button ("BUY", "SELL", ...),
--   buttonOff (true when it can't be done now),
--   theme = { text ("IRON 1 → 2: heals +1"), color, warn } for power-ups }
ShopView.Detail = function(view, run, pn)
	local Powerups, RunState = Roguelike.Powerups, Roguelike.RunState
	local player = player_of(run, pn)
	local coins = player.coins
	local it = ShopView.Selected(view, run, pn)
	if not it then return nil end

	local d = {}
	local afford = function(price)
		d.price = price
		if coins >= price then
			d.after = (coins - price) .. " left after buying"
		else
			d.after, d.afterWarn, d.buttonOff = "Need " .. (price - coins) .. " more coins", true, true
		end
	end

	if view.row == "held" and view.upgrade then
		local p = Powerups.Get(it.id)
		d.title, d.text = it.name, Powerups.Text(it.id, player.lifebar, it.plus)
		d.tag = p.rarity:upper() .. " " .. DOT .. " " .. Roguelike.Themes.Card(player, it.id).name .. " " .. DOT .. " YOURS"
		d.button = view.confirmUpgrade == it.id and "UPGRADE AGAIN" or "UPGRADE"
		if not Roguelike.Shop.CanUpgrade(run, pn, it.id) then
			d.after, d.afterWarn, d.buttonOff = "Already upgraded", true, true
			return d
		end
		local plus_name = Powerups.Name(it.id, true)
		d.text = "Becomes " .. plus_name .. ": " .. Powerups.Text(it.id, player.lifebar, true)
		afford(Roguelike.Shop.UpgradePrice(player, it.id))
		if not d.afterWarn then d.after = "Becomes " .. plus_name end
		return d
	end

	if view.row == "held" then
		local p = Powerups.Get(it.id)
		d.title, d.text = it.name, Powerups.Text(it.id, player_of(run, pn).lifebar, it.plus)
		local card = Roguelike.Themes.Card(player, it.id)
		d.tag = p.rarity:upper() .. " " .. DOT .. " " .. card.name .. " " .. DOT .. " YOURS"
		local warn = Roguelike.Themes.SellWarning(player, it.id)
		d.theme = { text = card.line .. (warn and (" " .. DOT .. " " .. warn) or ""), color = card.color, warn = warn ~= nil }
		d.price = it.sell
		d.after = "Sells for " .. it.sell .. " coins"
		-- a swap waiting: selling this buys the shop pick
		local want = view.swapFor and Roguelike.Shop.Offer(player, view.swapFor)
		if want then
			d.after = ("Sells for %d, then buys %s"):format(it.sell, Powerups.Get(want.id).name)
			if coins + it.sell < want.price then
				d.after, d.afterWarn = ("Sells for %d: still %d short of %s"):format(it.sell, want.price - coins - it.sell, Powerups.Get(want.id).name), true
			end
		end
		d.button = view.confirmSell == it.id and "SELL AGAIN" or "SELL"
		return d
	end

	if it.kind == "powerup" then
		if it.empty then
			d.title, d.text, d.buttonOff = "Sold out", "Nothing left to offer here. Reroll for new power-ups.", true
			d.button = "BUY"
			return d
		end
		local p = Powerups.Get(it.id)
		d.title, d.text = p.name, Powerups.Text(it.id, player_of(run, pn).lifebar)
		local card = Roguelike.Themes.Card(player, it.id)
		d.tag = p.rarity:upper() .. " " .. DOT .. " " .. card.name .. (it.sale and (" " .. DOT .. " ON SALE") or "")
		if not it.sold then d.theme = { text = card.line, color = card.color } end
		d.button = "BUY"
		if it.sold then
			d.after, d.buttonOff, d.price = "You bought this", true, nil
		else
			afford(it.price)
			if #player.powerups >= RunState.Slots(player) then
				d.after, d.afterWarn = "Your slots are full: sell one first", true
			end
		end
	elseif it.kind == "upgrade" then
		d.title, d.tag, d.button = "Upgrade", "SERVICE " .. DOT .. " ONCE PER SHOP", "UPGRADE"
		if it.sold then
			d.text = "Done: " .. Powerups.Name(player.shop.upgraded) .. " became " .. Powerups.Name(player.shop.upgraded, true) .. " here."
			d.after, d.buttonOff, d.price = "Once per shop", true, nil
		else
			local Shop = Roguelike.Shop
			d.text = ("Make one of your power-ups stronger: it becomes its + version, once each. Commons %d, uncommons %d, rares %d."):format(
				Shop.Price(player, Shop.UpgradePrices.common), Shop.Price(player, Shop.UpgradePrices.uncommon), Shop.Price(player, Shop.UpgradePrices.rare))
			afford(it.price)
			if not d.afterWarn then d.after = "From " .. it.price .. " coins" end
		end
	elseif it.kind == "heal" then
		local hearts = Roguelike.Shop.HealHearts(player)
		d.title, d.tag = it.name, "SERVICE"
		if player.lifebar == "gauge" then
			local _, max_life = RunState.GaugePercent(player)
			d.text = ("Heal %s of the gauge, up to your max of %d%%."):format(RunState.HeartText("gauge", hearts), max_life)
		else
			d.text = ("Heal %s, up to your max of %d."):format(plural(hearts, "heart"), RunState.MaxHearts(player))
		end
		d.button = "BUY"
		afford(it.price)
		if player.life >= player.maxLife then
			d.after, d.afterWarn, d.buttonOff = player.lifebar == "gauge" and "Your gauge is full" or "Your hearts are full", true, true
		end
	elseif it.kind == "curse" then
		local c = Roguelike.Curses.Get(it.curse)
		d.title, d.tag, d.text = it.name, "CURSED", "Lifts the " .. c.name .. " curse now."
		d.button = "BUY"
		afford(it.price)
	elseif it.kind == "curses" and view.cursePick then
		local removable = ShopView.Removable(run, pn)
		local id = removable[view.cursePick]
		local c = Roguelike.Curses.Get(id)
		local left = ""
		for _, held in ipairs(player.curses) do
			if held.id == id then left = " (" .. Roguelike.Curses.LeftText(held) .. ")" end
		end
		d.title = "Remove " .. c.name
		d.tag = "CURSED " .. DOT .. " " .. view.cursePick .. " OF " .. #removable
		d.text = Roguelike.Curses.Text(c, player.lifebar) .. left
		d.button = "REMOVE"
		afford(it.price)
		if not d.afterWarn then d.after = "Left/Right: other curses" end
	elseif it.kind == "curses" then
		local names = {}
		for i, id in ipairs(ShopView.Removable(run, pn)) do names[i] = Roguelike.Curses.Get(id).name end
		d.title, d.tag = it.name, "CURSED"
		d.text = "Lift one of your " .. it.count .. " curses now: " .. table.concat(names, ", ") .. ". Start to choose."
		d.button = "CHOOSE"
		afford(it.price)
	elseif it.kind == "deal" then
		local c = Roguelike.Curses.Get(it.curse)
		d.title, d.tag = "Deal: " .. c.name, "DEAL " .. DOT .. " CURSE"
		d.text = "Take a curse: " .. Roguelike.Curses.Text(c, player_of(run, pn).lifebar) .. " In return, " .. it.reward
			.. ". It can't be removed in this shop."
		d.button = "TAKE DEAL"
		if it.sold then
			d.after, d.buttonOff = "You took this deal", true
		else
			d.after = "Free: you get paid"
		end
	elseif it.kind == "reroll" then
		d.title, d.tag = "Reroll", "NEW POWER-UPS"
		d.text = ("Replace both power-ups with new ones. The next reroll here costs %d."):format(it.next)
		d.button = "REROLL"
		afford(it.price)
	elseif it.kind == "leave" then
		d.title, d.text, d.button = "Leave shop", "Back to the map for the next song.", "LEAVE"
	end
	return d
end

-- -----------------------------------------------------------------------
-- the view

-- Opens the shop at the player's node (or keeps the open one) and returns
-- the view.
ShopView.New = function(run, pn)
	local player = player_of(run, pn)
	Roguelike.Shop.Open(run, pn, player.position)
	local view = { row = "shop", index = 1, heldIndex = 1, confirm = nil, confirmSell = nil,
		message = nil, warn = false, timer = ShopView.Seconds }
	-- Second Wind comes first, when it's offered: 1 = heal, 2 = coins
	if Roguelike.Shop.SecondWindOffered(run, pn) then view.wind = 1 end
	return view
end

-- What the Second Wind panel shows, or nil when it's not up:
-- { title, text, choices = { { label, detail, selected }, ... } }
ShopView.SecondWind = function(view, run, pn)
	if not view.wind then return nil end
	local RunState = Roguelike.RunState
	local player = player_of(run, pn)
	local hearts = RunState.HeartAmounts.secondWind
	local low, heal_detail
	if player.lifebar == "gauge" then
		low = ("Your gauge is at %d%%"):format((RunState.GaugePercent(player)))
		heal_detail = ("+%d%% of the gauge"):format(hearts * RunState.Lifebars.gauge.perHeart / 10)
	else
		low = "You're down to " .. plural(math.floor(RunState.Hearts(player)), "heart")
		heal_detail = "up to your max of " .. RunState.MaxHearts(player)
	end
	return {
		title = "SECOND WIND",
		text = low .. ", and a boss is next. Take a free heal, or turn it down and get paid.",
		choices = {
			{ label = "Heal " .. RunState.HeartText(player.lifebar, hearts), detail = heal_detail, selected = view.wind == 1 },
			{ label = "Take " .. Roguelike.Shop.SecondWindCoins .. " coins", detail = "and face the boss as you are", selected = view.wind == 2 },
		},
	}
end

local clamp = function(view, run, pn)
	local n_items, n_held = #ShopView.Items(run, pn), #ShopView.Held(run, pn)
	view.index = max(1, min(view.index, n_items))
	if n_held == 0 then view.row = "shop" end
	view.heldIndex = max(1, min(view.heldIndex, max(1, n_held)))
end

local leave = function(view, run, pn)
	Roguelike.Shop.Close(run, pn)
	return { go = "leave" }
end

local reasons = {
	coins = "Not enough coins.",
	held = "You already have that power-up.",
	sold = "You already bought that.",
	empty = "Nothing to buy there.",
	["full life"] = "Your hearts are already full.",
	["no curse"] = "You don't have that curse.",
	["just taken"] = "You just took that curse: it can't be removed in this shop.",
	taken = "You already took this deal.",
	["no deal"] = "There's no deal here.",
	upgraded = "You already upgraded in this shop.",
	["no upgrade"] = "That one can't be upgraded.",
}

local buy = function(view, run, pn, it)
	local Shop = Roguelike.Shop
	local ok, reason
	if it.kind == "powerup" then
		if it.empty then ok, reason = false, "empty" else ok, reason = Shop.BuyPowerup(run, pn, it.slot) end
		if not ok and reason == "full" then
			-- remember the pick: selling one buys it (a swap)
			view.row, view.heldIndex, view.swapFor = "held", 1, it.slot
			say(view, ("Your %d power-up slots are full. Pick one to sell for %s."):format(Roguelike.RunState.Slots(player_of(run, pn)), it.name), true)
			return nil
		end
		if ok then say(view, "You bought " .. it.name .. "."); view.sound = "buy" end
	elseif it.kind == "upgrade" then
		if it.sold then ok, reason = false, "upgraded"
		elseif player_of(run, pn).coins < it.price then ok, reason = false, "coins"
		else
			-- pick the power-up next, starting on the first one that can
			view.row, view.upgrade, view.swapFor, view.heldIndex = "held", true, nil, 1
			for i, h in ipairs(ShopView.Held(run, pn)) do
				if Roguelike.Shop.CanUpgrade(run, pn, h.id) then view.heldIndex = i; break end
			end
			say(view, "Pick one of your power-ups to upgrade.")
			return nil
		end
	elseif it.kind == "heal" then
		local before = player_of(run, pn).life
		ok, reason = Shop.BuyHeal(run, pn)
		if ok then
			local per = Roguelike.RunState.Lifebars[run.lifebar].perHeart
			say(view, "You heal " .. Roguelike.RunState.HeartText(run.lifebar, math.floor((player_of(run, pn).life - before) / per)) .. ".")
			view.sound = "heal"
		end
	elseif it.kind == "curse" then
		ok, reason = Shop.BuyRemoveCurse(run, pn, it.curse)
		if ok then say(view, "The curse is lifted."); view.sound = "heal" end
	elseif it.kind == "curses" then
		if not view.cursePick then
			if player_of(run, pn).coins < it.price then ok, reason = false, "coins"
			else
				view.cursePick = 1
				say(view, "Pick a curse with Left and Right, then press Start to lift it.")
				return nil
			end
		else
			local id = ShopView.Removable(run, pn)[view.cursePick]
			ok, reason = Shop.BuyRemoveCurse(run, pn, id)
			if ok then
				view.cursePick = nil
				say(view, "The " .. Roguelike.Curses.Get(id).name .. " curse is lifted.")
				view.sound = "heal"
			end
		end
	elseif it.kind == "deal" then
		ok, reason = Shop.TakeDeal(run, pn)
		if ok then say(view, "Deal taken: " .. it.name .. ", " .. it.reward .. "."); view.sound = "curse" end
	elseif it.kind == "reroll" then
		ok, reason = Shop.Reroll(run, pn)
		if ok then say(view, "New power-ups are in."); view.sound = "reroll" end
	elseif it.kind == "leave" then
		return leave(view, run, pn)
	end
	if not ok then
		local text = reasons[reason]
		if reason == "full life" and run.lifebar == "gauge" then text = "Your gauge is already full." end
		say(view, text or ("You can't buy that (" .. tostring(reason) .. ")."), true)
		return nil
	end
	clamp(view, run, pn)
	return { go = "save" }
end

local sell = function(view, run, pn)
	local it = ShopView.Held(run, pn)[view.heldIndex]
	if not it then return nil end
	if view.confirmSell ~= it.id then
		view.confirmSell = it.id
		local warn = Roguelike.Themes.SellWarning(player_of(run, pn), it.id)
		say(view, ("Press Start again to sell %s for %d coins."):format(it.name, it.sell) .. (warn and (" " .. warn) or ""), warn ~= nil)
		return nil
	end
	view.confirmSell = nil
	local refund = Roguelike.Powerups.Sell(player_of(run, pn), it.id)
	say(view, ("You sold %s for %d coins."):format(it.name, refund or 0))
	view.sound = "sell"
	-- a swap: buy the shop pick with the refund
	local slot = view.swapFor
	view.swapFor = nil
	local want = slot and Roguelike.Shop.Offer(player_of(run, pn), slot)
	if want then
		local name = Roguelike.Powerups.Get(want.id).name
		local ok, reason = Roguelike.Shop.BuyPowerup(run, pn, slot)
		if ok then
			say(view, ("Sold %s, bought %s."):format(it.name, name))
			view.sound = "buy"
			view.row = "shop"
		elseif reason == "coins" then
			say(view, ("You sold %s for %d coins, but %s costs %d."):format(it.name, refund or 0, name, want.price), true)
		end
	end
	clamp(view, run, pn)
	return { go = "save" }
end

-- Upgrade the highlighted power-up: Start twice, like selling.
local upgrade = function(view, run, pn)
	local Shop, Powerups = Roguelike.Shop, Roguelike.Powerups
	local it = ShopView.Held(run, pn)[view.heldIndex]
	if not it then return nil end
	if not Shop.CanUpgrade(run, pn, it.id) then
		say(view, it.name .. " is already upgraded.", true)
		return nil
	end
	local target = Powerups.Name(it.id, true)
	if view.confirmUpgrade ~= it.id then
		view.confirmUpgrade = it.id
		say(view, ("Press Start again to make %s into %s for %d coins."):format(it.name, target, Shop.UpgradePrice(player_of(run, pn), it.id)))
		return nil
	end
	view.confirmUpgrade = nil
	local ok, reason = Shop.BuyUpgrade(run, pn, it.id)
	if not ok then
		say(view, reasons[reason] or ("You can't upgrade that (" .. tostring(reason) .. ")."), true)
		return nil
	end
	view.upgrade, view.row = nil, "shop"
	say(view, ("%s became %s."):format(it.name, target))
	view.sound = "buy"
	clamp(view, run, pn)
	return { go = "save" }
end

-- button: "Up", "Down", "Left", "Right", "Start" or "Back"
ShopView.Input = function(view, run, pn, button)
	-- the curse pick takes Left, Right and Start; anything else cancels it
	if view.cursePick then
		local n = #ShopView.Removable(run, pn)
		if button == "Left" or button == "Right" then
			view.cursePick = (view.cursePick - 1 + (button == "Left" and -1 or 1)) % n + 1
			say(view, "Pick a curse with Left and Right, then press Start to lift it.")
			return nil
		elseif button ~= "Start" then
			view.cursePick = nil
			say(view, "No curse removed.")
			return nil
		end
	end
	if button == "Back" then
		view.confirmSell, view.swapFor, view.upgrade, view.confirmUpgrade = nil, nil, nil, nil
		if view.confirm == "quit" then
			view.confirm = nil
			return { go = "quit" }
		end
		view.confirm = "quit"
		say(view, "Press Back again to save and quit. The shop stays open.")
		return nil
	end
	if view.confirm == "quit" then view.confirm = nil; say(view, nil) end

	-- the Second Wind panel takes the buttons until it's answered
	if view.wind then
		if button == "Left" or button == "Right" or button == "Up" or button == "Down" then
			view.wind = view.wind == 1 and 2 or 1
		elseif button == "Start" then
			local choice = view.wind == 1 and "heal" or "coins"
			local ok = Roguelike.Shop.TakeSecondWind(run, pn, choice)
			view.wind = nil
			if ok then
				say(view, choice == "heal" and "Second Wind: you catch your breath."
					or ("Second Wind turned down: +" .. Roguelike.Shop.SecondWindCoins .. " coins."))
				view.sound = choice == "heal" and "heal" or "buy"
				return { go = "save" }
			end
		end
		return nil
	end

	if button == "Left" or button == "Right" then
		local d = button == "Left" and -1 or 1
		if view.row == "held" then
			view.heldIndex = view.heldIndex + d
		else
			view.index, view.swapFor, view.upgrade = view.index + d, nil, nil
		end
		view.confirmSell, view.confirmUpgrade = nil, nil
		clamp(view, run, pn)
		say(view, nil)
	elseif button == "Down" then
		if #ShopView.Held(run, pn) > 0 and view.row ~= "held" then
			view.row = "held"
			say(view, nil)
		end
	elseif button == "Up" then
		if view.row == "held" then
			view.row, view.confirmSell, view.swapFor, view.upgrade, view.confirmUpgrade = "shop", nil, nil, nil, nil
			say(view, nil)
		end
	elseif button == "Start" then
		if view.row == "held" and view.upgrade then return upgrade(view, run, pn) end
		if view.row == "held" then return sell(view, run, pn) end
		local it = ShopView.Items(run, pn)[view.index]
		if it then return buy(view, run, pn, it) end
	end
	return nil
end

-- Count the timer down. When it runs out the shop closes. Returns an
-- action like Input.
ShopView.Tick = function(view, run, pn, seconds)
	-- the shop's time doesn't run while Second Wind waits for an answer
	if view.wind then return nil end
	view.timer = view.timer - seconds
	if view.timer > 0 then return nil end
	view.timer = 0
	return leave(view, run, pn)
end

Roguelike.ShopView = ShopView
return ShopView
