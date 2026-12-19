local T, sandbox = ...
local R = sandbox()
local Recovery, RunState = R.Recovery, R.RunState
local test, eq, ok = T.test, T.eq, T.ok

local rules = function(changes) return RunState.LifeRules("battery", changes) end

test("Fantastic +3, Excellent +2, Great and held freezes +1", function()
	local s = Recovery.New()
	Recovery.Judge(s, "W1", rules(), true)
	Recovery.Judge(s, "W2", rules(), true)
	Recovery.Judge(s, "W3", rules(), true)
	Recovery.Judge(s, "Held", rules(), true)
	eq(s.points, 7)
end)

test("anything that costs a heart resets the count", function()
	for _, kind in ipairs({ "W4", "W5", "Miss", "HitMine", "LetGo" }) do
		local s = Recovery.New()
		Recovery.Judge(s, "W1", rules(), true)
		local got, reset = Recovery.Judge(s, kind, rules(), true)
		eq(got, 0)
		eq(reset, true, kind)
		eq(s.points, 0, kind)
	end
end)

test("the song's rules decide: Brittle resets on a Great, Soft Step and Grip don't reset", function()
	local s = Recovery.New()
	Recovery.Judge(s, "W1", rules({ brittle = true }), true)
	Recovery.Judge(s, "W3", rules({ brittle = true }), true)
	eq(s.points, 0)
	Recovery.Judge(s, "W1", rules({ softStep = true, grip = true }), true)
	Recovery.Judge(s, "W4", rules({ softStep = true, grip = true }), true)
	Recovery.Judge(s, "LetGo", rules({ softStep = true, grip = true }), true)
	eq(s.points, 3, "a free Decent or drop scores nothing but keeps the count")
end)

test("every 900 points is one heart back", function()
	local s, hearts = Recovery.New(), 0
	for _ = 1, 600 do hearts = hearts + Recovery.Judge(s, "W1", rules(), true) end
	eq(hearts, 2)
	eq(s.earned, 2)
	eq(s.points, 0)
end)

test("at max hearts the count stops, full", function()
	local s = Recovery.New()
	for _ = 1, 400 do eq(Recovery.Judge(s, "W1", rules(), false), 0) end
	eq(s.points, Recovery.Goal)
	eq(Recovery.Fill(s), 1)
	eq(Recovery.Judge(s, "W1", rules(), true), 1, "a heart as soon as there's room")
end)

test("song results count hearts won back, with or without a shield", function()
	local base = { percent = 0.95, counts = { W1 = 900, Miss = 2 }, startLives = 3, rules = rules() }
	base.lives, base.recovered = 3, 2
	local res, note = R.SongResult.FromStats(base)
	eq(res.life, 3)
	eq(note, nil, "2 lost, 2 won back")
	-- shield: lost one (the spare), won one back
	res = R.SongResult.FromStats({ percent = 0.95, counts = { W1 = 300, Miss = 1 }, startLives = 3, shield = 1,
		lives = 4, recovered = 1, shieldUp = false, rules = rules() })
	eq(res.life, 4)
	eq(res.shielded, true)
end)
