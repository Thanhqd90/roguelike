local T, sandbox = ...
local R = sandbox()
local Daily, Seed, StyleView, SummaryView, Run, Achievements =
	R.Daily, R.Seed, R.StyleView, R.SummaryView, R.Run, R.Achievements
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
local menu = function(extra)
	local o = { pn = "P1", daily = { key = "2026-12-23", label = "Dec 23", first = true } }
	for k, v in pairs(extra or {}) do o[k] = v end
	return StyleView.New(o)
end

test("main menu: a Daily row under the two styles, none without today's date", function()
	local v = menu()
	eq(StyleView.Rows(v)[3], "daily")
	eq(StyleView.Row(v, 3).value, "Dec 23 \194\183 Quick")
	eq(StyleView.Row(v, 3).desc, "First try counts")
	v.index = 3
	T.same(StyleView.Input(v, "Start"), { go = "daily" })
	for _, r in ipairs(StyleView.Rows(StyleView.New({ pn = "P1" }))) do ok(r ~= "daily") end
	eq(StyleView.Row(menu({ daily = { key = "2026-12-23", first = false } }), 3).desc, "Played today: practice")
	eq(StyleView.Row(menu({ daily = { key = "2026-12-23", guest = true } }), 3).desc, "Guests play for practice")
end)

test("main menu: the daily plays the last run's band with the fixed rules", function()
	local v = menu({ daily = { key = "2026-12-23", first = false } })
	local a = StyleView.DailyRun(v, { floor = 9, ceiling = 11 }, COUNTS)
	eq(a.go, "new")
	eq(a.daily, "2026-12-23")
	eq(a.dailyFirst, false)
	eq(a.lifebar, "gauge")
	eq(a.loadout, "Standard")
	eq(a.heat, 0)
	eq(a.bandFloor, 9)
	eq(a.bandCeiling, 11)
	-- no last band: setup's default, fitted to the charts there are
	ok(StyleView.DailyRun(v, nil, COUNTS))
	-- too few charts in the band
	local none, why = StyleView.DailyRun(v, { floor = 9, ceiling = 11 }, { [9] = 5, [10] = 5, [11] = 5 })
	eq(none, nil)
	ok(why:find("needs 30 charts"), why)
end)

test("main menu: with a saved run, the daily starts on the first Start, warned in the help", function()
	local run = Run.New({ seed = 12345, mode = "quick", lifebar = "battery", songListVersion = 1, songs = T.songPool() })
	local v = menu({ saved = run })
	eq(StyleView.Rows(v)[4], "daily")
	v.index = 4
	local _, _, tip, warn = StyleView.Help(v)
	ok(tip:find("replaces your saved run"), tip)
	eq(warn, true)
	T.same(StyleView.Input(v, "Start"), { go = "daily" })
	-- no warning without a saved run
	local plain = menu()
	plain.index = 3
	local _, _, tip2, warn2 = StyleView.Help(plain)
	ok(not warn2, tostring(tip2))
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
