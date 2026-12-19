local T, sandbox = ...
local Payout = sandbox().Payout
local test, eq = T.test, T.eq

local pay = function(input)
	input.tier = input.tier or "easy"
	input.lifebar = input.lifebar or "gauge"
	input.plate = input.plate or "clear"
	return Payout.Calculate(input)
end

-- -----------------------------------------------------------------------
-- base

test("base tiers, right at each boundary", function()
	local cases = {
		{ 1.00, 36 }, { 0.99, 36 }, { 0.9899, 32 }, { 0.98, 32 },
		{ 0.9799, 28 }, { 0.96, 28 }, { 0.9599, 24 }, { 0.94, 24 },
		{ 0.9399, 20 }, { 0.91, 20 }, { 0.9099, 15 }, { 0.88, 15 },
		{ 0.8799, 10 }, { 0.50, 10 }, { 0, 10 },
	}
	for _, c in ipairs(cases) do
		eq(Payout.BaseFromScore(c[1]), c[2], "score " .. c[1])
	end
end)

test("scores are cut off at two decimals, as Simply Love shows them", function()
	eq(Payout.BaseFromScore(0.989999), 32, "98.99% on screen")
	eq(Payout.ScoreToHundredths(0.97535), 9753)
end)

-- -----------------------------------------------------------------------
-- plates

test("plate from judgment counts", function()
	eq(Payout.PlateFromCounts({ W1 = 500 }), "quad")
	eq(Payout.PlateFromCounts({ W1 = 490, W2 = 10 }), "fec")
	eq(Payout.PlateFromCounts({ W1 = 480, W2 = 10, W3 = 10 }), "fc")
	eq(Payout.PlateFromCounts({ W1 = 498, Miss = 2 }), "fewbreaks")
	eq(Payout.PlateFromCounts({ W1 = 497, Miss = 3 }), "clear")
end)

test("decents, Way Offs and mines break the combo", function()
	eq(Payout.PlateFromCounts({ W1 = 499, W4 = 1 }), "fewbreaks")
	eq(Payout.PlateFromCounts({ W1 = 499, W5 = 1 }), "fewbreaks")
	eq(Payout.PlateFromCounts({ W1 = 500, HitMine = 1 }), "fewbreaks")
	eq(Payout.PlateFromCounts({ W1 = 497, W4 = 1, Miss = 1, HitMine = 1 }), "clear")
end)

test("Plate Upgrade goes one tier up, no higher than FEC", function()
	eq(Payout.UpgradePlate("clear"), "fewbreaks")
	eq(Payout.UpgradePlate("fewbreaks"), "fc")
	eq(Payout.UpgradePlate("fc"), "fec")
	eq(Payout.UpgradePlate("fec"), "fec")
	eq(Payout.UpgradePlate("quad"), "quad")
	T.raises(function() Payout.UpgradePlate("gold") end)
end)

-- -----------------------------------------------------------------------
-- the whole calculation

test("the design doc's example: 97% FEC on an Easy song on Battery pays 46", function()
	local r = pay({ score = 0.97, plate = "fec", lifebar = "battery" })
	eq(r.base, 28)
	eq(r.plateMultiplier, 1.5)
	eq(r.bonusPercent, 10)
	T.near(r.uncapped, 46.2, 1e-9)
	eq(r.coins, 46)
end)

test("each plate's multiplier", function()
	eq(pay({ score = 0.97, plate = "quad" }).coins, 56)
	eq(pay({ score = 0.97, plate = "fec" }).coins, 42)
	eq(pay({ score = 0.97, plate = "fc" }).coins, 35)
	eq(pay({ score = 0.97, plate = "fewbreaks" }).coins, 30)  -- 30.8
	eq(pay({ score = 0.97, plate = "clear" }).coins, 28)
end)

test("percentage bonuses add together, not multiply", function()
	-- Normal on Battery: +15% +10% = +25%, not 1.15 x 1.1
	local r = pay({ score = 0.97, tier = "normal", lifebar = "battery" })
	eq(r.bonusPercent, 25)
	eq(r.coins, 35)  -- 28 x 1.25
end)

test("each difficulty label's bonus", function()
	local want = { easy = 0, normal = 15, hard = 30, elite = 30, miniboss = 15, boss = 30 }
	for tier, bonus in pairs(want) do
		eq(pay({ score = 0.97, tier = tier }).bonusPercent, bonus, tier)
	end
end)

test("whole-number math: a payout of exactly 63 isn't rounded down to 62", function()
	-- 36 x 1.25 x 1.4 is 62.999999999999993 in floating point
	eq(pay({ score = 0.99, plate = "fc", tier = "hard", lifebar = "battery" }).coins, 63)
	-- 36 x 1.25 x 1.4 x 2 is 125.99999999999999 in floating point
	eq(pay({ score = 0.99, plate = "fc", tier = "hard", lifebar = "battery", multipliers = { 2 } }).coins, 126)
end)

test("power-up multipliers multiply, capped at x2", function()
	local r = pay({ score = 0.97, multipliers = { 1.5 } })
	eq(r.powerupMultiplier, 1.5)
	eq(r.powerupCapped, false)
	eq(r.coins, 42)

	r = pay({ score = 0.97, multipliers = { 1.5, 1.75 } })  -- 2.625
	eq(r.powerupMultiplier, 2)
	eq(r.powerupCapped, true)
	eq(r.coins, 56)

	eq(pay({ score = 0.97, multipliers = { 2 } }).powerupCapped, false, "exactly x2 isn't over the cap")
end)

test("a song pays at most 4x its base", function()
	-- 36 x 2 x 1.4 x 2 = 201.6, capped at 144
	local r = pay({ score = 0.995, plate = "quad", tier = "hard", lifebar = "battery", multipliers = { 1.5, 1.5 } })
	eq(r.cap, 144)
	eq(r.capped, true)
	eq(r.coins, 144)
	T.near(r.uncapped, 201.6, 1e-9)
end)

test("Grade Insurance raises the base, and the cap with it", function()
	local r = pay({ score = 0.80, minBase = 24 })
	eq(r.base, 24)
	eq(r.cap, 96)
	eq(r.coins, 24)
	eq(pay({ score = 0.99, minBase = 24 }).base, 36, "a higher score keeps its own base")
end)

test("other percentage bonuses join the sum", function()
	eq(pay({ score = 0.97, lifebar = "battery", bonusPercent = 50 }).bonusPercent, 60)
end)

test("bad input is refused", function()
	T.raises(function() pay({ score = 0.97, plate = "gold" }) end)
	T.raises(function() Payout.Calculate({ score = 0.97, plate = "fc" }) end)
	T.raises(function() pay({ score = 0.97, tier = "brutal" }) end)
end)

-- -----------------------------------------------------------------------
-- interest and skipping

test("interest: +1 per 5 saved, up to 10", function()
	eq(Payout.Interest(0), 0)
	eq(Payout.Interest(4), 0)
	eq(Payout.Interest(5), 1)
	eq(Payout.Interest(49), 9)
	eq(Payout.Interest(50), 10)
	eq(Payout.Interest(500), 10)
end)

test("skipping a reward pays 10", function()
	eq(Payout.SkipReward, 10)
end)
