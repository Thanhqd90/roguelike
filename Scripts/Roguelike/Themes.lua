-- -----------------------------------------------------------------------
-- Roguelike: build themes
--
-- Every power-up belongs to one of five themes. Holding 2 or 3 power-ups
-- of the same theme switches on its bonus, on top of what the power-ups
-- do themselves (see docs/build-themes.md):
--
--   IRON    2: heals restore 1 more heart (not Mender)
--           3: the first heart lost in each song comes back after it
--   FLOW    2: a song at 96% or more pays +10%
--           3: +1% pay per 20 max combo, up to +30%
--   STORM   2: a song with 3 or more attacks heals 1 heart after it
--           3: boss and elite songs pay +25%
--   HOARD   2: +3 coins after every cleared song
--           3: each shop puts one power-up on sale at half price
--   TINKER  2: one free song swap per stretch
--           3: song swaps offer 2 songs to choose from
--
-- Bonuses that pay % go into the song's percentage bonuses, under the
-- usual caps (Payout.lua). Nothing here touches boss twists.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Themes = {}

local floor, min = math.floor, math.min
local DOT = "\194\183"
local ARROW = "\226\134\146"

-- color: a UI.C name, for chips on cards and the build bar
Themes.List = {
	{ id = "iron",   name = "IRON",   color = "red",    about = "don't lose hearts" },
	{ id = "flow",   name = "FLOW",   color = "green",  about = "play clean" },
	{ id = "storm",  name = "STORM",  color = "purple", about = "feed on attacks" },
	{ id = "hoard",  name = "HOARD",  color = "gold",   about = "grow your coins" },
	{ id = "tinker", name = "TINKER", color = "cyan",   about = "bend the songs" },
}
Themes.ById = {}
for _, t in ipairs(Themes.List) do Themes.ById[t.id] = t end

-- the counts that switch a bonus on
Themes.Tiers = { 2, 3 }

-- numbers, in one place for balancing
Themes.IronHeal = 1           -- iron 2: hearts added to each heal
Themes.IronRefund = 1         -- iron 3: hearts that come back after a song
Themes.FlowScore = 0.96       -- flow 2: the score...
Themes.FlowPercent = 10       -- ...and what it pays
Themes.FlowComboStep = 20     -- flow 3: +1% per this much max combo...
Themes.FlowComboMax = 30      -- ...up to this
Themes.StormAttacks = 3       -- storm 2: attacks in a song...
Themes.StormHeal = 1          -- ...for this many hearts
Themes.StormPercent = 25      -- storm 3: boss and elite songs
Themes.HoardCoins = 3         -- hoard 2: coins after every cleared song
Themes.SalePercent = 50       -- hoard 3: off one power-up in each shop

-- What each bonus says. h(n) is n hearts in the player's lifebar's words.
local TEXT = {
	iron = {
		[2] = function(h) return "Heals restore " .. h(Themes.IronHeal) .. " more (not Mender)." end,
		[3] = function(h) return "The first " .. h(Themes.IronRefund) .. " you lose in each song comes back after it." end,
	},
	flow = {
		[2] = function() return ("A song at %d%% or more pays +%d%%."):format(floor(Themes.FlowScore * 100 + 0.5), Themes.FlowPercent) end,
		[3] = function() return ("+1%% pay per %d max combo, up to +%d%%."):format(Themes.FlowComboStep, Themes.FlowComboMax) end,
	},
	storm = {
		[2] = function(h) return ("A song with %d or more attacks heals %s after it."):format(Themes.StormAttacks, h(Themes.StormHeal)) end,
		[3] = function() return ("Boss and elite songs pay +%d%%."):format(Themes.StormPercent) end,
	},
	hoard = {
		[2] = function() return ("+%d coins after every cleared song."):format(Themes.HoardCoins) end,
		[3] = function() return "Each shop puts one power-up on sale at half price." end,
	},
	tinker = {
		[2] = function() return "One free song swap per stretch, like Reroll." end,
		[3] = function() return "Song swaps offer 2 songs to choose from." end,
	},
}

