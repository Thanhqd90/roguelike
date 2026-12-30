local T, sandbox = ...
local R = sandbox()
local RunState = R.RunState
local test, eq, ok = T.test, T.eq, T.ok

-- Every run needs a song list version; tests use 1 unless they say.
local new_run = function(options)
	if options.songListVersion == nil then options.songListVersion = 1 end
	return RunState.New(options)
end

local battery = function(mode)
	local run = new_run({ seed = 12345, mode = mode or "standard", lifebar = "battery" })
	return run, RunState.GetPlayer(run, "P1")
end

local gauge = function()
	local run = new_run({ seed = 12345, mode = "standard", lifebar = "gauge" })
	return run, RunState.GetPlayer(run, "P1")
end

-- A Gauge run's bar set back to exactly 100%, for the per-song rules.
local gauge100 = function()
	local run, p = gauge()
	p.maxLife, p.life = 1000, 1000
	return run, p
end

-- -----------------------------------------------------------------------
-- new runs

test("a new Standard Battery run starts with an extra heart", function()
	local run, p = battery()
	eq(run.version, RunState.Version)
	eq(run.mode, "standard")
	eq(run.stepType, "singles")
	eq(p.life, 5)
	eq(p.maxLife, 5)
	eq(p.coins, 0)
	eq(#p.powerups, 0)
	eq(p.songInProgress, false)
end)

test("Long starts like Standard: an extra heart, no coins", function()
	local run, p = battery("long")
	eq(run.mode, "long")
	eq(p.maxLife, 5)
	eq(p.coins, 0)
end)

test("Standard, Long and Endless open a slot per mini boss, up to 7; Quick stays at 5", function()
	for _, mode in ipairs({ "standard", "long", "endless" }) do
		local run, p = battery(mode)
		eq(RunState.Slots(p), 5, mode .. " starts with 5 slots")
		eq(RunState.OpenSlot(run, p), 6)
		eq(RunState.OpenSlot(run, p), 7)
		eq(RunState.OpenSlot(run, p), nil, "7 at most")
		eq(RunState.Slots(p), 7)
	end
	local run, p = battery("quick")
	eq(RunState.OpenSlot(run, p), nil, "Quick keeps 5")
	eq(RunState.Slots(p), 5)
	eq(RunState.Slots({ powerups = {} }), 5, "a save from before slots grew")
end)

test("an opened slot takes a 6th power-up", function()
	local run, p = battery()
	for _, id in ipairs({ "Interest", "Vampire", "Coupon", "SpareParts", "MineSweeper" }) do ok(RunState.AddPowerup(p, id, 0), id) end
	eq(select(2, RunState.CanAddPowerup(p, "Mender")), "full")
	RunState.OpenSlot(run, p)
	ok(RunState.CanAddPowerup(p, "Mender"))
end)

test("Quick starts with 30 coins and the usual 4 hearts", function()
	local _, p = battery("quick")
	eq(p.coins, 30)
	eq(p.maxLife, 4)
end)

test("Song Path runs get no extra heart in Standard", function()
	local run = new_run({ seed = 1, mode = "standard", lifebar = "battery", rules = "songs" })
	eq(RunState.GetPlayer(run, "P1").maxLife, 4)
	run = new_run({ seed = 1, mode = "standard", lifebar = "gauge", rules = "songs" })
	eq(RunState.GetPlayer(run, "P1").maxLife, 1000)
end)

test("Standard Gauge starts at a full bar of 22 hearts (110%)", function()
	local _, p = gauge()
	eq(p.life, 1100)
	eq(RunState.Hearts(p), 22)
	eq(RunState.MaxHearts(p), 22)
end)

test("unknown settings are refused", function()
	T.raises(function() new_run({ seed = 1, mode = "marathon", lifebar = "battery" }) end)
	T.raises(function() new_run({ seed = 1, mode = "quick", lifebar = "hearts" }) end)
	T.raises(function() new_run({ seed = 1, mode = "quick", lifebar = "battery", stepType = "doubles" }) end)
	T.raises(function() new_run({ mode = "quick", lifebar = "battery" }) end)
	T.raises(function() RunState.GetPlayer(new_run({ seed = 1, mode = "quick", lifebar = "battery" }), "P2") end)
end)

test("a run needs a song list version from 0 to 999, and 0 needs its folders", function()
	T.raises(function() RunState.New({ seed = 1, mode = "quick", lifebar = "battery" }) end)
	T.raises(function() new_run({ seed = 1, mode = "quick", lifebar = "battery", songListVersion = 0 }) end)
	T.raises(function() new_run({ seed = 1, mode = "quick", lifebar = "battery", songListVersion = 1000 }) end)
	T.raises(function() new_run({ seed = 1, mode = "quick", lifebar = "battery", songListVersion = 1.5 }) end)
	eq(new_run({ seed = 1, mode = "quick", lifebar = "battery", songListVersion = 3 }).songListVersion, 3)
	local own = new_run({ seed = 1, mode = "quick", lifebar = "battery", songListVersion = 0,
		folders = { "ITL Online 2026" }, maxLength = 180 })
	T.same(own.folders, { "ITL Online 2026" })
	eq(own.maxLength, 180)
	-- a starter list run doesn't keep folders
	eq(new_run({ seed = 1, mode = "quick", lifebar = "battery", songListVersion = 2, folders = { "X" } }).folders, nil)
end)

test("a run's shareable run code", function()
	local Seed = R.Seed
	local run = new_run({ seed = Seed.Decode("7F3K92QD"), mode = "standard", lifebar = "battery" })
	eq(RunState.RunCode(run), "7F3K-92QD-SB1-0911")
	run = new_run({ seed = Seed.Decode("7F3K92QD"), mode = "quick", lifebar = "gauge", songListVersion = 12,
		bandFloor = 3, bandCeiling = 7 })
	eq(RunState.RunCode(run), "7F3K-92QD-QG12-0307")
end)

test("a run code gives back the same run", function()
	local Seed = R.Seed
	local run = new_run({ seed = 987654321, mode = "quick", lifebar = "gauge", songListVersion = 4,
		bandFloor = 10, bandCeiling = 13 })
	local parsed = Seed.ParseRunCode(RunState.RunCode(run))
	local again = new_run({
		seed = Seed.Decode(parsed.code), mode = parsed.mode,
		lifebar = parsed.lifebar, songListVersion = parsed.songListVersion,
		bandFloor = parsed.band.floor, bandCeiling = parsed.band.ceiling,
	})
	T.same(again, run)
end)

-- -----------------------------------------------------------------------
-- life

test("Battery heals cap at max and damage stops at 0", function()
	local _, p = battery()
	RunState.Damage(p, 3)
	eq(p.life, 2)
	eq(RunState.Heal(p, 10), 3, "only 3 hearts were missing")
	eq(p.life, 5)
	eq(RunState.Damage(p, 20), 5)
	eq(p.life, 0)
	ok(RunState.IsDead(p))
end)

test("Gauge hearts are 5% of the starting bar", function()
	local _, p = gauge()
	RunState.Damage(p, 2.5)
	eq(p.life, 975)
	eq(RunState.Hearts(p), 19.5)
	RunState.Heal(p, 1)
	eq(p.life, 1025)
	ok(not RunState.IsDead(p))
end)

test("+1 max heart: 3 of 5 hearts becomes 4 of 6", function()
	local _, p = battery()
	RunState.Damage(p, 2)
	ok(RunState.GrowMaxLife(p))
	eq(p.life, 4)
	eq(p.maxLife, 6)
end)

test("Battery max life caps at 8", function()
	local _, p = battery()
	for _ = 1, 3 do ok(RunState.GrowMaxLife(p)) end
	eq(p.maxLife, 8)
	ok(not RunState.GrowMaxLife(p), "no room past 8")
	eq(p.maxLife, 8)
	eq(p.life, 8)
end)

test("Gauge grows by 5% per max heart, up to 150%", function()
	local _, p = gauge()
	RunState.Damage(p, 6)
	ok(RunState.GrowMaxLife(p))
	eq(p.maxLife, 1150)
	eq(p.life, 850, "the new part arrives full, old damage stays")
	for _ = 1, 7 do RunState.GrowMaxLife(p) end
	eq(p.maxLife, 1500)
	ok(not RunState.GrowMaxLife(p))
end)

-- -----------------------------------------------------------------------
-- coins and power-ups

test("spending more than you have spends nothing", function()
	local _, p = battery("quick")
	ok(not RunState.SpendCoins(p, 31))
	eq(p.coins, 30)
	ok(RunState.SpendCoins(p, 30))
	eq(p.coins, 0)
	T.raises(function() RunState.AddCoins(p, 1.5) end)
	T.raises(function() RunState.AddCoins(p, -1) end)
end)

test("one of each power-up, 5 slots", function()
	local _, p = battery()
	ok(RunState.AddPowerup(p, "Interest", 20))
	local added, reason = RunState.AddPowerup(p, "Interest", 20)
	eq(added, false)
	eq(reason, "held")
	for _, id in ipairs({ "Vampire", "Scout", "Reroll", "Phoenix" }) do
		ok(RunState.AddPowerup(p, id, 45))
	end
	eq(#p.powerups, 5)
	added, reason = RunState.AddPowerup(p, "Blindfold", 45)
	eq(added, false)
	eq(reason, "full")
	ok(RunState.HasPowerup(p, "Scout"))
	ok(not RunState.HasPowerup(p, "Blindfold"))
end)

test("selling returns half the price paid, rounded up", function()
	eq(RunState.SellPrice(20), 10)
	eq(RunState.SellPrice(45), 23)
	eq(RunState.SellPrice(0), 10, "free power-ups sell for 10")
	eq(RunState.SellPrice(1), 1)

	local _, p = battery()
	RunState.AddPowerup(p, "Vampire", 45)
	RunState.AddPowerup(p, "Scout", 52)
	eq(RunState.SellPowerup(p, "Vampire"), 23)
	eq(p.coins, 23)
	eq(RunState.SellPowerup(p, "Vampire"), nil, "can't sell it twice")
	eq(#p.powerups, 1)
	eq(p.powerups[1].id, "Scout")
end)

test("removing a used-up power-up gives no refund", function()
	local _, p = battery()
	RunState.AddPowerup(p, "Phoenix", 80)
	eq(RunState.RemovePowerup(p, "Phoenix").paid, 80)
	eq(p.coins, 0)
	eq(RunState.RemovePowerup(p, "Phoenix"), nil)
end)

-- -----------------------------------------------------------------------
-- interrupted songs

test("an interrupted song costs 1 heart on continue", function()
	local _, p = battery()
	RunState.StartSong(p)
	ok(RunState.ResumeInterrupted(p))
	eq(p.life, 4)
	eq(p.songInProgress, false)
	ok(not RunState.ResumeInterrupted(p), "continuing again costs nothing more")
	eq(p.life, 4)
end)

test("a finished song costs nothing on continue", function()
	local _, p = battery()
	RunState.StartSong(p)
	RunState.FinishSong(p)
	ok(not RunState.ResumeInterrupted(p))
	eq(p.life, 5)
end)

test("an interrupted song at 1 heart ends the run", function()
	local _, p = battery()
	RunState.Damage(p, 4)
	ok(RunState.InterruptWouldEnd(p), "the pause warning should say so")
	RunState.StartSong(p)
	RunState.ResumeInterrupted(p)
	ok(RunState.IsDead(p))
end)

test("the pause warning only applies at 1 heart on Battery", function()
	local _, p = battery()
	RunState.Damage(p, 3)
	ok(not RunState.InterruptWouldEnd(p), "2 hearts left")
end)

test("on Gauge, an interruption ends the run at 5% or less", function()
	local _, p = gauge()
	RunState.Damage(p, 20.8)  -- 6% left
	ok(not RunState.InterruptWouldEnd(p))
	RunState.Damage(p, 0.2)   -- exactly 5%: the cost would empty the gauge
	ok(RunState.InterruptWouldEnd(p))
	RunState.StartSong(p)
	RunState.ResumeInterrupted(p)
	ok(RunState.IsDead(p))

	_, p = gauge()
	RunState.Damage(p, 21)    -- 5% left
	ok(RunState.InterruptWouldEnd(p))
	RunState.StartSong(p)
	RunState.ResumeInterrupted(p)
	ok(RunState.IsDead(p))
end)

-- -----------------------------------------------------------------------
-- streams

test("every player gets the same streams from one seed", function()
	local run = new_run({ seed = 999, mode = "standard", lifebar = "battery", players = { "P1", "P2" } })
	for _, name in ipairs(RunState.StreamNames) do
		eq(RunState.Stream(run, "P1", name):Int(1, 1e9), RunState.Stream(run, "P2", name):Int(1, 1e9), name)
	end
end)

test("players' streams are separate", function()
	local run = new_run({ seed = 999, mode = "standard", lifebar = "battery", players = { "P1", "P2" } })
	local p1 = RunState.Stream(run, "P1", "map")
	for _ = 1, 5 do p1:Next() end
	local fresh = new_run({ seed = 999, mode = "standard", lifebar = "battery" })
	eq(RunState.Stream(run, "P2", "map"):Int(1, 1e9), RunState.Stream(fresh, "P1", "map"):Int(1, 1e9))
end)

test("rerolling one shop doesn't change another", function()
	local a = new_run({ seed = 31337, mode = "standard", lifebar = "battery" })
	local b = new_run({ seed = 31337, mode = "standard", lifebar = "battery" })
	local first = RunState.Stream(a, "P1", "shop", "1-2")
	for _ = 1, 10 do first:Next() end  -- lots of rerolls in shop 1-2
	eq(RunState.Stream(a, "P1", "shop", "2-1"):Int(1, 1e9), RunState.Stream(b, "P1", "shop", "2-1"):Int(1, 1e9))
end)

test("a keyed stream picks up where it left off", function()
	local run = new_run({ seed = 5, mode = "quick", lifebar = "battery" })
	local fresh = new_run({ seed = 5, mode = "quick", lifebar = "battery" })
	RunState.Stream(run, "P1", "shop", "1-2"):Next()
	local second = RunState.Stream(run, "P1", "shop", "1-2"):Next()
	local s = RunState.Stream(fresh, "P1", "shop", "1-2")
	s:Next()
	eq(second, s:Next())
end)

test("unknown stream names are refused", function()
	local run = new_run({ seed = 5, mode = "quick", lifebar = "battery" })
	T.raises(function() RunState.Stream(run, "P1", "songs") end)
end)

-- -----------------------------------------------------------------------
-- saving

-- A run must be plain data: no functions, metatables or shared tables, so
-- it can be written to JSON and read back.
local function check_plain(v, seen, path)
	local t = type(v)
	if t == "string" or t == "boolean" then return end
	if t == "number" then
		ok(v == v and v ~= math.huge and v ~= -math.huge, path .. " is not a finite number")
		return
	end
	ok(t == "table", path .. " is a " .. t)
	ok(getmetatable(v) == nil, path .. " has a metatable")
	ok(not seen[v], path .. " is shared or cyclic")
	seen[v] = true
	for k, x in pairs(v) do
		ok(type(k) == "string" or type(k) == "number", path .. " has a " .. type(k) .. " key")
		check_plain(x, seen, path .. "." .. tostring(k))
	end
end

test("a run in progress is plain data", function()
	local run, p = battery()
	RunState.AddPowerup(p, "Interest", 20)
	RunState.Stream(run, "P1", "shop", "1-2"):Next()
	RunState.StartSong(p)
	check_plain(run, {}, "run")
end)

test("a deep copy of a saved run plays on identically", function()
	local deep = function(v)
		local function c(x)
			if type(x) ~= "table" then return x end
			local t = {}
			for k, y in pairs(x) do t[k] = c(y) end
			return t
		end
		return c(v)
	end
	local run = battery()
	RunState.Stream(run, "P1", "map"):Next()
	local loaded = deep(run)
	T.same(loaded, run)
	eq(RunState.Stream(loaded, "P1", "map"):Next(), RunState.Stream(run, "P1", "map"):Next())
end)

-- -----------------------------------------------------------------------
-- what a song costs

test("on Battery every Miss, Decent, hit mine and dropped hold costs a heart", function()
	T.same(RunState.SongLifeRules.battery, { Miss = 1, W3 = 0, W4 = 1, HitMine = 1, LetGo = 1 })
end)

test("Brittle makes Greats cost; Soft Step frees Decents; Grip frees dropped holds", function()
	T.same(RunState.LifeRules("battery", { brittle = true }), { Miss = 1, W3 = 1, W4 = 1, HitMine = 1, LetGo = 1 })
	T.same(RunState.LifeRules("battery", { softStep = true, grip = true }), { Miss = 1, W3 = 0, W4 = 0, HitMine = 1, LetGo = 0 })
	T.same(RunState.LifeRules("gauge", {}), { W4 = -0.02 })
	T.same(RunState.LifeRules("gauge", { brittle = true, grip = true }), { W3 = -0.02, W4 = -0.02, LetGo = 0 })
	T.same(RunState.LifeRules("gauge", { softStep = true }), { W4 = 0 })
end)

test("a Gauge song takes the song's life rules", function()
	local run = RunState.New({ seed = 1, mode = "standard", lifebar = "gauge", songListVersion = 1 })
	local p = RunState.GetPlayer(run, "P1")
	local g = RunState.GaugeSong(p, { W3 = 0.002, W4 = 0, LetGo = -0.08 }, { rules = RunState.LifeRules("gauge", { brittle = true, grip = true }) })
	ok(g.values.W3 < 0, "a Great takes life")
	eq(g.values.LetGo, 0)
end)

test("on Gauge a Decent takes 2% of the bar", function()
	eq(RunState.SongLifeRules.gauge.W4, -0.02)
end)

-- -----------------------------------------------------------------------
-- a Gauge song's lifebar

local ITG = { W1 = 0.008, W2 = 0.008, W3 = 0.004, W4 = 0, W5 = -0.05, Miss = -0.1, HitMine = -0.05, Held = 0.008, LetGo = -0.08 }
local near = function(a, b, what) ok(math.abs(a - b) < 1e-9, (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b)) end

test("a Gauge song starts the bar at the run's life, refilling at 25%", function()
	local _, p = gauge100()
	local song = RunState.GaugeSong(p, ITG)
	near(song.start, 1, "full bar")
	near(song.values.Miss, -0.1, "Miss")
	near(song.values.W4, -0.02, "Decent takes 2%")
	near(song.values.W1, 0.002, "Fantastic refills at a quarter")
	near(song.values.Held, 0.002, "held holds too")
	eq(song.pressure.level, 1)
	p.life = 730
	near(RunState.GaugeSong(p, ITG).start, 0.73, "73%")
end)

test("after bosses, losses drain more and refill drops", function()
	local _, p = gauge100()
	p.bossesBeaten = 1
	local song = RunState.GaugeSong(p, ITG)
	near(song.values.Miss, -0.115, "Miss x1.15")
	near(song.values.W1, 0.0016, "refill 20%")
	p.bossesBeaten = 2
	song = RunState.GaugeSong(p, ITG)
	near(song.values.Miss, -0.13, "Miss x1.3")
	near(song.values.LetGo, -0.104, "dropped hold x1.3")
	near(song.values.W1, 0.0012, "refill 15%")
	eq(RunState.PressureName(song.pressure.level), "III")
	p.bossesBeaten = 5
	song = RunState.GaugeSong(p, ITG)
	near(song.values.Miss, -0.175, "Miss x1.75")
	eq(song.values.W1, 0, "no refill from the fifth boss")
end)

test("a bigger max life makes each loss a smaller slice of the bar", function()
	local _, p = gauge()
	p.maxLife, p.life = 1200, 900
	local song = RunState.GaugeSong(p, ITG)
	near(song.start, 0.75, "900 of 1200")
	-- a Miss still costs 10% of the starting bar: 100 of 1200 units
	near(song.values.Miss * p.maxLife, -100, "Miss in units")
	near(song.values.W4 * p.maxLife, -20, "Decent in units")
	local life, max_life = RunState.GaugePercent(p)
	eq(life, 90)
	eq(max_life, 120)
end)

test("Drain halves refill during a Gauge song", function()
	local _, p = gauge100()
	local plain = RunState.GaugeSong(p, ITG)
	local song = RunState.GaugeSong(p, ITG, { halfHeal = true })
	ok(plain.values.W1 > 0)
	near(song.values.W1, plain.values.W1 / 2, "half refill")
	near(song.values.Held, plain.values.Held / 2, "half refill")
	near(song.values.Miss, -0.1, "losses as usual")
end)

test("the pressure tag shows on Gauge from Pressure II", function()
	local _, p = gauge()
	eq(RunState.PressureTag(p), nil, "Pressure I: where every Gauge run starts")
	p.bossesBeaten = 1
	eq(RunState.PressureTag(p), "PRESSURE II \194\183 losses x1.15, refill 20%")
	p.bossesBeaten = 2
	eq(RunState.PressureTag(p), "PRESSURE III \194\183 losses x1.3, refill 15%")
	p.bossesBeaten = 3
	eq(RunState.PressureTag(p), "PRESSURE IV \194\183 losses x1.45, refill 10%")
	local _, b = battery()
	b.bossesBeaten = 2
	eq(RunState.PressureTag(b), nil, "Battery has no gauge")
end)
