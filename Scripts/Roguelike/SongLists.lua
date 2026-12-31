-- -----------------------------------------------------------------------
-- Roguelike: song lists
--
-- A song list is a player's own pick of charts, from any folders, that
-- runs can draw from instead of whole folders (see Folders.lua, mode
-- "list"). A profile can keep several, each a plain text file in its
-- Roguelike/lists folder named after the list ("Friday Night.txt"), so a
-- list can be copied into a friend's profile:
--
--   # Simply Love Roguelike song list: Friday Night
--   # One chart per line: Pack/Song folder/Difficulty
--   Club Fantastic Season 2/Some Song/Hard
--   + Club Fantastic Season 2/Other Song/Hard
--
-- A line starting with + is another choice for the stage above it, when
-- the list is played as a setlist (up to MaxChoices charts a stage); in a
-- pool the + changes nothing.
--
-- Lines starting with # are notes. Difficulty is the engine's slot name
-- (Beginner, Easy, Medium, Hard, Challenge; Expert means Challenge), in
-- any case. The engine can't delete files, so a deleted list is
-- overwritten with DeletedText and skipped when lists are read.
--
-- A catalog is what the engine layer reads of the installed songs, for
-- the list builder and for counting:
--   { folders = { pack, ... },
--     songs = { [pack] = { { dir = folder, title, length,
--                charts = { { difficulty, meter }, ... } }, ... } } }
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local SongLists = {}

