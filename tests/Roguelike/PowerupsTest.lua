local T, sandbox = ...
local R = sandbox()
local Powerups, RunState = R.Powerups, R.RunState
local test, eq, ok = T.test, T.eq, T.ok

local player_for = function(lifebar)
	local run = RunState.New({ seed = 1, mode = "standard", lifebar = lifebar or "battery", songListVersion = 1 })
	return RunState.GetPlayer(run, "P1")
end

-- -----------------------------------------------------------------------
-- catalog

test("version 1 has 16 power-ups: 5 common, 8 uncommon, 3 rare", function()
	eq(#Powerups.List, 16)
	local n = { common = 0, uncommon = 0, rare = 0 }
	for _, p in ipairs(Powerups.List) do n[p.rarity] = n[p.rarity] + 1 end
	eq(n.common, 5)
	eq(n.uncommon, 8)
	eq(n.rare, 3)
end)

test("every power-up has a name, a 3-letter-or-shorter tag and text", function()
	local tags = {}
	for _, p in ipairs(Powerups.List) do
		ok(p.name ~= "" and p.text ~= "", p.id)
		ok(#p.short >= 2 and #p.short <= 3, p.id .. " tag")
		ok(not tags[p.short], "two power-ups share the tag " .. p.short)
		tags[p.short] = true
	end
end)

test("the first playable's 8 power-ups are all in the catalog", function()
	eq(#Powerups.FirstPlayable, 8)
	for _, id in ipairs(Powerups.FirstPlayable) do Powerups.Get(id) end
	T.raises(function() Powerups.Get("ComboBank") end, "later power-ups aren't in version 1")
end)

-- -----------------------------------------------------------------------
-- gaining and losing

test("Extra Life: +2 max hearts and heal 2", function()
	local p = player_for()
	RunState.Damage(p, 4)
	ok(Powerups.Gain(p, "ExtraLife", 20))
	eq(p.maxLife, 12)
	eq(p.life, 10, "6 + 2 new hearts + 2 healed")
end)

test("Extra Life at the cap still heals 2", function()
	local p = player_for()
	for _ = 1, 3 do RunState.GrowMaxLife(p) end
	RunState.Damage(p, 4)
	Powerups.Gain(p, "ExtraLife", 20)
	eq(p.maxLife, 15)
	eq(p.life, 13)
end)

test("Glass Cannon halves max life, rounded up to a whole heart", function()
	local p = player_for()
	Powerups.Gain(p, "GlassCannon", 80)
	eq(p.maxLife, 5)
	eq(p.life, 5)

	local q = player_for()
	RunState.GrowMaxLife(q, 1)
	Powerups.Gain(q, "GlassCannon", 80)
	eq(q.maxLife, 6, "11 halved is 5.5, rounded up")

	local g = player_for("gauge")
	Powerups.Gain(g, "GlassCannon", 80)
	eq(g.maxLife, 500)
	eq(g.life, 500)
end)

test("selling Glass Cannon gives the max life back, empty", function()
	local p = player_for()
	Powerups.Gain(p, "GlassCannon", 80)
	eq(Powerups.Sell(p, "GlassCannon"), 40)
	eq(p.maxLife, 10)
	eq(p.life, 5)
	eq(p.glassCannonUnits, 0)
end)

test("Gain refuses a power-up already held, and a sixth", function()
	local p = player_for()
	ok(Powerups.Gain(p, "Scout", 45))
	local added, reason = Powerups.Gain(p, "Scout", 45)
	eq(added, false)
	eq(reason, "held")
	for _, id in ipairs({ "Interest", "Vampire", "Reroll", "Phoenix" }) do Powerups.Gain(p, id, 0) end
	added, reason = Powerups.Gain(p, "SpeedDemon", 45)
	eq(reason, "full")
end)

test("using up a power-up gives no refund", function()
	local p = player_for()
	Powerups.Gain(p, "Phoenix", 80)
	Powerups.UseUp(p, "Phoenix")
	eq(p.coins, 0)
	ok(not RunState.HasPowerup(p, "Phoenix"))
end)

-- -----------------------------------------------------------------------
-- arming

test("arming takes the right choices, only for held power-ups", function()
	local p = player_for()
	T.raises(function() Powerups.Arm(p, "MineSweeper", true) end, "not held")
	Powerups.Gain(p, "MineSweeper", 20)
	Powerups.Gain(p, "DifficultyDial", 45)
	Powerups.Gain(p, "Interest", 20)
	Powerups.Arm(p, "MineSweeper", true)
	Powerups.Arm(p, "DifficultyDial", "down")
	T.raises(function() Powerups.Arm(p, "DifficultyDial", "sideways") end)
	T.raises(function() Powerups.Arm(p, "Interest", true) end, "Interest isn't armed")

	local mods = Powerups.SongMods(p)
	eq(mods.noMines, true)
	eq(mods.chartOffset, -1)
	eq(mods.rate, 1)
	eq(mods.hidden, false)
end)

test("an armed power-up that's spent can't be armed until it recharges", function()
	local p = player_for()
	Powerups.Gain(p, "MineSweeper", 20)
	ok(Powerups.CanArm(p, "MineSweeper"))
	p.spent.MineSweeper = true
	local armed, reason = Powerups.Arm(p, "MineSweeper", true)
	eq(armed, false)
	eq(reason, "spent")
	eq(p.armed.MineSweeper, nil)
	ok(Powerups.Arm(p, "MineSweeper", false), "disarming always works")
end)

test("free power-ups sell for 10, bought ones for half", function()
	local p = player_for()
	Powerups.Gain(p, "Scout", 0)
	Powerups.Gain(p, "Vampire", 52)
	eq(Powerups.Sell(p, "Scout"), 10)
	eq(Powerups.Sell(p, "Vampire"), 26)
end)

test("Speed Demon sets the rate; Blindfold sets Hidden and Sudden", function()
	local p = player_for()
	Powerups.Gain(p, "SpeedDemon", 45)
	Powerups.Gain(p, "Blindfold", 45)
	Powerups.Arm(p, "Blindfold", true)
	local mods = Powerups.SongMods(p)
	eq(mods.rate, 1.2)
	eq(mods.hidden, true)
	eq(mods.sudden, true)
end)

-- -----------------------------------------------------------------------
-- payout effects

local song = function(t)
	t.score = t.score or 0.97
	t.plate = t.plate or "fc"
	t.cleared = t.cleared ~= false
	return t
end

test("Clutch Bonus pays x2 only when clearing at 2 hearts or fewer", function()
	local p = player_for()
	Powerups.Gain(p, "ClutchBonus", 45)
	eq(#Powerups.ForPayout(p, song({})).multipliers, 0)
	RunState.Damage(p, 7)
	eq(#Powerups.ForPayout(p, song({})).multipliers, 0, "3 hearts left")
	RunState.Damage(p, 1)
	T.same(Powerups.ForPayout(p, song({})).multipliers, { 2 })
end)

test("Clutch Bonus on Gauge counts 10% or less as 1 heart", function()
	local p = player_for("gauge")
	Powerups.Gain(p, "ClutchBonus", 45)
	p.life = 101
	eq(#Powerups.ForPayout(p, song({})).multipliers, 0)
	p.life = 100
	eq(#Powerups.ForPayout(p, song({})).multipliers, 1)
end)

test("Streak Fever needs 300 combo at the end of the song", function()
	local p = player_for()
	Powerups.Gain(p, "StreakFever", 45)
	eq(#Powerups.ForPayout(p, song({ endCombo = 299 })).multipliers, 0)
	T.same(Powerups.ForPayout(p, song({ endCombo = 300 })).multipliers, { 1.5 })
end)

test("Glass Cannon and Speed Demon always pay", function()
	local p = player_for()
	Powerups.Gain(p, "GlassCannon", 80)
	Powerups.Gain(p, "SpeedDemon", 45)
	T.same(Powerups.ForPayout(p, song({})).multipliers, { 1.5, 1.75 })
end)

test("Difficulty Dial pays +50% only when dialled up", function()
	local p = player_for()
	Powerups.Gain(p, "DifficultyDial", 45)
	Powerups.Arm(p, "DifficultyDial", "down")
	eq(#Powerups.ForPayout(p, song({})).multipliers, 0)
	Powerups.Arm(p, "DifficultyDial", "up")
	T.same(Powerups.ForPayout(p, song({})).multipliers, { 1.5 })
end)

test("Grade Insurance fires only below the 95% tier, and is used up", function()
	local p = player_for()
	Powerups.Gain(p, "GradeInsurance", 45)
	local high = Powerups.ForPayout(p, song({ score = 0.95 }))
	eq(high.minBase, nil)
	eq(#high.usedUp, 0)
	local low = Powerups.ForPayout(p, song({ score = 0.85 }))
	eq(low.minBase, 24)
	T.same(low.usedUp, { "GradeInsurance" })
end)

test("Plate Upgrade raises the plate one tier", function()
	local p = player_for()
	Powerups.Gain(p, "PlateUpgrade", 80)
	eq(Powerups.ForPayout(p, song({ plate = "fc" })).plate, "fec")
	eq(Powerups.ForPayout(p, song({ plate = "quad" })).plate, "quad")
end)

-- -----------------------------------------------------------------------
-- heals

test("Full Combo Heal heals 2 on a full combo or better", function()
	local p = player_for()
	Powerups.Gain(p, "FullComboHeal", 20)
	eq((Powerups.HealsAfterSong(p, { plate = "fc" })), 2)
	eq((Powerups.HealsAfterSong(p, { plate = "quad" })), 2)
	eq((Powerups.HealsAfterSong(p, { plate = "fewbreaks" })), 0)
end)

test("Vampire heals 2 per 100 max combo, up to 4", function()
	local p = player_for()
	Powerups.Gain(p, "Vampire", 45)
	eq((Powerups.HealsAfterSong(p, { plate = "clear", maxCombo = 99 })), 0)
	eq((Powerups.HealsAfterSong(p, { plate = "clear", maxCombo = 150 })), 2)
	local hearts, fired = Powerups.HealsAfterSong(p, { plate = "clear", maxCombo = 431 })
	eq(hearts, 4)
	eq(fired[1].text, "Vampire: +4 hearts")
end)
