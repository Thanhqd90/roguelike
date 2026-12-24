local T, sandbox = ...
local R = sandbox()
local Loadouts, Run, RunState, Shop = R.Loadouts, R.Run, R.RunState, R.Shop
local test, eq, ok = T.test, T.eq, T.ok

local POOL = T.songPool()

local new_run = function(loadout, extra)
	local o = { seed = 21, mode = "standard", lifebar = "battery", songListVersion = 1,
		bandFloor = 9, bandCeiling = 11, songs = POOL, loadout = loadout }
	for k, v in pairs(extra or {}) do o[k] = v end
	if o.startPowerup == nil then o.startPowerup = false end
	local run = Run.New(o)
	return run, RunState.GetPlayer(run, "P1")
end

test("only Standard until achievements unlock Tank and Precision", function()
	T.same(Loadouts.Available(nil), { "Standard" })
	local progress = R.Achievements.NewProgress()
	T.same(Loadouts.Available(progress), { "Standard" })
	progress.earned.BossHunter = "d"
	T.same(Loadouts.Available(progress), { "Standard", "Tank" })
	progress.earned.PrecisionRun = "d"
	T.same(Loadouts.Available(progress), { "Standard", "Tank", "Precision" })
end)

test("every loadout's achievement names it as its unlock", function()
	for _, l in ipairs(Loadouts.List) do
		if l.achievement then eq(R.Achievements.ById[l.achievement].loadout, l.id) end
	end
end)

test("Standard: 5 hearts in a Standard run, normal prices, no power-ups; the run remembers it", function()
	local run, p = new_run(nil)
	eq(run.loadout, "Standard")
	eq(RunState.Hearts(p), 5)
	eq(RunState.MaxHearts(p), 5)
	eq(#p.powerups, 0)
	eq(Shop.Price(p, 50), 50)
end)

test("Tank: 2 more hearts, a cap 2 higher, and prices 20% up", function()
	local _, p = new_run("Tank")
	eq(RunState.Hearts(p), 7)
	eq(RunState.MaxHearts(p), 7)
	eq(RunState.Cap(p), RunState.Lifebars.battery.cap + 2)
	eq(Shop.Price(p, 50), 60)
	-- level-ups grow toward the higher cap
	ok(RunState.GrowMaxLife(p), "room to grow")
	eq(RunState.MaxHearts(p), 8)
end)

test("Precision: 1 heart fewer, a cap 1 lower, and a free Plate Upgrade", function()
	local _, p = new_run("Precision")
	eq(RunState.Hearts(p), 4)
	eq(RunState.Cap(p), RunState.Lifebars.battery.cap - 1)
	eq(#p.powerups, 1)
	eq(p.powerups[1].id, "PlateUpgrade")
	eq(p.powerups[1].paid, 0)
	eq(Shop.Price(p, 50), 50)
end)

test("Quick with Precision starts with Plate Upgrade and its free common power-up", function()
	local _, p = new_run("Precision", { mode = "quick", startPowerup = true })
	eq(#p.powerups, 2)
	eq(p.powerups[1].id, "PlateUpgrade")
end)

test("an unknown loadout is refused", function()
	local okay = pcall(new_run, "Wizard")
	ok(not okay, "refused")
end)

test("a run summary's Retry and New run keep the loadout", function()
	local run = new_run("Tank")
	eq(R.SummaryView.NextRun(run, "retry").loadout, "Tank")
	eq(R.SummaryView.NextRun(run, "new").loadout, "Tank")
end)
