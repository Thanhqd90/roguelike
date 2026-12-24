-- -----------------------------------------------------------------------
-- Roguelike: power-ups
--
-- The version 1 catalog and what each power-up does to the run state and
-- to a song's payout. Effects that happen inside a song (no mines, what
-- costs a heart, a chart one level up or down) are only described here,
-- by SongMods(); the engine layer applies them.
--
-- Every power-up only helps, but one: Storm Chaser trades 1 more attack
-- on Hard songs and elites for +20% pay, on purpose (docs/concept.md).
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Powerups = {}

-- short: the 3-letter tag shown on the map's top bar and shop cards
-- arm:   armed before a song from the map: "toggle", or "dial" (up or down)
-- once:  used up when it fires
Powerups.List = {
	{ id = "ExtraLife",      name = "Extra Life",      short = "EXL", rarity = "common",   theme = "iron",   text = "+1 max heart and heal 1." },
	{ id = "FullComboHeal",  name = "Full Combo Heal", short = "FCH", rarity = "common",   theme = "flow",   text = "Heal 2 hearts on a full combo." },
	{ id = "Grip",           name = "Grip",            short = "GRP", rarity = "common",   theme = "iron",   text = "Dropped holds and rolls don't cost hearts." },
	{ id = "Vampire",        name = "Vampire",         short = "VMP", rarity = "uncommon", theme = "flow",   text = "After the song, heal 1 heart per 100 max combo, up to 2." },
	{ id = "Mender",         name = "Mender",          short = "MND", rarity = "uncommon", theme = "iron",   text = "Heal 1 heart after every cleared song." },
	{ id = "Shield",         name = "Shield",          short = "SHD", rarity = "rare",     theme = "iron",   text = "The first heart you'd lose in each song is blocked." },
	{ id = "SoftStep",       name = "Soft Step",       short = "SFT", rarity = "uncommon", theme = "iron",   text = "Decents don't cost hearts (not on boss songs)." },
	{ id = "Phoenix",        name = "Phoenix",         short = "PHX", rarity = "rare",     theme = "iron",   text = "Once: a run-ending fail replays the song at 2 hearts.", once = true },
	{ id = "MineSweeper",    name = "Mine Sweeper",    short = "MIN", rarity = "common",   theme = "tinker", text = "Removes all mines from the next song.", arm = "toggle" },
	{ id = "DifficultyDial", name = "Difficulty Dial", short = "DIA", rarity = "uncommon", theme = "tinker", text = "Next song one chart lower for less pay, or higher for +50% pay.", arm = "dial" },
	{ id = "Interest",       name = "Interest",        short = "INT", rarity = "common",   theme = "hoard",  text = "+1 coin per 5 saved after each song, up to 10." },
	{ id = "Bargain",        name = "Bargain",         short = "BRG", rarity = "common",   theme = "hoard",  text = "Shop prices -20%." },
	{ id = "GradeInsurance", name = "Grade Insurance", short = "GRD", rarity = "uncommon", theme = "hoard",  text = "Once: score payout can't fall below the 95% tier.", once = true },
	{ id = "StreakFever",    name = "Streak Fever",    short = "FEV", rarity = "uncommon", theme = "flow",   text = "Ending a song at 300+ combo pays x1.5." },
	{ id = "PlateUpgrade",   name = "Plate Upgrade",   short = "PLT", rarity = "rare",     theme = "flow",   text = "Plate counts one tier higher, up to Full Excellent Combo." },
	{ id = "Reroll",         name = "Reroll",          short = "RR",  rarity = "common",   theme = "tinker", text = "Once: swap the next song for another at the same meter.", once = true },
	-- attacks: see BossFight.Tweaks
	{ id = "SteadyEyes",     name = "Steady Eyes",     short = "EYE", rarity = "common",   theme = "storm",  text = "Attacks in your songs last 25% shorter." },
	{ id = "ChargedUp",      name = "Charged Up",      short = "CHG", rarity = "uncommon", theme = "storm",  text = "The counter meter starts each song half full, and Excellents fill it as much as Fantastics it." },
	{ id = "CalmWaters",     name = "Calm Waters",     short = "CLM", rarity = "rare",     theme = "tinker", text = "Every song throws 1 fewer attack, bosses too." },
	{ id = "ThrillSeeker",   name = "Thrill Seeker",   short = "THR", rarity = "uncommon",theme = "storm",  text = "Each attack you play through adds +5% to the song's pay, up to +25%." },
	-- build themes: see Themes.lua
	{ id = "CleanSweep",     name = "Clean Sweep",     short = "CLN", rarity = "common",   theme = "flow",   text = "A song with no Misses pays +20%." },
	{ id = "LightningRod",   name = "Lightning Rod",   short = "ROD", rarity = "common",   theme = "storm",  text = "+2 coins for each attack that arrives with the counter meter at least half full." },
	{ id = "StormChaser",    name = "Storm Chaser",    short = "CHS", rarity = "uncommon", theme = "storm",  text = "Hard songs and elites throw 1 more attack and pay +20%." },
	{ id = "PiggyBank",      name = "Piggy Bank",      short = "PIG", rarity = "uncommon", theme = "hoard",  text = "Sells for what you paid plus all the interest earned while you held it." },
	{ id = "SpareParts",     name = "Spare Parts",     short = "SPR", rarity = "uncommon", theme = "tinker", text = "Used-up one-time power-ups (Reroll, Phoenix, Grade Insurance) come back after each boss." },
}

