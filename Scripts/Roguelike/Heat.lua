-- -----------------------------------------------------------------------
-- Roguelike heat levels: harder tiers, unlocked one at a time by winning,
-- like Ascension in Slay the Spire. Each level adds one rule and keeps
-- the ones below it.
--
--   1  shops cost 15% more
--   2  every song throws 1 more attack
--   3  Hard songs and elites curse twice as often
--   4  start 1 heart lower (Gauge: at 90%)
--   5  bosses' attacks last 25% longer, and rest stops heal 1 heart
--      (Gauge: 5%)
--
-- Quick and Standard each have their own ladder. Song Path has no heat:
-- it has no shops, curses or attacks to make harder.
--
-- The run keeps its heat (run.heat) and so does each player (player.heat),
-- so rules that only see a player can read it; nil means 0, as in runs
-- saved before heat existed.
--
-- Progress: progress.heat = { quick = n, standard = n }, the highest
-- level unlocked in each mode (see Achievements.Record). Winning a normal
-- run at that level unlocks the next; seeded runs and retries don't.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Heat = {}

Heat.Max = 5
Heat.Modes = { "quick", "standard" }

-- what each level adds; gauge is the wording on a Gauge run, if it
-- differs; short is the same in a few words, for lists
Heat.Levels = {
	{ text = "Shops cost 15% more", short = "shops +15%" },
	{ text = "Every song throws 1 more attack", short = "+1 attack a song" },
	{ text = "Hard songs and elites curse twice as often", short = "twice the curses" },
	{ text = "Start 1 heart lower", gauge = "Start at 90%", short = "1 heart lower", gaugeShort = "start at 90%" },
	{ text = "Bosses' attacks last 25% longer; rest stops heal 1 heart",
		gauge = "Bosses' attacks last 25% longer; rest stops heal 5%", short = "longer boss attacks, smaller rests" },
}

Heat.PricePercent = 15                     -- level 1
Heat.ExtraAttacks = 1                      -- level 2
Heat.CurseScale = 2                        -- level 3
Heat.StartUnits = { battery = 1, gauge = 100 }  -- level 4, in life units
Heat.BossLength = 1.25                     -- level 5
Heat.RestHeal = 1                          -- level 5, in hearts

-- A run's or player's heat, 0 if it has none.
Heat.Of = function(x)
	return (x and x.heat) or 0
end

-- True if a run or player is at this level or above.
Heat.Has = function(x, level)
	return Heat.Of(x) >= level
end

-- What a level adds, worded for the lifebar.
Heat.Text = function(level, lifebar)
	local l = Heat.Levels[level]
	if not l then return "" end
	return (lifebar == "gauge" and l.gauge) or l.text
end

-- A level's rule in a few words.
Heat.Short = function(level, lifebar)
	local l = Heat.Levels[level]
	if not l then return "" end
	return (lifebar == "gauge" and l.gaugeShort) or l.short
end

-- Everything a heat does, for the setup screen: its own rule in full,
-- then the ones below it in a few words.
Heat.Describe = function(heat, lifebar)
	if (heat or 0) <= 0 then return "" end
	local text = Heat.Text(heat, lifebar) .. "."
	if heat > 1 then
		local below = {}
		for level = 1, heat - 1 do below[level] = Heat.Short(level, lifebar) end
		text = text .. " Also: " .. table.concat(below, ", ") .. "."
	end
	return text
end

-- "Heat 2", or "" for 0.
Heat.Label = function(heat)
	return (heat or 0) > 0 and ("Heat " .. heat) or ""
end

-- -----------------------------------------------------------------------
-- the rules, where other modules ask

-- percent added to shop prices
Heat.PriceUp = function(player)
	return Heat.Has(player, 1) and Heat.PricePercent or 0
end

-- attacks added to every song
Heat.MoreAttacks = function(player)
	return Heat.Has(player, 2) and Heat.ExtraAttacks or 0
end

-- a curse chance after heat, 0 to 1
Heat.CurseChance = function(chance, heat)
	if (heat or 0) >= 3 then return math.min(1, chance * Heat.CurseScale) end
	return chance
end

-- life units taken off at the start of a run
Heat.StartCut = function(player)
	return Heat.Has(player, 4) and Heat.StartUnits[player.lifebar] or 0
end

-- how much longer a boss's attacks last, as a scale
Heat.BossScale = function(player)
	return Heat.Has(player, 5) and Heat.BossLength or 1
end

-- a rest stop's heal in hearts, with Iron 2's extra heart (Themes.lua)
Heat.RestHealFor = function(player)
	local n = Heat.Has(player, 5) and Heat.RestHeal or Roguelike.RunState.HeartAmounts.restHeal
	return n + Roguelike.Themes.HealBonus(player, n)
end

-- -----------------------------------------------------------------------
-- unlocking

-- The highest level unlocked in a mode, from a progress record.
Heat.Unlocked = function(progress, mode)
	local h = progress and type(progress.heat) == "table" and progress.heat[mode]
	return math.max(0, math.min(Heat.Max, tonumber(h) or 0))
end

-- The heat a run in this mode starts at, when the player wants "wanted":
-- no higher than the mode has unlocked.
Heat.For = function(progress, mode, wanted)
	return math.max(0, math.min(wanted or 0, Heat.Unlocked(progress, mode)))
end

-- After a run that counts: a win at the highest unlocked level unlocks the
-- next. Returns the level unlocked, or nil.
Heat.Record = function(progress, run, won)
	if not won or Roguelike.RunState.SongsOnly(run) then return nil end
	if type(progress.heat) ~= "table" then progress.heat = {} end
	local mode = run.mode
	local top = Heat.Unlocked(progress, mode)
	if Heat.Of(run) < top or top >= Heat.Max then return nil end
	progress.heat[mode] = top + 1
	return top + 1
end

Roguelike.Heat = Heat
return Heat