SongLists.Folder = "Roguelike/lists/"
SongLists.Extension = ".txt"
SongLists.MaxName = 24
SongLists.DeletedText = "# deleted song list\n"
-- the most charts one setlist stage offers (a map column's most songs)
SongLists.MaxChoices = 4

-- slot names a file may use, lower case, to the engine's names
local SLOTS = {
	beginner = "Beginner", easy = "Easy", medium = "Medium", hard = "Hard", challenge = "Challenge",
	expert = "Challenge",
}

local trim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

-- A list name made safe for a file name: letters, digits, spaces and
-- - _ ' . ( ) & ! only, at most MaxName characters. nil if nothing is left.
SongLists.SafeName = function(name)
	if type(name) ~= "string" then return nil end
	local s = trim(name:gsub("[^%w%s%-_'%.%(%)&!]", ""):gsub("%s+", " "))
	s = trim(s:sub(1, SongLists.MaxName)):gsub("^%.+", "")
	if s == "" then return nil end
	return s
end

-- True if a name is taken by another list (names ignore case, like file
-- names on Windows). except: a name that doesn't count, the list's own.
SongLists.Taken = function(names, name, except)
	local low = name:lower()
	for _, other in ipairs(names) do
		if other:lower() == low and (not except or other:lower() ~= except:lower()) then return true end
	end
	return false
end

-- A name for a new list: "List 1", or the first number not taken.
SongLists.NewName = function(names)
	local n = 1
	while SongLists.Taken(names, "List " .. n) do n = n + 1 end
	return "List " .. n
end

-- One chart id from a file line, or nil.
local parse_line = function(line)
	local pack, folder, slot = line:match("^(.+)/([^/]+)/([^/]+)$")
	if not pack then return nil end
	pack, folder, slot = trim(pack), trim(folder), SLOTS[trim(slot):lower()]
	if pack == "" or folder == "" or not slot then return nil end
	return Roguelike.SongPool.MakeId(pack, folder, slot)
end

-- A list's chart ids from a file's text, in the file's order (a setlist
-- plays them in that order), without repeats. Returns ids, true if the
-- file is a deleted list, and joins: { [id] = true } for the charts on a
-- + line (choices for the stage above; see SongLists.Stages).
SongLists.Parse = function(text)
	text = type(text) == "string" and text or ""
	if text:sub(1, #SongLists.DeletedText) == SongLists.DeletedText then return {}, true, {} end
	local seen, ids, joins = {}, {}, {}
	for line in (text .. "\n"):gmatch("([^\r\n]*)\r?\n") do
		line = trim(line)
		if line ~= "" and line:sub(1, 1) ~= "#" then
			local join = line:sub(1, 1) == "+"
			local id = parse_line(join and trim(line:sub(2)) or line)
			if id and not seen[id] then
				seen[id] = true
				ids[#ids + 1] = id
				if join and #ids > 1 then joins[id] = true end
			end
		end
	end
	return ids, false, joins
end

-- A setlist's stages from a list's ids in order and its joins: { { id,
-- ... }, ... }. A joined chart is another choice for the stage before it;
-- the first chart always starts stage 1, and a full stage (MaxChoices)
-- starts a new one.
SongLists.Stages = function(ids, joins)
	joins = joins or {}
	local stages = {}
	for _, id in ipairs(ids or {}) do
		local last = stages[#stages]
		if last and joins[id] and #last < SongLists.MaxChoices then
			last[#last + 1] = id
		else
			stages[#stages + 1] = { id }
		end
	end
	return stages
end

-- The joins that take effect (SongLists.Stages): a chart that's not the
-- first of its stage.
SongLists.Joined = function(ids, joins)
	local out = {}
	for _, stage in ipairs(SongLists.Stages(ids, joins)) do
		for k = 2, #stage do out[stage[k]] = true end
	end
	return out
end

-- A list's file text, its charts in the order given (the order they
-- were added in the builder; a setlist plays them in this order).
-- joins: charts that are another choice for the stage above (a + line).
SongLists.Encode = function(name, ids, joins)
	local lines = {
		"# Simply Love Roguelike song list: " .. name,
		"# One chart per line: Pack/Song folder/Difficulty",
		"# As a setlist, runs play them in this order, one a stage",
		"# A line starting with + is another choice for the stage above",
	}
	local joined = SongLists.Joined(ids, joins)
	for _, id in ipairs(ids) do lines[#lines + 1] = (joined[id] and "+ " or "") .. id end
	return table.concat(lines, "\n") .. "\n"
end

-- set <-> sorted list
SongLists.Set = function(ids)
	local set = {}
	for _, id in ipairs(ids or {}) do set[id] = true end
	return set
end
SongLists.Sorted = function(set)
	local ids = {}
	for id in pairs(set) do ids[#ids + 1] = id end
	table.sort(ids)
	return ids
end

-- The folders a list uses, sorted (ignoring case).
SongLists.Packs = function(ids)
	local seen, packs = {}, {}
	for _, id in ipairs(ids or {}) do
		local pack = Roguelike.SongPool.ParseId(id)
		if pack and not seen[pack] then
			seen[pack] = true
			packs[#packs + 1] = pack
		end
	end
	table.sort(packs, function(a, b) return a:lower() < b:lower() end)
	return packs
end

-- { [id] = ITG meter } for every installed chart in a catalog. scales:
-- { [pack] = scale } for folders rated on a DDR scale.
SongLists.Meters = function(catalog, scales)
	local SongPool = Roguelike.SongPool
	local out = {}
	for pack, songs in pairs((catalog and catalog.songs) or {}) do
		local scale = scales and scales[pack]
		for _, song in ipairs(songs) do
			for _, chart in ipairs(song.charts or {}) do
				out[SongPool.MakeId(pack, song.dir, chart.difficulty)] = SongPool.ToITG(scale, chart.meter)
			end
		end
	end
	return out
end

-- How a list stands against the installed songs: { total, installed,
-- missing, byMeter = { [meter] = n }, inBand = n with floor and ceiling }.
SongLists.Count = function(ids, catalog, scales, floor, ceiling)
	local meters = SongLists.Meters(catalog, scales)
	local out = { total = #(ids or {}), installed = 0, missing = 0, byMeter = {}, inBand = 0 }
	for _, id in ipairs(ids or {}) do
		local m = meters[id]
		if m then
			out.installed = out.installed + 1
			out.byMeter[m] = (out.byMeter[m] or 0) + 1
			if floor and m >= floor and m <= ceiling then out.inBand = out.inBand + 1 end
		else
			out.missing = out.missing + 1
		end
	end
	return out
end

Roguelike.SongLists = SongLists
return SongLists
