local T, sandbox = ...
local R = sandbox()
local ResultsView, Run, RunState = R.ResultsView, R.Run, R.RunState
local test, eq, ok = T.test, T.eq, T.ok

local POOL = T.songPool()

-- A Standard Battery run, on its first song.
local on_song = function()
	local run = Run.New({ seed = 21, mode = "standard", lifebar = "battery",
		songListVersion = 1, bandFloor = 9, bandCeiling = 11, songs = POOL })
	local player = RunState.GetPlayer(run, "P1")
	Run.Go(run, "P1", run.map.start[1])
	return run, player
end

local values = function(rows)
	local t = {}
	for i, r in ipairs(rows) do t[i] = r[1] .. " | " .. r[2] end
	return t
end

test("the score band behind the base", function()
	eq(ResultsView.ScoreBand(0.9742), "96-97.99%")
	eq(ResultsView.ScoreBand(0.995), "99% and up")
	eq(ResultsView.ScoreBand(0.99), "99% and up")
	eq(ResultsView.ScoreBand(0.88), "88-90.99%")
	eq(ResultsView.ScoreBand(0.8799), "below 88%")
end)

test("payout rows follow the payout order and match the report", function()
	local run, player = on_song()
	local node = Run.Node(run, "P1")
	local report = Run.SongFinished(run, "P1", { score = 0.9742,
		counts = { W1 = 300, W2 = 21 }, maxCombo = 321, endCombo = 321, life = player.life })
	local rows = ResultsView.PayoutRows(run, "P1", report)
	local p = report.payout
	eq(#rows, 3)
	eq(rows[1][1], "Base: 96-97.99%")
	eq(rows[1][2], tostring(p.base))
	eq(rows[2][1], "Plate: Full Excellent Combo")
	eq(rows[2][2], "x1.5 = " .. p.afterPlate)
	eq(rows[3][1], "Bonuses: " .. ResultsView.TierNames[node.tier] .. ", Battery")
	eq(rows[3][2], ("x%g = %d"):format(1 + p.bonusPercent / 100, p.afterBonuses))
	eq(p.afterBonuses, p.coins)
end)

test("power-up multipliers and interest get their own rows", function()
	local run, player = on_song()
	ok(RunState.AddPowerup(player, "StreakFever", 45))
	ok(RunState.AddPowerup(player, "Interest", 20))
	-- a Full Excellent Combo, so the multipliers stay under the 4x cap
	local report = Run.SongFinished(run, "P1", { score = 0.99,
		counts = { W1 = 399, W2 = 1 }, maxCombo = 400, endCombo = 400, life = player.life })
	local rows = values(ResultsView.PayoutRows(run, "P1", report))
	eq(#rows, 5)
	ok(rows[4]:find("^Power%-ups: Streak Fever | x1.5 = %d+$"), rows[4])
	eq(rows[5], "Interest (paid after) | +" .. report.interest)
	local s = ResultsView.Summary(run, "P1", report)
	eq(s.earned, report.payout.coins + report.interest)
	eq(s.total, player.coins)
	local kinds = {}
	for _, f in ipairs(s.fired) do kinds[f.text:match("^[^:]+")] = f.kind end
	eq(kinds["Streak Fever"], "pay")
	eq(kinds["Interest"], "other")
end)

test("a cleared song: heading, hearts lost and what comes next", function()
	local run, player = on_song()
	local start = player.life
	local report = Run.SongFinished(run, "P1", { score = 0.95,
		counts = { W1 = 300, Miss = 3 }, maxCombo = 200, endCombo = 50, life = start - 3 })
	local s = ResultsView.Summary(run, "P1", report)
	ok(s.heading:find("^STAGE 1 \194\183 CLEARED$"), s.heading)
	eq(s.warn, false)
	eq(s.lost, 3)
	eq(s.hearts, RunState.Hearts(player))
	eq(s.next, "Continue to map")
end)

test("a failed song pays nothing and ends the run", function()
	local run, player = on_song()
	local report = Run.SongFinished(run, "P1", { score = 0.6,
		counts = { W1 = 100, Miss = 40 }, maxCombo = 50, endCombo = 0, life = 0, failed = true })
	eq(#ResultsView.PayoutRows(run, "P1", report), 0)
	local s = ResultsView.Summary(run, "P1", report)
	ok(s.heading:find("FAILED$"), s.heading)
	eq(s.warn, true)
	eq(s.earned, 0)
	eq(s.outcome, "lost")
	eq(s.next, "Run over.")
end)

test("the timing histogram bins offsets, skips misses and autohits", function()
	local offsets = {
		{ 1, 0.000 }, { 2, 0.004 }, { 3, -0.004 }, { 4, 0.035 }, { 5, -0.200 },
		{ 6, "Miss" }, { 7, 0.010, true },
	}
	local h = ResultsView.Histogram(offsets, 10, 0.05)
	eq(h.misses, 1)
	-- 0.000 and 0.004 land in the bar just right of centre, -0.004 just left
	eq(h.counts[6], 2)
	eq(h.counts[5], 1)
	eq(h.counts[9], 1)  -- 0.035
	eq(h.counts[1], 1)  -- -0.200 is beyond the range: the first bar
	local total = 0
	for _, c in ipairs(h.counts) do total = total + c end
	eq(total, 5)
	ok(math.abs(h.mean - (-0.165 / 5 * 1000)) < 1e-9)
	eq(ResultsView.Histogram({}, 4, 0.05).mean, nil)
end)

test("bars are coloured by the timing window their centre falls in", function()
	local windows = { 0.023, 0.0445, 0.1035, 0.1365 }
	-- range 0.04: bar centres at 0.004, 0.012, ... 0.036 either side
	eq(ResultsView.BinWindow(5, 10, 0.04, windows), 1)
	eq(ResultsView.BinWindow(6, 10, 0.04, windows), 1)
	eq(ResultsView.BinWindow(8, 10, 0.04, windows), 1)  -- 0.020
	eq(ResultsView.BinWindow(9, 10, 0.04, windows), 2)  -- 0.028
	eq(ResultsView.BinWindow(1, 10, 0.04, windows), 2)
	eq(ResultsView.BinWindow(10, 10, 0.1, windows), 3)  -- 0.095
end)

test("Start or the timer moves on", function()
	local view = ResultsView.New()
	eq(ResultsView.Input(view, "Up"), nil)
	T.same(ResultsView.Input(view, "Start"), { go = "next" })
	eq(ResultsView.Tick(view, ResultsView.Seconds - 1), nil)
	T.same(ResultsView.Tick(view, 2), { go = "next" })
	eq(view.timer, 0)
end)

test("a level up shows a chip, and every cleared song an XP row", function()
	local run = Run.New({ seed = 21, mode = "standard", lifebar = "battery",
		songListVersion = 1, bandFloor = 9, bandCeiling = 11, songs = POOL })
	local player = RunState.GetPlayer(run, "P1")
	local leveled
	while not player.outcome and not leveled do
		T.passRewards(R, run, "P1")
		local node = Run.Go(run, "P1", Run.Choices(run, "P1")[1])
		if R.Map.IsSong(node) then
			local report = Run.SongFinished(run, "P1", { score = 0.97, counts = { W1 = 400 },
				maxCombo = 400, endCombo = 400, life = player.life })
			local s = ResultsView.Summary(run, "P1", report)
			eq(s.xp.text, "+" .. report.xp.gained .. " XP")
			eq(s.xp.barText, player.xp .. "/" .. R.Levels.Needed(R.Levels.Level(player)))
			if report.levelUp then leveled = s end
		end
	end
	ok(leveled, "a clean run levels up")
	local found
	for _, f in ipairs(leveled.fired) do
		if f.kind == "level" then found = f.text end
	end
	eq(found, "Level up: pick a reward on the map")
	eq(leveled.xp.levelText, "LEVEL 2")
end)

test("a Gauge run shows life in percent, and the map and shop do too", function()
	local run = Run.New({ seed = 21, mode = "standard", lifebar = "gauge",
		songListVersion = 1, bandFloor = 9, bandCeiling = 11, songs = POOL })
	local player = RunState.GetPlayer(run, "P1")
	Run.Go(run, "P1", run.map.start[1])
	local report = Run.SongFinished(run, "P1", { score = 0.9, counts = { W1 = 300, Miss = 2 },
		maxCombo = 150, endCombo = 100, life = 880 })
	local s = ResultsView.Summary(run, "P1", report)
	eq(s.lostLabel, "GAUGE LOST")
	eq(s.lostText, "-22%", "Standard's bar starts at 110%")
	eq(s.lifeLabel, "GAUGE")
	eq(s.lifeText, "88%/110%")
	local top = R.MapView.TopBar(run, "P1")
	T.same(top.gauge, { life = 88, max = 110 })
	ok(top.subtitle:find("Pressure I", 1, true), top.subtitle)
	T.same(R.ShopView.TopBar(run, "P1").gauge, { life = 88, max = 110 })
	-- Battery runs have no gauge
	local b = on_song()
	eq(R.MapView.TopBar(b, "P1").gauge, nil)
end)

test("the results screen's opening sound", function()
	eq(ResultsView.Sound(nil), nil)
	eq(ResultsView.Sound({ cleared = true }), "buy")
	eq(ResultsView.Sound({ cleared = false }), "deny")
	eq(ResultsView.Sound({ cleared = true, cursed = "Hidden" }), "curse")
	-- the run summary plays the run's jingle instead
	eq(ResultsView.Sound({ cleared = true, outcome = "won" }), nil)
	eq(ResultsView.Sound({ cleared = false, outcome = "lost" }), nil)
end)

test("a curse the song cast gets its own card, not a chip", function()
	local run, player = on_song()
	local report = Run.SongFinished(run, "P1", { score = 0.97, counts = { W1 = 300, W2 = 20 },
		maxCombo = 320, endCombo = 320, life = player.life })
	eq(ResultsView.Summary(run, "P1", report).curse, nil)
	report.cursed = "Hidden"
	report.fired[#report.fired + 1] = { id = "Curse", text = "Cursed: Hidden" }
	local s = ResultsView.Summary(run, "P1", report)
	eq(s.curse.name, "Hidden")
	eq(s.curse.text, R.Curses.Get("Hidden").text)
	for _, f in ipairs(s.fired) do ok(not f.text:find("Cursed"), "no curse chip: " .. f.text) end
end)

test("NEW BEST: only a cleared song that beat an older score on the chart", function()
	local cleared = { cleared = true }
	local best = R.ResultsView.Best({ index = 0, count = 3, previous = 0.91054 }, cleared)
	eq(best.title, "NEW BEST")
	eq(best.line, "was 91.05%")
	-- the chart's first score isn't a best
	eq(R.ResultsView.Best({ index = 0, count = 1 }, cleared), nil)
	-- not the top score, or not in the list at all
	eq(R.ResultsView.Best({ index = 1, count = 3, previous = 0.95 }, cleared), nil)
	eq(R.ResultsView.Best({ index = -1, count = 3 }, cleared), nil)
	-- a failed song, or nothing the engine could read
	eq(R.ResultsView.Best({ index = 0, count = 2, previous = 0.9 }, { cleared = false }), nil)
	eq(R.ResultsView.Best(nil, cleared), nil)
end)
