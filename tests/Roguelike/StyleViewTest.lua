-- The style screen: Continue, Roguelike or Song Path, before run setup.
local T, sandbox = ...
local R = sandbox()
local StyleView, Run = R.StyleView, R.Run
local test, eq, ok = T.test, T.eq, T.ok

local saved_run = function(rules)
	return Run.New({ seed = 12345, mode = "quick", lifebar = "battery",
		songListVersion = 1, songs = T.songPool(), rules = rules })
end

local press = function(view, ...)
	local action
	for i = 1, select("#", ...) do action = StyleView.Input(view, (select(i, ...))) end
	return action
end

test("without a saved run: the two styles, starting on the last one picked", function()
	local v = StyleView.New({ pn = "P1" })
	T.same(StyleView.Rows(v), { "full", "songs" })
	eq(v.index, 1)
	eq(StyleView.Row(v, 1).label, "Roguelike")
	eq(StyleView.Row(v, 2).label, "Song Path")
	ok(StyleView.Row(v, 2).desc:find("No shops"), StyleView.Row(v, 2).desc)
	eq(StyleView.New({ pn = "P1", last = "songs" }).index, 2)
	T.same(press(v, "Start"), { go = "setup", rules = "full" })
	T.same(press(v, "Down", "Start"), { go = "setup", rules = "songs" })
	-- Down wraps
	press(v, "Down")
	eq(v.index, 1)
end)

test("a saved run puts Continue first, with its style, and the cursor on it", function()
	local run = saved_run("songs")
	run.players.P1.stage = 1
	local v = StyleView.New({ pn = "P1", saved = run, last = "full" })
	T.same(StyleView.Rows(v), { "continue", "full", "songs" })
	eq(v.index, 1)
	local r = StyleView.Row(v, 1)
	eq(r.value, "Song Path \194\183 Quick \194\183 Stage 2 of 5")
	eq(r.desc, "4 hearts")
	T.same(press(v, "Start"), { go = "continue" })
	local full = StyleView.Row(StyleView.New({ pn = "P1", saved = saved_run() }), 1)
	ok(full.value:find("^Roguelike"), full.value)
	ok(full.desc:find("coins"), full.desc)
end)

test("a finished run, or another player's, isn't offered", function()
	local run = saved_run()
	run.players.P1.outcome = "lost"
	T.same(StyleView.Rows(StyleView.New({ pn = "P1", saved = run })), { "full", "songs" })
	T.same(StyleView.Rows(StyleView.New({ pn = "P2", saved = saved_run() })), { "full", "songs" })
end)

test("Back asks first, a second Back leaves, and anything else cancels it", function()
	local v = StyleView.New({ pn = "P1" })
	eq(press(v, "Back"), nil)
	ok(v.message:find("Press Back again"))
	press(v, "Down")
	eq(v.confirm, nil)
	eq(v.message, nil)
	eq(press(v, "Back"), nil)
	T.same(press(v, "Back"), { go = "leave" })
end)