Powerups.Rarities = { "common", "uncommon", "rare" }

-- Thrill Seeker: percent of pay per attack played through, up to the max
Powerups.ThrillSeekerPer, Powerups.ThrillSeekerMax = 5, 25
Powerups.CleanSweepPercent = 20     -- a song with no Misses
Powerups.LightningRodCoins = 2      -- per attack met with the meter half full
Powerups.StormChaserPercent = 20    -- Hard songs and elites
-- the one-time power-ups Spare Parts brings back
Powerups.SpareParts = { Reroll = true, Phoenix = true, GradeInsurance = true }

-- Gauge runs show no hearts, so these power-ups say their amounts as a
-- share of the gauge instead: a heart is 5%, but Extra Life's max grows
-- 10% (RunState.GrowScale). Built from HeartAmounts.
local GAUGE_TEXT = {
	ExtraLife = function(a, h) return "+" .. h(a.extraLife * Roguelike.RunState.GrowScale("gauge")) .. " max gauge and heal " .. h(a.extraLife) .. "." end,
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
	Roguelike.Collection.Took(player, id)

	if id == "PiggyBank" then player.piggy = 0 end
	if id == "ExtraLife" then
		-- shares the level-up cap; the heal happens either way
		RunState.GrowMaxLife(player, RunState.HeartAmounts.extraLife * RunState.GrowScale(player.lifebar))
		RunState.Heal(player, RunState.HeartAmounts.extraLife)
	end
	return true
end

local undo = function(player, id)
	player.armed[id] = nil
end

-- What selling a held power-up returns: half the price paid, rounded up;
-- Piggy Bank returns all of it plus the interest saved in it.
Powerups.SellValue = function(player, id)
	local RunState = Roguelike.RunState
	for _, entry in ipairs(player.powerups) do
		if entry.id == id then
			if id == "PiggyBank" then
				local paid = entry.paid > 0 and entry.paid or RunState.FreeSellPrice
				return paid + (player.piggy or 0)
			end
			return RunState.SellPrice(entry.paid)
		end
	end
	return nil
end

-- Sells a power-up. Returns the refund, or nil if not held.
Powerups.Sell = function(player, id)
	local RunState = Roguelike.RunState
	if not RunState.HasPowerup(player, id) then return nil end
	undo(player, id)
	if id == "PiggyBank" then
		local refund = Powerups.SellValue(player, id)
		RunState.RemovePowerup(player, id)
		RunState.AddCoins(player, refund)
		player.piggy = nil
		return refund
	end
	return RunState.SellPowerup(player, id)
end

-- Turns a held power-up into another in the same slot (the shop's
-- Upgrade). paid: what the new one counts as paid for selling. Returns
-- true, or false and "not held" / "held" (the new one is already held).
Powerups.Upgrade = function(player, old_id, new_id, paid)
	local RunState = Roguelike.RunState
	local index
	for i, e in ipairs(player.powerups) do if e.id == old_id then index = i end end
	if not index then return false, "not held" end
	if RunState.HasPowerup(player, new_id) then return false, "held" end
	undo(player, old_id)
	table.remove(player.powerups, index)
	local ok, reason = Powerups.Gain(player, new_id, paid)
	if not ok then return false, reason end
	-- back into the old one's place
	local entry = table.remove(player.powerups)
	table.insert(player.powerups, index, entry)
	return true
end

-- Removes a power-up with no refund (a "once" power-up that fired). Spare
-- Parts' power-ups are kept aside to come back after the next boss.
Powerups.UseUp = function(player, id)
	undo(player, id)
	local entry = Roguelike.RunState.RemovePowerup(player, id)
	if entry and Powerups.SpareParts[id] then
		player.usedUp = player.usedUp or {}
		player.usedUp[#player.usedUp + 1] = { id = id, paid = entry.paid }
	end
	return entry
end

-- After a boss: with Spare Parts, the one-time power-ups used up since come
-- back, as many as there are free slots. Returns their ids. Without Spare
-- Parts the list is just cleared, so buying it later can't bring back
-- older ones.
Powerups.Restock = function(player)
	local RunState = Roguelike.RunState
	local back = {}
	if RunState.HasPowerup(player, "SpareParts") then
		for _, used in ipairs(player.usedUp or {}) do
			if RunState.AddPowerup(player, used.id, used.paid) then back[#back + 1] = used.id end
		end
	end
	player.usedUp = nil
	return back
end

-- Piggy Bank: interest earned goes into the bank too.
Powerups.SaveInterest = function(player, coins)
	if Roguelike.RunState.HasPowerup(player, "PiggyBank") and (coins or 0) > 0 then
		player.piggy = (player.piggy or 0) + coins
	end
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
--   song.misses    Misses in the song (Clean Sweep)
--   song.maxCombo  the song's max combo (Flow 3)
--   song.tier      the tier the song pays as: "easy" ... "elite",
--                  "miniboss", "boss" (Storm Chaser, Storm 3)
--
-- Returns { plate, multipliers, minBase, bonusPercent, fired, usedUp }:
--   plate        plate after Plate Upgrade
--   multipliers  list for Payout.Calculate
--   minBase      Grade Insurance's floor, or nil
--   bonusPercent added to the song's percentage bonuses (Thrill Seeker,
--                Clean Sweep, Storm Chaser, theme bonuses)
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
	local bonus = function(id, pct, text)
		out.bonusPercent = out.bonusPercent + pct
		out.bonusNames[#out.bonusNames + 1] = Powerups.Get(id).name
		fire(id, text)
	end
	if has("ThrillSeeker") and (song.attacks or 0) > 0 then
		local pct = min(Powerups.ThrillSeekerMax, Powerups.ThrillSeekerPer * song.attacks)
		bonus("ThrillSeeker", pct, ("Thrill Seeker: %d attacks, +%d%%"):format(song.attacks, pct))
	end
	if has("CleanSweep") and song.misses == 0 then
		bonus("CleanSweep", Powerups.CleanSweepPercent, ("Clean Sweep: no Misses, +%d%%"):format(Powerups.CleanSweepPercent))
	end
	if has("StormChaser") and (song.tier == "hard" or song.tier == "elite") then
		bonus("StormChaser", Powerups.StormChaserPercent, ("Storm Chaser: %s song, +%d%%"):format(song.tier == "elite" and "elite" or "Hard", Powerups.StormChaserPercent))
	end
	local pct, names, fired = Roguelike.Themes.PayBonus(player, song)
	out.bonusPercent = out.bonusPercent + pct
	for _, n in ipairs(names) do out.bonusNames[#out.bonusNames + 1] = n end
	for _, f in ipairs(fired) do out.fired[#out.fired + 1] = f end

	return out
end

-- -----------------------------------------------------------------------
-- Heals after a cleared song.
--   song.plate     the plate actually earned (before Plate Upgrade)
--   song.maxCombo  the song's max combo
--   song.attacks   attacks in the song (Storm 2)
-- Returns hearts to heal and a list of { id, text }. Iron 2 adds to each
-- heal but Mender's.

Powerups.HealsAfterSong = function(player, song)
	local has = function(id) return Roguelike.RunState.HasPowerup(player, id) end
	local amounts = Roguelike.RunState.HeartAmounts
	local heart_text = function(n) return Roguelike.RunState.HeartText(player.lifebar, n) end
	local hearts, fired = 0, {}
	local iron = function(n) return n + Roguelike.Themes.HealBonus(player, n) end

	if has("FullComboHeal") and (song.plate == "quad" or song.plate == "fec" or song.plate == "fc") then
		local n = iron(amounts.fullComboHeal)
		hearts = hearts + n
		fired[#fired + 1] = { id = "FullComboHeal", text = "Full Combo Heal: +" .. heart_text(n) }
	end
	if has("Vampire") then
		local n = min(amounts.vampireMax, floor((song.maxCombo or 0) / 100) * amounts.vampirePer100)
		if n > 0 then
			n = iron(n)
			hearts = hearts + n
			fired[#fired + 1] = { id = "Vampire", text = "Vampire: +" .. heart_text(n) }
		end
	end
	local storm = Roguelike.Themes.StormHealFor(player, song.attacks)
	if storm > 0 then
		hearts = hearts + storm
		fired[#fired + 1] = { id = "Storm", text = ("STORM 2: %d attacks, +%s"):format(song.attacks, heart_text(storm)) }
	end
	if has("Mender") then
		hearts = hearts + amounts.mender
		fired[#fired + 1] = { id = "Mender", text = "Mender: +" .. heart_text(amounts.mender) }
	end
	return hearts, fired
end

Roguelike.Powerups = Powerups
return Powerups
