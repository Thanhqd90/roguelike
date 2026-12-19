-- -----------------------------------------------------------------------
-- Roguelike: boss attacks and the counter meter
--
-- Bosses fight back during their song with short modifier bursts, like
-- Guitar Hero's Battle Mode and ITG's old marathon courses:
--
--   1. BossFight.Plan picks the attacks before the song, from the run's
--      seed and the boss node, so the same seed always throws the same
--      attacks at the same beats. A mini boss throws 2 or 3, a boss 4 to
--      6, each 2 to 4 measures long, spread across the song.
--   2. Every frame, BossFight.Update says what changes at the current
--      beat: a warning one measure before an attack, the attack starting
--      and ending, or the counter meter blocking it.
--   3. No more than 3 visual effects (curses, the twist and attacks
--      together) are on at once: an attack that would make a fourth waits
--      for room, and is dropped if it would run past the song's end.
--   4. BossFight.Judge fills the counter meter from Fantastics. A full
--      meter blocks the next attack automatically and empties.
--
-- Beats, not seconds, so BPM changes and song rate don't move attacks off
-- their measures.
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
	Speed    = { name = "Speed burst",     chip = "SPEED" },  -- 1.5x scroll speed
	Reverse  = { name = "Scroll flip",     chip = "REVERSE" },
	Hallway  = { name = "Hallway view",    chip = "HALLWAY" },
	Distant  = { name = "Distant view",    chip = "DISTANT" },
	Incoming = { name = "Incoming view",   chip = "INCOMING" },
}

-- a boss's "Perspective" attack is one of these, chosen in the plan
BossFight.Perspectives = { "Hallway", "Distant", "Incoming" }

BossFight.MaxEffects = 3

-- The counter meter, 0 to 100: what each judgment adds. 50 Fantastics in
-- a row fill it; a Great or worse knocks a chunk off.
BossFight.Meter = { W1 = 2, W2 = 0, W3 = -10, W4 = -10, W5 = -10, Miss = -10 }

-- attacks start this many measures in, and end this many before the end
local LEAD_MEASURES, TAIL_MEASURES = 4, 2
-- a slot holds one attack: a measure of warning, then 2 to 4 measures
local MIN_SLOT = 5

-- The attacks for a boss song.
--   seed: the run's seed; node: the boss node { id, kind, boss };
--   lastBeat: the song's last beat
-- Returns { attacks = { { kind, start, stop } ... } (beats, in order),
--           limit = the beat no attack may run past }
BossFight.Plan = function(seed, node, lastBeat)
	local Random = Roguelike.Random
	local boss = Roguelike.Curses.BossById[node.boss]
	assert(boss, "BossFight.Plan: unknown boss '" .. tostring(node.boss) .. "'")
	local rng = Random.Wrap(Random.NewState(seed, "events/attacks/" .. tostring(node.id)))

	local plan = { attacks = {}, limit = max(0, lastBeat - 4) }
	local count = node.kind == "miniboss" and rng:Int(2, 3) or rng:Int(4, 6)
	local first = LEAD_MEASURES
	local last = floor(lastBeat / 4) - TAIL_MEASURES
	local measures = last - first
	count = min(count, floor(measures / MIN_SLOT))
	if count <= 0 then return plan end

	local slot = measures / count
	for i = 1, count do
		local a = first + floor((i - 1) * slot)
		local b = first + floor(i * slot)
		local length = min(rng:Int(2, 4), b - a - 1)
		local start = rng:Int(a + 1, b - length)
		local kind = rng:Pick(boss.attacks)
		if kind == "Perspective" then kind = rng:Pick(BossFight.Perspectives) end
		plan.attacks[i] = { kind = kind, start = start * 4, stop = (start + length) * 4 }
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
--   { type = "start", attack }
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
		if fight.meter >= 100 then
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
			local a = { kind = planned.kind, start = beat, stop = max(planned.stop, beat + length) }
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

-- For the boss card: { left, total, effects, meter, chips = { "SPEED", ... } }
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
	if blackoutOn and not mods.hidden then n = n + 1 end
	return n
end

Roguelike.BossFight = BossFight
return BossFight
