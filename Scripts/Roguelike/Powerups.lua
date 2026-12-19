-- -----------------------------------------------------------------------
-- Roguelike: power-ups
--
-- The version 1 catalog and what each power-up does to the run state and
-- to a song's payout. Effects that happen inside a song (no mines, song
-- rate, Hidden + Sudden, a chart one level up or down) are only described
-- here, by SongMods(); the engine layer applies them.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Powerups = {}

-- short: the 3-letter tag shown on the map's top bar and shop cards
-- arm:   armed before a song from the map: "toggle", or "dial" (up or down)
-- once:  used up when it fires
Powerups.List = {
	{ id = "ExtraLife",      name = "Extra Life",      short = "EXL", rarity = "common",   type = "Survival",  text = "+2 max hearts and heal 2." },
	{ id = "FullComboHeal",  name = "Full Combo Heal", short = "FCH", rarity = "common",   type = "Survival",  text = "Heal 2 hearts on a full combo." },
	{ id = "Vampire",        name = "Vampire",         short = "VMP", rarity = "uncommon", type = "Survival",  text = "After the song, heal 2 hearts per 100 max combo, up to 4." },
	{ id = "Phoenix",        name = "Phoenix",         short = "PHX", rarity = "rare",     type = "Survival",  text = "Once: a run-ending fail replays the song at 4 hearts.", once = true },
	{ id = "MineSweeper",    name = "Mine Sweeper",    short = "MIN", rarity = "common",   type = "Chart",     text = "Removes all mines from the next song.", arm = "toggle" },
	{ id = "DifficultyDial", name = "Difficulty Dial", short = "DIA", rarity = "uncommon", type = "Chart",     text = "Next song one chart lower for less pay, or higher for +50% pay.", arm = "dial" },
	{ id = "Interest",       name = "Interest",        short = "INT", rarity = "common",   type = "Scoring",   text = "+1 coin per 10 saved after each song, up to 5." },
	{ id = "ClutchBonus",    name = "Clutch Bonus",    short = "CLT", rarity = "uncommon", type = "Scoring",   text = "Clearing a song at 2 hearts or fewer pays x2." },
	{ id = "GradeInsurance", name = "Grade Insurance", short = "GRD", rarity = "uncommon", type = "Scoring",   text = "Once: score payout can't fall below the 95% tier.", once = true },
	{ id = "StreakFever",    name = "Streak Fever",    short = "FEV", rarity = "uncommon", type = "Scoring",   text = "Ending a song at 300+ combo pays x1.5." },
	{ id = "PlateUpgrade",   name = "Plate Upgrade",   short = "PLT", rarity = "rare",     type = "Scoring",   text = "Plate counts one tier higher, up to Full Excellent Combo." },
	{ id = "Reroll",         name = "Reroll",          short = "RR",  rarity = "common",   type = "Selection", text = "Once: swap the next song for another at the same meter.", once = true },
	{ id = "Scout",          name = "Scout",           short = "SCT", rarity = "uncommon", type = "Selection", text = "See song details 2 more columns ahead, including elite modifiers." },
	{ id = "GlassCannon",    name = "Glass Cannon",    short = "GLS", rarity = "rare",     type = "Risky",     text = "Max hearts halved; all payouts x1.5." },
	{ id = "SpeedDemon",     name = "Speed Demon",     short = "SPD", rarity = "uncommon", type = "Risky",     text = "Song rate 1.2x; payouts x1.75." },
	{ id = "Blindfold",      name = "Blindfold",       short = "BLD", rarity = "uncommon", type = "Risky",     text = "Hidden + Sudden for one song; a clear grants a rare power-up.", arm = "toggle" },
}

-- The 8 power-ups in the first playable.
Powerups.FirstPlayable = {
	"ExtraLife", "FullComboHeal", "Vampire", "MineSweeper",
	"Interest", "ClutchBonus", "GlassCannon", "Reroll",
}

Powerups.Rarities = { "common", "uncommon", "rare" }

