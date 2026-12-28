-- -----------------------------------------------------------------------
-- Roguelike: song payouts
--
-- Coins for a song are worked out in this order, and the results screen
-- shows each step:
--   1. base from the score
--   2. x plate
--   3. x percentage bonuses added together (the song's difficulty label:
--      Easy +0%, Normal +15%, Hard +30%; +10% on Battery; plus any others)
--   4. x power-up multipliers multiplied together, capped at x2 combined
--   5. capped at 4x base
--   6. rounded down
-- Interest is paid separately, after the song.
--
-- All the math is done in whole numbers (multipliers in hundredths), so a
-- payout that should be exactly 30 never comes out as 29.999 and rounds
-- down to 29.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Payout = {}

-- Minimum score in hundredths of a percent (9900 = 99.00%), and its base.
-- About half what they first were: coins came too easily, with a good
-- player buying two or three things every shop.
Payout.ScoreTiers = {
	{ min = 9900, base = 22 },
	{ min = 9800, base = 20 },
	{ min = 9600, base = 18 },
	{ min = 9400, base = 15 },
	{ min = 9100, base = 13 },
	{ min = 8800, base = 10 },
	{ min = 0,    base = 6 },
}

-- Plates from best to worst, with multipliers in hundredths.
Payout.Plates = { "quad", "fec", "fc", "fewbreaks", "clear" }
Payout.PlateMultipliers = {
	quad      = 200,  -- Full Fantastic Combo
	fec       = 150,  -- Full Excellent Combo
	fc        = 125,  -- Full Combo
	fewbreaks = 110,  -- 1-2 combo breaks
	clear     = 100,
}

-- Bonus for a song's difficulty label on the map (see Map.lua). Elites pay
-- Hard's bonus plus their reward; bosses pay as Hard, mini bosses as Normal.
-- The tier a song pays as when the Difficulty Dial takes it one chart
-- down: 15% less, never below Easy.
Payout.TierDown = { elite = "normal", hard = "normal", normal = "easy", easy = "easy" }

Payout.TierBonusPercent = {
	easy = 0, normal = 15, hard = 30, elite = 30, miniboss = 15, boss = 30,
}
Payout.BatteryBonusPercent = 10
Payout.PowerupMultiplierCap = 200  -- x2, in hundredths
Payout.BaseCap = 4                 -- a song pays at most 4x its base

Payout.InterestPer = 5    -- +1 coin per 5 saved...
Payout.InterestMax = 10   -- ...up to 10
Payout.SkipReward = 10    -- passing on a reward choice

local floor, max = math.floor, math.max

-- A multiplier such as 1.5 to hundredths (150).
local hundredths = function(m)
	return floor(m * 100 + 0.5)
end

-- -----------------------------------------------------------------------
-- Score as the engine reports it (0 to 1, e.g. 0.9753) to hundredths of a
-- percent, cut off the way Simply Love displays it, so the tier always
-- matches the score the player sees. The small nudge stops 0.99 from
-- becoming 9899.9999 and dropping a tier.

Payout.ScoreToHundredths = function(score)
	return floor(score * 10000 + 1e-6)
end

Payout.BaseFromScore = function(score)
	local h = Payout.ScoreToHundredths(score)
	for _, tier in ipairs(Payout.ScoreTiers) do
		if h >= tier.min then return tier.base end
	end
end

-- -----------------------------------------------------------------------
-- Plate from judgment counts, using the engine's names:
--   { W1=, W2=, W3=, W4=, W5=, Miss=, HitMine= }  (missing counts are 0)
-- Plates follow ITG's combo rules: a combo break is a Miss, a Decent or a
-- hit mine. Way Offs (W5) are off in a run, so any that show up count as
-- misses. Dropped holds and rolls don't affect the plate (on Battery they
-- still cost a heart, but that's the lifebar's business, not the plate's).

