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

test("attacks come throughout the song, more often from a boss than a mini boss", function()
	for seed = 1, 40 do
		-- 400 beats at 120 BPM: 188 seconds between the lead-in and the tail
		local p = BossFight.Plan(seed, boss("DJRewind"), 400)
		ok(#p.attacks >= 12, "boss: " .. #p.attacks)
		for _, a in ipairs(p.attacks) do
			ok(a.kind == "SpeedUp" or a.kind == "SlowDown" or a.kind == "Reverse" or a.kind == "Hallway" or a.kind == "Distant" or a.kind == "Incoming" or a.kind == "Boost" or a.kind == "Brake", a.kind)
		end
		ok(p.attacks[#p.attacks].start > 300, "the last attack comes near the end")
		local m = BossFight.Plan(seed, boss("Ghost", "miniboss"), 400)
		ok(#m.attacks >= 10 and #m.attacks < #p.attacks + 1, "mini boss: " .. #m.attacks)
		for _, a in ipairs(m.attacks) do ok(a.kind == "Hidden" or a.kind == "Sudden" or a.kind == "Dark", a.kind) end
	end
end)

test("a short song still gets the minimum, when it has room", function()
	-- 200 beats at 120 BPM: 88 seconds
	ok(#BossFight.Plan(1, boss("DJRewind"), 200).attacks >= BossFight.MinAttacks.boss)
	ok(#BossFight.Plan(1, boss("Ghost", "miniboss"), 200).attacks >= BossFight.MinAttacks.miniboss)
	eq(#BossFight.Plan(1, boss("Ghost", "miniboss"), 40).attacks, 0, "no room at all")
end)

test("each attack lasts its own base length times the song's scale, whatever the BPM", function()
	eq(BossFight.SecondsOf("Hidden"), 8)
	eq(BossFight.SecondsOf("Tornado"), 6)
	eq(BossFight.SecondsOf("Reverse"), 5)
	for _, bpm in ipairs({ 90, 120, 150, 200, 240 }) do
		local t = tempo(bpm)
		local last = 300 * bpm / 120
		for seed = 1, 40 do
			local p = BossFight.Plan(seed, boss("Tornado"), last, t)
			ok(#p.attacks >= 4, bpm .. " BPM: " .. #p.attacks)
			local prev_stop = 12
			for _, a in ipairs(p.attacks) do
				local secs = t.toSeconds(a.stop) - t.toSeconds(a.start)
				local want = BossFight.SecondsOf(a.kind) * BossFight.LengthScale.boss
				-- give or take half a second, and the rounding to a beat
				ok(math.abs(secs - want) <= 0.5 + 60 / bpm, bpm .. " BPM " .. a.kind .. ": " .. secs .. " s, want " .. want)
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

test("a full counter meter cuts 30% off the next attack, never blocks it, and empties", function()
	local plan = BossFight.Plan(7, boss(), 400)
	local filled = false
	local events, fight = run_fight(plan, nil, function(f, beat)
		if not filled then
			for _ = 1, 100 do BossFight.Judge(f, "W1") end
			filled = true
		end
	end)
	eq(#of_type(events, "block"), 0)
	ok(of_type(events, "warn")[1].ready, "the warning says it's full")
	local starts = of_type(events, "start")
	eq(#starts, #plan.attacks, "every attack lands")
	eq(starts[1].attack.cut, 30)
	local a = plan.attacks[1]
	T.near(starts[1].attack.stop - starts[1].attack.start, (a.stop - a.start) * 0.7, 1e-9)
	eq(starts[2].attack.cut, 0, "the meter emptied")
	eq(fight.meter, 0)
end)

test("the meter: Fantastics fill it, Greats and worse knock it down", function()
	local fight = BossFight.New({ attacks = {}, limit = 0 })
	for _ = 1, 20 do BossFight.Judge(fight, "W1") end
	eq(fight.meter, 20)
	BossFight.Judge(fight, "W2")
	eq(fight.meter, 19)
	BossFight.Judge(fight, "Miss")
	eq(fight.meter, 9)
	BossFight.Judge(fight, "W4")
	eq(fight.meter, 0)
	for _ = 1, 99 do BossFight.Judge(fight, "W1") end
	eq(fight.meter, 99, "100 Fantastics to fill it")
	BossFight.Judge(fight, "W1")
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

test("regular songs throw attacks more often, and longer, the harder they are", function()
	local song = function(kind, tier) return { id = "s3-1", kind = kind, tier = tier } end
	local set = function(list)
		local t = { SpeedUp = true, SlowDown = true }
		for _, k in ipairs(list) do t[k] = true end
		return t
	end
	local mild, strong = set(BossFight.SongAttacks.mild), set(BossFight.SongAttacks.strong)
	local cases = {
		{ song("song", "easy"), "easy", mild },
		{ song("song", "normal"), "normal", mild },
		{ song("song", "hard"), "hard", strong },
		{ song("elite", "elite"), "elite", strong },
	}
	for seed = 1, 30 do
		local counts = {}
		for i, c in ipairs(cases) do
			-- 300 beats at 120 BPM: 2 minutes 30
			local p = BossFight.Plan(seed, c[1], 300)
			counts[i] = #p.attacks
			ok(#p.attacks >= BossFight.MinAttacks[c[2]], c[2] .. ": " .. #p.attacks)
			for _, a in ipairs(p.attacks) do
				ok(c[3][a.kind], c[2] .. ": " .. a.kind)
				local secs = (a.stop - a.start) / 2
				local want = BossFight.SecondsOf(a.kind) * BossFight.LengthScale[c[2]]
				ok(math.abs(secs - want) <= 1, c[2] .. " " .. a.kind .. ": " .. secs .. " s, want " .. want)
			end
		end
		for i = 2, #counts do ok(counts[i] > counts[i - 1], "more attacks on harder songs: " .. table.concat(counts, " ")) end
	end
	for _, k in ipairs(BossFight.SongAttacks.mild) do ok(BossFight.Attacks[k], k) end
	for _, k in ipairs(BossFight.SongAttacks.strong) do ok(k == "Speed" or BossFight.Attacks[k], k) end
	ok(BossFight.Throws({ kind = "boss", boss = "Ghost" }))
	ok(not BossFight.Throws({ kind = "shop" }))
end)

test("the meter is spent on each attack: it cuts up to 30% of the length, then empties", function()
	local fight_with = function(meter)
		local f = BossFight.New({ attacks = { { kind = "Hidden", start = 20, stop = 36 } }, limit = 300 })
		f.meter = meter
		return f
	end
	local start_of = function(events)
		for _, e in ipairs(events) do if e.type == "start" or e.type == "block" then return e end end
	end
	-- half full: 15% off, 16 beats become 13.6
	local f = fight_with(50)
	local e = start_of(BossFight.Update(f, 20))
	eq(e.type, "start")
	T.near(e.attack.stop - e.attack.start, 13.6, 1e-9)
	eq(e.attack.cut, 15)
	eq(f.meter, 0)
	-- empty: the whole length
	f = fight_with(0)
	e = start_of(BossFight.Update(f, 20))
	eq(e.attack.stop - e.attack.start, 16)
	-- full: 30% off, not blocked
	f = fight_with(100)
	e = start_of(BossFight.Update(f, 20))
	eq(e.type, "start")
	T.near(e.attack.stop - e.attack.start, 11.2, 1e-9)
	eq(f.meter, 0)
end)
