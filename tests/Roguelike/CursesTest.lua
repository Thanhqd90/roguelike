local T, sandbox = ...
local R = sandbox()
local Curses, RunState = R.Curses, R.RunState
local test, eq, ok = T.test, T.eq, T.ok

local player_for = function(lifebar)
	local run = RunState.New({ seed = 1, mode = "standard", lifebar = lifebar or "battery", songListVersion = 1 })
	return RunState.GetPlayer(run, "P1")
end

test("version 1 has 4 curses and 3 bosses", function()
	eq(#Curses.List, 4)
	T.same(Curses.BossIds, { "Ghost", "Tornado", "DJRewind" })
	T.raises(function() Curses.Get("ArrowColorLock") end, "Arrow Color Lock waits for later")
end)

test("each boss has its twist", function()
	eq(Curses.TwistFor("Ghost").id, "Blackout")
	eq(Curses.TwistFor("Ghost").hiddenFinalSeconds, 12)
	eq(Curses.TwistFor("DJRewind").rate, 1.1)
	eq(Curses.TwistFor("Tornado").noRefill, true)
	eq(Curses.TwistFor("TheWall"), nil)
end)

test("Hidden lasts 3 songs, Drunk 2", function()
	local p = player_for()
	Curses.Add(p, "Hidden")
	Curses.Add(p, "Drunk")
	eq(#Curses.Tick(p, false), 0)
	T.same(Curses.Tick(p, false), { "Drunk" })
	T.same(Curses.Tick(p, false), { "Hidden" })
end)

test("Shuffle lasts until the next boss", function()
	local p = player_for()
	Curses.Add(p, "Shuffle")
	for _ = 1, 5 do Curses.Tick(p, false) end
	ok(RunState.HasCurse(p, "Shuffle"))
	T.same(Curses.Tick(p, true), { "Shuffle" })
end)

test("curses show up in the song's mods", function()
	local p = player_for()
	T.same(Curses.SongMods(p), { hidden = false, drunk = false, shuffle = false })
	Curses.Add(p, "Hidden")
	Curses.Add(p, "Shuffle")
	T.same(Curses.SongMods(p), { hidden = true, drunk = false, shuffle = true })
end)

test("Tight Belt takes 2 hearts of max life until the next boss", function()
	local p = player_for()
	Curses.Add(p, "TightBelt")
	eq(p.maxLife, 8)
	eq(p.life, 8)
	Curses.Tick(p, false)
	eq(p.maxLife, 8)
	Curses.Tick(p, true)
	eq(p.maxLife, 10)
	eq(p.life, 8, "the hearts come back empty")
end)

test("Tight Belt on Gauge takes 10% of the bar", function()
	local p = player_for("gauge")
	Curses.Add(p, "TightBelt")
	eq(p.maxLife, 900)
end)

test("Tight Belt never takes the last heart, or stacks", function()
	local p = player_for()
	p.maxLife, p.life = 1, 1
	Curses.Add(p, "TightBelt")
	eq(p.maxLife, 1)
	Curses.Remove(p, "TightBelt")
	eq(p.maxLife, 1)

	p.maxLife, p.life = 2, 2
	Curses.Add(p, "TightBelt")
	eq(p.maxLife, 1, "only 1 can go")
	Curses.Remove(p, "TightBelt")
	eq(p.maxLife, 2)

	local q = player_for()
	Curses.Add(q, "TightBelt")
	Curses.Add(q, "TightBelt")
	eq(q.maxLife, 8)
end)

test("removing Tight Belt at the shop gives the hearts back, empty", function()
	local p = player_for()
	Curses.Add(p, "TightBelt")
	ok(Curses.Remove(p, "TightBelt"))
	eq(p.maxLife, 10)
	eq(p.life, 8)
	eq(Curses.Remove(p, "TightBelt"), false)
end)