-- the same in a few words, for cards and the sell warning
local SHORT = {
	iron = {
		[2] = function(h) return "heals +" .. h(Themes.IronHeal) end,
		[3] = function(h) return "first " .. h(Themes.IronRefund) .. " lost comes back" end,
	},
	flow = {
		[2] = function() return ("%d%%+ pays +%d%%"):format(floor(Themes.FlowScore * 100 + 0.5), Themes.FlowPercent) end,
		[3] = function() return "long combos pay" end,
	},
	storm = {
		[2] = function(h) return ("%d attacks heal %s"):format(Themes.StormAttacks, h(Themes.StormHeal)) end,
		[3] = function() return ("bosses and elites +%d%%"):format(Themes.StormPercent) end,
	},
	hoard = {
		[2] = function() return ("+%d coins a song"):format(Themes.HoardCoins) end,
		[3] = function() return "a sale in each shop" end,
	},
	tinker = {
		[2] = function() return "a free swap" end,
		[3] = function() return "pick your swap" end,
	},
}

Themes.Get = function(id)
	local t = Themes.ById[id]
	assert(t, "Themes: unknown theme '" .. tostring(id) .. "'")
	return t
end

-- The theme of a power-up.
Themes.Of = function(powerup)
	return Roguelike.Powerups.Get(powerup).theme
end

-- How many power-ups of a theme the player holds.
Themes.Count = function(player, theme)
	local n = 0
	for _, entry in ipairs(player and player.powerups or {}) do
		local p = Roguelike.Powerups.ById[entry.id]
		if p and p.theme == theme then n = n + 1 end
	end
	return n
end

-- The bonus tier reached for a count: 0, 2 or 3.
Themes.TierFor = function(count)
	local tier = 0
	for _, t in ipairs(Themes.Tiers) do
		if count >= t then tier = t end
	end
	return tier
end

-- True if the player holds at least n power-ups of the theme. Songs only
-- has no power-ups, so nothing here ever fires there.
Themes.Has = function(player, theme, n)
	return Themes.Count(player, theme) >= n
end

local hearts_for = function(player)
	local lifebar = player and player.lifebar or "battery"
	return function(n) return Roguelike.RunState.HeartText(lifebar, n) end
end

-- What a theme's bonus at a tier says, on this player's lifebar.
Themes.Text = function(theme, tier, player)
	return TEXT[theme][tier](hearts_for(player))
end

Themes.Short = function(theme, tier, player)
	return SHORT[theme][tier](hearts_for(player))
end

