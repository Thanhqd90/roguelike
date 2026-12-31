-- Tests for Scripts/Roguelike/SongLists.lua, the song list mode in
-- Folders.lua and FoldersView.lua, and ListView.lua (the list builder)

local T, sandbox = ...
local R = sandbox()
local eq, ok, test = T.eq, T.ok, T.test
local SongLists, Folders, FoldersView, ListView = R.SongLists, R.Folders, R.FoldersView, R.ListView

local CF2, DDR = "Club Fantastic Season 2", "DDR Classics"

-- a catalog as the engine layer builds it
local CATALOG = {
	folders = { CF2, DDR },
	songs = {
		[CF2] = {
			{ dir = "Alpha", title = "Alpha", length = 100, charts = {
				{ difficulty = "Easy", meter = 4 }, { difficulty = "Hard", meter = 9 }, { difficulty = "Challenge", meter = 11 } } },
			{ dir = "Beta", title = "Beta", length = 120, charts = {
				{ difficulty = "Medium", meter = 7 }, { difficulty = "Hard", meter = 10 } } },
		},
		[DDR] = {
			{ dir = "Classic", title = "Classic", length = 90, charts = { { difficulty = "Hard", meter = 9 } } },
		},
	},
}

-- -----------------------------------------------------------------------
-- the file format

test("a list file reads back as the same chart ids, in the same order", function()
	local ids = { CF2 .. "/Beta/Hard", CF2 .. "/Alpha/Challenge", DDR .. "/Classic/Hard" }
	local text = SongLists.Encode("Friday Night", ids)
	ok(text:find("# Simply Love Roguelike song list: Friday Night", 1, true), "the header names the list")
	local back, deleted = SongLists.Parse(text)
	eq(deleted, false)
	T.same(back, ids, "a setlist's order survives the file")
end)

test("reading a file: notes, blank lines, repeats, any case, Expert, Windows line ends", function()
	local text = "# a note\r\n\r\n  " .. CF2 .. "/Alpha/hard  \r\n" .. CF2 .. "/Alpha/HARD\r\n"
		.. CF2 .. "/Alpha/Expert\r\nnot a chart\r\n" .. CF2 .. "/Alpha/Edit\r\n" .. CF2 .. "/Beta/Medium"
	T.same(SongLists.Parse(text), { CF2 .. "/Alpha/Hard", CF2 .. "/Alpha/Challenge", CF2 .. "/Beta/Medium" })
end)

