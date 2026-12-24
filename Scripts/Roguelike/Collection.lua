-- -----------------------------------------------------------------------
-- Roguelike: the collection. Everything a profile has come across in its
-- runs: power-ups, bosses, events and curses.
--
-- An entry fills in the first time it's seen:
--   powerups  offered by a shop, a reward or an event, or held
--   bosses    reached: the player steps onto its fight
--   events    stepped on
--   curses    taken (cast, a deal, the Cursed Shrine)
--
-- During a run, what the player sees is kept on the run, in player.seen
-- = { powerups = { [id] = true }, bosses, events, curses, taken }, with
-- player.seenNew set when something was added. The game layer merges it
-- into the profile's progress whenever the run saves (Collection.Merge),
-- so a run that's abandoned still counts. Once, when a run ends,
-- Collection.Record also adds the counts: runs a power-up was taken in
-- and won with, bosses met and beaten, events and curses met.
--
-- Every Roguelike run counts: normal, seeded and daily (practice tries
-- too), won, lost or abandoned. Song Path has none of these things, so it
-- adds nothing.
--
-- In the profile's progress (Roguelike/progress.json, see
-- Achievements.lua): progress.collection = { seen = { powerups, bosses,
-- events, curses }, taken, wins, met, beaten, visited, cursed }, the
-- counts keyed by id.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Collection = {}

Collection.Kinds = { "powerups", "bosses", "events", "curses" }
local COUNTS = { "taken", "wins", "met", "beaten", "visited", "cursed", "knockouts" }

-- The entries of a kind, in the order the collection shows them.
Collection.Entries = function(kind)
	local out = {}
	if kind == "powerups" then
		for _, p in ipairs(Roguelike.Powerups.List) do out[#out + 1] = p.id end
	elseif kind == "bosses" then
		-- the ones that can come any time, then the final-only ones
		for pass = 1, 2 do
			for _, b in ipairs(Roguelike.Curses.Bosses) do
				if (pass == 2) == (b.final == true) then out[#out + 1] = b.id end
			end
		end
	elseif kind == "events" then
		for _, id in ipairs(Roguelike.Events.Ids) do out[#out + 1] = id end
	elseif kind == "curses" then
		for _, c in ipairs(Roguelike.Curses.List) do out[#out + 1] = c.id end
	else
		error("Collection: unknown kind '" .. tostring(kind) .. "'")
	end
	return out
end

-- -----------------------------------------------------------------------
-- during a run

local seen_of = function(player)
	local s = player.seen
	if type(s) ~= "table" then s = {} player.seen = s end
	for _, k in ipairs(Collection.Kinds) do s[k] = s[k] or {} end
	s.taken = s.taken or {}
	return s
end

-- The player saw something. id nil is ignored.
Collection.See = function(player, kind, id)
	if id == nil or not player then return end
	local s = seen_of(player)
	assert(s[kind], "Collection.See: unknown kind '" .. tostring(kind) .. "'")
	if not s[kind][id] then
		s[kind][id] = true
		player.seenNew = true
	end
end

-- The player took a power-up (it's seen, too).
Collection.Took = function(player, id)
	Collection.See(player, "powerups", id)
	local s = seen_of(player)
	if not s.taken[id] then
		s.taken[id] = true
		player.seenNew = true
	end
end

-- -----------------------------------------------------------------------
-- the profile's collection

-- The collection in a progress record, filled in where it's missing.
Collection.Of = function(progress)
	local c = progress.collection
	if type(c) ~= "table" then c = {} progress.collection = c end
	if type(c.seen) ~= "table" then c.seen = {} end
	for _, k in ipairs(Collection.Kinds) do
		if type(c.seen[k]) ~= "table" then c.seen[k] = {} end
	end
	for _, k in ipairs(COUNTS) do
		if type(c[k]) ~= "table" then c[k] = {} end
	end
	return c
end

-- True if any player in the run has seen something not merged yet.
Collection.Pending = function(run)
	for _, player in pairs(run.players) do
		if player.seenNew then return true end
	end
	return false
end

-- Add what the run's players have seen to the progress. Safe to call as
-- often as the run saves: it only adds. Returns true if anything was new
-- to the progress.
Collection.Merge = function(progress, run)
	local c = Collection.Of(progress)
	local changed = false
	for _, player in pairs(run.players) do
		if type(player.seen) == "table" then
			for _, k in ipairs(Collection.Kinds) do
				for id in pairs(player.seen[k] or {}) do
					if not c.seen[k][id] then
						c.seen[k][id] = true
						changed = true
					end
				end
			end
		end
		player.seenNew = nil
	end
	return changed
end

local add = function(t, id) t[id] = (t[id] or 0) + 1 end

-- When the run ends: merge what was seen and add the counts, once per
-- player (the run remembers). Song Path adds nothing.
Collection.Record = function(progress, run, pn)
	local player = Roguelike.RunState.GetPlayer(run, pn)
	if Roguelike.RunState.SongsOnly(run) then return false end
	Collection.Merge(progress, run)
	if player.collected then return false end
	player.collected = true
	local c = Collection.Of(progress)
	local s = seen_of(player)
	local won = player.outcome == "won"
	for id in pairs(s.taken) do
		add(c.taken, id)
		if won then add(c.wins, id) end
	end
	for id in pairs(s.bosses) do add(c.met, id) end
	for id in pairs(s.events) do add(c.visited, id) end
	for id in pairs(s.curses) do add(c.cursed, id) end
	for _, b in ipairs(Roguelike.Run.Summary(run, pn).bossesBeaten) do
		if b.id then add(c.beaten, b.id) end
		if b.id and b.knockout then add(c.knockouts, b.id) end
	end
	return true
end

-- Seen and total for a kind, or for all four when kind is nil.
Collection.Count = function(progress, kind)
	local c = Collection.Of(progress)
	local seen, total = 0, 0
	for _, k in ipairs(kind and { kind } or Collection.Kinds) do
		for _, id in ipairs(Collection.Entries(k)) do
			total = total + 1
			if c.seen[k][id] then seen = seen + 1 end
		end
	end
	return seen, total
end

Roguelike.Collection = Collection
return Collection
