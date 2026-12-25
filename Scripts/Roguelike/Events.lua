-- -----------------------------------------------------------------------
-- Roguelike: events
--
-- An event is a map node, drawn as "?", that sits beside some shops in the
-- rest stop's spot (Map.lua). Stepping on it opens a small scene: a title,
-- a line of flavor and 1 to 3 choices, most with a way to leave (see
-- docs/events.md). The map gives each event node one of the ten events
-- below, from its own stream, so a run never meets the same one twice and
-- everyone on a seed meets the same ones in the same places.
--
--   LostAndFound     a free common power-up
--   Merchant         one of 2 power-ups at half price
--   Shrine           take a curse for an uncommon power-up (while cursed:
--                    walk away with a few coins instead)
--   DoubleOrNothing  bet coins on scoring 95% on the next song
--   SpeedTrap        the next song at 1.1x rate for +40% pay
--   BloodBank        a max heart or a heart for coins
--   PracticeRoom     XP, or a heart back (no way to leave: both help)
--   TinkersBench     swap a power-up for another of its build theme
--   BossScout        pay for the next boss to throw 1 fewer attack
--   MysteryBox       pay for a power-up of random rarity
--
-- An open event waits in player.rewards like a rest stop: { id, kind =
-- "event", event, node, options, choices }. options[i] is { id, name,
-- text, label (the card's top line), powerup (a power-up to gain),
-- price, disabled (why it can't be taken, or nil) }; choices[i] is the
-- option's power-up id or its own id, so the slots-full sell list works
-- as it does for rewards. What an event offers is drawn when it opens,
-- from the events stream keyed by the node.
--
-- Coin amounts rise 15% after each boss, like shop prices.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Events = {}

local floor, max = math.floor, math.max

Events.Ids = { "LostAndFound", "Merchant", "Shrine", "DoubleOrNothing", "SpeedTrap",
	"BloodBank", "PracticeRoom", "TinkersBench", "BossScout", "MysteryBox" }

-- name, flavor (the panel's line) and about (what it offers, for the
-- collection)
Events.Info = {
	LostAndFound    = { name = "Lost and Found",     flavor = "A box of things other players dropped.",
		about = "A free common power-up." },
	Merchant        = { name = "Wandering Merchant", flavor = "A traveler with a cart, in a hurry to sell.",
		about = "Two power-ups at half the shop price." },
	Shrine          = { name = "Cursed Shrine",      flavor = "A glowing stone hums at you.",
		about = "A curse in exchange for an uncommon power-up." },
	DoubleOrNothing = { name = "Double or Nothing",  flavor = "A bookie leans in: think you can score 95%?",
		about = "Bet coins on scoring 95% on your next song." },
	SpeedTrap       = { name = "Speed Trap",         flavor = "The next song's tape is running fast.",
		about = "Your next song at 1.1x speed for 40% more coins." },
	BloodBank       = { name = "Blood Bank",         flavor = "A clinic that pays for donations.",
		about = "Trade a heart, or a max heart, for coins." },
	PracticeRoom    = { name = "Practice Room",      flavor = "An empty studio with a mirror.",
		about = "XP toward your next level, or a heal." },
	TinkersBench    = { name = "Tinker's Bench",     flavor = "A workbench covered in parts.",
		about = "Swap a power-up for another of its build theme." },
	BossScout       = { name = "Boss Scout",         flavor = "Someone who has watched the next boss fight.",
		about = "Pay for the next boss to throw one fewer attack." },
	MysteryBox      = { name = "Mystery Box",        flavor = "A locked box with a coin slot.",
		about = "Pay for a power-up of random rarity." },
}

-- numbers, in one place for balancing (coins before the rise per boss)
Events.ShrineWalkCoins = 15   -- Shrine while cursed
Events.ShrineHeatSongs = 1    -- Heat 3: the Shrine's curse lasts this much longer
Events.BetStake = 20          -- Double or Nothing: the bet...
Events.BetWin = 50            -- ...what a win pays back...
Events.BetScore = 0.95        -- ...and the score it needs
Events.SpeedRate = 1.1        -- Speed Trap: the next song's rate...
Events.SpeedPercent = 40      -- ...and its pay bonus
Events.BloodMaxCoins = 60     -- Blood Bank: for a max heart...
Events.BloodHeartCoins = 25   -- ...or for a heart
Events.BloodMinHearts = 2     -- max hearts never go below this
Events.PracticeXP = 25
Events.PracticeHeal = 1
Events.ScoutPrice = 30        -- Boss Scout: the price...
Events.ScoutFewer = 1         -- ...and attacks taken off the next boss
Events.BoxPrice = 25          -- Mystery Box: the price, and the odds
Events.BoxOdds = { common = 60, uncommon = 30, rare = 10 }

local RARITIES = { "common", "uncommon", "rare" }
local FALLBACK = {
	common = { "common", "uncommon", "rare" },
	uncommon = { "uncommon", "rare", "common" },
	rare = { "rare", "uncommon", "common" },
}

Events.Get = function(id)
	local e = Events.Info[id]
	assert(e, "Events: unknown event '" .. tostring(id) .. "'")
	return e
end

-- A coin amount after the rise per boss.
Events.Coins = function(player, n)
	return floor(n * Roguelike.Shop.PriceRise ^ player.bossesBeaten + 0.5)
end

-- -----------------------------------------------------------------------
-- drawing power-ups

-- A power-up of a rarity the player could gain (falling back to the other
-- rarities), not in skip; or nil when there's none.
local draw_powerup = function(run, player, stream, rarity, skip)
	local Powerups, RunState = Roguelike.Powerups, Roguelike.RunState
	for _, r in ipairs(FALLBACK[rarity]) do
		local list = {}
		for _, id in ipairs(run.powerupPool) do
			if Powerups.Get(id).rarity == r and not RunState.HasPowerup(player, id) and not (skip and skip[id]) then
				list[#list + 1] = id
			end
		end
		if #list > 0 then return stream:Pick(list) end
	end
	return nil
end

-- The card for gaining a power-up.
local powerup_option = function(player, id, extra)
	local p = Roguelike.Powerups.Get(id)
	local o = { id = id, powerup = id, name = p.name, rarity = p.rarity,
		text = Roguelike.Powerups.Text(id, player.lifebar) }
	for k, v in pairs(extra or {}) do o[k] = v end
	return o
end

local leave = function(text)
	return { id = "Leave", name = "Leave", text = text or "Walk on. Nothing happens." }
end

local short_of = function(player, price)
	return player.coins < price and ("You need " .. price .. " coins.") or nil
end

-- -----------------------------------------------------------------------
-- what each event offers

local build = {}

build.LostAndFound = function(run, player, stream)
	local id = draw_powerup(run, player, stream, "common")
	if not id then return { leave("The box is empty. Nothing you don't already have.") } end
	return { powerup_option(player, id, { label = "FREE" }), leave("Leave it in the box.") }
end

build.Merchant = function(run, player, stream)
	local Shop = Roguelike.Shop
	local out, skip = {}, {}
	for _ = 1, 2 do
		local w = { Shop.Odds.common, Shop.Odds.uncommon, Shop.Odds.rare }
		local id = draw_powerup(run, player, stream, RARITIES[stream:Weighted(w)], skip)
		if id then
			skip[id] = true
			local price = Shop.SalePrice(Shop.PowerupPrice(player, id))
			out[#out + 1] = powerup_option(player, id, { price = price, label = price .. " COINS",
				disabled = short_of(player, price) })
		end
	end
	out[#out + 1] = leave("Let the merchant go.")
	return out
end

build.Shrine = function(run, player, stream)
	local Curses = Roguelike.Curses
	if Curses.Any(player) then
		local coins = Events.Coins(player, Events.ShrineWalkCoins)
		return { { id = "WalkAway", name = "Walk away", coins = coins,
			text = "Your curse scares the stone quiet. You find " .. coins .. " coins at its base." } }
	end
	local ids = {}
	for i, c in ipairs(Curses.List) do ids[i] = c.id end
	local curse = Curses.Get(stream:Pick(ids))
	local id = draw_powerup(run, player, stream, "uncommon")
	if not id then return { leave("The stone has nothing left to give you.") } end
	local p = Roguelike.Powerups.Get(id)
	return {
		{ id = id, powerup = id, curse = curse.id, name = "Take " .. curse.name, rarity = p.rarity,
			label = "CURSE + " .. p.rarity:upper(),
			text = Curses.Text(curse, player.lifebar) .. " Gain " .. p.name .. ": " .. Roguelike.Powerups.Text(id, player.lifebar) },
		leave("Back away from the stone."),
	}
end

build.DoubleOrNothing = function(run, player)
	local stake, win = Events.Coins(player, Events.BetStake), Events.Coins(player, Events.BetWin)
	local pct = floor(Events.BetScore * 100 + 0.5)
	return {
		{ id = "Bet", name = "Bet " .. stake, stake = stake, win = win, label = stake .. " COINS",
			text = ("Pay %d now. Score %d%% or better on your next song and get %d back."):format(stake, pct, win),
			disabled = short_of(player, stake) },
		leave("Keep your coins."),
	}
end

build.SpeedTrap = function()
	return {
		{ id = "Speed", name = "Speed up",
			text = ("Your next song plays at %gx rate and pays +%d%%."):format(Events.SpeedRate, Events.SpeedPercent) },
		leave("Play it at normal speed."),
	}
end

build.BloodBank = function(run, player)
	local RunState = Roguelike.RunState
	local per = RunState.Lifebars[player.lifebar].perHeart
	local h = function(n) return RunState.HeartText(player.lifebar, n) end
	local max_coins = Events.Coins(player, Events.BloodMaxCoins)
	local heart_coins = Events.Coins(player, Events.BloodHeartCoins)
	local maxed = player.lifebar == "gauge" and "Max gauge" or "Max heart"
	return {
		{ id = "GiveMax", name = "Give a " .. maxed:lower(), coins = max_coins, label = "+" .. max_coins .. " COINS",
			text = ("Lose %s of max life for the rest of the run."):format(h(1)),
			disabled = player.maxLife - per < Events.BloodMinHearts * per and "Your max life is too low." or nil },
		{ id = "GiveHeart", name = "Give " .. (player.lifebar == "gauge" and "some life" or "a heart"),
			coins = heart_coins, label = "+" .. heart_coins .. " COINS",
			text = ("Lose %s now. It can be healed back."):format(h(1)),
			disabled = player.life <= per and "You can't spare it." or nil },
		leave("Keep your blood."),
	}
end

build.PracticeRoom = function(run, player)
	local h = Roguelike.RunState.HeartText(player.lifebar, Events.PracticeHeal)
	return {
		{ id = "Practice", name = "Practice", label = "+" .. Events.PracticeXP .. " XP",
			text = ("Run drills: gain %d XP toward your next level."):format(Events.PracticeXP) },
		{ id = "Stretch", name = "Stretch", label = "HEAL",
			text = ("Take it easy: heal %s, up to your max."):format(h) },
	}
end

build.TinkersBench = function(run, player, stream)
	local Powerups, RunState = Roguelike.Powerups, Roguelike.RunState
	-- held power-ups with another of their theme the player could get
	local swappable = {}
	for _, entry in ipairs(player.powerups) do
		local theme = Powerups.Get(entry.id).theme
		local others = {}
		for _, id in ipairs(run.powerupPool) do
			if id ~= entry.id and Powerups.Get(id).theme == theme and not RunState.HasPowerup(player, id) then
				others[#others + 1] = id
			end
		end
		if #others > 0 then swappable[#swappable + 1] = { id = entry.id, others = others } end
	end
	if #swappable == 0 then
		return { leave("Nothing you hold has a part to swap for.") }
	end
	swappable = stream:Shuffle(swappable)
	local out, taken = {}, {}
	for i = 1, math.min(2, #swappable) do
		local s = swappable[i]
		local list = {}
		for _, id in ipairs(s.others) do if not taken[id] then list[#list + 1] = id end end
		if #list > 0 then
			local new = stream:Pick(list)
			taken[new] = true
			local p, old = Powerups.Get(new), Powerups.Get(s.id)
			local theme = Roguelike.Themes.Get(p.theme)
			out[#out + 1] = { id = "Swap", swapOut = s.id, swapIn = new, rarity = p.rarity,
				name = old.name .. " to " .. p.name, label = theme.name .. " SWAP",
				text = "Give up " .. old.name .. ". Gain " .. p.name .. ": " .. Powerups.Text(new, player.lifebar) }
		end
	end
	out[#out + 1] = leave("Leave your power-ups as they are.")
	return out
end

build.BossScout = function(run, player)
	local price = Events.Coins(player, Events.ScoutPrice)
	return {
		{ id = "Scout", name = "Pay " .. price, price = price, label = price .. " COINS",
			text = ("Your next boss throws %d fewer attack. Its twist stays."):format(Events.ScoutFewer),
			disabled = short_of(player, price) },
		leave("Face the boss as it is."),
	}
end

build.MysteryBox = function(run, player, stream)
	local price = Events.Coins(player, Events.BoxPrice)
	local o = Events.BoxOdds
	local rarity = RARITIES[stream:Weighted({ o.common, o.uncommon, o.rare })]
	local id = draw_powerup(run, player, stream, rarity)
	if not id then return { leave("The box rattles, empty.") } end
	return {
		{ id = "Open", name = "Open it", price = price, prize = id, label = price .. " COINS",
			text = ("Pay %d for a random power-up: %d%% common, %d%% uncommon, %d%% rare."):format(
				price, o.common, o.uncommon, o.rare),
			disabled = short_of(player, price) },
		leave("Leave the box locked."),
	}
end

-- -----------------------------------------------------------------------
-- opening and taking

-- Open the event on node id: it goes first in the player's reward queue.
Events.Open = function(run, pn, node_id)
	local RunState = Roguelike.RunState
	local player = RunState.GetPlayer(run, pn)
	local node = Roguelike.Map.Node(run.map, node_id)
	-- an event node, or a song hiding a random encounter
	local id = node.event or node.encounter
	Events.Get(id)
	local stream = RunState.Stream(run, pn, "events", "event/" .. node_id)
	local options = build[id](run, player, stream)
	local choices = {}
	for i, o in ipairs(options) do choices[i] = o.powerup or o.id end
	local reward = { id = "event/" .. node_id, kind = "event", event = id, node = node_id,
		options = options, choices = choices, encounter = (node.event == nil) or nil }
	-- the collection (Collection.lua): the event, and the power-ups it shows
	local See = Roguelike.Collection.See
	See(player, "events", id)
	for _, o in ipairs(options) do
		See(player, "powerups", o.powerup)
		See(player, "powerups", o.swapIn)
	end
	table.insert(player.rewards, 1, reward)
	return reward
end

-- Gains a power-up for an option, selling sell first when given. Returns
-- true and the refund, or false and a reason.
local gain = function(player, o, sell)
	local RunState, Powerups = Roguelike.RunState, Roguelike.Powerups
	if RunState.HasPowerup(player, o.powerup) then return false, "held" end
	local refund
	if sell then
		assert(RunState.HasPowerup(player, sell), "Events.Take: can't sell '" .. tostring(sell) .. "'")
		-- check the price with the refund counted, before selling anything
		local value = Powerups.SellValue(player, sell)
		if o.price and player.coins + value < o.price then return false, "coins" end
		refund = Powerups.Sell(player, sell)
	end
	if o.price and player.coins < o.price then return false, "coins" end
	local ok, reason = Powerups.Gain(player, o.powerup, o.price or 0)
	if not ok then return false, reason end
	if o.price then RunState.SpendCoins(player, o.price) end
	return true, refund
end

-- Take option i of the open event. sell: a power-up to sell first, when
-- slots are full. Returns true, the refund (if one was sold) and a line
-- saying what happened; or false and a reason ("held", "full", "coins",
-- or an option's disabled text).
Events.Take = function(run, pn, i, sell)
	local RunState, Powerups = Roguelike.RunState, Roguelike.Powerups
	local player = RunState.GetPlayer(run, pn)
	local reward = player.rewards[1]
	assert(reward and reward.kind == "event", "Events.Take: no event is open")
	local o = assert(reward.options[i], "Events.Take: no option " .. tostring(i))
	if o.disabled then return false, o.disabled end

	local done = function(text, refund)
		table.remove(player.rewards, 1)
		return true, refund, text
	end
	local h = function(n) return RunState.HeartText(player.lifebar, n) end

	if o.id == "Leave" then return done("You leave.") end
	if o.id == "WalkAway" then
		RunState.AddCoins(player, o.coins)
		return done("You walk away with " .. o.coins .. " coins.")
	end
	if o.curse or (o.powerup and not o.prize) then
		local ok, refund = gain(player, o, sell)
		if not ok then return false, refund end
		local name = Powerups.Get(o.powerup).name
		if o.curse then
			Roguelike.Curses.Add(player, o.curse)
			-- Heat 3: the shrine's curse lasts a song longer
			if Roguelike.Heat.Has(player, 3) then
				for _, c in ipairs(player.curses) do
					if c.id == o.curse and c.songsLeft then c.songsLeft = c.songsLeft + Events.ShrineHeatSongs end
				end
			end
			return done("Cursed with " .. Roguelike.Curses.Get(o.curse).name .. ". You gain " .. name .. ".", refund)
		end
		if o.price then return done(("You bought %s for %d coins."):format(name, o.price), refund) end
		return done("You took " .. name .. ".", refund)
	end
	if o.id == "Bet" then
		RunState.SpendCoins(player, o.stake)
		player.bet = { stake = o.stake, win = o.win, score = Events.BetScore }
		return done(("Bet placed: %d coins on %d%% next song."):format(o.stake, floor(Events.BetScore * 100 + 0.5)))
	end
	if o.id == "Speed" then
		player.speedTrap = true
		return done(("Your next song plays at %gx for +%d%%."):format(Events.SpeedRate, Events.SpeedPercent))
	end
	if o.id == "GiveMax" then
		local per = RunState.Lifebars[player.lifebar].perHeart
		player.maxLife = player.maxLife - per
		player.life = math.min(player.life, player.maxLife)
		RunState.AddCoins(player, o.coins)
		return done(("You gave %s of max life for %d coins."):format(h(1), o.coins))
	end
	if o.id == "GiveHeart" then
		RunState.Damage(player, 1)
		RunState.AddCoins(player, o.coins)
		return done(("You gave %s for %d coins."):format(h(1), o.coins))
	end
	if o.id == "Practice" then
		table.remove(player.rewards, 1)
		-- a level up queues after the event is gone
		local levels = Roguelike.Levels.Add(run, pn, Events.PracticeXP)
		return true, nil, ("You practiced: +%d XP%s."):format(Events.PracticeXP, levels > 0 and ", level up!" or "")
	end
	if o.id == "Stretch" then
		local healed = RunState.Heal(player, Events.PracticeHeal)
		return done(healed > 0 and ("You stretch and heal %s."):format(h(Events.PracticeHeal)) or "You stretch. You were already at full life.")
	end
	if o.id == "Swap" then
		local old = RunState.RemovePowerup(player, o.swapOut)
		player.armed[o.swapOut] = nil
		-- Piggy Bank pays out what it saved
		local piggy = 0
		if o.swapOut == "PiggyBank" then
			piggy = player.piggy or 0
			player.piggy = nil
			RunState.AddCoins(player, piggy)
		end
		Powerups.Gain(player, o.swapIn, old and old.paid or 0)
		local text = ("You swapped %s for %s."):format(Powerups.Get(o.swapOut).name, Powerups.Get(o.swapIn).name)
		if piggy > 0 then text = text .. " Piggy Bank paid out " .. piggy .. " coins." end
		return done(text)
	end
	if o.id == "Scout" then
		RunState.SpendCoins(player, o.price)
		player.bossScout = (player.bossScout or 0) + Events.ScoutFewer
		return done(("Paid %d: your next boss throws %d fewer attack."):format(o.price, Events.ScoutFewer))
	end
	if o.id == "Open" then
		RunState.SpendCoins(player, o.price)
		table.remove(player.rewards, 1)
		-- the prize waits as a one-card reward, so full slots can sell
		Roguelike.Collection.See(player, "powerups", o.prize)
		table.insert(player.rewards, 1, { id = "box/" .. reward.node, kind = "gift", choices = { o.prize },
			heading = "MYSTERY BOX", sub = "Take it, or leave it behind.", noSkipCoins = true })
		return true, nil, "The box opens: " .. Powerups.Get(o.prize).name .. "."
	end
	error("Events.Take: unknown option '" .. tostring(o.id) .. "'")
end

-- -----------------------------------------------------------------------
-- after a song

-- Speed Trap's rate for the player's next song (1 when not set). Bosses
-- never come straight after an event, but a boss song keeps its own rate.
Events.SongRate = function(player, node)
	if player.speedTrap and not (node and Roguelike.Map.IsBoss(node)) then return Events.SpeedRate end
	return 1
end

-- The pay bonus for this song: percent and a name for the results, or 0.
Events.PayBonus = function(player)
	if player.speedTrap then return Events.SpeedPercent, "Speed Trap" end
	return 0
end

-- After a song: settle the bet and clear the Speed Trap. score: the
-- song's score (nil when it wasn't cleared). Returns the coins the bet
-- pays back (0 when lost or none) and a line for the results, or nil.
Events.AfterSong = function(player, score)
	player.speedTrap = nil
	local bet = player.bet
	if not bet then return 0, nil end
	player.bet = nil
	if score and score >= bet.score then
		Roguelike.RunState.AddCoins(player, bet.win)
		return bet.win, ("Bet won: +%d"):format(bet.win)
	end
	return 0, ("Bet lost: -%d"):format(bet.stake)
end

-- Boss Scout: attacks to take off this node's song, and spend it when the
-- song is a boss.
Events.ScoutFor = function(player, node)
	if node and Roguelike.Map.IsBoss(node) then return player.bossScout or 0 end
	return 0
end

Roguelike.Events = Events
return Events
