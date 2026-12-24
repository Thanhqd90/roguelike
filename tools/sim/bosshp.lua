-- Boss HP simulator (docs/boss-hp.md): how often each kind of player
-- knocks out a mini boss or a final boss, and when.
--
--   lua5.1 tools/sim/bosshp.lua [fights]
--
-- Uses the game's own attack plans (BossFight.Plan) and the counter
-- meter's rates (BossFight.Meter), on made-up boss songs: 1:35 to 3:20
-- long, 130 to 190 BPM, 4.5 to 8 taps a second with busy and quiet
-- stretches. Each tap gets a judgment from the player's profile; taps
-- during an attack are judged harder (ATTACK_HARDER).
--
-- The rules being tested (not built in the game yet):
--   counter hit: an arriving attack takes the meter as damage (0-100)
--   parry: an attack that runs its whole length with no Miss deals 40
--   HP: SHARE of the most damage, worked out from the plan and the
--       chart's tap count (docs/boss-hp.md, "Fair across song lengths")
--   enraged at half HP: a mini boss's remaining attacks come 25% more
--       often; a final boss's always come in pairs
--   knockout: no more attacks

local here = (arg and arg[0] or ""):match("^(.-)[^/\\]*$")
local root = here .. "../../"
local FIGHTS = tonumber(arg and arg[1]) or 2000

local env = setmetatable({ Roguelike = {} }, { __index = _G })
for _, name in ipairs({ "Random", "Curses", "BossFight" }) do
	local chunk = assert(loadfile(root .. "Scripts/Roguelike/" .. name .. ".lua"))
	setfenv(chunk, env)
	chunk()
end
local R = env.Roguelike
local BossFight, Curses = R.BossFight, R.Curses

local PARRY = 40
local ENRAGE_MINI = 1.25
-- during an attack, Greats, Decents and Misses come this many times as often
local ATTACK_HARDER = tonumber(os.getenv("ATTACK_HARDER") or "") or 2.5
-- boss songs sit at the top of the band: the same, outside attacks
local BOSS_HARDER = 1.5

-- the player's dice
local seed_state = 12345
local rand = function()
	seed_state = (seed_state * 48271) % 2147483647
	return seed_state / 2147483647
end
local uniform = function(a, b) return a + (b - a) * rand() end
local normal = function()
	local u1, u2 = math.max(rand(), 1e-9), rand()
	return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
end
-- some songs go better than others: Greats, Decents and Misses scale by
-- e^(WOBBLE x a normal draw) for the whole song
local WOBBLE = tonumber(os.getenv("WOBBLE") or "") or 0.5

-- judgment shares per tap on a song at the band's floor; ITG score about
-- 98%, 95% and 90%
local PROFILES = {
	{ name = "strong", W1 = 0.92, W2 = 0.075, W3 = 0.004, W4 = 0.0005, Miss = 0.0005 },
	{ name = "solid",  W1 = 0.83, W2 = 0.15,  W3 = 0.014, W4 = 0.003,  Miss = 0.003 },
	{ name = "casual", W1 = 0.70, W2 = 0.25,  W3 = 0.035, W4 = 0.008,  Miss = 0.007 },
}

-- Greats, Decents and Misses k times as often, taken from W1 and W2
local harder = function(p, k)
	local d = { W3 = p.W3 * k, W4 = p.W4 * k, Miss = p.Miss * k }
	local bad = d.W3 + d.W4 + d.Miss
	local good = p.W1 + p.W2
	local left = 1 - bad
	d.W1, d.W2 = p.W1 / good * left, p.W2 / good * left
	return d
end

local ORDER = { "W1", "W2", "W3", "W4", "Miss" }
local judge = function(d)
	local r, acc = rand(), 0
	for _, j in ipairs(ORDER) do
		acc = acc + d[j]
		if r < acc then return j end
	end
	return "W1"
end

