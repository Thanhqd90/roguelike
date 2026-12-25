-- First-run tips: which shows when, and opening and closing one.
local T, sandbox = ...
local R = sandbox()
local Hints, Run, RunState, Map = R.Hints, R.Run, R.RunState, R.Map
local test, eq, ok = T.test, T.eq, T.ok

local POOL = T.songPool(20)

local new_run = function(extra)
	local o = { seed = 21, mode = "quick", lifebar = "battery", songListVersion = 1,
		bandFloor = 9, bandCeiling = 11, songs = POOL, elites = true }
	for k, v in pairs(extra or {}) do o[k] = v end
	return Run.New(o)
end

-- walk the run forward (taking rewards, any stop, shops left at once)
-- until a boss is one of the choices
local to_boss_choice = function(run)
	local p = RunState.GetPlayer(run, "P1")
	for _ = 1, 20 do
		T.passRewards(R, run, "P1")
		local choices = Run.Choices(run, "P1")
		for _, id in ipairs(choices) do
			if Map.IsBoss(Map.Node(run.map, id)) then return true end
		end
		local node = assert(Run.Go(run, "P1", choices[1]))
		if Map.IsSong(node) then
			Run.SongFinished(run, "P1", { score = 0.95, counts = { W1 = 400, W2 = 80, W3 = 20 }, maxCombo = 500,
				endCombo = 500, life = p.life, failed = false, meter = node.meter })
		end
	end
	return false
end

test("a new profile gets the map tip first, then the boss tip when a boss is a choice", function()
	local run = new_run()
	local seen = {}
	local hint = Hints.Next(run, "P1", "map", seen, false)
	eq(hint.id, "map")
	eq(hint.title, "HOW A RUN WORKS")
	Hints.Mark(seen, "map")
	eq(Hints.Next(run, "P1", "map", seen, false), nil)
	ok(to_boss_choice(run))
	eq(Hints.Next(run, "P1", "map", seen, false).id, "boss")
	Hints.Mark(seen, "boss")
	eq(Hints.Next(run, "P1", "map", seen, false), nil)
end)

test("the shop tip shows in the shop only, once", function()
	local run = new_run()
	local seen = {}
	local hint = Hints.Next(run, "P1", "shop", seen, false)
	eq(hint.id, "shop")
	ok(hint.lines[1]:find("up to 5", 1, true), hint.lines[1])
	ok(hint.lines[3]:find("every 5 saved, up to 10", 1, true), hint.lines[3])
	Hints.Mark(seen, "shop")
	eq(Hints.Next(run, "P1", "shop", seen, false), nil)
end)

test("a profile with finished runs only gets the boss tip", function()
	local run = new_run()
	eq(Hints.Next(run, "P1", "map", {}, true), nil)
	eq(Hints.Next(run, "P1", "shop", {}, true), nil)
	ok(to_boss_choice(run))
	eq(Hints.Next(run, "P1", "map", {}, true).id, "boss")
end)

test("the map tip fits the run: Song Path and Gauge", function()
	local battery = Hints.Get(new_run(), "P1", "map")
	ok(battery.lines[3]:find("hearts", 1, true))
	local gauge = Hints.Get(new_run({ lifebar = "gauge" }), "P1", "map")
	ok(gauge.lines[3]:find("gauge carries over", 1, true))
	local path = Hints.Get(new_run({ rules = "songs" }), "P1", "map")
	eq(path.title, "SONG PATH")
	ok(path.lines[2]:find("Easy 1 heart, Normal 2, Hard 3", 1, true), path.lines[2])
	local path_gauge = Hints.Get(new_run({ rules = "songs", lifebar = "gauge" }), "P1", "map")
	ok(path_gauge.lines[2]:find("Easy 5%, Normal 10%, Hard 15%", 1, true), path_gauge.lines[2])
	-- every tip fits the panel's four lines
	for _, id in ipairs(Hints.Order) do ok(#Hints.Get(new_run(), "P1", id).lines <= 4, id) end
end)

test("Start or Back closes an open tip and gives its id; other buttons don't", function()
	local view = {}
	eq(Hints.Input(view, "Start"), nil)
	Hints.Open(view, Hints.Get(new_run(), "P1", "boss"))
	eq(Hints.Input(view, "Left"), nil)
	ok(view.hint)
	eq(Hints.Input(view, "Back"), "boss")
	eq(view.hint, nil)
	Hints.Open(view, Hints.Get(new_run(), "P1", "shop"))
	eq(Hints.Input(view, "Start"), "shop")
	eq(Hints.Footer(Hints.Get(new_run(), "P1", "shop")), "Tip 2 of 3 \194\183 shown once")
end)

test("the boss tip names the parry damage", function()
	local hint = Hints.Get(new_run(), "P1", "boss")
	ok(hint.lines[3]:find("(" .. R.BossFight.Parry .. " damage)", 1, true), hint.lines[3])
end)