Powerups.ById = {}
for _, p in ipairs(Powerups.List) do Powerups.ById[p.id] = p end

local floor, ceil, min = math.floor, math.ceil, math.min

Powerups.Get = function(id)
	local p = Powerups.ById[id]
	assert(p, "Powerups: unknown power-up '" .. tostring(id) .. "'")
	return p
end

-- -----------------------------------------------------------------------
-- Gaining and losing. Use these instead of RunState.AddPowerup and
-- SellPowerup directly, so effects that change the run state happen.

-- Returns true, or false and "held" or "full".
Powerups.Gain = function(player, id, paid)
	local RunState = Roguelike.RunState
	Powerups.Get(id)
	local ok, reason = RunState.AddPowerup(player, id, paid)
	if not ok then return false, reason end

	if id == "ExtraLife" then
		-- shares the level-up cap; the heal happens either way
		RunState.GrowMaxLife(player, RunState.HeartAmounts.extraLife)
		RunState.Heal(player, RunState.HeartAmounts.extraLife)
	elseif id == "GlassCannon" then
		-- halve max life, rounded up to a whole heart
		local per = RunState.Lifebars[player.lifebar].perHeart
		local new_max = ceil(player.maxLife / per / 2) * per
		player.glassCannonUnits = player.maxLife - new_max
		player.maxLife = new_max
		player.life = min(player.life, new_max)
	end
	return true
end

local undo = function(player, id)
	if id == "GlassCannon" then
		-- the lost max life comes back, empty
		local cap = Roguelike.RunState.Lifebars[player.lifebar].cap
		player.maxLife = min(cap, player.maxLife + player.glassCannonUnits)
		player.glassCannonUnits = 0
	end
	player.armed[id] = nil
end

-- Sells a power-up for half the price paid, rounded up. Returns the refund,
-- or nil if not held.
Powerups.Sell = function(player, id)
	if not Roguelike.RunState.HasPowerup(player, id) then return nil end
	undo(player, id)
	return Roguelike.RunState.SellPowerup(player, id)
end

-- Removes a power-up with no refund (a "once" power-up that fired).
Powerups.UseUp = function(player, id)
	undo(player, id)
	return Roguelike.RunState.RemovePowerup(player, id)
end

-- -----------------------------------------------------------------------
-- Arming, before a song. Armed choices last one song.
--   toggle power-ups: Arm(player, id, true or false)
--   Difficulty Dial:  Arm(player, "DifficultyDial", "up" or "down" or false)
--
-- Each can be used once per stretch: after a song it was armed for, it's
-- spent until the player beats the next boss (Run.SongFinished handles
-- both). Using it on the boss song itself means it's ready again straight
-- after.

-- Can this power-up be armed now? Returns true, or false and "spent".
Powerups.CanArm = function(player, id)
	local p = Powerups.Get(id)
	assert(p.arm, "Powerups: " .. id .. " isn't armed before a song")
	assert(Roguelike.RunState.HasPowerup(player, id), "Powerups: " .. id .. " isn't held")
	if player.spent[id] then return false, "spent" end
	return true
end

-- Arm (or disarm, with false) for the next song. Returns true, or false and
-- "spent".
Powerups.Arm = function(player, id, choice)
	local p = Powerups.Get(id)
	if p.arm == "dial" then
		assert(choice == "up" or choice == "down" or choice == false or choice == nil,
			"Powerups.Arm: Difficulty Dial takes \"up\", \"down\" or false")
	end
	if choice then
		local ok, reason = Powerups.CanArm(player, id)
		if not ok then return false, reason end
	end
	player.armed[id] = choice or nil
	return true
end

