-- -----------------------------------------------------------------------
-- Roguelike: which song folders runs use
--
-- The player's choice, kept in the profile:
--   mode       "starter"  the starter song list (SongPool.Lists)
--              "all"      every installed folder except the excluded ones;
--                         folders installed later join automatically
--              "pick"     only the folders included
--              "list"     a song list, the player's own pick of charts
--                         (SongLists.lua); list names it
--   include    { [folder] = true } for "pick"
--   exclude    { [folder] = true } for "all"
--   maxLength  the longest song in seconds: 140, 180, or false for any
--   scales     { [folder] = "ddr10" or "ddr19" } for folders rated on a
--              DDR scale; every other folder is ITG (SongPool.Scales)
--   charts     which chart slots runs use, a SongPool.ChartSets id:
--              "all" (default), "expert", "hardexpert", "hard", "medium"
--   list       for "list": the song list's name
--   setlist    for "list": true to play the list as a setlist, its charts
--              in order, one a stage (Map.lua); such runs don't count
--              toward achievements, heat or records, like a typed seed
--
-- From a choice and the installed folders comes a pool spec, what the
-- engine layer reads songs from and what a run keeps:
--   { version, packs = { folder, ... }, maxLength = seconds or nil,
--     scales = { [folder] = scale } for its packs not on the ITG scale,
--     charts = a chart set id, or nil for every chart,
--     ids = the chart ids, and listName, for a song list;
--     setlist = the list's chart ids in its order, for a setlist }
-- A song list's spec has its own charts, so no length limit or chart set.
-- version is the starter list's version when the choice is exactly the
-- starter list at its own length limit with every chart, so run codes
-- can name it; any
-- other choice is version 0, "your own folders", and the run keeps the
-- folder names (the run summary shows them).
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Folders = {}

-- Max length choices, in order; false is no limit.
Folders.Lengths = { 140, 180, false }

Folders.LengthLabel = function(seconds)
	if not seconds then return "Any" end
	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

Folders.Default = function()
	return { mode = "starter", include = {}, exclude = {}, maxLength = 140, scales = {}, charts = "all" }
end

local MODES = { starter = true, all = true, pick = true, list = true }

-- A saved choice made safe to use: unknown or missing fields get defaults.
Folders.Normalize = function(choice)
	local out = Folders.Default()
	if type(choice) ~= "table" then return out end
	if MODES[choice.mode] then out.mode = choice.mode end
	for _, key in ipairs({ "include", "exclude" }) do
		if type(choice[key]) == "table" then
			for name, on in pairs(choice[key]) do
				if type(name) == "string" and on == true then out[key][name] = true end
			end
		end
	end
	for _, len in ipairs(Folders.Lengths) do
		if choice.maxLength == len then out.maxLength = len end
	end
	if Roguelike.SongPool.ChartSetById[choice.charts] then out.charts = choice.charts end
	out.list = Roguelike.SongLists.SafeName(choice.list)
	if out.mode == "list" and not out.list then out.mode = "starter" end
	out.setlist = (out.mode == "list" and choice.setlist == true) or nil
	if type(choice.scales) == "table" then
		local tables = Roguelike.SongPool.ScaleTables
		for name, scale in pairs(choice.scales) do
			if type(name) == "string" and tables[scale] then out.scales[name] = scale end
		end
	end
	return out
end

-- A folder's rating scale: "itg", "ddr10" or "ddr19".
Folders.Scale = function(choice, name)
	return (choice.scales and choice.scales[name]) or "itg"
end

-- The scales a list of packs uses, leaving out ITG ones.
local scales_for = function(scales, packs)
	local out = {}
	for _, name in ipairs(packs) do
		if scales and scales[name] and scales[name] ~= "itg" then out[name] = scales[name] end
	end
	return out
end

local starter_packs = function()
	local SongPool = Roguelike.SongPool
	return SongPool.Packs(SongPool.CurrentList)
end

local set_of = function(list)
	local set = {}
	for _, name in ipairs(list) do set[name] = true end
	return set
end

-- True if the folder is on in this choice.
Folders.IsOn = function(choice, name)
	if choice.mode == "list" then return false end
	if choice.mode == "all" then return not choice.exclude[name] end
	if choice.mode == "pick" then return choice.include[name] == true end
	return set_of(starter_packs())[name] == true
end

-- The folders a choice uses, in the installed order. installed: the
-- installed folder names, sorted. The starter list keeps its own order
-- and names its packs even when they aren't installed (the engine layer
-- reports those as missing).
Folders.Packs = function(choice, installed)
	if choice.mode == "starter" then
		local out = {}
		for _, name in ipairs(starter_packs()) do out[#out + 1] = name end
		return out
	end
	if choice.mode == "list" then return {} end
	local out = {}
	for _, name in ipairs(installed) do
		if Folders.IsOn(choice, name) then out[#out + 1] = name end
	end
	return out
end

-- The starter list keeps its version (and so a short run code) only at
-- its own length limit with every pack on the ITG scale. ids: for a song
-- list, its chart ids.
-- ids: a song list's charts in order; joins: its charts that are another
-- choice for the stage above (SongLists.Stages), for a setlist.
Folders.Spec = function(choice, installed, ids, joins)
	local SongPool = Roguelike.SongPool
	if choice.mode == "list" then
		local sorted = {}
		for i, id in ipairs(ids or {}) do sorted[i] = id end
		table.sort(sorted)
		local packs = Roguelike.SongLists.Packs(sorted)
		local setlist = nil
		-- a setlist: its stages in order, each { id, ... }
		if choice.setlist then setlist = Roguelike.SongLists.Stages(ids, joins) end
		return { version = 0, packs = packs, scales = scales_for(choice.scales, packs), ids = sorted,
			listName = choice.list, setlist = setlist }
	end
	local v = SongPool.CurrentList
	local packs = Folders.Packs(choice, installed)
	local scales = scales_for(choice.scales, packs)
	local charts = choice.charts ~= "all" and SongPool.ChartSetById[choice.charts] and choice.charts or nil
	if choice.mode == "starter" and (choice.maxLength or nil) == SongPool.MaxLength[v] and next(scales) == nil
	and not charts then
		return { version = v, packs = packs, maxLength = SongPool.MaxLength[v], scales = {} }
	end
	return { version = 0, packs = packs, maxLength = choice.maxLength or nil, scales = scales, charts = charts }
end

-- The pool spec a run was made with.
Folders.RunSpec = function(run)
	local SongPool = Roguelike.SongPool
	local v = run.songListVersion
	if v and v > 0 then
		return { version = v, packs = SongPool.Packs(v), maxLength = SongPool.MaxLength[v], scales = {} }
	end
	local packs = run.folders or {}
	if run.chartIds then
		return { version = 0, packs = packs, scales = scales_for(run.scales, packs), ids = run.chartIds,
			listName = run.listName, setlist = run.setlist }
	end
	return { version = 0, packs = packs, maxLength = run.maxLength, scales = scales_for(run.scales, packs),
		charts = run.charts }
end

-- A setlist as a string: stages apart by |, a stage's choices by +. A
-- stage is { id, ... } (a run saved before stages had choices has ids).
Folders.SetlistKey = function(setlist)
	local parts = {}
	for i, stage in ipairs(setlist) do
		parts[i] = type(stage) == "table" and table.concat(stage, "+") or tostring(stage)
	end
	return table.concat(parts, "|")
end

-- A string that names a spec, for caching pools.
Folders.Key = function(spec)
	local scaled = {}
	for _, name in ipairs(spec.packs) do
		local scale = spec.scales and spec.scales[name]
		if scale and scale ~= "itg" then scaled[#scaled + 1] = name .. "=" .. scale end
	end
	return spec.version .. ":" .. table.concat(spec.packs, "|") .. ":" .. tostring(spec.maxLength or "any")
		.. ":" .. table.concat(scaled, "|") .. ":" .. (spec.charts or "all")
		.. (spec.ids and (":" .. table.concat(spec.ids, "|")) or "")
		.. (spec.setlist and (":setlist:" .. Folders.SetlistKey(spec.setlist)) or "")
end

-- Which slot names fit a set of folders: "itg", "ddr" (every folder is on
-- a DDR scale) or "both". scales: { [folder] = scale }; packs: the folders.
Folders.Naming = function(packs, scales)
	local ddr, itg = 0, 0
	for _, name in ipairs(packs or {}) do
		local scale = scales and scales[name]
		if scale and scale ~= "itg" then ddr = ddr + 1 else itg = itg + 1 end
	end
	if ddr == 0 then return "itg" end
	return itg == 0 and "ddr" or "both"
end

-- A chart set's name, such as "Expert only"; nil is "All charts". naming:
-- "itg" (the default), "ddr" or "both", from Folders.Naming.
Folders.ChartsLabel = function(charts, naming)
	local set = Roguelike.SongPool.ChartSetById[charts or "all"]
	return (naming == "ddr" and set.ddr) or (naming == "both" and set.both) or set.name
end

-- The slot naming for a choice's folders, or a spec's.
Folders.ChoiceNaming = function(choice, installed)
	if choice.mode == "starter" then return "itg" end
	return Folders.Naming(Folders.Packs(choice, installed), choice.scales)
end
Folders.SpecNaming = function(spec)
	if spec.version and spec.version > 0 then return "itg" end
	return Folders.Naming(spec.packs, spec.scales)
end

-- A short name for a choice, such as "Starter list", "All folders",
-- "All but 2 folders", "3 folders" or the one folder's name.
Folders.Summary = function(choice, installed)
	if choice.mode == "starter" then return "Starter list" end
	if choice.mode == "list" then return (choice.setlist and "Setlist: " or "List: ") .. choice.list end
	if choice.mode == "all" then
		local off = 0
		for _, name in ipairs(installed) do
			if choice.exclude[name] then off = off + 1 end
		end
		if off == 0 then return "All folders" end
		return "All but " .. off .. (off == 1 and " folder" or " folders")
	end
	local on = Folders.Packs(choice, installed)
	if #on == 1 then return on[1] end
	return #on .. (#on == 1 and " folder" or " folders")
end

-- A short name for a run's folders, for the run summary and map: the
-- starter list, or the folder names.
Folders.RunLabel = function(run)
	local spec = Folders.RunSpec(run)
	local names = {}
	for i, name in ipairs(spec.packs) do
		local scale = spec.scales[name]
		names[i] = scale and (name .. " (" .. Roguelike.SongPool.ScaleNames[scale] .. ")") or name
	end
	if spec.setlist then
		return "Setlist " .. (spec.listName or "") .. " (" .. #spec.setlist .. (#spec.setlist == 1 and " stage" or " stages")
			.. " in order" .. (#names > 0 and ("): " .. table.concat(names, ", ")) or ")")
	end
	if spec.ids then
		return "List " .. (spec.listName or "") .. " (" .. #spec.ids .. (#spec.ids == 1 and " chart" or " charts")
			.. (#names > 0 and ("): " .. table.concat(names, ", ")) or ")")
	end
	local len = (spec.maxLength and (" \194\183 up to " .. Folders.LengthLabel(spec.maxLength)) or " \194\183 any length")
		.. (spec.charts and (" \194\183 " .. Folders.ChartsLabel(spec.charts, Folders.SpecNaming(spec))) or "")
	if spec.version > 0 then return "Starter list" .. len end
	return table.concat(names, ", ") .. len
end

-- -----------------------------------------------------------------------
-- changing a choice

Folders.SetMode = function(choice, mode, list)
	assert(MODES[mode], "Folders.SetMode: unknown mode")
	assert(mode ~= "list" or list, "Folders.SetMode: a song list needs its name")
	choice.mode = mode
	if mode == "all" then choice.exclude = {} end
	if mode == "list" then choice.list = list end
	-- a setlist is a way to play a list: picking anything starts as a pool
	choice.setlist = nil
end

-- A chosen song list: switch between drawing from it (a pool) and
-- playing it in order (a setlist).
Folders.ToggleSetlist = function(choice)
	if choice.mode ~= "list" then return end
	choice.setlist = (not choice.setlist) or nil
end

-- Turns one folder on or off. From the starter list, this starts a pick
-- of the installed starter packs, so the starter list's folders stay on.
Folders.Toggle = function(choice, name, installed)
	-- from a song list, a pick starts with just this folder
	if choice.mode == "list" then
		choice.include, choice.mode, choice.setlist = {}, "pick", nil
	end
	if choice.mode == "starter" then
		local installed_set = set_of(installed)
		choice.include = {}
		for _, pack in ipairs(starter_packs()) do
			if installed_set[pack] then choice.include[pack] = true end
		end
		choice.mode = "pick"
	end
	if choice.mode == "all" then
		choice.exclude[name] = (not choice.exclude[name]) or nil
	else
		choice.include[name] = (not choice.include[name]) or nil
	end
end

-- Steps a folder's rating scale through SongPool.Scales.
Folders.CycleScale = function(choice, name, delta)
	local list = Roguelike.SongPool.Scales
	local at = 1
	for i, scale in ipairs(list) do
		if scale == Folders.Scale(choice, name) then at = i end
	end
	local scale = list[(at - 1 + delta) % #list + 1]
	choice.scales = choice.scales or {}
	choice.scales[name] = scale ~= "itg" and scale or nil
end

Folders.CycleLength = function(choice, delta)
	local n, at = #Folders.Lengths, 1
	for i, len in ipairs(Folders.Lengths) do
		if len == choice.maxLength then at = i end
	end
	choice.maxLength = Folders.Lengths[(at - 1 + delta) % n + 1]
end

-- Steps the chart set through SongPool.ChartSets.
Folders.CycleCharts = function(choice, delta)
	local list = Roguelike.SongPool.ChartSets
	local at = 1
	for i, set in ipairs(list) do
		if set.id == (choice.charts or "all") then at = i end
	end
	choice.charts = list[(at - 1 + delta) % #list + 1].id
end

-- How many songs a folder has within a length limit, and with a chart the
-- chart set allows. songs: a list of song lengths in seconds, or of
-- { length = seconds, slots = { [difficulty] = true } }; a plain length
-- counts whatever the chart set.
Folders.CountWithin = function(songs, maxLength, charts)
	local SongPool = Roguelike.SongPool
	local n = 0
	for _, song in ipairs(songs or {}) do
		local len = type(song) == "table" and song.length or song
		local fits = not maxLength or len <= maxLength
		if fits and type(song) == "table" and song.slots then
			fits = false
			for d in pairs(song.slots) do
				if SongPool.ChartAllowed(charts, d) then fits = true end
			end
		end
		if fits then n = n + 1 end
	end
	return n
end

Roguelike.Folders = Folders
return Folders