Payout.PlateFromCounts = function(counts)
	local c = function(k) return counts[k] or 0 end
	local breaks = c("W4") + c("W5") + c("Miss") + c("HitMine")
	if breaks == 0 then
		if c("W3") == 0 and c("W2") == 0 then return "quad" end
		if c("W3") == 0 then return "fec" end
		return "fc"
	end
	if breaks <= 2 then return "fewbreaks" end
	return "clear"
end

-- Plate Upgrade: one tier higher, up to Full Excellent Combo.
Payout.UpgradePlate = function(plate)
	if plate == "quad" or plate == "fec" then return plate end
	for i, p in ipairs(Payout.Plates) do
		if p == plate then return Payout.Plates[i - 1] end
	end
	error("Payout.UpgradePlate: unknown plate '" .. tostring(plate) .. "'")
end

-- -----------------------------------------------------------------------
-- Work out a song's payout.
--
--   input.score         0 to 1, as the engine reports it
--   input.plate         one of Payout.Plates
--   input.tier          the song's label: a key of Payout.TierBonusPercent
--   input.lifebar       "battery" or "gauge"
--   input.minBase       optional: lowest base allowed (Grade Insurance)
--   input.bonusPercent  optional: other percentage bonuses, added in
--   input.multipliers   optional: list of power-up multipliers, e.g. { 1.5 }
--
-- Returns a table with every step, for the results screen:
--   base, afterPlate, afterBonuses, plateMultiplier, bonusPercent, powerupMultiplier,
--   powerupCapped, uncapped (before the 4x cap, not rounded), cap,
--   capped, coins

Payout.Calculate = function(input)
	local plate_m = Payout.PlateMultipliers[input.plate]
	assert(plate_m, "Payout.Calculate: unknown plate '" .. tostring(input.plate) .. "'")
	assert(type(input.score) == "number", "Payout.Calculate: score must be a number")
	local tier_bonus = Payout.TierBonusPercent[input.tier]
	assert(tier_bonus, "Payout.Calculate: unknown tier '" .. tostring(input.tier) .. "'")

	-- 1. base
	local base = Payout.BaseFromScore(input.score)
	if input.minBase then base = max(base, input.minBase) end

	-- 3. percentage bonuses, added together
	local bonus = tier_bonus
	if input.lifebar == "battery" then bonus = bonus + Payout.BatteryBonusPercent end
	bonus = bonus + (input.bonusPercent or 0)

	-- 4. power-up multipliers, multiplied together as an exact fraction
	--    pm_num / pm_den, then capped
	local pm_num, pm_den = 1, 1
	for _, m in ipairs(input.multipliers or {}) do
		pm_num = pm_num * hundredths(m)
		pm_den = pm_den * 100
	end
	local pm_capped = pm_num * 100 > Payout.PowerupMultiplierCap * pm_den
	if pm_capped then
		pm_num, pm_den = Payout.PowerupMultiplierCap, 100
	end

	-- 2-4 together: base x plate x (100 + bonus)% x power-ups
	local num = base * plate_m * (100 + bonus) * pm_num
	local den = 100 * 100 * pm_den

	-- 5. cap at 4x base, then 6. round down
	local cap = base * Payout.BaseCap
	local capped = num > cap * den
	local coins = capped and cap or floor(num / den)

	return {
		base = base,
		-- running totals after steps 2 and 3, rounded down, for display
		afterPlate = floor(base * plate_m / 100),
		afterBonuses = floor(base * plate_m * (100 + bonus) / 10000),
		plateMultiplier = plate_m / 100,
		bonusPercent = bonus,
		powerupMultiplier = pm_num / pm_den,
		powerupCapped = pm_capped,
		uncapped = num / den,
		cap = cap,
		capped = capped,
		coins = coins,
	}
end

-- Interest, paid after the song: +1 per 10 coins saved, up to 5.
-- most: the cap, default InterestMax (Interest+ raises it)
Payout.Interest = function(coins, most)
	return math.min(most or Payout.InterestMax, floor(coins / Payout.InterestPer))
end

Roguelike.Payout = Payout
return Payout