-- What the engine has to change for the next song.
--   noMines, hidden, sudden: booleans
--   rate:        song rate (1 normally)
--   chartOffset: -1, 0 or +1 charts from the node's chart
Powerups.SongMods = function(player)
	local has = function(id) return Roguelike.RunState.HasPowerup(player, id) end
	local dial = player.armed.DifficultyDial
	return {
		noMines = player.armed.MineSweeper == true,
		hidden = player.armed.Blindfold == true,
		sudden = player.armed.Blindfold == true,
		rate = has("SpeedDemon") and 1.2 or 1,
		chartOffset = (dial == "up" and 1) or (dial == "down" and -1) or 0,
	}
end

-- -----------------------------------------------------------------------
-- Payout effects, worked out from a finished song.
--
--   song.score     0 to 1
--   song.plate     the plate actually earned (see Payout.PlateFromCounts)
--   song.endCombo  combo when the song ended
--   song.cleared   true if the song was passed
--
-- Returns { plate, multipliers, minBase, fired, usedUp }:
--   plate        plate after Plate Upgrade
--   multipliers  list for Payout.Calculate
--   minBase      Grade Insurance's floor, or nil
--   fired        list of { id, text } for the results screen
--   multiplied   ids of the power-ups behind multipliers, in order
--   usedUp       "once" power-ups that fired; Run removes them

Powerups.ForPayout = function(player, song)
	local RunState, Payout = Roguelike.RunState, Roguelike.Payout
	local has = function(id) return RunState.HasPowerup(player, id) end
	local out = { plate = song.plate, multipliers = {}, multiplied = {}, fired = {}, usedUp = {} }
	local fire = function(id, text, m)
		out.fired[#out.fired + 1] = { id = id, text = text or Powerups.Get(id).name }
		if m then
			out.multipliers[#out.multipliers + 1] = m
			out.multiplied[#out.multiplied + 1] = id
		end
	end

	if has("PlateUpgrade") then
		local up = Payout.UpgradePlate(song.plate)
		if up ~= song.plate then
			out.plate = up
			fire("PlateUpgrade")
		end
	end
	if has("GradeInsurance") and Payout.BaseFromScore(song.score) < 24 then
		out.minBase = 24
		fire("GradeInsurance")
		out.usedUp[#out.usedUp + 1] = "GradeInsurance"
	end
	if has("ClutchBonus") and song.cleared and player.life > 0
	and player.life <= RunState.HeartAmounts.clutch * RunState.Lifebars[player.lifebar].perHeart then
		fire("ClutchBonus", nil, 2)
	end
	if has("StreakFever") and (song.endCombo or 0) >= 300 then
		fire("StreakFever", nil, 1.5)
	end
	if player.armed.DifficultyDial == "up" then
		fire("DifficultyDial", "Difficulty Dial: one chart up", 1.5)
	end
	if has("GlassCannon") then fire("GlassCannon", nil, 1.5) end
	if has("SpeedDemon") then fire("SpeedDemon", nil, 1.75) end

	return out
end

-- -----------------------------------------------------------------------
-- Heals after a cleared song.
--   song.plate     the plate actually earned (before Plate Upgrade)
--   song.maxCombo  the song's max combo
-- Returns hearts to heal and a list of { id, text }.

Powerups.HealsAfterSong = function(player, song)
	local has = function(id) return Roguelike.RunState.HasPowerup(player, id) end
	local amounts = Roguelike.RunState.HeartAmounts
	local hearts, fired = 0, {}

	if has("FullComboHeal") and (song.plate == "quad" or song.plate == "fec" or song.plate == "fc") then
		hearts = hearts + amounts.fullComboHeal
		fired[#fired + 1] = { id = "FullComboHeal", text = "Full Combo Heal: +" .. amounts.fullComboHeal .. " hearts" }
	end
	if has("Vampire") then
		local n = min(amounts.vampireMax, floor((song.maxCombo or 0) / 100) * amounts.vampirePer100)
		if n > 0 then
			hearts = hearts + n
			fired[#fired + 1] = { id = "Vampire", text = "Vampire: +" .. n .. (n == 1 and " heart" or " hearts") }
		end
	end
	return hearts, fired
end

Roguelike.Powerups = Powerups
return Powerups
