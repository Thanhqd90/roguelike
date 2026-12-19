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

-- The pool for a song list version. Returns the pool and a list of the
-- list's packs that aren't installed.
-- Songs.Pool's result, read once per version while the game runs (the
-- song list doesn't change without a restart).
local cache = {}
Songs.Cached = function(version)
	if not cache[version] then cache[version] = { Songs.Pool(version) } end
	return cache[version][1], cache[version][2]
end

Songs.Pool = function(version)
	local SongPool = Roguelike.SongPool
	local installed = {}
	for group in ivalues(SONGMAN:GetSongGroupNames()) do installed[group] = true end

	local charts, missing = {}, {}
	-- notes per measure come from the engine's cached chart data, cheap
	-- enough to read for every chart (Simply Love reads it on every wheel move)
	local pn = GAMESTATE:GetMasterPlayerNumber() or PLAYER_1
	for pack in ivalues(SongPool.Packs(version)) do
		if not installed[pack] then
			missing[#missing + 1] = pack
		else
			for song in ivalues(SONGMAN:GetSongsInGroup(pack)) do
				local bpms = song:GetDisplayBpms()
				for steps in ivalues(song:GetStepsByStepsType(STEPS_TYPE)) do
					charts[#charts + 1] = {
						pack = pack,
						folder = folder_of(song),
						difficulty = ToEnumShortString(steps:GetDifficulty()),
						meter = steps:GetMeter(),
						title = song:GetDisplayMainTitle(),
						artist = song:GetDisplayArtist(),
						bpms = { bpms[1], bpms[2] },
						length = song:MusicLengthSeconds(),
						notesPerMeasure = steps.GetNotesPerMeasure and steps:GetNotesPerMeasure(pn) or nil,
					}
				end
			end
		end
	end
	return SongPool.FromCharts(charts, version), missing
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