local minis, finals = {}, {}
for _, b in ipairs(Curses.Bosses) do
	if not b.final then minis[#minis + 1] = b.id end
	finals[#finals + 1] = b.id
end

-- one made-up boss song: timing, taps (seconds), plan
local song = function(i, role)
	local length = uniform(95, 200)
	local bpm = uniform(130, 190)
	local nps = uniform(4.5, 8)
	local timing = {
		toSeconds = function(beat) return beat * 60 / bpm end,
		toBeat = function(s) return s * bpm / 60 end,
	}
	local ids = role == "mini" and minis or finals
	local node = { id = "sim" .. i, kind = role == "mini" and "miniboss" or "boss", boss = ids[i % #ids + 1] }
	local plan = BossFight.Plan(1000 + i, node, timing.toBeat(length), timing)
	-- taps: density changes every 8 seconds between half and one and a half
	local taps, t = {}, 1.5
	while t < length - 1.5 do
		local busy = uniform(0.5, 1.5)
		local stop = math.min(t + 8, length - 1.5)
		while t < stop do
			taps[#taps + 1] = t
			t = t + 1 / (nps * busy)
		end
	end
	-- the plan in seconds
	local attacks = {}
	for _, a in ipairs(plan.attacks) do
		attacks[#attacks + 1] = { start = timing.toSeconds(a.start), stop = timing.toSeconds(a.stop), paired = a.paired }
	end
	return { length = length, taps = taps, attacks = attacks, limit = timing.toSeconds(plan.limit), bpm = bpm }
end

-- docs/boss-hp.md: the most damage a perfect player could deal
local most_damage = function(s)
	local total, prev = 0, 0
	for _, a in ipairs(s.attacks) do
		local notes = #s.taps * (a.start - prev) / s.length
		total = total + math.min(100, notes) + PARRY
		prev = a.start
	end
	return total
end

-- one fight; returns { ko = time share or nil, share = damage / most,
-- skipped = attacks never thrown }
local fight = function(s, profile, share, role, enrage)
	local most = most_damage(s)
	local hp = share * most
	local day = math.exp(WOBBLE * normal())
	local base = harder(profile, BOSS_HARDER * day)
	local attacked = harder(profile, BOSS_HARDER * ATTACK_HARDER * day)
	-- the attacks still to come, by start time
	local queue = {}
	for _, a in ipairs(s.attacks) do queue[#queue + 1] = { start = a.start, len = a.stop - a.start, paired = a.paired } end
	local meter, damage, enraged, ko, parried = 0, 0, false, nil, 0
	local active = {}
	local nexta = 1

	local hit = function(n, t)
		damage = damage + n
		if not ko and damage >= hp then ko = t end
		if enrage and not enraged and damage >= hp / 2 then
			enraged = t
			-- rebuild what's left of the plan
			local rest = {}
			for k = nexta, #queue do rest[#rest + 1] = queue[k] end
			for k = #queue, nexta, -1 do queue[k] = nil end
			if role == "mini" then
				-- 25% more often: squeeze the gaps, then add attacks at the
				-- same spacing until the end
				local last_start = t
				for _, a in ipairs(rest) do
					a.start = t + (a.start - t) / ENRAGE_MINI
					queue[#queue + 1] = a
					last_start = a.start
				end
				local gap = (BossFight.Spacing.miniboss) / ENRAGE_MINI
				local len = (#s.attacks > 0) and (s.attacks[1].stop - s.attacks[1].start) or 8
				while last_start + gap + len < s.limit do
					last_start = last_start + gap
					queue[#queue + 1] = { start = last_start, len = len }
				end
			else
				-- every attack comes in a pair
				for k, a in ipairs(rest) do
					queue[#queue + 1] = a
					if not a.paired and not (rest[k + 1] and rest[k + 1].paired) then
						local gap = 4 * 60 / s.bpm
						if gap < a.len then
							queue[#queue + 1] = { start = a.start + gap, len = a.len - gap, paired = true }
						end
					end
				end
			end
			table.sort(queue, function(x, y) return x.start < y.start end)
		end
	end

	local tick = function(t)
		-- attacks that ended
		for k = #active, 1, -1 do
			local a = active[k]
			if t >= a.stop then
				table.remove(active, k)
				if not a.missed then parried = parried + 1; hit(PARRY, a.stop) end
			end
		end
		-- attacks that arrive
		while not ko and queue[nexta] and t >= queue[nexta].start do
			local q = queue[nexta]
			nexta = nexta + 1
			local cut = BossFight.CutFor(meter)
			local spent = meter
			meter = 0
			active[#active + 1] = { stop = q.start + q.len * (100 - cut) / 100 }
			hit(spent, q.start)
		end
		if ko then active = {} end
	end

	for _, t in ipairs(s.taps) do
		tick(t)
		local j = judge(#active > 0 and attacked or base)
		if j == "Miss" then for _, a in ipairs(active) do a.missed = true end end
		meter = math.max(0, math.min(100, meter + BossFight.Meter[j]))
	end
	tick(s.length + 1)
	return { ko = ko and ko / s.length, share = damage / most, skipped = #queue - nexta + 1, attacks = #s.attacks, parried = parried }
end

local median = function(list)
	if #list == 0 then return nil end
	table.sort(list)
	return list[math.floor((#list + 1) / 2)]
end

local SHARES = { mini = { 0.6, 0.7, 0.75, 0.8 }, final = { 0.7, 0.75, 0.8, 0.9 } }
local songs = { mini = {}, final = {} }
for _, role in ipairs({ "mini", "final" }) do
	for i = 1, FIGHTS do songs[role][i] = song(i, role) end
end

print(("Boss HP simulator: %d songs per boss kind, attacks %.1fx harder to play, song-to-song wobble %.2f"):format(FIGHTS, ATTACK_HARDER, WOBBLE))
print("")
print("Damage dealt over the whole song with no HP (no knockout, no enrage), as a share of the most damage:")
print("")
print("| Boss | Player | 25th percentile | Median | 75th percentile | Parried |")
print("|---|---|---|---|---|---|")
for _, role in ipairs({ "mini", "final" }) do
	for _, profile in ipairs(PROFILES) do
		local list, parried = {}, 0
		for i = 1, FIGHTS do
			local r = fight(songs[role][i], profile, 99, role, false)
			list[#list + 1] = r.share
			parried = parried + r.parried / math.max(1, r.attacks)
		end
		table.sort(list)
		local at = function(q) return math.floor(list[math.max(1, math.floor(#list * q))] * 100 + 0.5) end
		print(("| %s | %s | %d%% | %d%% | %d%% | %d%% |"):format(role, profile.name, at(0.25), at(0.5), at(0.75),
			math.floor(parried / FIGHTS * 100 + 0.5)))
	end
end
print("")
print("")
print("| Boss | Player | HP share | Knocked out | KO lands at (median) | Damage / most | Attacks skipped after KO |")
print("|---|---|---|---|---|---|---|")
for _, role in ipairs({ "mini", "final" }) do
	for _, profile in ipairs(PROFILES) do
		for _, share in ipairs(SHARES[role]) do
			local kos, times, shares, skipped = 0, {}, 0, 0
			for i = 1, FIGHTS do
				local r = fight(songs[role][i], profile, share, role, true)
				shares = shares + r.share
				if r.ko then
					kos = kos + 1
					times[#times + 1] = r.ko
					skipped = skipped + r.skipped
				end
			end
			local m = median(times)
			print(("| %s | %s | %d%% | %d%% | %s | %d%% | %s |"):format(
				role, profile.name, share * 100, math.floor(kos / FIGHTS * 100 + 0.5),
				m and ("%d%% of the song"):format(m * 100) or "-",
				math.floor(shares / FIGHTS * 100 + 0.5),
				kos > 0 and ("%.1f"):format(skipped / kos) or "-"))
		end
	end
end

-- the songs themselves
local n_att, n_most = { mini = 0, final = 0 }, { mini = 0, final = 0 }
for _, role in ipairs({ "mini", "final" }) do
	for i = 1, FIGHTS do
		n_att[role] = n_att[role] + #songs[role][i].attacks
		n_most[role] = n_most[role] + most_damage(songs[role][i])
	end
end
print("")
print(("Attacks per song: mini %.1f, final %.1f. Most damage per song: mini %d, final %d."):format(
	n_att.mini / FIGHTS, n_att.final / FIGHTS, n_most.mini / FIGHTS, n_most.final / FIGHTS))
