-- -----------------------------------------------------------------------
-- Roguelike: boss attacks and the counter meter
--
-- Bosses fight back during their song with short modifier bursts, like
-- Guitar Hero's Battle Mode and ITG's old marathon courses:
--
--   1. BossFight.Plan picks the attacks before the song, from the run's
--      seed and the boss node, so the same seed always throws the same
--      attacks at the same beats. Attacks come throughout the song: about
--      one every 24 seconds from a mini boss and every 16 from a boss.
--      Each lasts 6 to 8 seconds whatever the BPM, and starts on a
--      measure line.
--   2. Every frame, BossFight.Update says what changes at the current
--      beat: a warning one measure before an attack, the attack starting
--      and ending, or the counter meter blocking it.
--   3. No more than 3 visual effects (curses, the twist and attacks
--      together) are on at once: an attack that would make a fourth waits
--      for room, and is dropped if it would run past the song's end.
--   4. BossFight.Judge fills the counter meter from Fantastics. A full
--      meter blocks the next attack automatically and empties.
--
-- Attacks are planned in beats, so BPM changes and song rate don't move
-- them off their measures; their lengths are chosen in seconds and turned
-- into beats with the song's timing.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local BossFight = {}

local floor, max, min = math.floor, math.max, math.min

-- name: shown in the warning; chip: shown on the boss card
BossFight.Attacks = {
	Hidden   = { name = "Hidden",          chip = "HIDDEN" },
	Sudden   = { name = "Sudden",          chip = "SUDDEN" },
	Drunk    = { name = "Drunk wobble",    chip = "DRUNK" },
	Tornado  = { name = "Tornado wobble",  chip = "TORNADO" },
	SpeedUp  = { name = "Speed up 10%",    chip = "FASTER" },  -- see SpeedChange
	SlowDown = { name = "Slow down 10%",   chip = "SLOWER" },
	Reverse  = { name = "Scroll flip",     chip = "REVERSE" },
	Hallway  = { name = "Hallway view",    chip = "HALLWAY" },
	Distant  = { name = "Distant view",    chip = "DISTANT" },
	Incoming = { name = "Incoming view",   chip = "INCOMING" },
	Mini     = { name = "Shrink",          chip = "MINI" },
	Blink    = { name = "Blink",           chip = "BLINK" },
	Invert   = { name = "Column swap",     chip = "INVERT" },
	Wave     = { name = "Wave",            chip = "WAVE" },
	Bumpy    = { name = "Bumpy ride",      chip = "BUMPY" },
	Beat     = { name = "Beat pulse",      chip = "BEAT" },
	Dizzy    = { name = "Dizzy spin",      chip = "DIZZY" },
	Confusion = { name = "Receptor spin",  chip = "CONFUSION" },
}

-- a boss's "Perspective" attack is one of these, chosen in the plan
BossFight.Perspectives = { "Hallway", "Distant", "Incoming" }
-- a boss's "Speed" attack is one of these: the player's own scroll speed
-- (M, C or X) goes up or down by SpeedChange, so an M650 reads at 715 or 585
BossFight.Speeds = { "SpeedUp", "SlowDown" }
BossFight.SpeedChange = 0.10

-- Hard and elite songs (not bosses) throw a few mild attacks too: a Hard
-- song 1, an elite 2, from this gentler list. Easy and Normal stay clean.
BossFight.SongAttacks = { "Hidden", "Sudden", "Drunk", "Speed", "Wave" }
BossFight.SongAttackCount = { hard = 1, elite = 2 }

-- How many attacks a map node's song throws: bosses by length (see Plan),
-- other songs by their label. nil for a boss.
BossFight.SongCount = function(node)
	if not node or node.boss then return nil end
	if node.kind == "elite" then return BossFight.SongAttackCount.elite end
	return BossFight.SongAttackCount[node.tier] or 0
end

BossFight.MaxEffects = 3

