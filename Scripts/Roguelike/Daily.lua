-- -----------------------------------------------------------------------
-- Roguelike daily run: the same seed for everyone each day, so friends can
-- play the same run and compare summaries.
--
-- The daily is a Quick run from the starter list (the Club Fantastic
-- packs, which every player is told to install) with fixed rules: Gauge,
-- the Standard loadout and no heat, drawing from every power-up like a
-- typed seed. It's played at the player's own band, so friends at the
-- same band play the exact same run, and friends at other bands the same
-- map, shops and bosses with their own songs.
--
-- Only the first daily run of the day counts toward achievements and
-- heat; more tries that day, and retries, are practice. A try is used when
-- the run starts, so quitting doesn't give another.
--
-- Progress: progress.daily = { last = "2026-12-23", runs = n }, the last
-- day a counted try was started and how many days have had one.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- The game layer passes in today's date.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Daily = {}

Daily.Rules = { mode = "quick", lifebar = "gauge", loadout = "Standard", heat = 0 }

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

-- The day's key, such as "2026-12-23". month is 1 to 12.
Daily.Key = function(year, month, day)
	return ("%04d-%02d-%02d"):format(year, month, day)
end

-- "Dec 23" for "2026-12-23"; the key itself if it isn't a date.
Daily.Label = function(key)
	local _, m, d = tostring(key):match("^(%d+)-(%d+)-(%d+)$")
	m, d = tonumber(m), tonumber(d)
	if not (m and MONTHS[m] and d) then return tostring(key) end
	return MONTHS[m] .. " " .. d
end

-- The day's seed, a number like any other seed: the same for everyone.
Daily.Seed = function(key)
	return Roguelike.Seed.FromEntropy("daily", key)
end

-- True if today's counted try hasn't been started.
Daily.FirstTry = function(progress, key)
	local d = progress and type(progress.daily) == "table" and progress.daily
	return not (d and d.last == key)
end

-- Use today's counted try. Returns true if this was it, false if it was
-- already used (this run is practice).
Daily.Start = function(progress, key)
	if not Daily.FirstTry(progress, key) then return false end
	if type(progress.daily) ~= "table" then progress.daily = { runs = 0 } end
	progress.daily.last = key
	progress.daily.runs = (progress.daily.runs or 0) + 1
	return true
end

-- What run setup's Daily row starts: the fixed rules, today's seed and the
-- player's band. first: whether this is the counted try.
Daily.Options = function(key, first, bandFloor, bandCeiling)
	local o = { go = "new", daily = key, dailyFirst = first and true or false,
		seed = Roguelike.Seed.Encode(Daily.Seed(key)), bandFloor = bandFloor, bandCeiling = bandCeiling }
	for k, v in pairs(Daily.Rules) do o[k] = v end
	return o
end

Roguelike.Daily = Daily
return Daily
