-- -----------------------------------------------------------------------
-- Roguelike: power-ups
--
-- The version 1 catalog and what each power-up does to the run state and
-- to a song's payout. Effects that happen inside a song (no mines, what
-- costs a heart, a chart one level up or down) are only described here,
-- by SongMods(); the engine layer applies them.
--
-- Every power-up only helps: none trades a weakness for a bigger reward.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Powerups = {}

-- short: the 3-letter tag shown on the map's top bar and shop cards
-- arm:   armed before a song from the map: "toggle", or "dial" (up or down)
-- once:  used up when it fires
Powerups.List = {
	{ id = "ExtraLife",      name = "Extra Life",      short = "EXL", rarity = "common",   type = "Survival",  text = "+1 max heart and heal 1." },
	{ id = "FullComboHeal",  name = "Full Combo Heal", short = "FCH", rarity = "common",   type = "Survival",  text = "Heal 2 hearts on a full combo." },
	{ id = "Grip",           name = "Grip",            short = "GRP", rarity = "common",   type = "Survival",  text = "Dropped holds and rolls don't cost hearts." },
	{ id = "Vampire",        name = "Vampire",         short = "VMP", rarity = "uncommon", type = "Survival",  text = "After the song, heal 1 heart per 100 max combo, up to 2." },
	{ id = "Mender",         name = "Mender",          short = "MND", rarity = "uncommon", type = "Survival",  text = "Heal 1 heart after every cleared song." },
	{ id = "Shield",         name = "Shield",          short = "SHD", rarity = "rare"    , type = "Survival",  text = "The first heart you'd lose in each song is blocked." },
	{ id = "SoftStep",       name = "Soft Step",       short = "SFT", rarity = "uncommon", type = "Survival",  text = "Decents don't cost hearts (not on boss songs)." },
	{ id = "Phoenix",        name = "Phoenix",         short = "PHX", rarity = "rare",     type = "Survival",  text = "Once: a run-ending fail replays the song at 2 hearts.", once = true },
	{ id = "MineSweeper",    name = "Mine Sweeper",    short = "MIN", rarity = "common",   type = "Chart",     text = "Removes all mines from the next song.", arm = "toggle" },
	{ id = "DifficultyDial", name = "Difficulty Dial", short = "DIA", rarity = "uncommon", type = "Chart",     text = "Next song one chart lower for less pay, or higher for +50% pay.", arm = "dial" },
	{ id = "Interest",       name = "Interest",        short = "INT", rarity = "common",   type = "Scoring",   text = "+1 coin per 5 saved after each song, up to 10." },
	{ id = "Bargain",        name = "Bargain",         short = "BRG", rarity = "common",   type = "Scoring",   text = "Shop prices -20%." },
	{ id = "GradeInsurance", name = "Grade Insurance", short = "GRD", rarity = "uncommon", type = "Scoring",   text = "Once: score payout can't fall below the 95% tier.", once = true },
	{ id = "StreakFever",    name = "Streak Fever",    short = "FEV", rarity = "uncommon", type = "Scoring",   text = "Ending a song at 300+ combo pays x1.5." },
	{ id = "PlateUpgrade",   name = "Plate Upgrade",   short = "PLT", rarity = "rare",     type = "Scoring",   text = "Plate counts one tier higher, up to Full Excellent Combo." },
	{ id = "Reroll",         name = "Reroll",          short = "RR",  rarity = "common",   type = "Selection", text = "Once: swap the next song for another at the same meter.", once = true },
	-- attacks: see BossFight.Tweaks
	{ id = "SteadyEyes",     name = "Steady Eyes",     short = "EYE", rarity = "common",   type = "Attacks",   text = "Attacks in your songs last 25% shorter." },
	{ id = "ChargedUp",      name = "Charged Up",      short = "CHG", rarity = "uncommon", type = "Attacks",   text = "The counter meter starts each song half full, and Excellents don't drain it." },
	{ id = "CalmWaters",     name = "Calm Waters",     short = "CLM", rarity = "rare",     type = "Attacks",   text = "Every song throws 1 fewer attack, bosses too." },
	{ id = "ThrillSeeker",   name = "Thrill Seeker",   short = "THR", rarity = "uncommon", type = "Scoring",   text = "Each attack you play through adds +5% to the song's pay, up to +25%." },
}

Powerups.Rarities = { "common", "uncommon", "rare" }

-- Thrill Seeker: percent of pay per attack played through, up to the max
Powerups.ThrillSeekerPer, Powerups.ThrillSeekerMax = 5, 25

