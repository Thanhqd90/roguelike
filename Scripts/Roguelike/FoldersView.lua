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
--   folder:*   each installed folder with a checkbox and its song count;
--              Start turns it on or off. Checking folders from the
--              starter list or after a pick makes a pick of just those.
--              Left and Right change its rating scale (ITG, DDR 1-10,
--              DDR 1-19), so runs can mix folders rated differently.
--
-- Up and Down move (the list scrolls), Back goes back to run setup with
-- the choice. The screen saves the choice to the profile.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local FoldersView = {}

-- rows shown at once; the list scrolls past that
FoldersView.Visible = 10

local copy = function(choice)
	local out = { mode = choice.mode, include = {}, exclude = {}, maxLength = choice.maxLength, scales = {},
		charts = choice.charts or "all" }
	for k in pairs(choice.include) do out.include[k] = true end
	for k in pairs(choice.exclude) do out.exclude[k] = true end
	for k, v in pairs(choice.scales or {}) do out.scales[k] = v end
	return out
end

-- choice: from Folders.Normalize. installed: the installed folder names,
-- sorted. lengths: { [folder] = { song, ... } }, songs with singles charts
-- only, each a length in seconds or { length, slots } (see CountWithin).
FoldersView.New = function(choice, installed, lengths)
	return { choice = copy(choice), installed = installed, lengths = lengths or {}, index = 1, top = 1 }
end

FoldersView.Rows = function(view)
	local rows = { "length", "charts", "starter", "all" }
	for _, name in ipairs(view.installed) do rows[#rows + 1] = "folder:" .. name end
	return rows
end

local folder_of = function(row) return row:match("^folder:(.+)$") end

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
--   kind:  "length", "charts", "mode" (starter, all) or "folder"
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
		out.desc = "Longer songs make longer runs"
	elseif row == "charts" then
		out.kind, out.label = "charts", "Charts"
		out.value = Folders.ChartsLabel(choice.charts, Folders.ChoiceNaming(choice, view.installed))
		out.desc = choice.charts == "all" and "Every slot but Edit"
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
-- { go = "back", choice = choice } when leaving, otherwise nil.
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
