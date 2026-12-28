-- -----------------------------------------------------------------------
-- Roguelike game layer: songs
--
-- Reads the run's packs from the engine into a song pool (see
-- SongPool.lua for what a pool record holds), and finds a pool record's
-- song and chart again when it's time to play it.
--
-- Engine layer: calls SONGMAN, so it isn't loaded by the tests.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}
Roguelike.Game = Roguelike.Game or {}

local Songs = {}

local STEPS_TYPE = "StepsType_Dance_Single"

local folder_of = function(song)
	-- GetSongDir() is "/Songs/Pack/Folder/"
	return song:GetSongDir():match("([^/]+)/?$")
end

-- The installed song folders, sorted by name (ignoring case).
Songs.Installed = function()
	local names = {}
	for group in ivalues(SONGMAN:GetSongGroupNames()) do names[#names + 1] = group end
	table.sort(names, function(a, b) return a:lower() < b:lower() end)
	return names
end

-- For the folder screen: { [folder] = { { length = seconds, slots =
-- { [difficulty] = true } }, ... } } for the songs with singles charts, so
-- it can count songs by length and chart set (Folders.CountWithin).
-- Cheap: no chart data is read.
Songs.FolderLengths = function(installed)
	local out = {}
	for _, group in ipairs(installed) do
		local lengths = {}
		for song in ivalues(SONGMAN:GetSongsInGroup(group)) do
			local steps = song:GetStepsByStepsType(STEPS_TYPE)
			if #steps > 0 then
				local slots = {}
				for s in ivalues(steps) do slots[ToEnumShortString(s:GetDifficulty())] = true end
				lengths[#lengths + 1] = { length = math.floor(song:MusicLengthSeconds() + 0.5), slots = slots }
			end
		end
		out[group] = lengths
	end
	return out
end

-- The pool for a pool spec (see Folders.lua: { version, packs, maxLength }).
-- Returns the pool and a list of the spec's packs that aren't installed.
-- Songs.Pool's result, read once per spec while the game runs (songs
-- don't change without a restart).
local cache = {}
Songs.Cached = function(spec)
	local key = Roguelike.Folders.Key(spec)
	if not cache[key] then cache[key] = { Songs.Pool(spec) } end
	return cache[key][1], cache[key][2]
end

Songs.Pool = function(spec)
	local SongPool = Roguelike.SongPool
	local installed = {}
	for group in ivalues(SONGMAN:GetSongGroupNames()) do installed[group] = true end

	-- a song list: only its charts
	local only = spec.ids and Roguelike.SongLists.Set(spec.ids) or nil
	local charts, missing = {}, {}
	-- notes per measure come from the engine's cached chart data, cheap
	-- enough to read for every chart (Simply Love reads it on every wheel move)
	local pn = GAMESTATE:GetMasterPlayerNumber() or PLAYER_1
	for pack in ivalues(spec.packs) do
		if not installed[pack] then
			missing[#missing + 1] = pack
		else
			for song in ivalues(SONGMAN:GetSongsInGroup(pack)) do
				local bpms = song:GetDisplayBpms()
				local folder = folder_of(song)
				for steps in ivalues(song:GetStepsByStepsType(STEPS_TYPE)) do
					local difficulty = ToEnumShortString(steps:GetDifficulty())
					if not only or only[SongPool.MakeId(pack, folder, difficulty)] then
					charts[#charts + 1] = {
						pack = pack,
						folder = folder,
						difficulty = difficulty,
						meter = steps:GetMeter(),
						title = SongPool.ShownName(song:GetDisplayMainTitle(), song.GetTranslitMainTitle and song:GetTranslitMainTitle()),
						artist = SongPool.ShownName(song:GetDisplayArtist(), song.GetTranslitArtist and song:GetTranslitArtist()),
						bpms = { bpms[1], bpms[2] },
						length = song:MusicLengthSeconds(),
						notesPerMeasure = steps.GetNotesPerMeasure and steps:GetNotesPerMeasure(pn) or nil,
					}
					end
				end
			end
		end
	end
	return SongPool.FromCharts(charts, spec.maxLength, spec.scales, spec.charts), missing
end

-- Every installed song with singles charts, for the song list builder
-- and for counting a list's charts (see SongLists.lua for the catalog).
-- Read once while the game runs; no chart data is read.
local catalog = nil
Songs.Catalog = function()
	if catalog then return catalog end
	local SongPool = Roguelike.SongPool
	catalog = { folders = Songs.Installed(), songs = {} }
	for _, group in ipairs(catalog.folders) do
		local list = {}
		for song in ivalues(SONGMAN:GetSongsInGroup(group)) do
			local charts = {}
			for steps in ivalues(song:GetStepsByStepsType(STEPS_TYPE)) do
				local d = ToEnumShortString(steps:GetDifficulty())
				if SongPool.SlotRank[d] and steps:GetMeter() >= 1 then
					charts[#charts + 1] = { difficulty = d, meter = steps:GetMeter() }
				end
			end
			if #charts > 0 then
				table.sort(charts, function(a, b) return SongPool.SlotRank[a.difficulty] < SongPool.SlotRank[b.difficulty] end)
				list[#list + 1] = { dir = folder_of(song), title = SongPool.ShownName(song:GetDisplayMainTitle(), song.GetTranslitMainTitle and song:GetTranslitMainTitle()),
					length = math.floor(song:MusicLengthSeconds() + 0.5), charts = charts }
			end
		end
		table.sort(list, function(a, b) return a.title:lower() < b.title:lower() end)
		catalog.songs[group] = list
	end
	return catalog
end

-- The engine's Song and Steps for a pool record's id, or nil and a reason.
Songs.Find = function(id)
	local pack, folder, difficulty = Roguelike.SongPool.ParseId(id)
	if not pack then return nil, "bad id " .. tostring(id) end
	local song = SONGMAN:FindSong(pack .. "/" .. folder)
	if not song then return nil, "song not found: " .. pack .. "/" .. folder end
	local steps = song:GetOneSteps(STEPS_TYPE, "Difficulty_" .. difficulty)
	if not steps then return nil, "chart not found: " .. id end
	return song, steps
end

Roguelike.Game.Songs = Songs
