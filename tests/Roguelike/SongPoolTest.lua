local T, sandbox = ...
local R = sandbox()
local SongPool = R.SongPool
local test, eq, ok = T.test, T.eq, T.ok

local chart = function(extra)
	local c = {
		pack = "Club Fantastic Season 1", folder = "BOSSY", difficulty = "Hard",
		meter = 10, title = "BOSSY", artist = "Someone", bpms = { 150, 150 }, length = 112.4,
	}
	for k, v in pairs(extra or {}) do c[k] = v end
	return c
end

test("the first song list is the two Club Fantastic packs", function()
	T.same(SongPool.Packs(1), { "Club Fantastic Season 1", "Club Fantastic Season 2" })
	T.same(SongPool.Packs(2), SongPool.Packs(1))
	eq(SongPool.CurrentList, 2)
	T.raises(function() SongPool.Packs(99) end)
end)

test("song list 2 leaves out songs longer than 2:20; list 1 keeps them", function()
	local charts = {
		chart({ folder = "Short", length = 139.6 }),
		chart({ folder = "Edge", length = 140 }),
		chart({ folder = "Long", length = 140.4 }),
		chart({ folder = "Unknown" }),
	}
	-- a song whose length the engine didn't give
	charts[4].length = nil
	local folders = function(pool)
		local out = {}
		for _, r in ipairs(pool) do out[#out + 1] = r.folder end
		return table.concat(out, ",")
	end
	eq(folders(SongPool.FromCharts(charts, SongPool.MaxLength[2])), "Edge,Short,Unknown")
	eq(folders(SongPool.FromCharts(charts, SongPool.MaxLength[1])), "Edge,Long,Short,Unknown")
	eq(folders(SongPool.FromCharts(charts)), "Edge,Long,Short,Unknown")
end)

test("a chart becomes a pool record", function()
	local pool = SongPool.FromCharts({ chart() })
	eq(#pool, 1)
	T.same(pool[1], {
		id = "Club Fantastic Season 1/BOSSY/Hard", group = "Club Fantastic Season 1/BOSSY",
		pack = "Club Fantastic Season 1", folder = "BOSSY", difficulty = "Hard",
		meter = 10, title = "BOSSY", artist = "Someone", bpm = 150, length = 112,
	})
end)

test("ids split back into pack, folder and difficulty", function()
	local pack, folder, difficulty = SongPool.ParseId("Club Fantastic Season 1/BOSSY/Challenge")
	eq(pack, "Club Fantastic Season 1")
	eq(folder, "BOSSY")
	eq(difficulty, "Challenge")
	eq(SongPool.ParseId("no slashes"), nil)
end)

test("charts of one song share a group", function()
	local pool = SongPool.FromCharts({ chart(), chart({ difficulty = "Challenge", meter = 12 }) })
	eq(#pool, 2)
	eq(pool[1].group, pool[2].group)
	ok(pool[1].id ~= pool[2].id)
end)

test("edits, missing or odd meters and repeated charts are left out", function()
	local pool = SongPool.FromCharts({
		chart(),
		chart(),                                  -- same id again
		chart({ difficulty = "Edit" }),
		chart({ difficulty = "Medium", meter = 0 }),
		chart({ difficulty = "Easy", meter = "" }),
		chart({ difficulty = "Beginner", meter = 2.5 }),
	})
	eq(#pool, 1)
end)

test("a changing BPM keeps both ends", function()
	local pool = SongPool.FromCharts({ chart({ bpms = { 180, 90 } }) })
	eq(pool[1].bpm, 180)
	eq(pool[1].bpmMin, 90)
end)

test("the pool comes out sorted by id, whatever order the charts came in", function()
	local a = SongPool.FromCharts({ chart({ folder = "B" }), chart({ folder = "A" }), chart({ folder = "C" }) })
	local b = SongPool.FromCharts({ chart({ folder = "C" }), chart({ folder = "A" }), chart({ folder = "B" }) })
	T.same(a, b)
	eq(a[1].folder, "A")
end)

test("charts are counted by meter", function()
	local pool = SongPool.FromCharts({
		chart(), chart({ difficulty = "Challenge", meter = 12 }), chart({ folder = "X" }),
	})
	T.same(SongPool.CountByMeter(pool), { [10] = 2, [12] = 1 })
end)

test("a pool from charts makes a playable map", function()
	local charts = {}
	for i = 1, 30 do
		for meter = 8, 13 do
			charts[#charts + 1] = chart({ folder = ("Song %02d"):format(i), difficulty = "D" .. meter, meter = meter })
		end
	end
	local map = R.Map.Generate({ seed = 1, mode = "standard", band = { floor = 9, ceiling = 11 }, songs = SongPool.FromCharts(charts) })
	for _, node in pairs(map.nodes) do
		if R.Map.IsSong(node) then ok(node.song, "every song node gets a song") end
	end
end)

test("stream: measures with 16 or more notes", function()
	local SongPool = R.SongPool
	eq(SongPool.StreamMeasures(nil), nil)
	eq(SongPool.StreamMeasures({}), 0)
	eq(SongPool.StreamMeasures({ 4, 16, 24, 15, 32, 8 }), 3)
	local pool = SongPool.FromCharts({
		{ pack = "P", folder = "A", difficulty = "Hard", meter = 9, notesPerMeasure = { 16, 16, 8 } },
		{ pack = "P", folder = "B", difficulty = "Hard", meter = 9 },
	})
	eq(pool[1].stream, 2)
	eq(pool[2].stream, nil)
end)

test("stream: a saved run's songs get missing counts from the pool", function()
	local SongPool = R.SongPool
	local pool = SongPool.FromCharts({
		{ pack = "P", folder = "A", difficulty = "Hard", meter = 9, notesPerMeasure = { 16, 16, 8 } },
		{ pack = "P", folder = "B", difficulty = "Hard", meter = 9, notesPerMeasure = { 20 } },
	})
	local a, b = pool[1].id, pool[2].id
	local run = {
		map = { nodes = { n1 = { song = { id = a } }, n2 = { song = { id = b, stream = 7 } }, n3 = {} } },
		players = { P1 = { songOverrides = { n1 = { id = b } }, dialSong = { node = "n1", song = { id = "gone" } } } },
	}
	-- n2 keeps its count but gets the shape it lacked
	eq(SongPool.FillStream(run, pool), 3)
	eq(run.map.nodes.n1.song.stream, 2)
	eq(run.map.nodes.n2.song.stream, 7)
	eq(run.map.nodes.n2.song.shape, pool[2].shape)
	eq(run.players.P1.songOverrides.n1.stream, 1)
	eq(run.players.P1.dialSong.song.stream, nil)
	eq(SongPool.FillStream(run, pool), 0)
end)

test("shape: measures squeezed into columns, stream marked", function()
	local SongPool = R.SongPool
	eq(SongPool.Shape(nil), nil)
	eq(SongPool.Shape({}), nil)
	-- one column a measure while there are few measures
	local cols = SongPool.ShapeOf(SongPool.Shape({ 0, 4, 16, 24, 40 }))
	eq(#cols, 5)
	eq(cols[1].notes, 0); eq(cols[1].stream, false)
	eq(cols[2].notes, 4); eq(cols[2].stream, false)
	eq(cols[3].notes, 16); eq(cols[3].stream, true)
	eq(cols[4].notes, 24); eq(cols[4].stream, true)
	eq(cols[5].notes, 31) -- capped
	-- 90 measures: 30 columns of 3; a column is stream when most of it is
	local npm = {}
	for m = 1, 90 do npm[m] = (m <= 45) and 16 or ((m % 3 == 0) and 16 or 8) end
	cols = SongPool.ShapeOf(SongPool.Shape(npm))
	eq(#cols, SongPool.ShapeColumns)
	eq(cols[1].stream, true); eq(cols[1].notes, 16)
	eq(cols[30].stream, false); eq(cols[30].notes, 11) -- (8 + 8 + 16) / 3
	-- every measure lands in exactly one column
	cols = SongPool.ShapeOf(SongPool.Shape({ 16, 16, 16, 16, 16, 16, 16 }, 3))
	eq(#cols, 3)
	for _, c in ipairs(cols) do eq(c.stream, true) end
	-- the pool record carries it; unknown characters read as empty
	local pool = SongPool.FromCharts({ { pack = "P", folder = "A", difficulty = "Hard", meter = 9, notesPerMeasure = { 16, 8 } } })
	eq(#SongPool.ShapeOf(pool[1].shape), 2)
	eq(SongPool.ShapeOf("?")[1].notes, 0)
	eq(#SongPool.ShapeOf(nil), 0)
end)

test("names the pixel fonts can't draw use the romanized one", function()
	local SongPool = R.SongPool
	eq(SongPool.ShownName("MAXX UNLIMITED", "whatever"), "MAXX UNLIMITED")
	eq(SongPool.ShownName("\230\151\165\230\156\172", "Nihon"), "Nihon")
	-- no romanized one, or one that isn't plain: the name as it is
	eq(SongPool.ShownName("\230\151\165\230\156\172", ""), "\230\151\165\230\156\172")
	eq(SongPool.ShownName("\230\151\165\230\156\172", nil), "\230\151\165\230\156\172")
	eq(SongPool.ShownName("Caf\195\169", "Caf\195\169"), "Caf\195\169")
	eq(SongPool.ShownName(nil, nil), "")
end)
