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

test("every attack a boss or a song can throw is a known kind, with a base length", function()
	local known = function(kind)
		if kind == "Speed" or kind == "Perspective" then return true end
		return BossFight.Attacks[kind] ~= nil and BossFight.SecondsOf(kind) ~= nil
	end
	for _, b in ipairs(R.Curses.Bosses) do
		for _, kind in ipairs(b.attacks) do ok(known(kind), b.id .. ": " .. kind) end
	end
	for _, list in pairs(BossFight.SongAttacks) do
		for _, kind in ipairs(list) do ok(known(kind), kind) end
	end
	-- the new kinds have their own lengths
	eq(BossFight.SecondsOf("Fade"), 8)
	eq(BossFight.SecondsOf("Boomerang"), 6)
	eq(BossFight.SecondsOf("Cross"), 5)
end)

test("attacks come throughout the song, more often from a boss than a mini boss", function()
	for seed = 1, 40 do
		-- 400 beats at 120 BPM: 188 seconds between the lead-in and the tail
		local p = BossFight.Plan(seed, boss("DJRewind"), 400)
		ok(#p.attacks >= 12, "boss: " .. #p.attacks)
		for _, a in ipairs(p.attacks) do
			ok(a.kind == "SpeedUp" or a.kind == "SlowDown" or a.kind == "Reverse" or a.kind == "Hallway" or a.kind == "Distant" or a.kind == "Incoming" or a.kind == "Boost" or a.kind == "Brake" or a.kind == "Boomerang" or a.kind == "Throwback", a.kind)
		end
		ok(p.attacks[#p.attacks].start > 300, "the last attack comes near the end")
		local m = BossFight.Plan(seed, boss("Ghost", "miniboss"), 400)
		ok(#m.attacks >= 10 and #m.attacks < #p.attacks + 1, "mini boss: " .. #m.attacks)
		for _, a in ipairs(m.attacks) do ok(a.kind == "Hidden" or a.kind == "Sudden" or a.kind == "Dark" or a.kind == "Fade" or a.kind == "Vanish", a.kind) end
	end
end)

test("a short song still gets the minimum, when it has room", function()
	-- 200 beats at 120 BPM: 88 seconds
	ok(#BossFight.Plan(1, boss("DJRewind"), 200).attacks >= BossFight.MinAttacks.boss)
	ok(#BossFight.Plan(1, boss("Ghost", "miniboss"), 200).attacks >= BossFight.MinAttacks.miniboss)
	eq(#BossFight.Plan(1, boss("Ghost", "miniboss"), 40).attacks, 0, "no room at all")
end)

test("each attack lasts its own base length times the song's scale, whatever the BPM (a mini boss: one at a time)", function()
	eq(BossFight.SecondsOf("Hidden"), 8)
	eq(BossFight.SecondsOf("Tornado"), 6)
	eq(BossFight.SecondsOf("Reverse"), 5)
	for _, bpm in ipairs({ 90, 120, 150, 200, 240 }) do
		local t = tempo(bpm)
		local last = 300 * bpm / 120
		for seed = 1, 40 do
			local p = BossFight.Plan(seed, boss("Tornado", "miniboss"), last, t)
			ok(#p.attacks >= 4, bpm .. " BPM: " .. #p.attacks)
			local prev_stop = 12
			for _, a in ipairs(p.attacks) do
				local secs = t.toSeconds(a.stop) - t.toSeconds(a.start)
				local want = BossFight.SecondsOf(a.kind) * BossFight.LengthScale.miniboss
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
	ok(#BossFight.Plan(1, boss(nil, "miniboss"), 100).attacks <= 3, "short song")
	ok(#BossFight.Plan(1, boss(), 100).attacks <= 6, "short song, attacks in pairs")
end)

test("each attack is warned a measure ahead, then starts and ends on time", function()
	local plan = BossFight.Plan(7, boss(nil, "miniboss"), 400)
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

test("the meter: Fantastics, Excellents and Greats fill it, Decents and Misses knock it down", function()
	local fight = BossFight.New({ attacks = {}, limit = 0 })
	for _ = 1, 20 do BossFight.Judge(fight, "W1") end
	eq(fight.meter, 20)
	BossFight.Judge(fight, "W2")
	eq(fight.meter, 20.5)
	BossFight.Judge(fight, "W3")
	eq(fight.meter, 20.75)
	eq(BossFight.Status(fight).meter, 20, "the card shows whole percents")
	BossFight.Judge(fight, "Miss")
	eq(fight.meter, 10.75)
	BossFight.Judge(fight, "W4")
	eq(fight.meter, 5.75)
	BossFight.Judge(fight, "Miss")
	eq(fight.meter, 0)
	for _ = 1, 200 do BossFight.Judge(fight, "W2") end
	eq(fight.meter, 100, "200 Excellents fill it")
	fight.meter = 0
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

-- -----------------------------------------------------------------------
-- tweaks: power-ups, curses and level-up picks

local tweaks = function(set)
	local t = BossFight.Tweaks(nil)
	for k, v in pairs(set or {}) do t[k] = v end
	return t
end
local player_with = function(powerups, curses, extra)
	local run = R.RunState.New({ seed = 1, mode = "standard", lifebar = "battery", songListVersion = 1 })
	local p = R.RunState.GetPlayer(run, "P1")
	for _, id in ipairs(powerups or {}) do R.Powerups.Gain(p, id, 0) end
	for _, id in ipairs(curses or {}) do R.Curses.Add(p, id) end
	for k, v in pairs(extra or {}) do p[k] = v end
	return p
end
local total_seconds = function(plan)
	local s = 0
	for _, a in ipairs(plan.attacks) do s = s + a.seconds end
	return s / math.max(1, #plan.attacks)
end

test("Tweaks: what each power-up, curse and level-up pick changes", function()
	local plain = BossFight.Tweaks(player_with())
	T.same(plain, BossFight.Tweaks(nil))
	eq(BossFight.Tweaks(player_with({ "SteadyEyes" })).lengthScale, 0.75)
	eq(BossFight.Tweaks(player_with(nil, nil, { thickSkin = 2 })).lengthScale, 0.8)
	-- Steady Eyes and Thick Skin add up, but never below 40% of the length
	eq(BossFight.Tweaks(player_with({ "SteadyEyes" }, nil, { thickSkin = 5 })).lengthScale, 0.45)
	eq(BossFight.Tweaks(player_with({ "CalmWaters" })).fewer, 1)
	local charged = BossFight.Tweaks(player_with({ "ChargedUp" }, nil, { focus = 1 }))
	eq(charged.meterStart, 70)
	eq(charged.excellentFull, true)
	eq(BossFight.Tweaks(player_with({ "ChargedUp" }, nil, { focus = 9 })).meterStart, 100)
	eq(BossFight.Tweaks(player_with(nil, { "Restless" })).often, 1.25)
	eq(BossFight.Tweaks(player_with(nil, { "Lingering" })).extraSeconds, 2)
	eq(BossFight.Tweaks(player_with(nil, { "Ambush" })).warnBeats, 1)
	eq(BossFight.Tweaks(player_with(nil, { "Escalation" })).strong, true)
end)

test("tweaked plans: shorter, longer, more and fewer attacks", function()
	local song = { id = "s3-1", kind = "song", tier = "normal" }
	for seed = 1, 20 do
		local base = BossFight.Plan(seed, song, 400)
		local short = BossFight.Plan(seed, song, 400, nil, tweaks({ lengthScale = 0.75 }))
		ok(total_seconds(short) < total_seconds(base) - 1, "Steady Eyes shortens attacks")
		local long = BossFight.Plan(seed, song, 400, nil, tweaks({ extraSeconds = 2 }))
		ok(total_seconds(long) > total_seconds(base) + 1.5, "Lingering lengthens attacks")
		local busy = BossFight.Plan(seed, song, 400, nil, tweaks({ often = 1.25 }))
		ok(#busy.attacks > #base.attacks, "Restless: " .. #busy.attacks .. " vs " .. #base.attacks)
		local calm = BossFight.Plan(seed, song, 400, nil, tweaks({ fewer = 1 }))
		eq(#calm.attacks, #base.attacks - 1, "Calm Waters takes one off")
		local boss_calm = BossFight.Plan(seed, boss("Ghost", "miniboss"), 400, nil, tweaks({ fewer = 1 }))
		eq(#boss_calm.attacks, #BossFight.Plan(seed, boss("Ghost", "miniboss"), 400).attacks - 1, "bosses too")
	end
	-- never below 1 attack
	local tiny = BossFight.Plan(1, song, 140)
	if #tiny.attacks == 1 then eq(#BossFight.Plan(1, song, 140, nil, tweaks({ fewer = 1 })).attacks, 1) end
end)

test("Escalation: easy songs throw the strong attacks", function()
	local strong = {}
	for _, k in ipairs(BossFight.SongAttacks.strong) do strong[k] = true end
	strong.SpeedUp, strong.SlowDown = true, true
	local saw_strong_only = false
	for seed = 1, 30 do
		local p = BossFight.Plan(seed, { id = "s2-1", kind = "song", tier = "easy" }, 400, nil, tweaks({ strong = true }))
		for _, a in ipairs(p.attacks) do
			ok(strong[a.kind], a.kind)
			if a.kind == "SpeedUp" or a.kind == "SlowDown" or a.kind == "Mini" or a.kind == "Tornado" then saw_strong_only = true end
		end
	end
	ok(saw_strong_only, "Escalation should bring strong-only attacks to easy songs")
end)

test("Ambush warns 1 beat ahead; Charged Up starts the meter and spares Excellents", function()
	local plan = BossFight.Plan(3, boss("Ghost", "miniboss"), 400, nil, tweaks({ warnBeats = 1 }))
	local events = run_fight(plan)
	local warns, starts = of_type(events, "warn"), of_type(events, "start")
	ok(#warns > 0)
	for i, w in ipairs(warns) do eq(starts[i].beat - w.beat, 1) end

	local charged = BossFight.Plan(3, boss("Ghost", "miniboss"), 400, nil, tweaks({ meterStart = 50, excellentFull = true }))
	local fight = BossFight.New(charged)
	eq(fight.meter, 50)
	eq(BossFight.Judge(fight, "W2"), 51)
	eq(BossFight.Judge(fight, "W1"), 52)
	eq(BossFight.Judge(fight, "W3"), 52.25)
	-- without it, an Excellent adds half
	local plain = BossFight.New(BossFight.Plan(3, boss("Ghost", "miniboss"), 400))
	eq(plain.meter, 0)
	plain.meter = 10
	eq(BossFight.Judge(plain, "W2"), 10.5)
end)

test("TweakNames: what the side panel lists as helping and hurting", function()
	T.same(BossFight.TweakNames(player_with()), { helps = {}, hurts = {} })
	local p = player_with({ "SteadyEyes", "ThrillSeeker", "Bargain" }, { "Ambush" }, { thickSkin = 2, focus = 1 })
	T.same(BossFight.TweakNames(p), { helps = { "Steady Eyes", "Thrill Seeker", "Thick Skin x2", "Focus" }, hurts = { "Ambush" } })
end)

-- -----------------------------------------------------------------------
-- stacking: final bosses pair attacks, mini bosses don't

local pairs_in = function(plan)
	local n = 0
	for _, a in ipairs(plan.attacks) do if a.paired then n = n + 1 end end
	return n
end

test("a final boss pairs about half its attacks; a mini boss and songs never do", function()
	local paired, singles = 0, 0
	for seed = 1, 40 do
		local p = BossFight.Plan(seed, boss("Tornado"), 400)
		local n = pairs_in(p)
		paired = paired + n
		singles = singles + #p.attacks - 2 * n
		eq(pairs_in(BossFight.Plan(seed, boss("Tornado", "miniboss"), 400)), 0)
		eq(pairs_in(BossFight.Plan(seed, { id = "2-1", kind = "song", tier = "hard" }, 400)), 0)
	end
	ok(paired > 0.3 * (paired + singles) and paired < 0.7 * (paired + singles),
		("paired %d of %d first attacks"):format(paired, paired + singles))
end)

test("a pair: the second starts a measure after the first, is a different kind, and never sets the same mod", function()
	for seed = 1, 40 do
		for _, id in ipairs({ "DJRewind", "Hydra", "Vertigo", "Conductor", "Static", "MirrorTwins" }) do
			local p = BossFight.Plan(seed, boss(id), 400)
			for i, a in ipairs(p.attacks) do
				if a.paired then
					local first = p.attacks[i - 1]
					eq(a.start, first.start + BossFight.PairGap)
					ok(a.start < first.stop, "they overlap")
					ok(a.kind ~= first.kind, a.kind)
					ok(not BossFight.Clash(a.kind, first.kind), id .. ": " .. first.kind .. " and " .. a.kind)
				end
			end
		end
	end
	ok(BossFight.Clash("SpeedUp", "Fermata"), "both change the scroll speed")
	ok(BossFight.Clash("Hallway", "Freefall"), "both tilt the view")
	ok(not BossFight.Clash("Hidden", "Drunk"))
end)

test("The Hydra pairs every attack, and each lasts a second longer than the one before", function()
	for seed = 1, 20 do
		local p = BossFight.Plan(seed, boss("Hydra"), 400)
		local singles = 0
		for i, a in ipairs(p.attacks) do
			-- speed attacks (its Boost) come alone
			if not a.paired and not (p.attacks[i + 1] and p.attacks[i + 1].paired) and not BossFight.IsSpeed(a.kind) then singles = singles + 1 end
		end
		ok(singles <= 1, "seed " .. seed .. ": " .. singles .. " unpaired")
		-- Regrowth: planned lengths, less the half-second jitter, grow by 1 s up to +6
		local base = BossFight.SecondsOf("Hidden") * BossFight.LengthScale.boss
		ok(p.attacks[#p.attacks].seconds >= base + math.min(6, #p.attacks - 1) - 0.6, "the last is longest")
	end
end)

test("paired attacks all start and end on time in the fight, two at once", function()
	local plan = BossFight.Plan(3, boss("Hydra"), 400)
	local events = run_fight(plan)
	local starts, ends = of_type(events, "start"), of_type(events, "end")
	eq(#starts, #plan.attacks)
	eq(#ends, #plan.attacks)
	local want_starts, want_ends, got_starts, got_ends = {}, {}, {}, {}
	for i, a in ipairs(plan.attacks) do want_starts[i], want_ends[i] = a.start, a.stop end
	for i, e in ipairs(starts) do got_starts[i] = e.beat end
	for i, e in ipairs(ends) do got_ends[i] = e.beat end
	table.sort(want_ends); table.sort(got_ends)
	T.same(got_starts, want_starts)
	T.same(got_ends, want_ends)
end)

test("Interference and High Wire count as effects while they're on", function()
	eq(BossFight.OtherEffects({ dark = 0.5 }), 1)
	eq(BossFight.OtherEffects({ sway = 0.4, hidden = true }), 2)
end)

test("every attack kind has the mods it sets; fight attacks set none", function()
	for kind in pairs(BossFight.Attacks) do
		ok(BossFight.AttackMods[kind], kind)
		eq(#BossFight.AttackMods[kind] == 0, BossFight.IsFight(kind), kind)
	end
end)

-- -----------------------------------------------------------------------
-- boss HP (docs/boss-hp.md)

-- a hand-made boss plan: attacks at beats 16, 48 and 80 (120 BPM, so 8,
-- 24 and 40 seconds), 8 beats long
local hp_plan = function(kind, more)
	local plan = { limit = 300, seconds = 150, warnBeats = 4, hpShare = BossFight.HPShare[kind], bossKind = kind,
		seed = 7, nodeId = "9-1", list = { "Drunk", "Tipsy", "Hidden" }, attacks = {} }
	for i, b in ipairs({ 16, 48, 80 }) do
		plan.attacks[i] = { kind = ({ "Drunk", "Tipsy", "Hidden" })[i], start = b, stop = b + 8, seconds = 4, at = b / 2 }
	end
	for _, a in ipairs(more or {}) do plan.attacks[#plan.attacks + 1] = a end
	return plan
end

local step = function(fight, from, to, judge)
	local events = {}
	for beat = from, to, 0.5 do
		if judge then judge(fight, beat) end
		for _, e in ipairs(BossFight.Update(fight, beat, 0)) do e.beat = beat; events[#events + 1] = e end
	end
	return events
end

test("most damage: a full meter's worth of the notes before each attack, plus a parry each", function()
	-- 900 taps in 150 s: 6 a second; 8 s before the first (48 notes), then
	-- 16 s (96), then 16 s (96)
	eq(BossFight.MostDamage(hp_plan("miniboss"), 900), 48 + 40 + 96 + 40 + 96 + 40)
	-- more notes cap at 100 a stretch
	eq(BossFight.MostDamage(hp_plan("miniboss"), 1800), 96 + 40 + 100 + 40 + 100 + 40)
	-- no tap count: guessed at 6 a second
	eq(BossFight.MostDamage(hp_plan("miniboss"), nil), BossFight.MostDamage(hp_plan("miniboss"), 900))
end)

test("only bosses have HP: 70% of the most damage for a mini boss, 80% for a final boss", function()
	local mini = BossFight.New(hp_plan("miniboss"), 900)
	eq(mini.hp, math.floor(0.70 * 360))
	eq(mini.damage, 0)
	ok(not mini.tapsGuessed)
	local final = BossFight.New(hp_plan("boss"), 900)
	eq(final.hp, math.floor(0.80 * 360))
	ok(BossFight.New(hp_plan("boss")).tapsGuessed)
	-- planned for real: a boss node has HP, a Hard song doesn't
	ok(BossFight.New(BossFight.Plan(3, boss("Ghost", "miniboss"), 400)).hp)
	ok(not BossFight.New(BossFight.Plan(3, { id = "2-1", kind = "song", tier = "hard" }, 400)).hp)
	eq(BossFight.Status(BossFight.New(BossFight.Plan(3, { id = "2-1", kind = "song", tier = "hard" }, 400))).hp, nil)
end)

test("a counter hit: the meter an attack spends hits the boss", function()
	local fight = BossFight.New(hp_plan("miniboss"), 900)
	fight.meter = 62.5
	local events = step(fight, 0, 16)
	local hits = of_type(events, "hit")
	eq(#hits, 1)
	eq(hits[1].amount, 62)
	eq(fight.damage, 62)
	eq(BossFight.Status(fight).hp, math.ceil((fight.hp - 62) * 100 / fight.hp))
	-- an empty meter deals nothing
	local events2 = step(fight, 16.5, 47.5, function(f, b) if b < 40 then BossFight.Judge(f, "Miss") end end)
	eq(#of_type(events2, "hit"), 0)
end)

test("a parry: an attack played through with no Miss deals 40; a Miss during it loses that", function()
	local fight = BossFight.New(hp_plan("miniboss"), 900)
	local events = step(fight, 0, 30)
	local ends = of_type(events, "end")
	eq(#ends, 1)
	ok(ends[1].parried)
	eq(fight.parried, 1)
	eq(fight.damage, 40)
	local hit = of_type(events, "hit")
	ok(hit[#hit].parry)
	-- the next attack: a Miss during it
	local events2 = step(fight, 30.5, 60, function(f, b) if b == 50 then BossFight.Judge(f, "Miss") end end)
	eq(#of_type(events2, "end"), 1)
	ok(not of_type(events2, "end")[1].parried)
	eq(fight.parried, 1)
	eq(fight.damage, 40)
	-- a Decent doesn't break a parry
	local events3 = step(fight, 60.5, 100, function(f, b) if b == 82 then BossFight.Judge(f, "W5") end end)
	ok(of_type(events3, "end")[1].parried)
end)

test("judgments are counted during attacks and outside them, for the log", function()
	local fight = BossFight.New(hp_plan("miniboss"), 900)
	step(fight, 0, 20, function(f, b)
		if b == 10 then BossFight.Judge(f, "W1") end
		if b == 18 then BossFight.Judge(f, "Miss"); BossFight.Judge(f, "W2") end
	end)
	eq(fight.outside.W1, 1)
	eq(fight.inside.Miss, 1)
	eq(fight.inside.W2, 1)
end)

test("a knockout: the attack that's on ends at once, and no more come", function()
	local fight = BossFight.New(hp_plan("miniboss"), 900)
	fight.hp = 50
	fight.meter = 100
	local events = step(fight, 0, 200)
	eq(#of_type(events, "ko"), 1)
	eq(of_type(events, "ko")[1].beat, 16)
	local ends = of_type(events, "end")
	eq(#ends, 1)
	ok(ends[1].knockedOut)
	eq(#of_type(events, "start"), 1)
	eq(fight.ko, 16)
	local s = BossFight.Status(fight)
	eq(s.left, 0)
	eq(s.hp, 0)
	ok(s.ko)
	-- a parry can knock out too
	local f2 = BossFight.New(hp_plan("miniboss"), 900)
	f2.hp = 40
	step(f2, 0, 30)
	eq(f2.ko, 24)
end)

test("enraged at half HP: a mini boss's attacks come closer, with more after them", function()
	local plan = hp_plan("miniboss")
	local fight = BossFight.New(plan, 900)
	fight.hp = 200
	fight.meter = 100
	local events = step(fight, 0, 16)
	eq(#of_type(events, "enrage"), 1)
	ok(fight.enraged)
	-- the next attack moved closer (48 -> 16 + 32 / 1.25 = 41.6, on a measure)
	local a = plan.attacks
	eq(a[2].start, 44)
	ok(#a > 3, "more attacks after the old last one: " .. #a)
	for i = 2, #a do
		ok(a[i].start >= a[i - 1].stop + 4, "a measure between attacks")
		ok(a[i].stop <= plan.limit, "inside the song")
		ok(BossFight.Attacks[a[i].kind], "a known kind")
	end
	-- the same seed enrages the same way
	local plan2 = hp_plan("miniboss")
	local f2 = BossFight.New(plan2, 900)
	f2.hp, f2.meter = 200, 100
	step(f2, 0, 16)
	eq(#plan2.attacks, #a)
	eq(plan2.attacks[#a].kind, a[#a].kind)
end)

test("enraged at half HP: a final boss's attacks all come in pairs", function()
	local plan = hp_plan("boss")
	local fight = BossFight.New(plan, 900)
	fight.hp = 200
	fight.meter = 100
	step(fight, 0, 16)
	ok(fight.enraged)
	-- attacks 2 and 3 each got a partner a measure later, ending with them
	eq(#plan.attacks, 5)
	eq(plan.attacks[3].start, 52)
	ok(plan.attacks[3].paired)
	eq(plan.attacks[3].stop, plan.attacks[2].stop)
	ok(plan.attacks[3].kind ~= plan.attacks[2].kind)
	ok(not BossFight.Clash(plan.attacks[3].kind, plan.attacks[2].kind))
end)

-- -----------------------------------------------------------------------
-- fight attacks (Jam, Siphon, Guard) and the fight twists (Thick Hide,
-- Heavy): docs/bosses-proposal.md

-- hp_plan with its three attacks set to these kinds
local kinds_plan = function(kinds, kind)
	local plan = hp_plan(kind or "miniboss")
	for i, k in ipairs(kinds) do plan.attacks[i].kind = k end
	return plan
end

test("Jam: the meter can't fill while it's on; Decents and Misses still drain it", function()
	local fight = BossFight.New(kinds_plan({ "Jam", "Drunk", "Tipsy" }), 900)
	step(fight, 0, 16)  -- the Jam lands at beat 16 and runs to 24
	eq(BossFight.Status(fight).jammed, true)
	BossFight.Judge(fight, "W1")
	eq(fight.meter, 0)
	fight.meter = 50
	BossFight.Judge(fight, "W1")
	eq(fight.meter, 50)
	BossFight.Judge(fight, "Miss")
	eq(fight.meter, 40)
	step(fight, 16.5, 30)
	eq(BossFight.Status(fight).jammed, nil)
	BossFight.Judge(fight, "W1")
	eq(fight.meter, 41)
end)

test("Siphon: each Miss while it's on heals the boss 10 HP, never below none dealt", function()
	local fight = BossFight.New(kinds_plan({ "Drunk", "Siphon", "Tipsy" }), 900)
	step(fight, 0, 30)  -- the first attack is parried: 40 dealt
	eq(fight.damage, 40)
	step(fight, 30.5, 48)  -- the Siphon lands
	eq(BossFight.Status(fight).siphon, true)
	local _, healed = BossFight.Judge(fight, "Miss")
	eq(healed, 10)
	eq(fight.damage, 30)
	for _ = 1, 5 do BossFight.Judge(fight, "Miss") end
	eq(fight.damage, 0)
	eq(fight.healed, 40)
	-- outside a Siphon a Miss heals nothing
	step(fight, 48.5, 60)
	fight.damage = 20
	local _, none = BossFight.Judge(fight, "Miss")
	eq(none, 0)
	eq(fight.damage, 20)
end)

test("Guard: its own counter hit and any landing while it's on deal half", function()
	local plan = kinds_plan({ "Guard", "Drunk", "Tipsy" })
	plan.attacks[2].start, plan.attacks[2].stop, plan.attacks[2].at = 20, 28, 10  -- lands during the Guard
	local fight = BossFight.New(plan, 900)
	fight.meter = 60
	step(fight, 0, 16)
	eq(fight.damage, 30)
	fight.meter = 50
	step(fight, 16.5, 20)
	eq(fight.damage, 30 + 25)
	-- once it's over, hits are whole again
	step(fight, 20.5, 79.5)
	local before = fight.damage
	fight.meter = 40
	step(fight, 80, 80)
	eq(fight.damage - before, 40)
end)

test("fight attacks don't count toward the 3 visual effects, and wait for nothing", function()
	local plan = kinds_plan({ "Jam", "Drunk", "Tipsy" })
	local fight = BossFight.New(plan, 900)
	-- 3 effects are on already: the Jam still lands
	local events = {}
	for beat = 0, 16, 0.5 do
		for _, e in ipairs(BossFight.Update(fight, beat, 3)) do events[#events + 1] = e end
	end
	eq(#of_type(events, "start"), 1)
	eq(BossFight.Status(fight, 0).effects, 0)
end)

test("Thick Hide (The Leech): counter hits deal half; parries full; less HP", function()
	local node = boss("Leech", "miniboss")
	local plan = BossFight.Plan(3, node, 400)
	eq(plan.counterScale, 0.5)
	T.near(plan.hpShare, BossFight.HPShare.miniboss - 0.10, 1e-9)
	local fight = BossFight.New(kinds_plan({ "Drunk", "Tipsy", "Hidden" }), 900)
	fight.plan.counterScale = 0.5
	fight.meter = 80
	step(fight, 0, 30)
	eq(fight.damage, 40 + 40)  -- half of 80, then a parry
	-- most damage halves the counter part only
	local p = hp_plan("miniboss")
	p.counterScale = 0.5
	eq(BossFight.MostDamage(p, 900), (48 + 96 + 96) / 2 + 3 * 40)
end)

test("Heavy (The Wall): half as many attacks, half again as long, and more HP", function()
	local wall = BossFight.Plan(5, boss("Wall"), 240, tempo(120))  -- a 2-minute song
	local conductor = BossFight.Plan(5, boss("Conductor"), 240, tempo(120))
	local singles = function(plan)
		local n, len = 0, 0
		for _, a in ipairs(plan.attacks) do
			if not a.paired then n = n + 1; len = len + a.seconds end
		end
		return n, len / math.max(1, n)
	end
	local wn, wlen = singles(wall)
	local cn, clen = singles(conductor)
	ok(wn <= math.ceil(cn / 2) + 1 and wn >= 2, ("Wall %d attacks, Conductor %d"):format(wn, cn))
	ok(wlen > clen * 1.3, ("Wall %.1f s, Conductor %.1f s"):format(wlen, clen))
	T.near(wall.hpShare, BossFight.HPShare.boss + 0.10, 1e-9)
end)

test("Static, The Hydra and The Wall each carry a fight attack; The Leech has three", function()
	local count = function(id)
		local n = 0
		for _, k in ipairs(R.Curses.BossById[id].attacks) do if BossFight.IsFight(k) then n = n + 1 end end
		return n
	end
	eq(count("Leech"), 3)
	eq(count("Static"), 1)
	eq(count("Hydra"), 1)
	eq(count("Wall"), 1)
	eq(count("Ghost"), 0)
	-- regular songs never throw them
	for _, list in pairs(BossFight.SongAttacks) do
		for _, k in ipairs(list) do ok(not BossFight.IsFight(k), k) end
	end
end)

test("the mod probe: each untried mod in turn, 4 seconds each, a measure apart or more", function()
	local plan = BossFight.ProbePlan(600, tempo(150))  -- a 4-minute song: all of them fit
	eq(#plan.attacks, #BossFight.Probe)
	ok(plan.probe)
	local prev
	for i, a in ipairs(plan.attacks) do
		eq(a.kind, "Probe" .. i)
		eq(a.start % 4, 0)
		ok(BossFight.AttackMods[a.kind][1], a.kind)
		T.near(tempo(150).toSeconds(a.stop - a.start), 4, 0.25)
		if prev then ok(tempo(150).toSeconds(a.start - prev.stop) >= 2, "a gap after " .. prev.kind) end
		prev = a
	end
	eq(BossFight.Attacks.Probe1.name, "Probe 1/" .. #BossFight.Probe .. ": Somersault")
	-- a short song fits fewer, and none runs past the end
	local short = BossFight.ProbePlan(160, tempo(120))
	ok(#short.attacks < #BossFight.Probe and #short.attacks > 0)
	for _, a in ipairs(short.attacks) do ok(a.stop <= short.limit) end
	-- it runs like any fight
	local fight = BossFight.New(plan)
	local started = 0
	for b = 0, 600, 0.5 do
		for _, e in ipairs(BossFight.Update(fight, b, 0)) do if e.type == "start" then started = started + 1 end end
	end
	eq(started, #BossFight.Probe)
end)

test("+ attack power-ups: Steady Eyes 40%, Charged Up from 75%, Calm Waters 2 fewer in songs", function()
	local p = player_with({ "SteadyEyes", "ChargedUp", "CalmWaters" })
	for _, id in ipairs({ "SteadyEyes", "ChargedUp", "CalmWaters" }) do R.Powerups.MakePlus(p, id, 0) end
	local t = BossFight.Tweaks(p)
	eq(t.lengthScale, 0.6)
	eq(t.meterStart, 75)
	eq(t.fewer, 1, "bosses keep 1 fewer")
	eq(t.fewerSongs, 2)
	local names = BossFight.TweakNames(p).helps
	eq(names[1], "Steady Eyes+")
end)

-- -----------------------------------------------------------------------
-- Mirror Twins' turns, Throwback and Sudden's offset

test("turn attacks swap states every measure, starting with the first", function()
	local a = { kind = "Seesaw", start = 100 }
	eq(BossFight.TurnOf(a, 100), 1)
	eq(BossFight.TurnOf(a, 103.5), 1)
	eq(BossFight.TurnOf(a, 104), 2)
	eq(BossFight.TurnOf(a, 108), 1)
	T.same(BossFight.ModsAt(a, 101), { { "Split", 1 } })
	T.same(BossFight.ModsAt(a, 105), { { "Cross", 1 } })
	-- Ping-pong's second state sets nothing: the flip goes back
	T.same(BossFight.ModsAt({ kind = "PingPong", start = 0 }, 5), {})
	-- other attacks don't take turns and keep their own mods
	eq(BossFight.TurnOf({ kind = "Reverse", start = 0 }, 9), nil)
	T.same(BossFight.ModsAt({ kind = "Reverse", start = 0 }, 9), BossFight.AttackMods.Reverse)
end)

test("Mirror Twins throw only flips and turns; turn attacks clash with what they set", function()
	local twins = R.Curses.BossById.MirrorTwins
	T.same(twins.attacks, { "Reverse", "PingPong", "Seesaw", "TagTeam" })
	for seed = 1, 20 do
		for _, a in ipairs(BossFight.Plan(seed, boss("MirrorTwins", "miniboss"), 400).attacks) do
			ok(a.kind == "Reverse" or BossFight.Turns[a.kind], a.kind)
		end
	end
	ok(BossFight.Clash("Seesaw", "Cross"), "Seesaw sets Cross")
	ok(BossFight.Clash("PingPong", "Reverse"), "Ping-pong flips the scroll")
	ok(not BossFight.Clash("TagTeam", "Drunk"))
	-- long enough to swap a few times
	eq(BossFight.SecondsOf("Seesaw"), 8)
end)

test("Throwback: the tempo bosses and Hard songs throw it, and it never pairs with a speed change", function()
	local has = function(list, k) for _, v in ipairs(list) do if v == k then return true end end return false end
	ok(has(R.Curses.BossById.DJRewind.attacks, "Throwback"))
	ok(has(R.Curses.BossById.Conductor.attacks, "Throwback"))
	ok(has(BossFight.SongAttacks.strong, "Throwback"))
	ok(not has(BossFight.SongAttacks.mild, "Throwback"), "not on Easy and Normal")
	T.same(BossFight.AttackMods.Throwback, { { "speed", "1x" } })
	ok(BossFight.Clash("Throwback", "SpeedUp") and BossFight.Clash("Throwback", "Fermata"))
	eq(BossFight.Attacks.Throwback.chip, "1X")
end)

test("Sudden and Spotlight move Sudden's line out", function()
	T.same(BossFight.AttackMods.Sudden, { { "Sudden", 1 }, { "SuddenOffset", BossFight.SuddenOffset } })
	ok(BossFight.SuddenOffset > 0)
	local found = false
	for _, m in ipairs(BossFight.AttackMods.Spotlight) do if m[1] == "SuddenOffset" then found = true end end
	ok(found, "Spotlight too")
end)

-- -----------------------------------------------------------------------
-- speed attacks come alone, and the attack log

test("speed attacks never pair, in the plan or when a boss is enraged", function()
	for _, k in ipairs({ "Boost", "Brake", "SpeedUp", "SlowDown", "Throwback", "Rubato", "Crescendo", "Freefall", "Whiplash", "Fermata", "Speed" }) do
		ok(BossFight.IsSpeed(k), k)
	end
	for _, k in ipairs({ "Reverse", "Hallway", "Drunk", "Spotlight", "Jam", "PingPong" }) do ok(not BossFight.IsSpeed(k), k) end
	ok(not BossFight.CanPair(R.Curses.BossById.Conductor.attacks), "The Conductor's are all speed attacks")
	ok(BossFight.CanPair(R.Curses.BossById.DJRewind.attacks))
	for seed = 1, 40 do
		for _, id in ipairs({ "DJRewind", "Hydra", "Tornado", "Conductor" }) do
			local plan = BossFight.Plan(seed, boss(id), 400)
			for i, a in ipairs(plan.attacks) do
				local nxt = plan.attacks[i + 1]
				if a.paired then ok(not BossFight.IsSpeed(a.kind), id .. " paired " .. a.kind) end
				if nxt and nxt.paired then ok(not BossFight.IsSpeed(a.kind), id .. " paired with " .. a.kind) end
			end
			-- enraged halfway: still no speed attack in a pair
			local fight = BossFight.New(plan, 600)
			local events = {}
			for beat = 0, plan.limit + 8, 0.5 do
				if beat == 100 and fight.hp then fight.damage = math.ceil(fight.hp / 2) - 1; fight.meter = 100 end
				for _, e in ipairs(BossFight.Update(fight, beat, 0)) do events[#events + 1] = e end
			end
			for _, a in ipairs(fight.done) do
				if a.paired then ok(not BossFight.IsSpeed(a.kind), id .. " enraged, paired " .. a.kind) end
			end
		end
	end
end)

test("the attack log counts what was hit during each attack, and which ones overlapped", function()
	local plan = { attacks = {
		{ kind = "Reverse", start = 16, stop = 32 },
		{ kind = "Drunk", start = 20, stop = 32 },
		{ kind = "Hidden", start = 48, stop = 56 },
		{ kind = "Dark", start = 72, stop = 90 },
	}, limit = 96, warnBeats = 4, meterStart = 0 }
	local fight = BossFight.New(plan)
	for beat = 0, 80, 0.5 do
		BossFight.Update(fight, beat, 0)
		if beat == 18 then BossFight.Judge(fight, "W1") end
		if beat == 24 then BossFight.Judge(fight, "W3"); BossFight.Judge(fight, "Miss") end
		if beat == 50 then BossFight.Judge(fight, "W1"); BossFight.Judge(fight, "W2") end
		if beat == 76 then BossFight.Judge(fight, "W4") end
	end
	local log = BossFight.AttackLog(fight)
	eq(#log, 4)
	T.same(log[1], { kind = "Drunk", paired = true, clean = false, taps = 2, w1 = 0, off = 1, miss = 1 })
	T.same(log[2], { kind = "Reverse", paired = true, clean = false, taps = 3, w1 = 1, off = 1, miss = 1 })
	T.same(log[3], { kind = "Hidden", clean = true, taps = 2, w1 = 1, off = 0, miss = 0 })
	-- still on when the song ended
	eq(log[4].kind, "Dark")
	eq(log[4].open, true)
	eq(log[4].off, 1)
end)