test("a deleted list reads as deleted and empty", function()
	local ids, deleted = SongLists.Parse(SongLists.DeletedText)
	eq(deleted, true)
	eq(#ids, 0)
	eq(select(2, SongLists.Parse("")), false, "an empty file is an empty list, not a deleted one")
end)

test("list names: safe for files, not taken, and new ones numbered", function()
	eq(SongLists.SafeName("  Friday   Night! "), "Friday Night!")
	eq(SongLists.SafeName("a/b\\c:d*e?"), "abcde")
	eq(SongLists.SafeName("..hidden"), "hidden")
	eq(SongLists.SafeName("///"), nil)
	eq(#SongLists.SafeName(string.rep("x", 40)), SongLists.MaxName)
	ok(SongLists.Taken({ "Stamina" }, "stamina"), "names ignore case")
	ok(not SongLists.Taken({ "Stamina" }, "STAMINA", "Stamina"), "a list's own name isn't taken")
	eq(SongLists.NewName({}), "List 1")
	eq(SongLists.NewName({ "List 1", "list 2", "Other" }), "List 3")
end)

test("counting a list: installed, missing, by meter, in the band, with DDR scales", function()
	local ids = { CF2 .. "/Alpha/Hard", CF2 .. "/Beta/Hard", DDR .. "/Classic/Hard", "Gone Pack/Song/Hard" }
	local c = SongLists.Count(ids, CATALOG, { [DDR] = "ddr10" }, 9, 10)
	eq(c.total, 4)
	eq(c.installed, 3)
	eq(c.missing, 1)
	eq(c.byMeter[9], 1)
	eq(c.byMeter[10], 2, "a DDR 9 counts as 10")
	eq(c.inBand, 3)
	T.same(SongLists.Packs(ids), { CF2, DDR, "Gone Pack" })
end)

-- -----------------------------------------------------------------------
-- the list mode in Folders

test("a song list's spec: its charts and folders, no length limit or chart set", function()
	local c = Folders.Default()
	Folders.SetMode(c, "list", "Friday Night")
	c.scales[DDR] = "ddr10"
	local spec = Folders.Spec(c, { CF2, DDR }, { DDR .. "/Classic/Hard", CF2 .. "/Alpha/Hard" })
	eq(spec.version, 0)
	T.same(spec.ids, { CF2 .. "/Alpha/Hard", DDR .. "/Classic/Hard" })
	T.same(spec.packs, { CF2, DDR })
	eq(spec.maxLength, nil)
	eq(spec.charts, nil)
	eq(spec.scales[DDR], "ddr10")
	eq(spec.listName, "Friday Night")
	eq(Folders.Summary(c, { CF2, DDR }), "List: Friday Night")
	ok(Folders.Key(spec) ~= Folders.Key(Folders.Spec(c, { CF2, DDR }, { CF2 .. "/Alpha/Hard" })),
		"lists with different charts cache different pools")
end)

test("a saved list choice survives Normalize; one without a name falls back to the starter list", function()
	local c = Folders.Normalize({ mode = "list", list = "Friday Night" })
	eq(c.mode, "list")
	eq(c.list, "Friday Night")
	eq(Folders.Normalize({ mode = "list" }).mode, "starter")
	eq(Folders.Normalize({ mode = "list", list = "///" }).mode, "starter")
end)

test("a run keeps its list's charts, and its label names the list and its folders", function()
	local run = R.Run.New({ seed = 5, mode = "quick", lifebar = "gauge", songListVersion = 0,
		folders = { CF2 }, chartIds = { CF2 .. "/Alpha/Hard", CF2 .. "/Beta/Hard" }, listName = "Friday Night" })
	local spec = Folders.RunSpec(run)
	T.same(spec.ids, { CF2 .. "/Alpha/Hard", CF2 .. "/Beta/Hard" })
	eq(spec.listName, "Friday Night")
	eq(Folders.RunLabel(run), "List Friday Night (2 charts): " .. CF2)
	local plain = R.Run.New({ seed = 5, mode = "quick", lifebar = "gauge", songListVersion = 0, folders = { CF2 } })
	eq(plain.chartIds, nil)
	eq(plain.listName, nil)
end)

test("checking a folder from a song list starts a pick of just that folder", function()
	local c = Folders.Default()
	Folders.SetMode(c, "list", "Friday Night")
	Folders.Toggle(c, DDR, { CF2, DDR })
	eq(c.mode, "pick")
	T.same(Folders.Packs(c, { CF2, DDR }), { DDR })
end)

-- -----------------------------------------------------------------------
-- the Songs screen

local LISTS = { { name = "Friday Night", count = 46 }, { name = "Stamina", count = 0 } }

test("the Songs screen lists song lists and New for a profile, not for a guest", function()
	local v = FoldersView.New(Folders.Default(), { CF2 }, {}, LISTS)
	T.same(FoldersView.Rows(v), { "length", "charts", "starter", "all", "list:Friday Night", "list:Stamina", "new",
		"folder:" .. CF2 })
	local guest = FoldersView.New(Folders.Default(), { CF2 }, {}, nil)
	T.same(FoldersView.Rows(guest), { "length", "charts", "starter", "all", "folder:" .. CF2 })
end)

test("Start uses a list, Right edits it, Start on New makes one", function()
	local v = FoldersView.New(Folders.Default(), { CF2 }, {}, LISTS)
	v.index = 5
	eq(FoldersView.Input(v, "Start"), nil)
	eq(v.choice.mode, "list")
	eq(v.choice.list, "Friday Night")
	local r = FoldersView.Row(v, 5)
	eq(r.kind, "list")
	eq(r.on, true)
	ok(r.desc:find("46 charts", 1, true), r.desc)
	eq((FoldersView.Status(v)), "List: Friday Night: 46 charts. Start again to play it in order as a setlist.")
	eq(FoldersView.Row(v, 1).desc, "Song lists don't use it")
	local edit = FoldersView.Input(v, "Right")
	eq(edit.go, "edit")
	eq(edit.name, "Friday Night")
	v.index = 7
	eq(FoldersView.Input(v, "Start").go, "new")
	v.index = 6
	FoldersView.Input(v, "Start")
	local text, warn = FoldersView.Status(v)
	eq(warn, true, "an empty list warns: " .. text)
	v.index = 3
	FoldersView.Input(v, "Start")
	eq(v.choice.mode, "starter", "the starter list again")
end)

-- -----------------------------------------------------------------------
-- the builder

local press = function(view, ...)
	local out
	for _, b in ipairs({ ... }) do out = ListView.Input(view, b) end
	return out
end

local new_view = function(ids)
	return ListView.New("Friday Night", ids or {}, CATALOG, { "Friday Night", "Stamina" },
		{ band = { 9, 10 }, scales = { [DDR] = "ddr10" } })
end

test("the builder starts on the folders, with name, delete and each folder's count", function()
	local v = new_view({ CF2 .. "/Alpha/Hard" })
	T.same(ListView.Rows(v), { "name", "delete", "order", "pack:" .. CF2, "pack:" .. DDR })
	eq(ListView.Row(v, 1).value, "Friday Night")
	eq(ListView.Row(v, 3).desc, "1 stage \194\183 1 chart")
	eq(ListView.Row(v, 4).desc, "1 of 5 charts")
	eq(ListView.Row(v, 4).on, true)
	eq(ListView.Row(v, 5).desc, "1 song")
end)

test("in a folder, chips put single charts on and off, ALL does the whole song", function()
	local v = new_view()
	press(v, "Down", "Down", "Down", "Start")
	eq(v.level, "songs")
	eq(v.index, 2, "on the first song")
	local r = ListView.Row(v, 2)
	eq(r.label, "Alpha")
	T.same({ r.chips[1].label, r.chips[2].label, r.chips[3].label, r.chips[4].label }, { "ALL", "EASY 4", "HARD 9", "EXP 11" })
	eq(r.chips[1].selected, true)
	press(v, "Right", "Right", "Start")
	T.same(ListView.Ids(v), { CF2 .. "/Alpha/Hard" })
	eq(ListView.Row(v, 2).chips[3].on, true)
	press(v, "Left", "Left", "Start")
	eq(#ListView.Ids(v), 3, "ALL puts the rest on")
	eq(ListView.Row(v, 2).chips[1].on, true)
	press(v, "Start")
	eq(#ListView.Ids(v), 0, "ALL again takes them all off")
	press(v, "Left")
	eq(v.chip, 3, "Left from ALL wraps to the last chart")
	press(v, "Down")
	eq(ListView.Row(v, 3).chips[3].selected, true, "the chip stays put, within the song's charts")
	press(v, "Start")
	T.same(ListView.Ids(v), { CF2 .. "/Beta/Hard" })
end)

test("the builder keeps the order charts were added in; taking one off and back moves it to the end", function()
	local v = ListView.New("Set", { CF2 .. "/Beta/Hard", CF2 .. "/Alpha/Easy" }, CATALOG, { "Set" })
	T.same(ListView.Ids(v), { CF2 .. "/Beta/Hard", CF2 .. "/Alpha/Easy" }, "a file's order to start")
	press(v, "Down", "Down", "Down", "Start")  -- into the first folder, on Alpha
	press(v, "Right", "Right", "Start")        -- Alpha Hard on
	T.same(ListView.Ids(v), { CF2 .. "/Beta/Hard", CF2 .. "/Alpha/Easy", CF2 .. "/Alpha/Hard" })
	press(v, "Left", "Start", "Start")         -- Alpha Easy off, then on again
	T.same(ListView.Ids(v), { CF2 .. "/Beta/Hard", CF2 .. "/Alpha/Hard", CF2 .. "/Alpha/Easy" })
end)

test("Start again on the list in use plays it as a setlist, and back; picking anything else drops it", function()
	local v = FoldersView.New(Folders.Default(), { CF2 }, {}, LISTS)
	v.index = 5
	FoldersView.Input(v, "Start")
	eq(v.choice.setlist, nil, "a pool first")
	ok(FoldersView.Row(v, 5).desc:find("pool", 1, true))
	FoldersView.Input(v, "Start")
	eq(v.choice.setlist, true)
	ok(FoldersView.Row(v, 5).desc:find("setlist", 1, true))
	ok((FoldersView.Status(v)):find("played in order", 1, true))
	eq(Folders.Summary(v.choice, { CF2 }), "Setlist: Friday Night")
	FoldersView.Input(v, "Start")
	eq(v.choice.setlist, nil, "and back to a pool")
	FoldersView.Input(v, "Start")
	v.index = 3                                -- the starter list
	FoldersView.Input(v, "Start")
	eq(v.choice.mode, "starter")
	eq(v.choice.setlist, nil)
	eq(Folders.Normalize({ mode = "starter", setlist = true }).setlist, nil, "only a list can be a setlist")
	eq(Folders.Normalize({ mode = "list", list = "Friday Night", setlist = true }).setlist, true)
end)

test("a setlist's spec keeps the list's order; the pool's ids stay sorted", function()
	local choice = { mode = "list", list = "Set", setlist = true, include = {}, exclude = {}, scales = {} }
	local ids = { CF2 .. "/Beta/Hard", CF2 .. "/Alpha/Easy" }
	local spec = Folders.Spec(choice, { CF2 }, ids)
	T.same(spec.setlist, { { ids[1] }, { ids[2] } }, "stages of one chart")
	T.same(spec.ids, { CF2 .. "/Alpha/Easy", CF2 .. "/Beta/Hard" })
	ok(Folders.Key(spec) ~= Folders.Key(Folders.Spec({ mode = "list", list = "Set", include = {}, exclude = {}, scales = {} }, { CF2 }, ids)),
		"a setlist and its pool cache apart")
	local run = { songListVersion = 0, folders = spec.packs, chartIds = spec.ids, listName = "Set", setlist = spec.setlist, scales = {} }
	T.same(Folders.RunSpec(run).setlist, spec.setlist, "a retry plays the same setlist")
	ok(Folders.RunLabel(run):find("Setlist Set (2 stages in order)", 1, true), Folders.RunLabel(run))
	local joined = Folders.Spec(choice, { CF2 }, ids, { [ids[2]] = true })
	T.same(joined.setlist, { { ids[1], ids[2] } }, "a joined chart is a choice in the stage above")
	ok(Folders.Key(joined) ~= Folders.Key(spec), "and caches apart")
	ok(Folders.RunLabel({ songListVersion = 0, folders = {}, chartIds = {}, listName = "Old", setlist = { "a", "b", "c" }, scales = {} })
		:find("Setlist Old (3 stages in order)", 1, true), "a run saved with plain ids still reads")
end)

test("+ lines: another choice for the stage above, read and written back", function()
	local a, b, c, d = CF2 .. "/Alpha/Hard", CF2 .. "/Beta/Hard", DDR .. "/Classic/Hard", CF2 .. "/Alpha/Easy"
	local text = "+ " .. a .. "\n" .. b .. "\n+" .. c .. "\n  +  " .. d .. "\n"
	local ids, deleted, joins = SongLists.Parse(text)
	T.same(ids, { a, b, c, d })
	eq(deleted, false)
	T.same(joins, { [c] = true, [d] = true }, "a + on the first chart means nothing")
	T.same(SongLists.Stages(ids, joins), { { a }, { b, c, d } })
	local back = SongLists.Encode("Set", ids, joins)
	ok(back:find("\n" .. b .. "\n%+ " .. c:gsub("%p", "%%%0") .. "\n%+ "), back)
	local ids2, _, joins2 = SongLists.Parse(back)
	T.same(SongLists.Stages(ids2, joins2), { { a }, { b, c, d } }, "the stages survive the file")
	T.same(SongLists.Parse(back), ids, "a pool reads the same charts")
end)

test("a stage offers at most 4 charts; a fifth starts the next stage", function()
	local ids, joins = {}, {}
	for i = 1, 6 do ids[i] = "P/S" .. i .. "/Hard"; joins[ids[i]] = i > 1 or nil end
	local stages = SongLists.Stages(ids, joins)
	eq(#stages, 2)
	eq(#stages[1], SongLists.MaxChoices)
	T.same(stages[2], { ids[5], ids[6] })
	ok(not SongLists.Encode("S", ids, joins):find("+ " .. ids[5], 1, true), "the fifth is saved as its own stage")
end)

test("setlist order: charts in stages, Start joins the stage above, Left/Right move", function()
	local a, b, c, d = CF2 .. "/Alpha/Hard", CF2 .. "/Beta/Hard", DDR .. "/Classic/Hard", CF2 .. "/Alpha/Easy"
	local v = new_view({ a, b, c, d })
	v.index = 3
	eq(ListView.Row(v, 3).desc, "4 stages \194\183 4 charts")
	press(v, "Start")
	eq(v.level, "stages")
	T.same(ListView.Rows(v), { "chart:1", "chart:2", "chart:3", "chart:4" })
	local r = ListView.Row(v, 1)
	eq(r.kind, "chart")
	eq(r.label, "1. Alpha")
	eq(r.desc, "HARD 9")
	press(v, "Start")
	ok(v.message:find("first chart", 1, true), "the first chart can't join anything")
	press(v, "Down", "Down", "Start")          -- Classic joins Beta's stage
	eq(v.message, nil)
	eq(ListView.Row(v, 3).label, "+ Classic")
	eq(ListView.Row(v, 3).indent, true)
	eq(ListView.Row(v, 4).label, "3. Alpha", "the next chart is stage 3 now")
	T.same(ListView.Stages(v), { { a }, { b, c }, { d } })
	press(v, "Start")
	T.same(ListView.Stages(v), { { a }, { b }, { c }, { d } }, "Start again: its own stage")
	press(v, "Start", "Down", "Start")          -- Classic and Easy both join Beta
	T.same(ListView.Stages(v), { { a }, { b, c, d } })
	press(v, "Up", "Up", "Left")               -- Beta moves to the top
	eq(v.index, 1)
	T.same(ListView.Ids(v), { b, a, c, d })
	T.same(ListView.Stages(v), { { b }, { a, c, d } }, "joins travel with their charts")
	press(v, "Left")
	eq(v.index, 1, "nothing above the top")
	local out = press(v, "Back", "Back")
	eq(out.go, "back")
	T.same(out.ids, { b, a, c, d })
	T.same(out.joins, { [c] = true, [d] = true })
end)

test("setlist order: a stage full of 4 takes no more; empty lists can't open it; re-added charts stand alone", function()
	local ids, joins = {}, {}
	for i = 1, 5 do ids[i] = "P/S" .. i .. "/Hard"; joins[ids[i]] = (i > 1 and i < 5) or nil end
	local v = ListView.New("S", ids, CATALOG, { "S" }, { joins = joins })
	T.same(ListView.Stages(v), { { ids[1], ids[2], ids[3], ids[4] }, { ids[5] } })
	v.index = 3
	press(v, "Start", "Down", "Down", "Down", "Down", "Start")
	ok(v.message and v.message:find("at most 4", 1, true), tostring(v.message))
	eq(ListView.Row(v, 5).desc, "not installed")
	local empty = new_view()
	empty.index = 3
	press(empty, "Start")
	eq(empty.level, "folders")
	ok(empty.message:find("Add charts", 1, true))
	-- a chart taken off and put back starts its own stage at the end
	local a, b = CF2 .. "/Alpha/Hard", CF2 .. "/Beta/Hard"
	local w = ListView.New("S", { a, b }, CATALOG, { "S" }, { joins = { [b] = true } })
	T.same(ListView.Stages(w), { { a, b } })
	press(w, "Down", "Down", "Down", "Start", "Down", "Right", "Right", "Start", "Start")
	T.same(ListView.Stages(w), { { a }, { b } })
end)

test("Whole folder adds every chart, then takes them all off", function()
	local v = new_view()
	press(v, "Down", "Down", "Down", "Start", "Up", "Start")
	eq(#ListView.Ids(v), 5)
	eq(ListView.Row(v, 1).on, true)
	press(v, "Start")
	eq(#ListView.Ids(v), 0)
end)

test("Back goes from a folder to the folders where it was, then leaves with the list", function()
	local v = new_view()
	press(v, "Down", "Down", "Down", "Down", "Start", "Start")
	eq(v.folder, DDR)
	press(v, "Back")
	eq(v.level, "folders")
	eq(v.index, 5)
	local out = press(v, "Back")
	eq(out.go, "back")
	eq(out.name, "Friday Night")
	T.same(out.ids, { DDR .. "/Classic/Hard" })
end)

test("status: the chart count, the band, and a warning under 30", function()
	local v = new_view({ CF2 .. "/Alpha/Hard", DDR .. "/Classic/Hard", "Gone/Song/Hard" })
	local text, warn = ListView.Status(v)
	eq(text, "Friday Night: 3 charts (1 not installed) \194\183 2 in your band 9-10, runs need 30.")
	eq(warn, true)
	eq(ListView.MeterLine(v), "9: 1  10: 1")
	eq(ListView.MeterLine(new_view()), "No charts yet")
end)

test("delete needs two Starts in a row; rename checks the name", function()
	local v = new_view()
	eq(press(v, "Down", "Start"), nil)
	eq(ListView.Row(v, 2).warn, true)
	press(v, "Up", "Down")
	eq(ListView.Row(v, 2).warn, false, "moving away cancels")
	press(v, "Start")
	eq(press(v, "Start").go, "delete")
	v.index = 1
	eq(press(v, "Start").go, "rename")
	eq(ListView.Rename(v, "stamina"), false, "taken")
	eq(ListView.Rename(v, "???"), false, "no letters")
	eq(ListView.Rename(v, "Friday NIGHT"), true, "its own name in another case")
	eq(ListView.Rename(v, " Late  Night "), true)
	eq(v.name, "Late Night")
	T.same(v.names, { "Late Night", "Stamina" })
end)
