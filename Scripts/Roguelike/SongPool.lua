-- -----------------------------------------------------------------------
-- Roguelike: the song pool
--
-- Which songs a run can use, and how a chart becomes a pool record. The
-- engine layer (Game/Songs.lua) reads the charts from the installed packs
-- and passes them in here; everything that decides what goes in the pool
-- is here, so it can be tested.
--
-- A pool record is one singles chart:
--   id       "Pack/Folder/Difficulty", unique, and how the engine layer
--            finds the chart again
--   group    "Pack/Folder", shared by every chart of one song, so a song
--            is never offered twice in a run (see Map.SongKey)
--   pack, folder, difficulty, meter, title, artist
--   bpm      the song's display BPM (the higher one if it changes)
--   bpmMin   the lower display BPM, if it changes
--   length   seconds
--   stream   measures of 16th-note stream (16 or more notes), or nil if
--            the engine didn't give notes per measure
--   meter is in ITG numbers. A chart from a folder rated on another scale
--   (see Scales) also keeps its own number:
--   rawMeter, scale   e.g. 9 and "ddr10" for a classic DDR 9 (meter 10)
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local SongPool = {}

-- Starter song lists. A run stores its list's version, and the run code
-- carries it, so a shared run code always means the same songs.
SongPool.Lists = {
	[1] = { "Club Fantastic Season 1", "Club Fantastic Season 2" },
	[2] = { "Club Fantastic Season 1", "Club Fantastic Season 2" },
}
SongPool.CurrentList = 2

-- The longest song each list allows, in seconds; nil for no limit.
-- Version 1 had none, so runs and run codes made with it keep their songs.
SongPool.MaxLength = {
	[2] = 140,
}

-- Charts that never go in the pool. Edits can be anything, and there can
-- be several per song.
SongPool.SkipDifficulties = { Edit = true }

-- Which chart slots the pool uses. Some packs rate a song's Hard and
-- Expert charts close together, so a band can catch both; a chart set
-- keeps only the slots the player wants. "all" uses every slot but Edit;
-- "hardest" keeps each song's highest slot.
-- The engine's slots are Beginner, Easy, Medium, Hard and Challenge. ITG
-- calls the top two Hard and Expert; DDR calls them Expert and Challenge,
-- so each set has an ITG name, a DDR name, and a name for a mix of both.
SongPool.ChartSets = {
	{ id = "all", name = "All charts" },
	{ id = "expert", name = "Expert only", ddr = "Challenge only", both = "Expert / DDR Challenge",
		list = { "Challenge" } },
	{ id = "hardexpert", name = "Hard + Expert", ddr = "Expert+ (Expert, Challenge)",
		both = "Hard+Expert / DDR Expert+", list = { "Hard", "Challenge" } },
	{ id = "hard", name = "Hard only", ddr = "Expert only", both = "Hard / DDR Expert", list = { "Hard" } },
	{ id = "medium", name = "Medium and up", ddr = "Difficult and up", both = "Medium and up",
		list = { "Medium", "Hard", "Challenge" } },
	{ id = "hardest", name = "Hardest per song", hardest = true },
}
-- Slot order, lowest first, for "hardest".
SongPool.SlotRank = { Beginner = 1, Easy = 2, Medium = 3, Hard = 4, Challenge = 5 }
SongPool.ChartSetById = {}
for _, set in ipairs(SongPool.ChartSets) do
	if set.list then
		set.allows = {}
		for _, d in ipairs(set.list) do set.allows[d] = true end
	end
	SongPool.ChartSetById[set.id] = set
end

-- True if a chart set (an id; nil is "all") lets in a difficulty slot.
SongPool.ChartAllowed = function(chartSet, difficulty)
	if SongPool.SkipDifficulties[difficulty] then return false end
	local set = SongPool.ChartSetById[chartSet or "all"]
	return not (set and set.allows) or set.allows[difficulty] == true
end

local floor = math.floor

