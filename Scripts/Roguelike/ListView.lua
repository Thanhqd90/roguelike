-- -----------------------------------------------------------------------
-- Roguelike: the song list builder, reached from the song folders
-- screen (a list's row, or New song list).
--
-- Three levels:
--   folders   Name (Start renames the list), Delete list (Start twice),
--             Setlist order (Start opens it), then every installed
--             folder with how many of its charts are on the list; Start
--             opens a folder
--   stages    the list's charts in order, grouped into setlist stages.
--             Start on a chart makes it another choice for the stage
--             above (or its own stage again); Left and Right move it
--             earlier or later. Back goes back to folders.
--   songs     one folder: Whole folder (Start adds every chart, or takes
--             them all off when they're all on), then its songs. Each
--             song row shows chips: ALL, then each chart with its meter.
--             Left and Right pick a chip, Start puts it on or takes it
--             off (ALL does the whole song). Back goes back to folders.
--
-- Back from the folders level leaves with the list. The engine layer
-- saves it, and does the renaming and deleting.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local ListView = {}

-- rows shown at once; the list scrolls past that
ListView.Visible = 10

-- a chart chip's short slot name, ITG names
ListView.SlotNames = { Beginner = "BEG", Easy = "EASY", Medium = "MED", Hard = "HARD", Challenge = "EXP" }

local plural = function(n, word) return n .. " " .. word .. (n == 1 and "" or "s") end

-- name: the list's name. ids: its chart ids. catalog: see SongLists.lua.
-- names: every list's name, this one's included, for renaming.
-- options: { band = { floor, ceiling }, scales = { [pack] = scale },
--   joins = { [id] = true }: charts that are another choice for the
--   stage above (SongLists.Stages) }
ListView.New = function(name, ids, catalog, names, options)
	options = options or {}
	return {
		name = name, set = Roguelike.SongLists.Set(ids), catalog = catalog, names = names or { name },
		-- the charts in the order they were added: a setlist's order
		order = { unpack(ids or {}) },
		joins = Roguelike.SongLists.Joined(ids, options.joins),
		band = options.band, scales = options.scales or {},
		level = "folders", folder = nil,
		index = 1, top = 1, chip = 0,
		-- where the folders level was, to come back to
		folderIndex = 1, folderTop = 1,
		confirm = nil, message = nil,
	}
end

local songs_of = function(view, pack)
	return (view.catalog.songs and view.catalog.songs[pack]) or {}
end

local id_of = function(pack, song, chart)
	return Roguelike.SongPool.MakeId(pack, song.dir, chart.difficulty)
end

-- id -> { title, chart = "HARD 9" } for every chart in the catalog
local chart_info = function(view)
	if view.info then return view.info end
	local info = {}
	for pack, songs in pairs(view.catalog.songs or {}) do
		for _, song in ipairs(songs) do
			for _, chart in ipairs(song.charts) do
				info[id_of(pack, song, chart)] = { title = song.title,
					chart = (ListView.SlotNames[chart.difficulty] or chart.difficulty) .. " " .. chart.meter }
			end
		end
	end
	view.info = info
	return info
end

ListView.Rows = function(view)
	if view.level == "stages" then
		local rows = {}
		for k = 1, #ListView.Ids(view) do rows[k] = "chart:" .. k end
		return rows
	end
	if view.level == "songs" then
		local rows = { "folder" }
		for i = 1, #songs_of(view, view.folder) do rows[#rows + 1] = "song:" .. i end
		return rows
	end
	local rows = { "name", "delete", "order" }
	for _, pack in ipairs(view.catalog.folders or {}) do rows[#rows + 1] = "pack:" .. pack end
	return rows
end

-- On and total charts: of one song, or of a whole folder.
local song_counts = function(view, pack, song)
	local on = 0
	for _, chart in ipairs(song.charts) do
		if view.set[id_of(pack, song, chart)] then on = on + 1 end
	end
	return on, #song.charts
end
ListView.FolderCounts = function(view, pack)
	local on, total = 0, 0
	for _, song in ipairs(songs_of(view, pack)) do
		local a, b = song_counts(view, pack, song)
		on, total = on + a, total + b
	end
	return on, total
end

-- What row i shows: { kind, label, value, desc, on, warn, selected,
-- chips = { { label, on, selected }, ... } for songs, indent (a chart
-- that's another choice for the stage above) }
--   kind: "name", "delete", "order", "pack", "folder" (the whole
--   folder), "song" or "chart" (in the setlist order)
ListView.Row = function(view, i)
	local row = ListView.Rows(view)[i]
	if not row then return nil end
	local out = { selected = view.index == i }
	if row == "name" then
		out.kind, out.label, out.value = "name", "Name", view.name
		out.desc = "Start to rename"
	elseif row == "delete" then
		out.kind, out.label = "delete", "Delete list"
		out.warn = view.confirm == "delete"
		out.desc = out.warn and "Start again to delete it" or "Start twice"
	elseif row == "order" then
		local ids = ListView.Ids(view)
		out.kind, out.label = "order", "Setlist order"
		out.desc = #ids == 0 and "No charts yet"
			or (plural(#ListView.Stages(view), "stage") .. " \194\183 " .. plural(#ids, "chart"))
	elseif row:match("^chart:") then
		local k = tonumber(row:match("^chart:(%d+)$"))
		local id = ListView.Ids(view)[k]
		local info = chart_info(view)[id]
		local stage, first = ListView.StageOf(view, k)
		out.kind = "chart"
		out.indent = not first
		out.label = (first and (stage .. ". ") or "+ ") .. (info and info.title or id)
		out.desc = info and info.chart or "not installed"
		out.warn = info == nil
	elseif row == "folder" then
		local on, total = ListView.FolderCounts(view, view.folder)
		out.kind, out.label = "folder", "Whole folder"
		out.on = total > 0 and on == total
		out.desc = out.on and "Start takes every chart off" or ("Start adds all " .. plural(total, "chart"))
	elseif row:match("^pack:") then
		local pack = row:match("^pack:(.+)$")
		local on, total = ListView.FolderCounts(view, pack)
		out.kind, out.label = "pack", pack
		out.on = on > 0
		out.desc = on > 0 and (on .. " of " .. plural(total, "chart")) or plural(#songs_of(view, pack), "song")
	else
		local song = songs_of(view, view.folder)[tonumber(row:match("^song:(%d+)$"))]
		local on, total = song_counts(view, view.folder, song)
		out.kind, out.label = "song", song.title
		out.on = on > 0
		local chip = out.selected and math.min(view.chip, total) or nil
		out.chips = { { label = "ALL", on = total > 0 and on == total, selected = chip == 0 } }
		for k, chart in ipairs(song.charts) do
			out.chips[#out.chips + 1] = {
				label = (ListView.SlotNames[chart.difficulty] or chart.difficulty) .. " " .. chart.meter,
				on = view.set[id_of(view.folder, song, chart)] == true,
				selected = chip == k,
			}
		end
	end
	return out
end

-- The list's chart ids, sorted.
-- The list's charts in the order they were added (a setlist plays them
-- in that order).
ListView.Ids = function(view)
	local out = {}
	for _, id in ipairs(view.order) do
		if view.set[id] then out[#out + 1] = id end
	end
	return out
end

-- The setlist's stages: { { id, ... }, ... } (SongLists.Stages).
ListView.Stages = function(view)
	return Roguelike.SongLists.Stages(ListView.Ids(view), view.joins)
end

-- The joins that take effect, for saving.
ListView.Joins = function(view)
	return Roguelike.SongLists.Joined(ListView.Ids(view), view.joins)
end

-- Chart k's stage number, true if it's the stage's first chart, and the
-- stage's charts.
ListView.StageOf = function(view, k)
	local n = 0
	for s, stage in ipairs(ListView.Stages(view)) do
		if k <= n + #stage then return s, k == n + 1, stage end
		n = n + #stage
	end
	return nil
end

-- In the setlist order: chart k joins the stage above, or starts its own
-- stage again. Returns a reason when it can't.
local toggle_join = function(view, k)
	local SongLists = Roguelike.SongLists
	local ids = ListView.Ids(view)
	local id = ids[k]
	local s, first, stage = ListView.StageOf(view, k)
	if not first then
		view.joins[id] = nil
		return nil
	end
	if s == 1 then return "The first chart always starts stage 1." end
	-- it brings the charts joined after it along
	local _, _, above = ListView.StageOf(view, k - 1)
	if #above + #stage > SongLists.MaxChoices then
		return "A stage offers at most " .. SongLists.MaxChoices .. " charts."
	end
	view.joins[id] = true
	return nil
end

-- In the setlist order: move chart k one place earlier (-1) or later (1).
local move_chart = function(view, k, d)
	local ids = ListView.Ids(view)
	local j = k + d
	if j < 1 or j > #ids then return false end
	ids[k], ids[j] = ids[j], ids[k]
	view.order = ids
	view.joins = Roguelike.SongLists.Joined(ids, view.joins)
	return true
end

-- Put a chart on (added at the end) or take it off.
local set_chart = function(view, id, on)
	if on and not view.set[id] then
		view.set[id] = true
		local order = {}
		for _, other in ipairs(view.order) do if other ~= id then order[#order + 1] = other end end
		order[#order + 1] = id
		view.order = order
		-- back on the list as a stage of its own
		view.joins[id] = nil
	elseif not on then
		view.set[id] = nil
	end
end

-- The line under the rows: the list's size, how many charts are in the
-- band, and whether a run can use it. Returns text, warn.
ListView.Status = function(view)
	local SongLists = Roguelike.SongLists
	local band = view.band
	local count = SongLists.Count(ListView.Ids(view), view.catalog, view.scales, band and band[1], band and band[2])
	local text = view.name .. ": " .. plural(count.total, "chart")
	if count.missing > 0 then text = text .. " (" .. count.missing .. " not installed)" end
	if not band then return text .. ".", count.total == 0 end
	local need = Roguelike.Setup and Roguelike.Setup.MinCharts or 30
	text = text .. " \194\183 " .. count.inBand .. " in your band " .. band[1] .. "-" .. band[2]
	if count.inBand < need then return text .. ", runs need " .. need .. ".", true end
	return text .. ".", false
end

-- Charts on the list by meter, for the help panel: "8: 4  9: 12  10: 14".
ListView.MeterLine = function(view)
	local count = Roguelike.SongLists.Count(ListView.Ids(view), view.catalog, view.scales)
	local meters = {}
	for m in pairs(count.byMeter) do meters[#meters + 1] = m end
	table.sort(meters)
	local parts = {}
	for _, m in ipairs(meters) do parts[#parts + 1] = m .. ": " .. count.byMeter[m] end
	return #parts > 0 and table.concat(parts, "  ") or "No charts yet"
end

local keep_visible = function(view)
	if view.index < view.top then view.top = view.index end
	if view.index > view.top + ListView.Visible - 1 then view.top = view.index - ListView.Visible + 1 end
end

-- every chart of one song, or of a whole folder, on (or off if all are on)
local toggle_all = function(view, pack, songs)
	local all_on, any = true, false
	for _, song in ipairs(songs) do
		for _, chart in ipairs(song.charts) do
			any = true
			if not view.set[id_of(pack, song, chart)] then all_on = false end
		end
	end
	if not any then return end
	for _, song in ipairs(songs) do
		for _, chart in ipairs(song.charts) do set_chart(view, id_of(pack, song, chart), not all_on) end
	end
end

-- button: "Up", "Down", "Left", "Right", "Start" or "Back". Returns
-- { go = "back", name, ids, joins } when leaving, { go = "rename" } to ask for a
-- new name (then ListView.Rename), { go = "delete", name } once Delete
-- is confirmed, otherwise nil.
ListView.Input = function(view, button)
	local rows = ListView.Rows(view)
	local row = rows[view.index]
	local confirming = view.confirm
	view.confirm, view.message = nil, nil
	if button == "Back" then
		if view.level == "stages" then
			view.level = "folders"
			view.index, view.top = view.folderIndex, view.folderTop
			return nil
		end
		if view.level == "songs" then
			view.level, view.folder = "folders", nil
			view.index, view.top = view.folderIndex, view.folderTop
			return nil
		end
		return { go = "back", name = view.name, ids = ListView.Ids(view), joins = ListView.Joins(view) }
	end
	if #rows == 0 then return nil end
	if button == "Up" or button == "Down" then
		view.index = (view.index - 1 + (button == "Up" and -1 or 1)) % #rows + 1
		keep_visible(view)
		return nil
	end
	local chart_k = tonumber(row:match("^chart:(%d+)$") or "")
	if chart_k and (button == "Left" or button == "Right") then
		if move_chart(view, chart_k, button == "Left" and -1 or 1) then
			view.index = chart_k + (button == "Left" and -1 or 1)
			keep_visible(view)
		end
		return nil
	end
	local song_i = row:match("^song:(%d+)$")
	if song_i and (button == "Left" or button == "Right") then
		local song = songs_of(view, view.folder)[tonumber(song_i)]
		local n = #song.charts + 1
		view.chip = (math.min(view.chip, n - 1) + (button == "Left" and -1 or 1)) % n
		return nil
	end
	if button ~= "Start" then return nil end
	if row == "name" then return { go = "rename" } end
	if row == "delete" then
		if confirming == "delete" then return { go = "delete", name = view.name } end
		view.confirm = "delete"
		return nil
	end
	if chart_k then
		view.message = toggle_join(view, chart_k)
		return nil
	end
	if row == "order" then
		if #ListView.Ids(view) == 0 then
			view.message = "Add charts from the folders below first."
			return nil
		end
		view.folderIndex, view.folderTop = view.index, view.top
		view.level, view.index, view.top = "stages", 1, 1
		return nil
	end
	local pack = row:match("^pack:(.+)$")
	if pack then
		view.folderIndex, view.folderTop = view.index, view.top
		view.level, view.folder = "songs", pack
		-- start on the first song, if there is one
		view.index, view.top = math.min(2, #songs_of(view, pack) + 1), 1
		return nil
	end
	if row == "folder" then
		toggle_all(view, view.folder, songs_of(view, view.folder))
		return nil
	end
	local song = songs_of(view, view.folder)[tonumber(song_i)]
	local chip = math.min(view.chip, #song.charts)
	if chip == 0 then
		toggle_all(view, view.folder, { song })
	else
		local id = id_of(view.folder, song, song.charts[chip])
		set_chart(view, id, not view.set[id])
	end
	return nil
end

-- Rename the list. Returns true, or false and a reason to show.
ListView.Rename = function(view, text)
	local SongLists = Roguelike.SongLists
	local name = SongLists.SafeName(text)
	if not name then
		view.message = "A name needs letters or numbers."
		return false, view.message
	end
	if SongLists.Taken(view.names, name, view.name) then
		view.message = "There's already a list called " .. name .. "."
		return false, view.message
	end
	for i, other in ipairs(view.names) do
		if other == view.name then view.names[i] = name end
	end
	view.name = name
	return true
end

Roguelike.ListView = ListView
return ListView
