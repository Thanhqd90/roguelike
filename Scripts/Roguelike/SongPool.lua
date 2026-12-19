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

local floor = math.floor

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

-- Build the pool from charts read from the engine:
--   { pack, folder, difficulty, meter, title, artist, bpms = { lo, hi }, length,
--     notesPerMeasure = { n, n, ... } or nil }
-- difficulty is the short name ("Hard", "Challenge", ...). Charts with a
-- skipped difficulty, no meter or a meter below 1 are left out, and so is
-- a second chart with the same id. With a song list version, songs longer
-- than its MaxLength are left out too. Returns the pool, sorted by id.
SongPool.FromCharts = function(charts, version)
	local pool, seen = {}, {}
	local max_length = version and SongPool.MaxLength[version]
	for _, c in ipairs(charts) do
		local meter = tonumber(c.meter)
		if c.pack and c.folder and c.difficulty
		and not SongPool.SkipDifficulties[c.difficulty]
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
					meter = meter,
					title = c.title or c.folder,
					artist = c.artist or "",
					bpm = floor(hi + 0.5),
					length = floor((c.length or 0) + 0.5),
					stream = SongPool.StreamMeasures(c.notesPerMeasure),
				}
				if floor(lo + 0.5) ~= record.bpm then record.bpmMin = floor(lo + 0.5) end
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

-- Fills in stream counts missing from a saved run's songs (runs saved
-- before stream counts existed), from the installed pool by chart id.
-- Changes the run in place and returns how many songs it filled.
SongPool.FillStream = function(run, pool)
	local by_id = {}
	for _, s in ipairs(pool or {}) do by_id[s.id] = s end
	local filled = 0
	local fill = function(song)
		if type(song) ~= "table" or song.stream ~= nil then return end
		local found = by_id[song.id]
		if found and found.stream ~= nil then
			song.stream = found.stream
			filled = filled + 1
		end
	end
	for _, node in pairs((run.map and run.map.nodes) or {}) do fill(node.song) end
	for _, player in pairs(run.players or {}) do
		for _, song in pairs(player.songOverrides or {}) do fill(song) end
		if player.dialSong then fill(player.dialSong.song) end
	end
	return filled
end

Roguelike.SongPool = SongPool