-- Rating scales a folder can use. Runs work in ITG numbers, so charts from
-- other scales are converted when the pool is built. The DDR tables are
-- rough, to be tuned in playtests.
--   itg     old ITG (1 to 13), ITL and today's packs: unchanged
--   ddr10   classic DDR feet, 1 to 10: the top is compressed
--   ddr19   DDR X to World, 1 to 19 (20): about 0.6 of the number
SongPool.Scales = { "itg", "ddr10", "ddr19" }
SongPool.ScaleNames = { itg = "ITG", ddr10 = "DDR 1-10", ddr19 = "DDR 1-19" }
SongPool.ScaleTables = {
	ddr10 = { 1, 2, 3, 4, 5, 6, 8, 9, 10, 12 },
	ddr19 = { 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 7, 8, 8, 9, 10, 11, 12, 13, 14, 15 },
}

-- A meter on a scale, in ITG numbers. Past a table's end, each step up
-- adds 1.
SongPool.ToITG = function(scale, meter)
	local t = SongPool.ScaleTables[scale]
	if not t then return meter end
	if meter <= #t then return t[meter] end
	return t[#t] + (meter - #t)
end

SongPool.Packs = function(version)
	local packs = SongPool.Lists[version]
	assert(packs, "SongPool: unknown song list version " .. tostring(version))
	return packs
end

SongPool.MakeId = function(pack, folder, difficulty)
	return pack .. "/" .. folder .. "/" .. difficulty
end

-- pack, folder, difficulty from an id. Pack and folder names can't contain
-- "/", so the last two slashes split it.
SongPool.ParseId = function(id)
	local pack, folder, difficulty = tostring(id):match("^(.+)/([^/]+)/([^/]+)$")
	return pack, folder, difficulty
end

-- The name to show for a song's title or artist. The roguelike's pixel
-- heading font has only Latin letters, so a name with other characters
-- (Japanese, say) uses the simfile's romanized one when it has a plain one.
SongPool.ShownName = function(display, translit)
	display = display or ""
	if not display:find("[\128-\255]") then return display end
	if type(translit) == "string" and translit ~= "" and not translit:find("[\128-\255]") then return translit end
	return display
end

-- Measures with 16 or more notes, the count Simply Love calls stream. nil
-- for no data.
SongPool.StreamThreshold = 16
SongPool.StreamMeasures = function(notesPerMeasure)
	if type(notesPerMeasure) ~= "table" then return nil end
	local n = 0
	for _, notes in ipairs(notesPerMeasure) do
		if notes >= SongPool.StreamThreshold then n = n + 1 end
	end
	return n
end

-- The chart's shape for the map's STREAM tile: its measures squeezed into
-- at most ShapeColumns columns, left to right, one character each. A
-- column's height is its measures' average notes (0 to 31), plus 32 when
-- most of them are stream. nil for no data or no measures.
SongPool.ShapeColumns = 30
local SHAPE_CHARS = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_"
SongPool.Shape = function(notesPerMeasure, columns)
	if type(notesPerMeasure) ~= "table" or #notesPerMeasure == 0 then return nil end
	local total = #notesPerMeasure
	local count = math.min(columns or SongPool.ShapeColumns, total)
	local out = {}
	for j = 1, count do
		local first, last = floor((j - 1) * total / count) + 1, floor(j * total / count)
		local notes, streams = 0, 0
		for m = first, last do
			local n = tonumber(notesPerMeasure[m]) or 0
			notes = notes + n
			if n >= SongPool.StreamThreshold then streams = streams + 1 end
		end
		local size = last - first + 1
		local v = math.min(31, floor(notes / size + 0.5))
		if streams * 2 > size then v = v + 32 end
		out[j] = SHAPE_CHARS:sub(v + 1, v + 1)
	end
	return table.concat(out)
end

-- A shape back as columns: { { notes = 0-31, stream = bool }, ... }.
-- Characters it doesn't know read as empty columns.
SongPool.ShapeOf = function(shape)
	local cols = {}
	if type(shape) ~= "string" then return cols end
	for i = 1, #shape do
		local v = (SHAPE_CHARS:find(shape:sub(i, i), 1, true) or 1) - 1
		cols[i] = { notes = v % 32, stream = v >= 32 }
	end
	return cols
end

-- Build the pool from charts read from the engine:
--   { pack, folder, difficulty, meter, title, artist, bpms = { lo, hi }, length,
--     notesPerMeasure = { n, n, ... } or nil }
-- difficulty is the short name ("Hard", "Challenge", ...). Charts with a
-- skipped difficulty, no meter or a meter below 1 are left out, and so is
-- a second chart with the same id. With maxLength (seconds), longer songs
-- are left out too. scales: { [pack] = "ddr10" or "ddr19" } for packs not
-- on the ITG scale. chartSet: a SongPool.ChartSets id; nil for every slot.
-- Returns the pool, sorted by id.
SongPool.FromCharts = function(charts, maxLength, scales, chartSet)
	local pool, seen = {}, {}
	scales = scales or {}
	local max_length = maxLength
	-- "hardest": each song's highest slot with a usable meter
	local top
	local set = SongPool.ChartSetById[chartSet or "all"]
	if set and set.hardest then
		top = {}
		for _, c in ipairs(charts) do
			local meter, rank = tonumber(c.meter), SongPool.SlotRank[c.difficulty or ""]
			if c.pack and c.folder and rank and meter and meter >= 1 and meter == floor(meter) then
				local key = c.pack .. "/" .. c.folder
				if rank > (top[key] or 0) then top[key] = rank end
			end
		end
	end
	for _, c in ipairs(charts) do
		local meter = tonumber(c.meter)
		if c.pack and c.folder and c.difficulty
		and SongPool.ChartAllowed(chartSet, c.difficulty)
		and not (top and top[c.pack .. "/" .. c.folder] ~= SongPool.SlotRank[c.difficulty])
		and not (max_length and (c.length or 0) > max_length)
		and meter and meter >= 1 and meter == floor(meter) then
			local id = SongPool.MakeId(c.pack, c.folder, c.difficulty)
			if not seen[id] then
				seen[id] = true
				local lo, hi = 0, 0
				if c.bpms then
					lo = c.bpms[1] or 0
					hi = c.bpms[2] or lo
					if hi < lo then lo, hi = hi, lo end
				end
				local record = {
					id = id,
					group = c.pack .. "/" .. c.folder,
					pack = c.pack,
					folder = c.folder,
					difficulty = c.difficulty,
					meter = SongPool.ToITG(scales[c.pack], meter),
					title = c.title or c.folder,
					artist = c.artist or "",
					bpm = floor(hi + 0.5),
					length = floor((c.length or 0) + 0.5),
					stream = SongPool.StreamMeasures(c.notesPerMeasure),
					shape = SongPool.Shape(c.notesPerMeasure),
				}
				if floor(lo + 0.5) ~= record.bpm then record.bpmMin = floor(lo + 0.5) end
				if SongPool.ScaleTables[scales[c.pack]] then
					record.rawMeter, record.scale = meter, scales[c.pack]
				end
				pool[#pool + 1] = record
			end
		end
	end
	table.sort(pool, function(a, b) return a.id < b.id end)
	return pool
end

-- How many charts the pool has at each meter, for checking a pool is big
-- enough. Returns { [meter] = count }.
SongPool.CountByMeter = function(pool)
	local counts = {}
	for _, song in ipairs(pool) do
		counts[song.meter] = (counts[song.meter] or 0) + 1
	end
	return counts
end

-- Fills in stream counts and shapes missing from a saved run's songs
-- (runs saved before they existed), from the installed pool by chart id.
-- Changes the run in place and returns how many songs it filled.
SongPool.FillStream = function(run, pool)
	local by_id = {}
	for _, s in ipairs(pool or {}) do by_id[s.id] = s end
	local filled = 0
	local fill = function(song)
		if type(song) ~= "table" then return end
		local found = by_id[song.id]
		if not found then return end
		local changed = false
		if song.stream == nil and found.stream ~= nil then song.stream, changed = found.stream, true end
		if song.shape == nil and found.shape ~= nil then song.shape, changed = found.shape, true end
		if changed then filled = filled + 1 end
	end
	for _, node in pairs((run.map and run.map.nodes) or {}) do fill(node.song) end
	for _, player in pairs(run.players or {}) do
		for _, song in pairs(player.songOverrides or {}) do fill(song) end
		if player.dialSong then fill(player.dialSong.song) end
	end
	return filled
end

Roguelike.SongPool = SongPool
