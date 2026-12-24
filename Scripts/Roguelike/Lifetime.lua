-- -----------------------------------------------------------------------
-- Roguelike: lifetime ladders. Totals that build up over every song a
-- profile plays, in both modes (Roguelike and Song Path): Fantastics,
-- notes hit, songs cleared, bosses beaten, the best combo and misses.
-- Each ladder has tiers, and each tier earns a title (Titles.lua).
--
-- Every finished song counts: normal, seeded and daily runs, practice
-- tries and retries too, since these are notes actually played. A song
-- quit partway has no results and adds nothing.
--
-- During a run, a finished song's numbers wait on the player
-- (player.lifetimeNew); the game layer adds them to the profile whenever
-- the run saves (Lifetime.Merge), the same way the collection does, so an
-- abandoned run still counts.
--
-- In the profile's progress (Roguelike/progress.json, see
-- Achievements.lua): progress.lifetime = { fantastics, notes, cleared,
-- bosses, bestCombo, misses, announced = { [ladder id] = tier } }.
-- announced is the highest tier the run summary has shown a popup for.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Lifetime = {}

-- stat: the total in progress.lifetime. best: the highest value seen,
-- not a sum. what: the total in words; short: the same for popups. secret: shown as ??? until its first tier.
Lifetime.Ladders = {
	{ id = "Fantastics", name = "Fantastics", stat = "fantastics", what = "Fantastics hit", short = "Fantastics",
		tiers = { { 1000, "Sharp" }, { 10000, "Fantastic Feet" }, { 50000, "Razor" }, { 100000, "Metronome" } } },
	{ id = "Notes", name = "Notes Hit", stat = "notes", what = "notes hit (any judgment but a Miss)", short = "notes hit",
		tiers = { { 5000, "Stepper" }, { 50000, "Marathoner" }, { 250000, "Iron Legs" }, { 500000, "Perpetual Motion" } } },
	{ id = "Cleared", name = "Songs Cleared", stat = "cleared", what = "songs cleared", short = "songs cleared",
		tiers = { { 10, "Regular" }, { 50, "Veteran" }, { 200, "Lifer" }, { 500, "Legend" } } },
	{ id = "Bosses", name = "Bosses Beaten", stat = "bosses", what = "bosses beaten (mini and final)", short = "bosses beaten",
		tiers = { { 5, "Brawler" }, { 25, "Boss Slayer" }, { 100, "Nemesis" }, { 250, "Final Form" } } },
	{ id = "Combo", name = "Best Combo", stat = "bestCombo", best = true, what = "combo in one song", short = "combo",
		tiers = { { 250, "Linked" }, { 500, "Chained" }, { 1000, "Unbroken" }, { 2000, "Endless" } } },
	{ id = "Misses", name = "Misses", stat = "misses", secret = true, what = "misses", short = "misses",
		hint = "Keep going, whatever happens.",
		tiers = { { 1000, "Persistent" }, { 10000, "Never Gives Up" } } },
}

Lifetime.ById = {}
for _, l in ipairs(Lifetime.Ladders) do Lifetime.ById[l.id] = l end

local STATS = { "fantastics", "notes", "cleared", "bosses", "bestCombo", "misses" }
local max = math.max

-- The totals in a progress record, filled in where they're missing.
Lifetime.Of = function(progress)
	local l = progress.lifetime
	if type(l) ~= "table" then l = {} progress.lifetime = l end
	for _, k in ipairs(STATS) do
		if type(l[k]) ~= "number" then l[k] = 0 end
	end
	if type(l.announced) ~= "table" then l.announced = {} end
	return l
end

-- -----------------------------------------------------------------------
-- during a run

-- A song finished. song = { counts = { W1=, ..., Miss= }, maxCombo,
-- cleared, boss (true for a mini or final boss) }.
Lifetime.AddSong = function(player, song)
	local n = player.lifetimeNew
	if type(n) ~= "table" then n = {} player.lifetimeNew = n end
	for _, k in ipairs(STATS) do n[k] = n[k] or 0 end
	local c = song.counts or {}
	n.fantastics = n.fantastics + (c.W1 or 0)
	n.notes = n.notes + (c.W1 or 0) + (c.W2 or 0) + (c.W3 or 0) + (c.W4 or 0) + (c.W5 or 0)
	n.misses = n.misses + (c.Miss or 0)
	if song.cleared then
		n.cleared = n.cleared + 1
		if song.boss then n.bosses = n.bosses + 1 end
	end
	n.bestCombo = max(n.bestCombo, song.maxCombo or 0)
end

-- True if any player in the run has numbers not added yet.
Lifetime.Pending = function(run)
	for _, player in pairs(run.players) do
		if type(player.lifetimeNew) == "table" then return true end
	end
	return false
end

-- Add what the run's players have played to the progress, and clear it
-- from the run. Returns true if anything was added.
Lifetime.Merge = function(progress, run)
	local l = Lifetime.Of(progress)
	local changed = false
	for _, player in pairs(run.players) do
		local n = player.lifetimeNew
		if type(n) == "table" then
			for _, ladder in ipairs(Lifetime.Ladders) do
				local k, v = ladder.stat, n[ladder.stat] or 0
				if ladder.best then l[k] = max(l[k], v) else l[k] = l[k] + v end
			end
			player.lifetimeNew = nil
			changed = true
		end
	end
	return changed
end

-- -----------------------------------------------------------------------
-- tiers

-- tier reached (0 for none), the total, and the next tier's goal (nil at
-- the top).
Lifetime.Tier = function(progress, id)
	local ladder = assert(Lifetime.ById[id], "Lifetime: unknown ladder '" .. tostring(id) .. "'")
	local value = Lifetime.Of(progress)[ladder.stat]
	local tier = 0
	for i, t in ipairs(ladder.tiers) do
		if value >= t[1] then tier = i end
	end
	local next_tier = ladder.tiers[tier + 1]
	return tier, value, next_tier and next_tier[1]
end

-- Tiers reached that the summary hasn't shown yet, in ladder order, as
-- { ladder = id, tier = n }; marks them shown.
Lifetime.Announce = function(progress)
	local l = Lifetime.Of(progress)
	local out = {}
	for _, ladder in ipairs(Lifetime.Ladders) do
		local tier = Lifetime.Tier(progress, ladder.id)
		local shown = l.announced[ladder.id] or 0
		for t = shown + 1, tier do out[#out + 1] = { ladder = ladder.id, tier = t } end
		if tier > shown then l.announced[ladder.id] = tier end
	end
	return out
end

-- Tiers reached and tiers in all.
Lifetime.Count = function(progress)
	local got, total = 0, 0
	for _, ladder in ipairs(Lifetime.Ladders) do
		got = got + Lifetime.Tier(progress, ladder.id)
		total = total + #ladder.tiers
	end
	return got, total
end

-- "II" for tier 2.
local ROMAN = { "I", "II", "III", "IV", "V" }
Lifetime.Roman = function(n) return ROMAN[n] or tostring(n) end

-- 12431 -> "12,431"
Lifetime.Number = function(n)
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

Roguelike.Lifetime = Lifetime
return Lifetime
