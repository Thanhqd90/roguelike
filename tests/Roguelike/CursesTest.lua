local T, sandbox = ...
local R = sandbox()
local Curses, RunState = R.Curses, R.RunState
local test, eq, ok = T.test, T.eq, T.ok

local player_for = function(lifebar)
	local run = RunState.New({ seed = 1, mode = "standard", lifebar = lifebar or "battery", songListVersion = 1 })
	return RunState.GetPlayer(run, "P1")
end

test("12 curses and 13 bosses, 5 of them final only", function()
	eq(#Curses.List, 12)
	T.same(Curses.BossIds, { "Ghost", "Tornado", "DJRewind", "Perfectionist", "MirrorTwins", "CaptainSwell", "Jester",
		"Leech", "Static", "Vertigo", "Conductor", "Hydra", "Wall" })
	local finals = {}
	for _, b in ipairs(Curses.Bosses) do if b.final then finals[#finals + 1] = b.id end end
	T.same(finals, { "Static", "Vertigo", "Conductor", "Hydra", "Wall" })
	T.raises(function() Curses.Get("ArrowColorLock") end, "Arrow Color Lock waits for later")
end)

test("each boss has its twist", function()
	eq(Curses.TwistFor("Ghost").id, "Blackout")
	eq(Curses.TwistFor("Ghost").hiddenFinalSeconds, 12)
	eq(Curses.TwistFor("DJRewind").rate, 1.1)
	eq(Curses.TwistFor("Tornado").halfHeal, true)
	eq(Curses.TwistFor("TheWall"), nil)
	eq(Curses.TwistFor("Perfectionist").brittle, true)
	eq(Curses.TwistFor("MirrorTwins").turn, "Mirror")
	eq(Curses.TwistFor("CaptainSwell").tipsy, 0.5)
	eq(Curses.TwistFor("Jester").turn, "LeftRight")
end)

test("every boss's attacks are known attacks", function()
	for _, b in ipairs(Curses.Bosses) do
		for _, a in ipairs(b.attacks) do
			ok(R.BossFight.Attacks[a] or a == "Perspective" or a == "Speed", b.id .. ": " .. a)
		end
		ok(b.taunt ~= "" and b.name ~= "", b.id)
	end
end)

test("Hidden lasts 3 songs, Drunk 2", function()
	local p = player_for()
	Curses.Add(p, "Hidden")
	Curses.Add(p, "Drunk")
	eq(#Curses.Tick(p, false), 0)
	T.same(Curses.Tick(p, false), { "Drunk" })
	T.same(Curses.Tick(p, false), { "Hidden" })
end)

test("Shuffle lasts until the next boss", function()
	local p = player_for()
	Curses.Add(p, "Shuffle")
	for _ = 1, 5 do Curses.Tick(p, false) end
	ok(RunState.HasCurse(p, "Shuffle"))
	T.same(Curses.Tick(p, true), { "Shuffle" })
end)

test("curses show up in the song's mods", function()
	local p = player_for()
	T.same(Curses.SongMods(p), { hidden = false, sudden = false, drunk = false, shuffle = false, brittle = false })
	Curses.Add(p, "Hidden")
	Curses.Add(p, "Shuffle")
	Curses.Add(p, "Brittle")
	T.same(Curses.SongMods(p), { hidden = true, sudden = false, drunk = false, shuffle = true, brittle = true })
end)

-- -----------------------------------------------------------------------
-- casting

local run_for = function(seed)
	local run = RunState.New({ seed = seed or 1, mode = "standard", lifebar = "battery", songListVersion = 1 })
	return run, RunState.GetPlayer(run, "P1")
end

test("only Hard songs and elites can curse: 15% and 40%", function()
	eq(Curses.ChanceFor({ kind = "song", tier = "easy" }), 0)
	eq(Curses.ChanceFor({ kind = "song", tier = "normal" }), 0)
	eq(Curses.ChanceFor({ kind = "song", tier = "hard" }), 0.15)
	eq(Curses.ChanceFor({ kind = "elite", tier = "hard" }), 0.40)
	eq(Curses.ChanceFor({ kind = "boss" }), 0)
	eq(Curses.ChanceFor({ kind = "miniboss" }), 0)
end)

test("casting is seeded by the node, and happens about as often as its chance", function()
	local hits = 0
	for i = 1, 400 do
		local run, p = run_for(i)
		local node = { id = "s1c" .. (i % 7), kind = "elite", tier = "hard" }
		local id = Curses.Cast(run, "P1", p, node)
		local run2, p2 = run_for(i)
		eq(Curses.Cast(run2, "P1", p2, node), id, "same seed, same node, same curse")
		if id then
			hits = hits + 1
			ok(RunState.HasCurse(p, id))
		end
	end
	ok(hits > 120 and hits < 200, "about 40% of 400: " .. hits)
end)

test("one curse at a time: nothing casts while one is held", function()
	for i = 1, 60 do
		local run, p = run_for(i)
		Curses.Add(p, "Drunk")
		eq(Curses.Cast(run, "P1", p, { id = "n" .. i, kind = "elite", tier = "hard" }), nil)
		eq(#p.curses, 1)
	end
end)

test("the curse line says how long is left", function()
	eq(Curses.LeftText({ songsLeft = 2 }), "2 songs left")
	eq(Curses.LeftText({ songsLeft = 1 }), "1 song left")
	eq(Curses.LeftText({ untilBoss = true }), "until the boss")
end)

test("Tight Belt takes 1 heart of max life until the next boss", function()
	local p = player_for()
	Curses.Add(p, "TightBelt")
	eq(p.maxLife, 4)
	eq(p.life, 4)
	Curses.Tick(p, false)
	eq(p.maxLife, 4)
	Curses.Tick(p, true)
	eq(p.maxLife, 5)
	eq(p.life, 4, "the heart comes back empty")
end)

test("Tight Belt on Gauge takes 5% of the bar", function()
	local p = player_for("gauge")
	Curses.Add(p, "TightBelt")
	eq(p.maxLife, 1050)
end)

test("Tight Belt never takes the last heart, or stacks", function()
	local p = player_for()
	p.maxLife, p.life = 1, 1
	Curses.Add(p, "TightBelt")
	eq(p.maxLife, 1)
	Curses.Remove(p, "TightBelt")
	eq(p.maxLife, 1)

	p.maxLife, p.life = 2, 2
	Curses.Add(p, "TightBelt")
	eq(p.maxLife, 1)
	Curses.Remove(p, "TightBelt")
	eq(p.maxLife, 2)

	local q = player_for()
	Curses.Add(q, "TightBelt")
	Curses.Add(q, "TightBelt")
	eq(q.maxLife, 4)
end)

test("removing Tight Belt at the shop gives the hearts back, empty", function()
	local p = player_for()
	Curses.Add(p, "TightBelt")
	ok(Curses.Remove(p, "TightBelt"))
	eq(p.maxLife, 5)
	eq(p.life, 4)
	eq(Curses.Remove(p, "TightBelt"), false)
end)

test("on Gauge, curses and twists say what they do to the gauge", function()
	eq(Curses.Text(Curses.Get("Brittle"), "battery"), "Greats cost a heart for 2 songs.")
	eq(Curses.Text(Curses.Get("Brittle"), "gauge"), "Greats drain 2% of the gauge for 2 songs.")
	eq(Curses.Text(Curses.Twists.Brittle, "gauge"), "Greats drain 2% of the gauge.")
	eq(Curses.Text(Curses.Get("TightBelt"), "gauge"), "Max gauge -5% until the next boss.")
	for _, c in ipairs(Curses.List) do
		ok(not Curses.Text(c, "gauge"):lower():find("heart%f[^%a]"), c.id .. " still says hearts on Gauge")
	end
	for _, tw in pairs(Curses.Twists) do
		ok(not Curses.Text(tw, "gauge"):lower():find("heart"), tw.id .. " still says hearts on Gauge")
	end
end)

test("the line during a song counts the song being played", function()
	local p = player_for()
	eq(Curses.SongLine(p), nil)
	p.curses = { { id = "Hidden", songsLeft = 2 } }
	eq(Curses.SongLine(p), "Cursed: Hidden \194\183 2 songs left")
	p.curses = { { id = "Hidden", songsLeft = 1 } }
	eq(Curses.SongLine(p), "Cursed: Hidden \194\183 last song")
	p.curses = { { id = "Tax", untilBoss = true }, { id = "Drunk", songsLeft = 2 } }
	eq(Curses.SongLine(p), "Cursed: Tax \194\183 until the boss, Drunk \194\183 2 songs left")
end)

-- -----------------------------------------------------------------------
-- auras

test("auras: final bosses have their own, mini bosses none, elites roll one from the seed", function()
	eq(Curses.NodeAura({ id = "4-1", kind = "boss", boss = "Ghost" }, 1).id, "Haunt")
	eq(Curses.NodeAura({ id = "4-1", kind = "miniboss", boss = "Ghost" }, 1), nil)
	eq(Curses.NodeAura({ id = "10-1", kind = "boss", boss = "Wall" }, 1).id, "Looming")
	-- Captain Swell's twist already lasts the whole song
	eq(Curses.NodeAura({ id = "10-1", kind = "boss", boss = "CaptainSwell" }, 1), nil)
	eq(Curses.NodeAura({ id = "3-1", kind = "song", tier = "hard" }, 1), nil)
	local seen = {}
	for seed = 1, 60 do
		local a = Curses.NodeAura({ id = "3-2", kind = "elite" }, seed)
		ok(a and Curses.Auras[a.id], "an elite has an aura")
		eq(Curses.NodeAura({ id = "3-2", kind = "elite" }, seed).id, a.id, "the same every time")
		seen[a.id] = true
	end
	for _, id in ipairs(Curses.AuraOrder) do ok(seen[id], id .. " comes up") end
	-- every boss aura exists, and every aura is light
	for boss, id in pairs(Curses.BossAura) do ok(Curses.BossById[boss] and Curses.Auras[id], boss) end
	for id, a in pairs(Curses.Auras) do
		eq(#a.mods, 1, id)
		ok(math.abs(a.mods[1][2]) <= 0.5, id .. " is light")
	end
end)
