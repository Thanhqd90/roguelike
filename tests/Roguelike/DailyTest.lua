local T, sandbox = ...
local R = sandbox()
local Daily, Seed, Setup, SummaryView, Run, Achievements =
	R.Daily, R.Seed, R.Setup, R.SummaryView, R.Run, R.Achievements
local test, eq, ok = T.test, T.eq, T.ok

test("a day's key, label and seed", function()
	eq(Daily.Key(2026, 12, 23), "2026-12-23")
	eq(Daily.Key(2027, 1, 5), "2027-01-05")
	eq(Daily.Label("2026-12-23"), "Dec 23")
	eq(Daily.Label("2027-01-05"), "Jan 5")
	eq(Daily.Label("not a date"), "not a date")
	eq(Daily.Seed("2026-12-23"), Daily.Seed("2026-12-23"), "the same for everyone")
	ok(Daily.Seed("2026-12-23") ~= Daily.Seed("2026-12-24"), "a new one each day")
	local n = Daily.Seed("2026-12-23")
	ok(n >= 0 and n < Seed.Count and n == math.floor(n), "a valid seed")
end)

test("only the first try of the day counts", function()
	local progress = Achievements.NewProgress()
	ok(Daily.FirstTry(progress, "2026-12-23"))
	eq(Daily.Start(progress, "2026-12-23"), true)
	ok(not Daily.FirstTry(progress, "2026-12-23"))
	eq(Daily.Start(progress, "2026-12-23"), false, "a second try is practice")
	eq(progress.daily.runs, 1)
	ok(Daily.FirstTry(progress, "2026-12-24"), "tomorrow is new")
	eq(Daily.Start(progress, "2026-12-24"), true)
	eq(progress.daily.runs, 2)
	ok(Daily.FirstTry(nil, "2026-12-23"), "no progress (a guest)")
end)

test("the daily's options: fixed rules, today's seed, the player's band", function()
	local o = Daily.Options("2026-12-23", true, 10, 12)
	eq(o.go, "new")
	eq(o.mode, "quick")
	eq(o.lifebar, "gauge")
	eq(o.loadout, "Standard")
	eq(o.heat, 0)
	eq(o.bandFloor, 10)
	eq(o.bandCeiling, 12)
	eq(o.seed, Seed.Encode(Daily.Seed("2026-12-23")))
	eq(o.daily, "2026-12-23")
	eq(o.dailyFirst, true)
end)

local COUNTS = { [9] = 18, [10] = 14, [11] = 17 }
local new_setup = function(extra)
	local o = { pn = "P1", counts = COUNTS }
	for k, v in pairs(extra or {}) do o[k] = v end
	return Setup.New(o)
end

test("setup: a Daily row under the modes for Roguelike, none for Song Path", function()
	local s = new_setup({ daily = { key = "2026-12-23", first = true } })
	eq(Setup.Rows(s)[3], "daily")
	local songs = new_setup({ rules = "songs", daily = { key = "2026-12-23", first = true } })
	for _, r in ipairs(Setup.Rows(songs)) do ok(r ~= "daily", "no daily in Song Path") end
	for _, r in ipairs(Setup.Rows(new_setup())) do ok(r ~= "daily", "none without today's date") end
end)

test("setup: Start on Daily starts it with the fixed rules, whatever is picked", function()
	local s = new_setup({ daily = { key = "2026-12-23", first = false }, lifebar = "battery",
		loadouts = { "Standard", "Tank" }, loadout = "Tank", heats = { quick = 3 } })
	s.index = 3
	local a = Setup.Input(s, "Start")
	eq(a.go, "new")
	eq(a.daily, "2026-12-23")
	eq(a.dailyFirst, false)
	eq(a.lifebar, "gauge")
	eq(a.loadout, "Standard")
	eq(a.heat, 0)
	eq(a.bandFloor, 9)
	eq(a.bandCeiling, 11)
end)

test("a daily's summary says which day and whether it counted; a retry is practice", function()
	local run = Run.New({ seed = Daily.Seed("2026-12-23"), mode = "quick", lifebar = "gauge",
		songListVersion = 1, songs = T.songPool() })
	run.daily = "2026-12-23"
	local P = R.RunState.GetPlayer(run, "P1")
	P.outcome = "lost"
	local v = SummaryView.Build(run, "P1")
	ok(v.subtitle:find("^Daily Dec 23 first try"), v.subtitle)
	run.dailyPractice = true
	v = SummaryView.Build(run, "P1")
	ok(v.subtitle:find("^Daily Dec 23 practice"), v.subtitle)
	local retry = SummaryView.NextRun(run, "retry")
	eq(retry.daily, "2026-12-23")
	eq(retry.dailyFirst, false)
	eq(SummaryView.NextRun(run, "new").daily, nil, "a new run after the daily is a normal run")
end)
