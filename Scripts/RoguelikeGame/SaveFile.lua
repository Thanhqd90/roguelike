-- -----------------------------------------------------------------------
-- Roguelike game layer: the save file
--
-- One run per profile, saved as JSON (see Save.lua) to
-- <profile folder>/Roguelike/run.json. A player without a saved profile
-- (a guest) has nowhere to save, so their run lives only in memory.
--
-- Engine layer: calls PROFILEMAN and RageFile, so it isn't loaded by the
-- tests.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}
Roguelike.Game = Roguelike.Game or {}

local SaveFile = {}

local SLOTS = { PlayerNumber_P1 = "ProfileSlot_Player1", PlayerNumber_P2 = "ProfileSlot_Player2" }

-- The save file's path for a player (PLAYER_1 or PLAYER_2), or nil if
-- they have no saved profile.
SaveFile.Path = function(player)
	if not PROFILEMAN:IsPersistentProfile(player) then return nil end
	local dir = PROFILEMAN:GetProfileDir(SLOTS[player])
	if not dir or dir == "" then return nil end
	return dir .. "Roguelike/run.json"
end

local read_text = function(path)
	local f = RageFileUtil.CreateRageFile()
	local text
	if f:Open(path, 1) then
		text = f:Read()
		f:Close()
	end
	f:destroy()
	return text
end

local write_text = function(path, text)
	local f = RageFileUtil.CreateRageFile()
	local ok = false
	if f:Open(path, 2) then
		f:Write(text)
		f:Close()
		ok = true
	end
	f:destroy()
	return ok
end

-- Save a run. Returns true, or false and a reason.
SaveFile.Write = function(player, run)
	local path = SaveFile.Path(player)
	if not path then return false, "no profile" end
	-- what the run has seen joins the profile's collection, and the songs
	-- it finished join the lifetime totals, first, so the run saves with
	-- them marked as merged (Collection.lua, Lifetime.lua)
	if Roguelike.Collection.Pending(run) or Roguelike.Lifetime.Pending(run) then
		local progress = SaveFile.Progress(player)
		local seen = Roguelike.Collection.Merge(progress, run)
		local played = Roguelike.Lifetime.Merge(progress, run)
		if seen or played then SaveFile.WriteProgress(player, progress) end
	end
	if not write_text(path, Roguelike.Save.Write(run)) then
		Warn("Roguelike: couldn't write " .. path)
		return false, "couldn't write"
	end
	return true
end