-- Themes with a bonus on, in the list's order:
-- { { theme, name, color, count, tier }, ... }
Themes.Active = function(player)
	local out = {}
	for _, t in ipairs(Themes.List) do
		local count = Themes.Count(player, t.id)
		local tier = Themes.TierFor(count)
		if tier > 0 then
			out[#out + 1] = { theme = t.id, name = t.name, color = t.color, count = count, tier = tier }
		end
	end
	return out
end

-- The build bar: "IRON 2/3 · STORM 3/3", or nil with no bonus on.
Themes.BarText = function(player)
	local parts = {}
	for _, a in ipairs(Themes.Active(player)) do
		parts[#parts + 1] = ("%s %d/%d"):format(a.name, min(a.count, 3), 3)
	end
	if #parts == 0 then return nil end
	return table.concat(parts, " " .. DOT .. " ")
end

-- What a power-up's card says about its theme, for a player who doesn't
-- hold it yet:
--   { theme, name, color, line }
-- line: "IRON 1 → 2: heals +1" when taking it switches a bonus on,
-- else "IRON 0 → 1" (or "IRON 3/3" at the top).
-- For a power-up the player holds: "IRON 2/3".
Themes.Card = function(player, powerup)
	local theme = Themes.Of(powerup)
	local t = Themes.Get(theme)
	local now = Themes.Count(player, theme)
	local out = { theme = theme, name = t.name, color = t.color }
	if Roguelike.RunState.HasPowerup(player, powerup) then
		out.line = ("%s %d/3"):format(t.name, min(now, 3))
		return out
	end
	local after = now + 1
	if after > 3 then
		out.line = t.name .. " 3/3"
	elseif Themes.TierFor(after) > Themes.TierFor(now) then
		out.line = ("%s %d %s %d: %s"):format(t.name, now, ARROW, after, Themes.Short(theme, Themes.TierFor(after), player))
		out.unlocks = Themes.TierFor(after)
	else
		out.line = ("%s %d %s %d"):format(t.name, now, ARROW, after)
	end
	return out
end

-- The warning when selling a power-up would switch a bonus off, or nil:
-- "Selling drops IRON 2: heals +1."
Themes.SellWarning = function(player, powerup)
	if not Roguelike.RunState.HasPowerup(player, powerup) then return nil end
	local theme = Themes.Of(powerup)
	local now = Themes.Count(player, theme)
	local before, after = Themes.TierFor(now), Themes.TierFor(now - 1)
	if before == after then return nil end
	return ("Selling drops %s %d: %s."):format(Themes.Get(theme).name, before, Themes.Short(theme, before, player))
end

-- -----------------------------------------------------------------------
-- Effects, worked out by the modules that apply them.

-- Iron 2: hearts added to a heal (rest stops, the shop, level-ups, Full
-- Combo Heal, Vampire). A heal of 0 stays 0.
Themes.HealBonus = function(player, hearts)
	if (hearts or 0) <= 0 then return 0 end
	if Themes.Has(player, "iron", 2) then return Themes.IronHeal end
	return 0
end

-- Percentage bonuses for a finished song, added to the payout's other
-- percentage bonuses:
--   song.score, song.maxCombo, song.tier ("easy" ... "elite", "miniboss",
--   "boss")
-- Returns percent, names, fired { { id, text } }.
Themes.PayBonus = function(player, song)
	local pct, names, fired = 0, {}, {}
	if Themes.Has(player, "flow", 2) and (song.score or 0) >= Themes.FlowScore then
		pct = pct + Themes.FlowPercent
		names[#names + 1] = "Flow 2"
		fired[#fired + 1] = { id = "Flow", text = ("FLOW 2: %d%%+ score, +%d%%"):format(floor(Themes.FlowScore * 100 + 0.5), Themes.FlowPercent) }
	end
	if Themes.Has(player, "flow", 3) then
		local n = min(Themes.FlowComboMax, floor((song.maxCombo or 0) / Themes.FlowComboStep))
		if n > 0 then
			pct = pct + n
			names[#names + 1] = "Flow 3"
			fired[#fired + 1] = { id = "Flow", text = ("FLOW 3: %d max combo, +%d%%"):format(song.maxCombo, n) }
		end
	end
	local tier = song.tier
	if Themes.Has(player, "storm", 3) and (tier == "elite" or tier == "miniboss" or tier == "boss") then
		pct = pct + Themes.StormPercent
		names[#names + 1] = "Storm 3"
		fired[#fired + 1] = { id = "Storm", text = ("STORM 3: %s song, +%d%%"):format(tier == "elite" and "elite" or "boss", Themes.StormPercent) }
	end
	return pct, names, fired
end

-- Storm 2: hearts healed after a song with enough attacks.
Themes.StormHealFor = function(player, attacks)
	if Themes.Has(player, "storm", 2) and (attacks or 0) >= Themes.StormAttacks then
		return Themes.StormHeal
	end
	return 0
end

-- Hoard 2: coins after a cleared song.
Themes.HoardCoinsFor = function(player)
	return Themes.Has(player, "hoard", 2) and Themes.HoardCoins or 0
end

-- Iron 3: hearts that come back after a cleared song that lost some.
Themes.IronRefundFor = function(player)
	return Themes.Has(player, "iron", 3) and Themes.IronRefund or 0
end

-- Hoard 3: does this player's shop put a power-up on sale?
Themes.HasSale = function(player)
	return Themes.Has(player, "hoard", 3)
end

-- Tinker 2 and 3.
Themes.FreeSwaps = function(player)
	return Themes.Has(player, "tinker", 2) and 1 or 0
end
Themes.SwapChoices = function(player)
	return Themes.Has(player, "tinker", 3) and 2 or 1
end

Roguelike.Themes = Themes
return Themes