-- Gauge runs show no hearts, so these power-ups say their amounts as a
-- share of the gauge instead (a heart is 5%). Built from HeartAmounts.
local GAUGE_TEXT = {
	ExtraLife = function(a, h) return "+" .. h(a.extraLife) .. " max gauge and heal " .. h(a.extraLife) .. "." end,
	FullComboHeal = function(a, h) return "Heal " .. h(a.fullComboHeal) .. " on a full combo." end,
	Grip = function() return "Dropped holds and rolls don't drain the gauge." end,
	Vampire = function(a, h) return "After the song, heal " .. h(a.vampirePer100) .. " per 100 max combo, up to " .. h(a.vampireMax) .. "." end,
	Mender = function(a, h) return "Heal " .. h(a.mender) .. " after every cleared song." end,
	Shield = function(a, h) return "The first " .. h(a.shield) .. " you lose in each song comes back after it." end,
	SoftStep = function() return "Decents don't drain the gauge (not on boss songs)." end,
	Phoenix = function(a, h) return "Once: a run-ending fail replays the song at " .. h(a.phoenix) .. "." end,
}

-- What a power-up's card says on this lifebar ("battery" or "gauge").
Powerups.Text = function(id, lifebar)
	local p = Powerups.Get(id)
	local gauge_text = lifebar == "gauge" and GAUGE_TEXT[id]
	if not gauge_text then return p.text end
	local RunState = Roguelike.RunState
	return gauge_text(RunState.HeartAmounts, function(n) return RunState.HeartText("gauge", n) end)
end

Powerups.ById = {}
for _, p in ipairs(Powerups.List) do Powerups.ById[p.id] = p end

local floor, min = math.floor, math.min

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
	end
	return true
end

local undo = function(player, id)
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
--   noMines:     Mine Sweeper armed
--   softStep:    Decents don't cost a life (Soft Step)
--   grip:        dropped holds and rolls don't cost a life (Grip)
--   shield:      the first life lost in the song is blocked (Shield)
--   rate:        song rate (1 normally)
--   chartOffset: -1, 0 or +1 charts from the node's chart
Powerups.SongMods = function(player)
	local has = function(id) return Roguelike.RunState.HasPowerup(player, id) end
	local dial = player.armed.DifficultyDial
	return {
		noMines = player.armed.MineSweeper == true,
		softStep = has("SoftStep"),
		grip = has("Grip"),
		shield = has("Shield"),
		rate = 1,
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
--   song.attacks   attacks that hit the player in the song
--
-- Returns { plate, multipliers, minBase, bonusPercent, fired, usedUp }:
--   plate        plate after Plate Upgrade
--   multipliers  list for Payout.Calculate
--   minBase      Grade Insurance's floor, or nil
--   bonusPercent added to the song's percentage bonuses (Thrill Seeker)
--   bonusNames   names for the results' Bonuses row
--   fired        list of { id, text } for the results screen
--   multiplied   ids of the power-ups behind multipliers, in order
--   usedUp       "once" power-ups that fired; Run removes them

Powerups.ForPayout = function(player, song)
	local RunState, Payout = Roguelike.RunState, Roguelike.Payout
	local has = function(id) return RunState.HasPowerup(player, id) end
	local out = { plate = song.plate, multipliers = {}, multiplied = {}, fired = {}, usedUp = {}, bonusPercent = 0, bonusNames = {} }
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
	local insured = Payout.BaseFromScore(0.94)  -- the 94-95.99% tier
	if has("GradeInsurance") and Payout.BaseFromScore(song.score) < insured then
		out.minBase = insured
		fire("GradeInsurance")
		out.usedUp[#out.usedUp + 1] = "GradeInsurance"
	end
	if has("StreakFever") and (song.endCombo or 0) >= 300 then
		fire("StreakFever", nil, 1.5)
	end
	if player.armed.DifficultyDial == "up" then
		fire("DifficultyDial", "Difficulty Dial: one chart up", 1.5)
	end
	if has("ThrillSeeker") and (song.attacks or 0) > 0 then
		local pct = min(Powerups.ThrillSeekerMax, Powerups.ThrillSeekerPer * song.attacks)
		out.bonusPercent = pct
		out.bonusNames = { "Thrill Seeker" }
		fire("ThrillSeeker", ("Thrill Seeker: %d attacks, +%d%%"):format(song.attacks, pct))
	end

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
	local heart_text = function(n) return Roguelike.RunState.HeartText(player.lifebar, n) end
	local hearts, fired = 0, {}

	if has("FullComboHeal") and (song.plate == "quad" or song.plate == "fec" or song.plate == "fc") then
		hearts = hearts + amounts.fullComboHeal
		fired[#fired + 1] = { id = "FullComboHeal", text = "Full Combo Heal: +" .. heart_text(amounts.fullComboHeal) }
	end
	if has("Vampire") then
		local n = min(amounts.vampireMax, floor((song.maxCombo or 0) / 100) * amounts.vampirePer100)
		if n > 0 then
			hearts = hearts + n
			fired[#fired + 1] = { id = "Vampire", text = "Vampire: +" .. heart_text(n) }
		end
	end
	if has("Mender") then
		hearts = hearts + amounts.mender
		fired[#fired + 1] = { id = "Mender", text = "Mender: +" .. heart_text(amounts.mender) }
	end
	return hearts, fired
end

Roguelike.Powerups = Powerups
return Powerups
