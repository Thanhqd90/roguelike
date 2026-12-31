local T, sandbox = ...
local R = sandbox()
local View, Achievements = R.AchievementsView, R.Achievements
local test, eq, ok = T.test, T.eq, T.ok

local progress = function()
	local p = Achievements.NewProgress()
	p.earned = { FirstSteps = "2026-12-19 10:00", Champion = true }
	p.new = { Champion = true }
	p.bosses = { Ghost = true, Tornado = true }
	return p
end

test("tiles: the first page has the 15 achievements, then the secrets", function()
	local tiles = View.Tiles(progress())
	eq(#tiles, 17)
	eq(tiles[1].name, "First Steps")
	ok(tiles[1].earned)
	ok(not tiles[1].new)
	ok(tiles[3].earned and tiles[3].new, "Champion is new")
	ok(not tiles[4].earned)
	eq(tiles[11].name, "Heavy Hitter")
	eq(tiles[14].name, "Deep End")
	eq(tiles[15].name, "Long Hauler")
	ok(tiles[16].secret)
	eq(tiles[17].name, "???")
	eq(View.Heading(progress()), "2 of 21 earned \194\183 3 secrets \194\183 0 of 22 tiers")
end)

test("the arrows move through a 6-wide grid", function()
	local v = View.New()
	View.Input(v, "Left")
	eq(v.index, 1)
	View.Input(v, "Down")
	eq(v.index, 7)
	View.Input(v, "Down")
	eq(v.index, 13)
	View.Input(v, "Down")
	eq(v.index, 13, "no fourth row")
	View.Input(v, "Right"); View.Input(v, "Right"); View.Input(v, "Right")
	eq(v.index, 16, "the third row has 4")
	View.Input(v, "Up")
	eq(v.index, 10)
	eq(View.Input(v, "Back").go, "back")
end)

test("the panel shows goal, progress, unlock and date", function()
	local v = View.New()
	local d = View.Detail(v, progress())
	eq(d.name, "First Steps")
	ok(d.earned)
	eq(d.date, "2026-12-19 10:00")
	eq(d.unlocks, "Shield, Soft Step and Difficulty Dial")
	eq(d.progress, nil)
	v.index = 10
	d = View.Detail(v, progress())
	eq(d.name, "Boss Hunter")
	eq(d.progress.n, 2)
	eq(d.progress.total, 5)
	ok(not d.earned)
	v.index = 16
	d = View.Detail(v, progress())
	eq(d.name, "???")
	eq(d.unlocks, nil)
end)

test("seeing the screen clears the new marks", function()
	local p = View.Seen(progress())
	eq(next(p.new), nil)
	ok(p.earned.Champion)
end)
