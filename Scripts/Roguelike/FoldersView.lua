-- -----------------------------------------------------------------------
-- Roguelike: the song folders screen, reached from run setup's Songs row.
--
-- Rows, top to bottom:
--   length     Max length: 2:20, 3:00 or Any; Left, Right or Start change it
--   charts     which chart slots runs use: All charts, Expert only, Hard +
--              Expert, Hard only, Medium and up; Left, Right or Start
--              change it
--   starter    the starter song list
--   all        every installed folder; uncheck folders below to leave
--              them out (folders installed later join automatically).
--              Start here turns every folder back on.
--   list:*     each of the player's song lists (SongLists.lua) with its
--              chart count; Start uses it, Left or Right edits it. Start
--              on the list in use switches it between a pool (runs draw
--              from it) and a setlist (runs play it in order, one chart a
--              stage; such runs don't count toward achievements)
--   new        New song list: Start makes one and opens the builder
--              (song lists and New are left out for a guest)
--   folder:*   each installed folder with a checkbox and its song count;
--              Start turns it on or off. Checking folders from the
--              starter list or after a pick makes a pick of just those.
--              Left and Right change its rating scale (ITG, DDR 1-10,
--              DDR 1-19), so runs can mix folders rated differently.
--
-- Up and Down move (the list scrolls), Back goes back to run setup with
-- the choice. Song lists ignore Max length and Charts: they have their
-- own charts. The screen saves the choice to the profile.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local FoldersView = {}

-- rows shown at once; the list scrolls past that
FoldersView.Visible = 10

local copy = function(choice)
	local out = { mode = choice.mode, include = {}, exclude = {}, maxLength = choice.maxLength, scales = {},
		charts = choice.charts or "all", list = choice.list, setlist = choice.setlist }
	for k in pairs(choice.include) do out.include[k] = true end
	for k in pairs(choice.exclude) do out.exclude[k] = true end
	for k, v in pairs(choice.scales or {}) do out.scales[k] = v end
	return out
end

-- choice: from Folders.Normalize. installed: the installed folder names,
-- sorted. lengths: { [folder] = { song, ... } }, songs with singles charts
-- only, each a length in seconds or { length, slots } (see CountWithin).
-- lists: the player's song lists, { { name, count }, ... } sorted, or nil
-- for a guest (no lists).
FoldersView.New = function(choice, installed, lengths, lists)
	return { choice = copy(choice), installed = installed, lengths = lengths or {}, lists = lists,
		index = 1, top = 1 }
end

FoldersView.Rows = function(view)
	local rows = { "length", "charts", "starter", "all" }
	if view.lists then
		for _, list in ipairs(view.lists) do rows[#rows + 1] = "list:" .. list.name end
		rows[#rows + 1] = "new"
	end
	for _, name in ipairs(view.installed) do rows[#rows + 1] = "folder:" .. name end
	return rows
end

local folder_of = function(row) return row:match("^folder:(.+)$") end
local list_of = function(row) return row:match("^list:(.+)$") end

local list_count = function(view, name)
	for _, list in ipairs(view.lists or {}) do
		if list.name == name then return list.count end
	end
	return 0
end

local plural = function(n, word) return n .. " " .. word .. (n == 1 and "" or "s") end

-- Songs within the length limit in one folder.
FoldersView.Songs = function(view, name)
	return Roguelike.Folders.CountWithin(view.lengths[name], view.choice.maxLength, view.choice.charts)
end

-- Songs within the length limit in every folder the choice uses.
FoldersView.Total = function(view)
	local n = 0
	for _, name in ipairs(Roguelike.Folders.Packs(view.choice, view.installed)) do
		n = n + FoldersView.Songs(view, name)
	end
	return n
end

-- What row i shows: { kind, label, value, desc, on, selected, scale }
--   kind:  "length", "charts", "mode" (starter, all), "list", "new" or
--          "folder"
--   on:    the mode is chosen, or the folder is in
--   scale: folders only, the rating scale's name, e.g. "DDR 1-10"
FoldersView.Row = function(view, i)
	local Folders = Roguelike.Folders
	local row = FoldersView.Rows(view)[i]
	if not row then return nil end
	local choice = view.choice
	local out = { selected = view.index == i }
	if row == "length" then
		out.kind, out.label = "length", "Max length"
		out.value = Folders.LengthLabel(choice.maxLength)
		out.desc = choice.mode == "list" and "Song lists don't use it" or "Longer songs make longer runs"
	elseif row == "charts" then
		out.kind, out.label = "charts", "Charts"
		out.value = Folders.ChartsLabel(choice.charts, Folders.ChoiceNaming(choice, view.installed))
		out.desc = choice.mode == "list" and "Song lists don't use it"
			or choice.charts == "all" and "Every slot but Edit"
			or choice.charts == "hardest" and "Each song's top chart"
			or "Other slots are left out"
	elseif row == "starter" then
		out.kind, out.label = "mode", "Starter list"
		out.on = choice.mode == "starter"
		out.desc = "Club Fantastic, what every tester has"
	elseif row == "all" then
		out.kind, out.label = "mode", "All folders"
		out.on = choice.mode == "all"
		out.desc = choice.mode == "all" and "Uncheck folders to leave them out"
			or plural(#view.installed, "folder")
	elseif list_of(row) then
		local name = list_of(row)
		out.kind, out.label = "list", name
		out.on = choice.mode == "list" and choice.list == name
		out.desc = plural(list_count(view, name), "chart")
			.. (out.on and (choice.setlist and " \194\183 setlist" or " \194\183 pool") or "")
			.. (out.selected and " \194\183 Right: edit" or "")
	elseif row == "new" then
		out.kind, out.label = "new", "New song list"
		out.desc = "Pick songs and charts"
	else
		local name = folder_of(row)
		out.kind, out.label = "folder", name
		out.on = Folders.IsOn(choice, name)
		out.scale = Roguelike.SongPool.ScaleNames[Folders.Scale(choice, name)]
		local n = FoldersView.Songs(view, name)
		out.desc = n > 0 and plural(n, "song")
			or (choice.charts ~= "all" and ("No " .. Folders.ChartsLabel(choice.charts, Folders.ChoiceNaming(choice, view.installed)) .. " songs")
				or ("No songs up to " .. Folders.LengthLabel(choice.maxLength)))
	end
	return out
end

-- The line under the list: the choice and how many songs it has.
FoldersView.Status = function(view)
	local Folders = Roguelike.Folders
	if view.choice.mode == "list" then
		local n = list_count(view, view.choice.list)
		local text = Folders.Summary(view.choice, view.installed) .. ": " .. plural(n, "chart")
		if n == 0 then return text .. ". Right on it to add charts.", true end
		if view.choice.setlist then
			return text .. ", played in order, stage by stage. Doesn't count for achievements. Start again: pool.", false
		end
		return text .. ". Start again to play it in order as a setlist.", false
	end
	local total = FoldersView.Total(view)
	local text = Folders.Summary(view.choice, view.installed) .. ": " .. plural(total, "song")
		.. " up to " .. Folders.LengthLabel(view.choice.maxLength)
		.. (view.choice.charts ~= "all" and (", " .. Folders.ChartsLabel(view.choice.charts, Folders.ChoiceNaming(view.choice, view.installed))) or "")
	if total == 0 then return text .. ". Pick folders with songs.", true end
	return text .. ".", false
end

local keep_visible = function(view)
	if view.index < view.top then view.top = view.index end
	if view.index > view.top + FoldersView.Visible - 1 then view.top = view.index - FoldersView.Visible + 1 end
end

-- button: "Up", "Down", "Left", "Right", "Start" or "Back". Returns
-- { go = "back", choice = choice } when leaving, { go = "edit", name,
-- choice } to open a song list in the builder, { go = "new", choice } to
-- make one, otherwise nil.
FoldersView.Input = function(view, button)
	local Folders = Roguelike.Folders
	local rows = FoldersView.Rows(view)
	local row = rows[view.index]
	if button == "Back" then return { go = "back", choice = view.choice } end
	if button == "Up" or button == "Down" then
		view.index = (view.index - 1 + (button == "Up" and -1 or 1)) % #rows + 1
		keep_visible(view)
	elseif row == "length" and (button == "Left" or button == "Right" or button == "Start") then
		Folders.CycleLength(view.choice, button == "Left" and -1 or 1)
	elseif row == "charts" and (button == "Left" or button == "Right" or button == "Start") then
		Folders.CycleCharts(view.choice, button == "Left" and -1 or 1)
	elseif list_of(row) and (button == "Left" or button == "Right") then
		return { go = "edit", name = list_of(row), choice = view.choice }
	elseif row == "new" and button == "Start" then
		return { go = "new", choice = view.choice }
	elseif list_of(row) and button == "Start" then
		if view.choice.mode == "list" and view.choice.list == list_of(row) then
			Folders.ToggleSetlist(view.choice)
		else
			Folders.SetMode(view.choice, "list", list_of(row))
		end
	elseif folder_of(row) and (button == "Left" or button == "Right") then
		Folders.CycleScale(view.choice, folder_of(row), button == "Left" and -1 or 1)
	elseif button == "Start" then
		if row == "starter" then
			Folders.SetMode(view.choice, "starter")
		elseif row == "all" then
			-- every folder again, even after unchecking some
			Folders.SetMode(view.choice, "all")
		else
			Folders.Toggle(view.choice, folder_of(row), view.installed)
		end
	end
	return nil
end

Roguelike.FoldersView = FoldersView
return FoldersView
