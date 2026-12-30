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

test("there are 26 power-ups: 10 common, 12 uncommon, 4 rare", function()
	eq(#Powerups.List, 26)
	local n = { common = 0, uncommon = 0, rare = 0 }
	for _, p in ipairs(Powerups.List) do n[p.rarity] = n[p.rarity] + 1 end
	eq(n.common, 10)
	eq(n.uncommon, 12)
	eq(n.rare, 4)
end)

test("no power-up trades a weakness for a reward", function()
	for _, id in ipairs({ "GlassCannon", "SpeedDemon", "Blindfold", "ClutchBonus", "Scout" }) do
		T.raises(function() Powerups.Get(id) end, id .. " is gone")
	end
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

test("later power-ups aren't in version 1", function()
	T.raises(function() Powerups.Get("ComboBank") end)
end)

-- -----------------------------------------------------------------------
-- gaining and losing

test("Extra Life: +1 max heart and heal 1", function()
	local p = player_for()
	RunState.Damage(p, 3)
	ok(Powerups.Gain(p, "ExtraLife", 20))
	eq(p.maxLife, 6)
	eq(p.life, 4, "2 + 1 new heart + 1 healed")
end)

test("Extra Life at the cap still heals 1", function()
	local p = player_for()
	for _ = 1, 4 do RunState.GrowMaxLife(p) end
	RunState.Damage(p, 4)
	Powerups.Gain(p, "ExtraLife", 20)
	eq(p.maxLife, 8)
	eq(p.life, 5)
end)

test("Gain refuses a power-up already held, and a sixth", function()
	local p = player_for()
	ok(Powerups.Gain(p, "Bargain", 20))
	local added, reason = Powerups.Gain(p, "Bargain", 20)
	eq(added, false)
	eq(reason, "held")
	for _, id in ipairs({ "Interest", "Vampire", "Reroll", "Phoenix" }) do Powerups.Gain(p, id, 0) end
	added, reason = Powerups.Gain(p, "Grip", 20)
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
	eq(mods.softStep, false)
	eq(mods.shield, false)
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
	Powerups.Gain(p, "Grip", 0)
	Powerups.Gain(p, "Vampire", 52)
	eq(Powerups.Sell(p, "Grip"), 10)
	eq(Powerups.Sell(p, "Vampire"), 26)
end)

test("Soft Step, Grip and Shield are always on while held", function()
	local p = player_for()
	Powerups.Gain(p, "SoftStep", 45)
	Powerups.Gain(p, "Grip", 20)
	Powerups.Gain(p, "Shield", 80)
	local mods = Powerups.SongMods(p)
	eq(mods.softStep, true)
	eq(mods.grip, true)
	eq(mods.shield, true)
end)

-- -----------------------------------------------------------------------
-- payout effects

local song = function(t)
	t.score = t.score or 0.97
	t.plate = t.plate or "fc"
	t.cleared = t.cleared ~= false
	return t
end

test("Streak Fever needs 300 combo at the end of the song", function()
	local p = player_for()
	Powerups.Gain(p, "StreakFever", 45)
	eq(#Powerups.ForPayout(p, song({ endCombo = 299 })).multipliers, 0)
	T.same(Powerups.ForPayout(p, song({ endCombo = 300 })).multipliers, { 1.5 })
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
	eq(low.minBase, 15)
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

test("Mender heals 1 after every cleared song", function()
	local p = player_for()
	Powerups.Gain(p, "Mender", 45)
	local hearts, fired = Powerups.HealsAfterSong(p, { plate = "clear", maxCombo = 10 })
	eq(hearts, 1)
	eq(fired[1].id, "Mender")
end)

test("Vampire heals 1 per 100 max combo, up to 2", function()
	local p = player_for()
	Powerups.Gain(p, "Vampire", 45)
	eq((Powerups.HealsAfterSong(p, { plate = "clear", maxCombo = 99 })), 0)
	eq((Powerups.HealsAfterSong(p, { plate = "clear", maxCombo = 150 })), 1)
	local hearts, fired = Powerups.HealsAfterSong(p, { plate = "clear", maxCombo = 431 })
	eq(hearts, 2)
	eq(fired[1].text, "Vampire: +2 hearts")
end)

test("on Gauge, power-ups say their heart amounts as a share of the gauge", function()
	eq(RunState.HeartText("battery", 1), "1 heart")
	eq(RunState.HeartText("battery", 2), "2 hearts")
	eq(RunState.HeartText("gauge", 1), "5%")
	eq(RunState.HeartText("gauge", 2), "10%")
	eq(Powerups.Text("Mender", "battery"), "Heal 1 heart after every cleared song.")
	eq(Powerups.Text("Mender", "gauge"), "Heal 5% after every cleared song.")
	eq(Powerups.Text("ExtraLife", "gauge"), "+10% max gauge and heal 5%.")
	eq(Powerups.Text("Vampire", "gauge"), "After the song, heal 5% per 100 max combo, up to 10%.")
	eq(Powerups.Text("Phoenix", "gauge"), "Once: a run-ending fail replays the song at 10%.")
	-- power-ups with no hearts in their text say the same on both
	eq(Powerups.Text("Bargain", "gauge"), Powerups.Get("Bargain").text)
	-- no Gauge text mentions hearts
	for _, p in ipairs(Powerups.List) do
		ok(not Powerups.Text(p.id, "gauge"):lower():find("heart"), p.id .. " still says hearts on Gauge")
	end
end)

test("the heals after a song say percentages on Gauge", function()
	local player = player_for("gauge")
	player.powerups = { { id = "Mender", paid = 0 }, { id = "FullComboHeal", paid = 0 } }
	local _, fired = Powerups.HealsAfterSong(player, { plate = "fc", maxCombo = 50 })
	eq(fired[1].text, "Full Combo Heal: +10%")
	eq(fired[2].text, "Mender: +5%")
end)

test("Thrill Seeker: +5% of pay per attack played through, up to +25%", function()
	local player = player_for()
	R.Powerups.Gain(player, "ThrillSeeker", 0)
	local out = Powerups.ForPayout(player, { score = 0.95, plate = "clear", endCombo = 10, cleared = true, attacks = 3 })
	eq(out.bonusPercent, 15)
	eq(out.bonusNames[1], "Thrill Seeker")
	eq(out.fired[#out.fired].text, "Thrill Seeker: 3 attacks, +15%")
	eq(Powerups.ForPayout(player, { score = 0.95, plate = "clear", cleared = true, attacks = 9 }).bonusPercent, 25)
	eq(Powerups.ForPayout(player, { score = 0.95, plate = "clear", cleared = true, attacks = 0 }).bonusPercent, 0)
	-- it adds to the percentage bonuses, so it shows in the payout
	local pay = R.Payout.Calculate({ score = 0.95, plate = "clear", tier = "normal", lifebar = "gauge", bonusPercent = 15 })
	local plain = R.Payout.Calculate({ score = 0.95, plate = "clear", tier = "normal", lifebar = "gauge" })
	ok(pay.coins > plain.coins, "pays more: " .. pay.coins .. " vs " .. plain.coins)
end)

test("on Gauge, Extra Life grows the max 10% and heals 5%; on Battery 1 and 1", function()
	local p = player_for("gauge")
	p.life = 800
	Powerups.Gain(p, "ExtraLife", 0)
	eq(p.maxLife, 1200, "+10% max")
	eq(p.life, 950, "the new 10% arrives full, then heal 5%")
	local b = player_for("battery")
	b.life = 2
	Powerups.Gain(b, "ExtraLife", 0)
	eq(b.maxLife, 6)
	eq(b.life, 4)
end)

-- -----------------------------------------------------------------------
-- upgraded ("+") versions

test("every power-up has a + text, and + shows in its name and tag", function()
	for _, p in ipairs(Powerups.List) do
		ok(type(p.plus) == "string" and p.plus ~= "" and p.plus ~= p.text, p.id .. " has its own + text")
		ok(Powerups.Text(p.id, "gauge", true) ~= "", p.id .. " on Gauge")
	end
	eq(Powerups.Name("Vampire", true), "Vampire+")
	eq(Powerups.Short("Vampire", true), "VMP+")
	eq(Powerups.Name("Vampire"), "Vampire")
	eq(Powerups.Text("Shield", "battery", true), "The first 2 hearts you'd lose in each song are blocked.")
	eq(Powerups.Text("Shield", "gauge", true), "The first 10% you lose in each song comes back after it.")
end)

test("MakePlus upgrades once and adds the cost to what it counts as paid", function()
	local p = player_for()
	eq(select(2, Powerups.MakePlus(p, "Vampire", 55)), "not held")
	Powerups.Gain(p, "Vampire", 35)
	ok(Powerups.MakePlus(p, "Vampire", 55))
	ok(Powerups.IsPlus(p, "Vampire"))
	eq(p.powerups[1].paid, 90)
	eq(Powerups.SellValue(p, "Vampire"), 45)
	eq(select(2, Powerups.MakePlus(p, "Vampire", 55)), "plus")
end)

test("Extra Life+ adds its second max heart and heal when upgraded", function()
	local p = player_for()
	p.life = 2
	Powerups.Gain(p, "ExtraLife", 0)
	eq(p.maxLife, 6)
	eq(p.life, 4)
	Powerups.MakePlus(p, "ExtraLife", 40)
	eq(p.maxLife, 7)
	eq(p.life, 6, "the same again: the new heart filled, and 1 healed")
end)

test("+ heals: Full Combo Heal 3, Vampire per 75 up to 3, Mender 2 with no Misses", function()
	local p = player_for()
	for _, id in ipairs({ "FullComboHeal", "Vampire", "Mender" }) do Powerups.Gain(p, id, 0); Powerups.MakePlus(p, id, 0) end
	local hearts = Powerups.HealsAfterSong(p, { plate = "fc", maxCombo = 150, misses = 0 })
	eq(hearts, 3 + 2 + 2, "FC 3, 150 combo is 2 at 75 each, Mender 1 + 1")
	eq(Powerups.HealsAfterSong(p, { plate = "clear", maxCombo = 400, misses = 3 }), 3 + 1, "Vampire up to 3; a Miss: Mender 1")
end)

test("+ song mods: Shield blocks 2, Grip covers mines, Soft Step plays bosses, Mine Sweeper is always on", function()
	local p = player_for()
	for _, id in ipairs({ "Shield", "Grip", "SoftStep", "MineSweeper" }) do Powerups.Gain(p, id, 0) end
	local mods = Powerups.SongMods(p)
	eq(mods.shieldLives, 1)
	eq(mods.gripMines, false)
	eq(mods.noMines, false)
	for _, id in ipairs({ "Shield", "Grip", "SoftStep", "MineSweeper" }) do Powerups.MakePlus(p, id, 0) end
	mods = Powerups.SongMods(p)
	eq(mods.shieldLives, 2)
	eq(mods.gripMines, true)
	eq(mods.softStepBoss, true)
	eq(mods.noMines, true, "no arming needed")
	local rules = RunState.LifeRules("battery", mods)
	eq(rules.HitMine, 0)
	eq(rules.LetGo, 0)
end)

test("+ payouts: Streak Fever at 200, Dial up x1.75, Clean Sweep 35%, Storm Chaser 35%, Thrill Seeker 8% up to 40%", function()
	local p = player_for()
	local ids = { "StreakFever", "DifficultyDial", "CleanSweep", "StormChaser", "ThrillSeeker" }
	for _, id in ipairs(ids) do Powerups.Gain(p, id, 0) end
	p.armed.DifficultyDial = "up"
	local played = song({ endCombo = 200, misses = 0, tier = "hard", attacks = 3 })
	local plain = Powerups.ForPayout(p, played)
	T.same(plain.multipliers, { 1.5 }, "200 combo isn't enough for plain Streak Fever")
	for _, id in ipairs(ids) do Powerups.MakePlus(p, id, 0) end
	local out = Powerups.ForPayout(p, played)
	T.same(out.multipliers, { 1.5, 1.75 })
	-- Thrill Seeker 15% -> 24%, Clean Sweep and Storm Chaser 20% -> 35%; theme bonuses alike
	eq(out.bonusPercent - plain.bonusPercent, 9 + 15 + 15)
	local long = song({ endCombo = 0, misses = 1, tier = "normal", attacks = 9 })
	local names = {}
	for _, n in ipairs(Powerups.ForPayout(p, long).bonusNames) do names[n] = true end
	ok(names["Thrill Seeker"])
	local said
	for _, f in ipairs(Powerups.ForPayout(p, long).fired) do if f.id == "ThrillSeeker" then said = f.text end end
	eq(said, "Thrill Seeker: 9 attacks, +40%", "up to 40%")
end)

test("+ floors: Grade Insurance at the 98% tier, Plate Upgrade two tiers", function()
	local p = player_for()
	local Payout = R.Payout
	Powerups.Gain(p, "GradeInsurance", 0)
	Powerups.Gain(p, "PlateUpgrade", 0)
	Powerups.MakePlus(p, "GradeInsurance", 0)
	Powerups.MakePlus(p, "PlateUpgrade", 0)
	local out = Powerups.ForPayout(p, song({ score = 0.90, plate = "clear" }))
	eq(out.minBase, Payout.BaseFromScore(0.98))
	eq(out.plate, Payout.UpgradePlate(Payout.UpgradePlate("clear")))
end)

test("Reroll+ has two uses, and Spare Parts brings it back upgraded", function()
	local p = player_for()
	Powerups.Gain(p, "Reroll", 15)
	Powerups.Gain(p, "SpareParts", 35)
	Powerups.MakePlus(p, "Reroll", 40)
	eq(Powerups.UseReroll(p), true, "first use: still held")
	eq(Powerups.UseReroll(p), false, "second use: gone")
	ok(not RunState.HasPowerup(p, "Reroll"))
	eq(#Powerups.Restock(p, true), 0, "plain Spare Parts waits for a boss")
	Powerups.MakePlus(p, "SpareParts", 0)
	T.same(Powerups.Restock(p, true), { "Reroll" }, "Spare Parts+ restocks after an elite")
	ok(Powerups.IsPlus(p, "Reroll"), "back upgraded")
end)

test("Piggy Bank+ saves twice the interest", function()
	local p = player_for()
	Powerups.Gain(p, "PiggyBank", 35)
	Powerups.MakePlus(p, "PiggyBank", 55)
	Powerups.SaveInterest(p, 4)
	eq(p.piggy, 8)
end)

-- -----------------------------------------------------------------------
-- Lifeline

test("Lifeline: what it heals in a song, on each lifebar and upgraded", function()
	local p = player_for("battery")
	eq(Powerups.LifelineFor(p), nil)
	eq(Powerups.SongMods(p).lifeline, nil)
	Powerups.Gain(p, "Lifeline", 0)
	T.same(Powerups.LifelineFor(p), { heal = 2 })
	T.same(Powerups.SongMods(p).lifeline, { heal = 2 })
	ok(Powerups.MakePlus(p, "Lifeline", 55))
	T.same(Powerups.LifelineFor(p), { heal = 3 })
	local g = player_for("gauge")
	Powerups.Gain(g, "Lifeline", 0)
	T.same(Powerups.LifelineFor(g), { heal = 150, below = 300 })
	eq(Powerups.Text("Lifeline", "gauge"), "Once a song: below 30%, heal 15% on the spot.")
	eq(Powerups.Text("Lifeline", "gauge", true), "Once a song: below 30%, heal 25% on the spot.")
	eq(Powerups.Text("Lifeline", "battery"), "Once a song: down to your last heart, heal 2 hearts on the spot.")
	ok(Powerups.MakePlus(g, "Lifeline", 55))
	T.same(Powerups.LifelineFor(g), { heal = 250, below = 300 })
end)
