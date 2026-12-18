local T, sandbox = ...
local Payout = sandbox().Payout
local test, eq = T.test, T.eq

local pay = function(input)
	input.meter = input.meter or 10
	input.bandFloor = input.bandFloor or 10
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
	eq(Payout.PlateFromCounts({ W1 = 498, Miss = 2 }), "fewmisses")
	eq(Payout.PlateFromCounts({ W1 = 497, Miss = 3 }), "clear")
end)

test("decents, Way Offs and mines break the combo", function()
	eq(Payout.PlateFromCounts({ W1 = 499, W4 = 1 }), "fewmisses")
	eq(Payout.PlateFromCounts({ W1 = 499, W5 = 1 }), "fewmisses")
	eq(Payout.PlateFromCounts({ W1 = 500, HitMine = 1 }), "fewmisses")
	eq(Payout.PlateFromCounts({ W1 = 497, W4 = 1, Miss = 1, HitMine = 1 }), "clear")
end)

test("Plate Upgrade goes one tier up, no higher than FEC", function()
	eq(Payout.UpgradePlate("clear"), "fewmisses")
	eq(Payout.UpgradePlate("fewmisses"), "fc")
	eq(Payout.UpgradePlate("fc"), "fec")
	eq(Payout.UpgradePlate("fec"), "fec")
	eq(Payout.UpgradePlate("quad"), "quad")
	T.raises(function() Payout.UpgradePlate("gold") end)
end)

-- -----------------------------------------------------------------------
-- the whole calculation

test("the design doc's example: 97% FEC at the floor on Battery pays 46", function()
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
	eq(pay({ score = 0.97, plate = "fewmisses" }).coins, 30)  -- 30.8
	eq(pay({ score = 0.97, plate = "clear" }).coins, 28)
end)

test("percentage bonuses add together, not multiply", function()
	-- 2 meters above the floor on Battery: +20% +10% = +30%, not 1.2 x 1.1
	local r = pay({ score = 0.97, meter = 12, lifebar = "battery" })
	eq(r.bonusPercent, 30)
	eq(r.coins, 36)  -- 28 x 1.3 = 36.4
end)

test("a chart below the band floor gets no bonus, not a penalty", function()
	eq(pay({ score = 0.97, meter = 9 }).bonusPercent, 0)
end)

test("whole-number math: a payout of exactly 63 isn't rounded down to 62", function()
	-- 36 x 1.25 x 1.4 is 62.999999999999993 in floating point
	eq(pay({ score = 0.99, plate = "fc", meter = 14 }).coins, 63)
	-- 36 x 1.25 x 1.4 x 2 is 125.99999999999999 in floating point
	eq(pay({ score = 0.99, plate = "fc", meter = 14, multipliers = { 2 } }).coins, 126)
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
	local r = pay({ score = 0.995, plate = "quad", meter = 13, lifebar = "battery", multipliers = { 1.5, 1.5 } })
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
end)

-- -----------------------------------------------------------------------
-- interest and skipping

test("interest: +1 per 10 saved, up to 5", function()
	eq(Payout.Interest(0), 0)
	eq(Payout.Interest(9), 0)
	eq(Payout.Interest(10), 1)
	eq(Payout.Interest(49), 4)
	eq(Payout.Interest(50), 5)
	eq(Payout.Interest(500), 5)
end)

test("skipping a reward pays 10", function()
	eq(Payout.SkipReward, 10)
end)
