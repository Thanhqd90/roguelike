local T, sandbox = ...
local R = sandbox()
local BossFight = R.BossFight
local test, eq, ok = T.test, T.eq, T.ok

local boss = function(id, kind) return { id = "9-1", kind = kind or "boss", boss = id or "DJRewind" } end

-- step through the song one beat at a time, collecting events
local run_fight = function(plan, others, judge)
	local fight = BossFight.New(plan)
	local events = {}
	for beat = 0, plan.limit + 8, 0.5 do
		if judge then judge(fight, beat) end
		for _, e in ipairs(BossFight.Update(fight, beat, others and others(beat) or 0)) do
			e.beat = beat
			events[#events + 1] = e
		end
	end
	return events, fight
end

local of_type = function(events, kind)
	local list = {}
	for _, e in ipairs(events) do if e.type == kind then list[#list + 1] = e end end
	return list
end

-- a steady tempo, as the song's timing data would give it
local tempo = function(bpm)
	return {
		toSeconds = function(beat) return beat * 60 / bpm end,
		toBeat = function(seconds) return seconds * bpm / 60 end,
	}
end

test("attacks come throughout the song: about one per 16 s from a boss, 24 s from a mini boss", function()
	for seed = 1, 40 do
		-- 400 beats at 120 BPM: 188 seconds between the lead-in and the tail
		local p = BossFight.Plan(seed, boss("DJRewind"), 400)
		eq(#p.attacks, 11)
		for _, a in ipairs(p.attacks) do
			ok(a.kind == "SpeedUp" or a.kind == "SlowDown" or a.kind == "Reverse" or a.kind == "Hallway" or a.kind == "Distant" or a.kind == "Incoming", a.kind)
		end
		ok(p.attacks[#p.attacks].start > 300, "the last attack comes near the end")
		local m = BossFight.Plan(seed, boss("Ghost", "miniboss"), 400)
		eq(#m.attacks, 7)
		for _, a in ipairs(m.attacks) do ok(a.kind == "Hidden" or a.kind == "Sudden", a.kind) end
	end
end)

test("a short song still gets the minimum, when it has room", function()
	-- 200 beats at 120 BPM: 88 seconds, 5 by spacing for a boss, 3 for a mini boss
	eq(#BossFight.Plan(1, boss("DJRewind"), 200).attacks, 5)
	eq(#BossFight.Plan(1, boss("Ghost", "miniboss"), 200).attacks, 3)
end)

test("each attack lasts 6 to 8 seconds whatever the BPM, starts on a measure line, and they stay apart", function()
	for _, bpm in ipairs({ 90, 120, 150, 200, 240 }) do
		local t = tempo(bpm)
		local last = 300 * bpm / 120
		for seed = 1, 40 do
			local p = BossFight.Plan(seed, boss("Tornado"), last, t)
			ok(#p.attacks >= 4, bpm .. " BPM: " .. #p.attacks)
			local prev_stop = 12
			for _, a in ipairs(p.attacks) do
				local secs = t.toSeconds(a.stop) - t.toSeconds(a.start)
				ok(secs >= 6 - 0.3 and secs <= 8 + 0.3, bpm .. " BPM: " .. secs .. " seconds")
				eq(a.start % 4, 0)
				ok(a.start >= prev_stop + 4, "a measure of warning after the last attack")
				ok(a.stop <= (math.floor(last / 4) - 2) * 4, "ends 2 measures before the end")
				prev_stop = a.stop
			end
		end
	end
end)

test("the same seed and boss give the same plan; other nodes differ", function()
	local a = BossFight.Plan(5, boss("DJRewind"), 400)
	local b = BossFight.Plan(5, boss("DJRewind"), 400)
	eq(#a.attacks, #b.attacks)
	for i, x in ipairs(a.attacks) do
		eq(x.kind, b.attacks[i].kind)
		eq(x.start, b.attacks[i].start)
	end
	local differs = false
	for seed = 1, 10 do
		local c = BossFight.Plan(seed, { id = "3-1", kind = "boss", boss = "DJRewind" }, 400)
		local d = BossFight.Plan(seed, boss("DJRewind"), 400)
		if c.attacks[1].start ~= d.attacks[1].start or c.attacks[1].kind ~= d.attacks[1].kind then differs = true end
	end
	ok(differs, "a different node gets different attacks")
end)

test("a short song gets fewer attacks, or none", function()
	eq(#BossFight.Plan(1, boss(), 40).attacks, 0)
	ok(#BossFight.Plan(1, boss(), 100).attacks <= 3, "short song")
end)

test("each attack is warned a measure ahead, then starts and ends on time", function()
	local plan = BossFight.Plan(7, boss(), 400)
	local events = run_fight(plan)
	local warns, starts, ends = of_type(events, "warn"), of_type(events, "start"), of_type(events, "end")
	eq(#warns, #plan.attacks)
	eq(#starts, #plan.attacks)
	eq(#ends, #plan.attacks)
	for i, a in ipairs(plan.attacks) do
		eq(warns[i].beat, a.start - 4)
		eq(starts[i].beat, a.start)
		eq(ends[i].beat, a.stop)
	end
end)

test("a full counter meter blocks the next attack and empties", function()
	local plan = BossFight.Plan(7, boss(), 400)
	local filled = false
	local events, fight = run_fight(plan, nil, function(f, beat)
		if not filled then
			for _ = 1, 50 do BossFight.Judge(f, "W1") end
			filled = true
		end
	end)
	local blocks = of_type(events, "block")
	eq(#blocks, 1)
	eq(blocks[1].attack.kind, plan.attacks[1].kind)
	ok(of_type(events, "warn")[1].ready, "the warning says it'll be blocked")
	eq(#of_type(events, "start"), #plan.attacks - 1)
	eq(fight.meter, 0)
	eq(fight.blocked, 1)
end)

test("the meter: Fantastics fill it, Greats and worse knock it down", function()
	local fight = BossFight.New({ attacks = {}, limit = 0 })
	for _ = 1, 10 do BossFight.Judge(fight, "W1") end
	eq(fight.meter, 20)
	BossFight.Judge(fight, "W2")
	eq(fight.meter, 20)
	BossFight.Judge(fight, "Miss")
	eq(fight.meter, 10)
	BossFight.Judge(fight, "W4")
	BossFight.Judge(fight, "W5")
	eq(fight.meter, 0)
	for _ = 1, 80 do BossFight.Judge(fight, "W1") end
	eq(fight.meter, 100)
end)

test("with 3 effects on, an attack waits for room, then runs its full length", function()
	local plan = { attacks = { { kind = "Hidden", start = 40, stop = 48 } }, limit = 200 }
	-- 3 other effects until beat 60
	local events = run_fight(plan, function(beat) return beat < 60 and 3 or 0 end)
	local wait, start, stop = of_type(events, "wait"), of_type(events, "start"), of_type(events, "end")
	eq(#wait, 1)
	eq(wait[1].beat, 40)
	eq(start[1].beat, 60)
	eq(stop[1].beat, 68)
end)

test("an attack that never finds room is dropped", function()
	local plan = { attacks = { { kind = "Hidden", start = 40, stop = 48 } }, limit = 100 }
	local events, fight = run_fight(plan, function() return 3 end)
	eq(#of_type(events, "start"), 0)
	eq(#of_type(events, "drop"), 1)
	eq(fight.dropped, 1)
end)

test("the boss card: attacks left, effects on and the chips", function()
	local plan = { attacks = {
		{ kind = "SpeedUp", start = 20, stop = 28 },
		{ kind = "Reverse", start = 40, stop = 48 },
		{ kind = "SpeedUp", start = 60, stop = 68 },
	}, limit = 200 }
	local fight = BossFight.New(plan)
	local s = BossFight.Status(fight, 1)
	eq(s.left, 3)
	eq(s.total, 3)
	eq(s.effects, 1)
	eq(table.concat(s.chips, " "), "FASTER REVERSE")
	BossFight.Update(fight, 22, 1)
	s = BossFight.Status(fight, 1)
	eq(s.left, 2)
	eq(s.effects, 2)
end)

test("other effects: Hidden, Sudden, Drunk and Blackout once it's on", function()
	eq(BossFight.OtherEffects({}, false), 0)
	eq(BossFight.OtherEffects({ hidden = true, drunk = true }, false), 2)
	eq(BossFight.OtherEffects({ sudden = true }, true), 2)
	-- Blackout is Hidden, so it adds nothing when Hidden is already on
	eq(BossFight.OtherEffects({ hidden = true }, true), 1)
end)

test("every boss has a taunt and attacks the fight knows", function()
	for _, b in ipairs(R.Curses.Bosses) do
		ok(type(b.taunt) == "string" and b.taunt ~= "", b.id .. " taunt")
		for _, k in ipairs(b.attacks) do
			ok(k == "Perspective" or k == "Speed" or BossFight.Attacks[k], b.id .. ": " .. k)
		end
	end
end)

test("a Speed attack is a 10% speed up or slow down, both turning up", function()
	eq(BossFight.SpeedChange, 0.10)
	local seen = {}
	for seed = 1, 40 do
		for _, a in ipairs(BossFight.Plan(seed, boss("DJRewind"), 400).attacks) do seen[a.kind] = true end
	end
	ok(seen.SpeedUp, "speed up")
	ok(seen.SlowDown, "slow down")
	ok(not seen.Speed, "always one or the other")
end)

test("Hard songs throw 1 mild attack, elites 2, Easy and Normal none", function()
	local song = function(kind, tier) return { id = "s3-1", kind = kind, tier = tier } end
	local mild = {}
	for _, k in ipairs(BossFight.SongAttacks) do mild[k] = true end
	mild.SpeedUp, mild.SlowDown = true, true
	for seed = 1, 30 do
		local hard = BossFight.Plan(seed, song("song", "hard"), 300)
		eq(#hard.attacks, 1)
		local elite = BossFight.Plan(seed, song("elite", "elite"), 300)
		eq(#elite.attacks, 2)
		for _, a in ipairs(elite.attacks) do ok(mild[a.kind], a.kind) end
		eq(#BossFight.Plan(seed, song("song", "normal"), 300).attacks, 0)
		eq(#BossFight.Plan(seed, song("song", "easy"), 300).attacks, 0)
	end
	eq(BossFight.SongCount({ kind = "boss", boss = "Ghost" }), nil)
end)

test("the meter is spent on each attack: it cuts the length by its share, then empties", function()
	local fight_with = function(meter)
		local f = BossFight.New({ attacks = { { kind = "Hidden", start = 20, stop = 36 } }, limit = 300 })
		f.meter = meter
		return f
	end
	local start_of = function(events)
		for _, e in ipairs(events) do if e.type == "start" or e.type == "block" then return e end end
	end
	-- half full: 16 beats become 8
	local f = fight_with(50)
	local e = start_of(BossFight.Update(f, 20))
	eq(e.type, "start")
	eq(e.attack.stop - e.attack.start, 8)
	eq(e.attack.cut, 50)
	eq(f.meter, 0)
	-- empty: the whole length
	f = fight_with(0)
	e = start_of(BossFight.Update(f, 20))
	eq(e.attack.stop - e.attack.start, 16)
	-- full: blocked
	f = fight_with(100)
	eq(start_of(BossFight.Update(f, 20)).type, "block")
	eq(f.meter, 0)
	eq(f.blocked, 1)
	-- under a beat left counts as blocked
	f = fight_with(96)
	eq(start_of(BossFight.Update(f, 20)).type, "block")
end)