-- The counter meter, 0 to 100: what each judgment adds. 50 Fantastics in
-- a row fill it; a Great or worse knocks a chunk off. When an attack
-- arrives the meter is spent on it: a full meter blocks it, a part-full one
-- cuts its length by that share (half full, half as long), and the meter
-- goes back to 0 either way.
BossFight.Meter = { W1 = 2, W2 = 0, W3 = -10, W4 = -10, W5 = -10, Miss = -10 }

-- attacks start this many measures in, and end this many before the end
local LEAD_MEASURES, TAIL_MEASURES = 4, 2

-- How long an attack lasts, in seconds (a whole number from the range).
BossFight.AttackSeconds = { 6, 8 }
-- About one attack per this many seconds of song.
BossFight.Spacing = { miniboss = 24, boss = 16 }
-- At least this many, when the song has room for them.
BossFight.MinAttacks = { miniboss = 3, boss = 4 }

-- Without the song's timing (the tests): a steady 120 BPM.
local STEADY = {
	toSeconds = function(beat) return beat / 2 end,
	toBeat = function(seconds) return seconds * 2 end,
}

-- The attacks for a boss song, or a Hard or elite song.
--   seed: the run's seed; node: the map node { id, kind, tier, boss };
--   lastBeat: the song's last beat
--   timing: { toSeconds(beat), toBeat(seconds) } from the song's timing
--           data; default a steady 120 BPM
-- Returns { attacks = { { kind, start, stop } ... } (beats, in order),
--           limit = the beat no attack may run past }
BossFight.Plan = function(seed, node, lastBeat, timing)
	local Random = Roguelike.Random
	local boss = node.boss and Roguelike.Curses.BossById[node.boss]
	assert(boss or not node.boss, "BossFight.Plan: unknown boss '" .. tostring(node.boss) .. "'")
	local list = boss and boss.attacks or BossFight.SongAttacks
	local rng = Random.Wrap(Random.NewState(seed, "events/attacks/" .. tostring(node.id)))
	timing = timing or STEADY
	local kind_of = node.kind == "miniboss" and "miniboss" or "boss"

	local plan = { attacks = {}, limit = max(0, lastBeat - 4) }
	local first = LEAD_MEASURES * 4
	local last = (floor(lastBeat / 4) - TAIL_MEASURES) * 4
	if last <= first then return plan end
	local t0, t1 = timing.toSeconds(first), timing.toSeconds(last)
	local duration = t1 - t0

	-- a slot holds a measure of warning, the longest attack and a breath
	local longest = BossFight.AttackSeconds[2]
	local count = BossFight.SongCount(node)
		or max(BossFight.MinAttacks[kind_of], floor(duration / BossFight.Spacing[kind_of]))
	local need = function(n)
		local d = duration / n
		local warn = timing.toSeconds(first + 4) - t0
		return d >= longest + warn + 1
	end
	while count > 0 and not need(count) do count = count - 1 end
	if count <= 0 then return plan end

	local slot = duration / count
	local prev_stop = first - 4
	for i = 1, count do
		local slot_start = timing.toBeat(t0 + (i - 1) * slot)
		local slot_end = floor(timing.toBeat(t0 + i * slot))
		local seconds = rng:Int(BossFight.AttackSeconds[1], BossFight.AttackSeconds[2])
		-- the first measure line with a measure of warning after the slot
		-- opens and after the last attack
		local a = math.ceil((max(slot_start, prev_stop) + 4) / 4)
		local b = floor(timing.toBeat(t0 + i * slot - seconds) / 4)
		if b < a then b = a end
		local start = rng:Int(a, b) * 4
		local stop = floor(timing.toBeat(timing.toSeconds(start) + seconds) + 0.5)
		stop = min(stop, slot_end, last)
		local kind = rng:Pick(list)
		if kind == "Perspective" then kind = rng:Pick(BossFight.Perspectives) end
		if kind == "Speed" then kind = rng:Pick(BossFight.Speeds) end
		if stop > start then
			plan.attacks[#plan.attacks + 1] = { kind = kind, start = start, stop = stop }
			prev_stop = stop
		end
	end
	return plan
end

-- The fight's state for one play of the song.
BossFight.New = function(plan)
	return { plan = plan, meter = 0, next = 1, active = {}, warned = {}, blocked = 0, landed = 0, dropped = 0 }
end

-- What changes at this beat. others: how many visual effects that aren't
-- attacks are on now (curses, the twist). Returns a list of events:
--   { type = "warn",  attack, ready = true if the meter will block it }
--   { type = "wait",  attack }  (3 effects are on; it starts when there's room)
--   { type = "start", attack }  (attack.cut: the meter it spent, in percent)
--   { type = "end",   attack }
--   { type = "block", attack }
--   { type = "drop",  attack }  (it never found room before the end)
-- attack is { kind, start, stop } with start and stop as it really runs.
BossFight.Update = function(fight, beat, others)
	local events = {}
	others = others or 0

	-- attacks that have run their length
	for i = #fight.active, 1, -1 do
		local a = fight.active[i]
		if beat >= a.stop then
			table.remove(fight.active, i)
			events[#events + 1] = { type = "end", attack = a }
		end
	end

	while true do
		local planned = fight.plan.attacks[fight.next]
		if not planned then break end
		if not fight.warned[fight.next] then
			if beat < planned.start - 4 then break end
			fight.warned[fight.next] = true
			events[#events + 1] = { type = "warn", attack = planned, ready = fight.meter >= 100 }
		end
		if beat < planned.start then break end

		local length = planned.stop - planned.start
		-- the meter's share of the attack is cut off; under a beat left
		-- counts as blocked
		local cut = fight.meter
		local left = length * (100 - cut) / 100
		if cut >= 100 or left < 1 then
			fight.meter = 0
			fight.blocked = fight.blocked + 1
			fight.next = fight.next + 1
			events[#events + 1] = { type = "block", attack = planned }
		elseif others + #fight.active >= BossFight.MaxEffects then
			if beat + length > fight.plan.limit then
				fight.dropped = fight.dropped + 1
				fight.next = fight.next + 1
				events[#events + 1] = { type = "drop", attack = planned }
			else
				if not fight.waiting then events[#events + 1] = { type = "wait", attack = planned } end
				fight.waiting = true
				break
			end
		else
			local a = { kind = planned.kind, start = beat, stop = beat + left, cut = cut }
			fight.meter = 0
			fight.active[#fight.active + 1] = a
			fight.landed = fight.landed + 1
			fight.next = fight.next + 1
			fight.waiting = nil
			events[#events + 1] = { type = "start", attack = a }
		end
	end
	return events
end

-- A tap judgment: "W1" to "W5" or "Miss". Returns the meter.
BossFight.Judge = function(fight, judgment)
	local change = BossFight.Meter[judgment]
	if change then fight.meter = max(0, min(100, fight.meter + change)) end
	return fight.meter
end

-- For the boss card: { left, total, effects, meter, chips = { "FASTER", ... } }
-- left counts attacks not yet thrown or blocked; chips are the plan's
-- attack kinds in the order they first appear.
BossFight.Status = function(fight, others)
	local total = #fight.plan.attacks
	local chips, seen = {}, {}
	for _, a in ipairs(fight.plan.attacks) do
		if not seen[a.kind] then
			seen[a.kind] = true
			chips[#chips + 1] = BossFight.Attacks[a.kind].chip
		end
	end
	return {
		left = total - fight.next + 1,
		total = total,
		effects = min(BossFight.MaxEffects, (others or 0) + #fight.active),
		meter = fight.meter,
		chips = chips,
	}
end

-- How many visual effects a song's mods turn on (see Run.SongMods), not
-- counting attacks: Hidden, Sudden and Drunk, plus Blackout once it's on.
BossFight.OtherEffects = function(mods, blackoutOn)
	local n = 0
	if mods.hidden then n = n + 1 end
	if mods.sudden then n = n + 1 end
	if mods.drunk then n = n + 1 end
	if mods.tipsy then n = n + 1 end
	if blackoutOn and not mods.hidden then n = n + 1 end
	return n
end

Roguelike.BossFight = BossFight
return BossFight
