local T, sandbox = ...
local R = sandbox()
local SongResult = R.SongResult
local test, eq, ok = T.test, T.eq, T.ok

test("Misses, Decents, hit mines and dropped holds each cost a life", function()
	eq(SongResult.ExpectedLives(10, { W1 = 300, W4 = 2, Miss = 1, HitMine = 1 }, 1), 5)
	eq(SongResult.ExpectedLives(10, { W1 = 300, W2 = 40, W3 = 10 }, 0), 10, "Greats and better are free")
end)

test("a Way Off costs what a Miss does", function()
	eq(SongResult.ExpectedLives(10, { W5 = 2 }, 0), 8)
end)

test("expected lives stop at 0", function()
	eq(SongResult.ExpectedLives(3, { Miss = 9 }, 0), 0)
end)

local stats = function(extra)
	local s = {
		percent = 0.9512, counts = { W1 = 300, W2 = 50, W4 = 1, Miss = 1 }, letGo = 0,
		maxCombo = 210, endCombo = 80, failed = false, lives = 8, startLives = 10, meter = 10,
	}
	for k, v in pairs(extra or {}) do s[k] = v end
	return s
end

test("engine stats become a result for Run.SongFinished", function()
	local result, note = SongResult.FromStats(stats())
	T.same(result, {
		score = 0.9512,
		counts = { W1 = 300, W2 = 50, W3 = 0, W4 = 1, W5 = 0, Miss = 1, HitMine = 0 },
		maxCombo = 210, endCombo = 80, life = 8, failed = false, meter = 10,
	})
	eq(note, nil)
end)

test("without the life meter's count, the judgments decide", function()
	local result = SongResult.FromStats(stats({ lives = false }))
	eq(result.life, 8)
	result = SongResult.FromStats(stats({ lives = nil }))
	eq(result.life, 8)
end)

test("the engine's lives win when they disagree, with a note", function()
	local result, note = SongResult.FromStats(stats({ lives = 7 }))
	eq(result.life, 7)
	ok(note and note:find("7") and note:find("8"))
end)

test("a failed song ends at 0 lives", function()
	local result, note = SongResult.FromStats(stats({ failed = true, lives = 2 }))
	eq(result.life, 0)
	eq(result.failed, true)
	eq(note, nil)
end)

test("scores are kept between 0 and 1", function()
	eq(SongResult.FromStats(stats({ percent = -0.1 })).score, 0)
	eq(SongResult.FromStats(stats({ percent = 1.2 })).score, 1)
end)

test("a result plays through Run.SongFinished", function()
	local run = R.Run.New({ seed = 5, mode = "quick", lifebar = "battery", songListVersion = 1, songs = T.songPool() })
	local p = R.RunState.GetPlayer(run, "P1")
	R.Run.Go(run, "P1", R.Run.Choices(run, "P1")[1])
	local report = R.Run.SongFinished(run, "P1", (SongResult.FromStats(stats())))
	ok(report.cleared)
	eq(p.life, 8)
	ok(report.payout.coins > 0)
end)