-- The saved run for a player, or nil and a reason ("no profile",
-- "no save", or why the file couldn't be read).
SaveFile.Read = function(player)
	local path = SaveFile.Path(player)
	if not path then return nil, "no profile" end
	if not FILEMAN:DoesFileExist(path) then return nil, "no save" end
	local text = read_text(path)
	if not text or text == "" then return nil, "no save" end
	local run, reason = Roguelike.Save.Read(text)
	if not run then Warn("Roguelike: couldn't read " .. path .. ": " .. tostring(reason)) end
	return run, reason
end

-- Remove a finished run's save, so Continue no longer offers it.
SaveFile.Clear = function(player)
	local path = SaveFile.Path(player)
	if not path then return end
	write_text(path, "")
end

-- -----------------------------------------------------------------------
-- achievement progress, in Roguelike/progress.json

local progress_path = function(player)
	local path = SaveFile.Path(player)
	return path and path:gsub("run%.json$", "progress.json") or nil
end

local settings_path = function(player)
	local path = SaveFile.Path(player)
	return path and path:gsub("run%.json$", "settings.json") or nil
end

-- The settings file: { folders = choice, style = "full" or "songs",
-- band = { floor, ceiling } }, or an empty table when there's none.
local read_settings = function(player)
	local path = settings_path(player)
	if not path or not FILEMAN:DoesFileExist(path) then return {} end
	local text = read_text(path)
	local ok, settings = pcall(function() return text and text ~= "" and Roguelike.Save.Decode(text) or nil end)
	return (ok and type(settings) == "table") and settings or {}
end

-- Changes one setting and keeps the rest. Returns true, or false for a
-- guest or a failed write.
local write_setting = function(player, key, value)
	local path = settings_path(player)
	if not path then return false end
	local settings = read_settings(player)
	settings[key] = value
	if not write_text(path, Roguelike.Save.Encode(settings)) then
		Warn("Roguelike: couldn't write " .. path)
		return false
	end
	return true
end

-- The player's song folder choice (see Folders.lua); the default for a
-- new profile or a guest.
SaveFile.Folders = function(player)
	return Roguelike.Folders.Normalize(read_settings(player).folders)
end

-- Returns true, or false for a guest or a failed write. A guest's choice
-- lasts while the game runs (see Session.Folders).
SaveFile.WriteFolders = function(player, choice)
	return write_setting(player, "folders", choice)
end

-- -----------------------------------------------------------------------
-- song lists (SongLists.lua): one text file each in the profile's
-- Roguelike/lists folder. A guest has none.

local list_dir = function(player)
	local path = SaveFile.Path(player)
	return path and (path:gsub("run%.json$", "lists/")) or nil
end
local list_path = function(player, name)
	local dir = list_dir(player)
	return dir and (dir .. name .. Roguelike.SongLists.Extension) or nil
end

-- The player's song lists, sorted by name (ignoring case): { { name,
-- ids, joins }, ... } (joins: SongLists.Parse). Files whose names aren't safe list names are skipped.
SaveFile.Lists = function(player)
	local dir = list_dir(player)
	local out = {}
	if not dir then return out end
	local SongLists = Roguelike.SongLists
	for file in ivalues(FILEMAN:GetDirListing(dir .. "*" .. SongLists.Extension, false, false) or {}) do
		local name = file:gsub("%.[Tt][Xx][Tt]$", "")
		if SongLists.SafeName(name) == name then
			local ids, deleted, joins = SongLists.Parse(read_text(dir .. file))
			if not deleted then out[#out + 1] = { name = name, ids = ids, joins = joins } end
		end
	end
	table.sort(out, function(a, b) return a.name:lower() < b.name:lower() end)
	return out
end

-- One list's chart ids and joins, or nil if there's no such list.
SaveFile.ListIds = function(player, name)
	for _, list in ipairs(SaveFile.Lists(player)) do
		if list.name:lower() == tostring(name):lower() then return list.ids, list.joins end
	end
	return nil
end

-- Save a list. joins: charts that are another choice for the stage above.
-- Returns true, or false for a guest or a failed write.
SaveFile.WriteList = function(player, name, ids, joins)
	local path = list_path(player, name)
	return path ~= nil and write_text(path, Roguelike.SongLists.Encode(name, ids, joins))
end

-- The engine can't delete files, so a deleted list is marked as one.
SaveFile.DeleteList = function(player, name)
	local path = list_path(player, name)
	return path ~= nil and write_text(path, Roguelike.SongLists.DeletedText)
end

-- The style picked last on the style screen: "full" (Roguelike) or
-- "songs" (Song Path); full for a new profile.
SaveFile.Style = function(player)
	return read_settings(player).style == "songs" and "songs" or "full"
end

SaveFile.WriteStyle = function(player, style)
	return write_setting(player, "style", style == "songs" and "songs" or "full")
end

-- The band of the player's last new run, { floor = n, ceiling = n }, or
-- nil before their first; the daily run on the main menu uses it.
SaveFile.Band = function(player)
	local band = read_settings(player).band
	if type(band) ~= "table" or type(band.floor) ~= "number" or type(band.ceiling) ~= "number" then return nil end
	return { floor = band.floor, ceiling = band.ceiling }
end

SaveFile.WriteBand = function(player, floor, ceiling)
	return write_setting(player, "band", { floor = floor, ceiling = ceiling })
end

-- The first-run tips the player has seen (Hints.lua): { map = true, ... }.
SaveFile.Hints = function(player)
	local hints = read_settings(player).hints
	return type(hints) == "table" and hints or {}
end
SaveFile.WriteHints = function(player, seen)
	return write_setting(player, "hints", seen)
end

-- The player's achievement progress (see Achievements.lua); an empty
-- record for a new profile or a guest.
SaveFile.Progress = function(player)
	local path = progress_path(player)
	if not path or not FILEMAN:DoesFileExist(path) then return Roguelike.Achievements.NewProgress() end
	local text = read_text(path)
	local progress = text and text ~= "" and Roguelike.Save.Decode(text) or nil
	return Roguelike.Achievements.Normalize(progress)
end

-- Returns true, or false for a guest or a failed write.
SaveFile.WriteProgress = function(player, progress)
	local path = progress_path(player)
	if not path then return false end
	if not write_text(path, Roguelike.Save.Encode(progress)) then
		Warn("Roguelike: couldn't write " .. path)
		return false
	end
	return true
end

-- Add a finished run to the achievement progress, once per run. Returns
-- the ids it earned (kept on the run, so the summary can show them again).
SaveFile.RecordAchievements = function(player, run, pn, date)
	if run.achievements then return run.achievements end
	if not SaveFile.Path(player) then return {} end
	local progress = SaveFile.Progress(player)
	-- every Roguelike run adds to the collection, seeded ones too
	Roguelike.Collection.Record(progress, run, pn)
	-- every run adds to the lifetime totals, in both modes; tiers reached
	-- since the last summary are kept on the run for its popups
	Roguelike.Lifetime.Merge(progress, run)
	run.tiersReached = Roguelike.Lifetime.Announce(progress)
	local earned = Roguelike.Achievements.Record(progress, run, pn, date)
	if not SaveFile.WriteProgress(player, progress) then return {} end
	run.achievements = earned
	SaveFile.Write(player, run)
	return earned
end

-- -----------------------------------------------------------------------
-- run history: finished runs, newest first, in Roguelike/history.json

local history_path = function(player)
	local path = SaveFile.Path(player)
	return path and path:gsub("run%.json$", "history.json") or nil
end

-- The player's finished runs, newest first; an empty list if there are none.
SaveFile.History = function(player)
	local path = history_path(player)
	if not path or not FILEMAN:DoesFileExist(path) then return {} end
	local text = read_text(path)
	if not text or text == "" then return {} end
	local list, reason = Roguelike.Save.Decode(text)
	if type(list) ~= "table" then
		Warn("Roguelike: couldn't read " .. path .. ": " .. tostring(reason))
		return {}
	end
	return list
end

-- Add a finished run to the history, once: the run is marked so showing
-- its summary again doesn't add it twice. Returns true if it's in the
-- history (now or before), false for a guest or a failed write.
SaveFile.AddToHistory = function(player, run, entry)
	if run.inHistory then return true end
	local path = history_path(player)
	if not path then return false end
	local list = Roguelike.SummaryView.AddToHistory(SaveFile.History(player), entry)
	if not write_text(path, Roguelike.Save.Encode(list)) then
		Warn("Roguelike: couldn't write " .. path)
		return false
	end
	run.inHistory = true
	SaveFile.Write(player, run)
	return true
end

Roguelike.Game.SaveFile = SaveFile
