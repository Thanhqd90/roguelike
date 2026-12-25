-- -----------------------------------------------------------------------
-- Calibrate the simulator's heart model from real runs.
--
--   lua5.1 tools/sim/calibrate.lua <history.json> [more history.json ...]
--   lua5.1 tools/sim/calibrate.lua --selftest [casual|solid|strong] [runs]
--
-- Reads the run history players save (Save/LocalProfiles/<profile>/
-- Roguelike/history.json; per-song data from Beta 0.2 on) and compares the
-- hearts lost per song with the model in tools/sim/sim.lua:
--
--   hearts lost ~ Poisson(misses x (1 + 0.5 x steps above the band's floor)
--                         x 1.6 on bosses x 1.3 on elites)
--
-- It prints the "misses" and score that fit the runs best, the closest of
-- the simulator's player profiles, and a table of what the runs lost
-- against what the fitted model expects, by kind of song and meter. If
-- the two columns drift apart (say bosses cost far more than 1.6x), the
-- model's shape is off, not just its numbers.
--
-- --selftest plays simulated runs with a known profile and fits them, to
-- check the fit gets the profile back. It reads low: the simulator's
-- Shield, Iron and the like take hearts off after the model's losses, and
-- real runs do the same, so a fitted "misses" is what a player loses
-- after their power-ups.
--
-- Analysis only: it changes nothing in the game or the simulator.
-- -----------------------------------------------------------------------

local here = (arg and arg[0] or ""):match("^(.-)[^/\\]*$")
local args = {}
for i = 1, #arg do args[i] = arg[i] end
SIM_LIBRARY = true
local sim = dofile(here .. "sim.lua")
local R = sim.load_modules()

local BOSS, ELITE, SLOPE = 1.6, 1.3, 0.5
local KINDS = { "song", "elite", "miniboss", "boss" }

local factor = function(kind, step)
	local boss = kind == "miniboss" or kind == "boss"
	return math.max(0, 1 + SLOPE * step) * (boss and BOSS or 1) * (kind == "elite" and ELITE or 1)
end

-- one sample per song played: kind, steps above the floor, hearts lost
local samples, runs, skipped = {}, 0, 0
local add_entry = function(e)
	if type(e) ~= "table" or type(e.songs) ~= "table" or #e.songs == 0 then skipped = skipped + 1; return end
	runs = runs + 1
	local per = e.lifebar == "gauge" and R.RunState.Lifebars.gauge.perHeart or 1
	local floor = e.band and e.band.floor
	if not floor then
		for _, s in ipairs(e.songs) do if s.meter and (not floor or s.meter < floor) then floor = s.meter end end
	end
	for _, s in ipairs(e.songs) do
		if s.meter and s.lost then
			local kind = s.kind == "miniboss" and "miniboss" or s.kind == "boss" and "boss" or s.kind == "elite" and "elite" or "song"
			samples[#samples + 1] = { kind = kind, step = s.meter - floor, hearts = s.lost / per, score = s.score,
				failed = s.cleared == false }
		end
	end
end

local read = function(path)
	local f = assert(io.open(path, "rb"), "can't open " .. path)
	local text = f:read("*a")
	f:close()
	local list, reason = R.Save.Decode(text)
	assert(type(list) == "table", path .. ": " .. tostring(reason))
	for _, e in ipairs(list) do add_entry(e) end
end

if args[1] == "--selftest" then
	local name, n = args[2] or "solid", tonumber(args[3]) or 200
	local profile
	for _, p in ipairs(sim.PROFILES) do if p.name == name then profile = p end end
	assert(profile, "no profile " .. name)
	for i = 1, n do
		local out = sim.play(sim.load_modules(), "standard", 9000 + i, profile, false)
		-- through the save format, as the game writes it
		add_entry(R.Save.Decode(R.Save.Encode({ out.entry }))[1])
	end
	print(("Self-test: %d simulated Standard runs, profile %s (misses %.2f, score %.3f)."):format(n, name, profile.misses, profile.score))
elseif #args == 0 then
	print("usage: lua5.1 tools/sim/calibrate.lua <history.json> [...]  or  --selftest [profile] [runs]")
	os.exit(1)
else
	for _, path in ipairs(args) do read(path) end
end

if #samples == 0 then
	print(("No songs to fit (%d runs without per-song data: those are from before Beta 0.2)."):format(skipped))
	os.exit(0)
end

-- the fit: for a Poisson count with known multipliers, the best "misses"
-- is total hearts over total multipliers. Failed songs end the count
-- early (the run ran out of hearts), so they read a little low.
local hearts, weight, score_sum, score_n, failed = 0, 0, 0, 0, 0
for _, s in ipairs(samples) do
	hearts = hearts + s.hearts
	weight = weight + factor(s.kind, s.step)
	if s.score then
		local boss = s.kind == "miniboss" or s.kind == "boss"
		score_sum = score_sum + s.score + 0.012 * s.step + (boss and 0.01 or 0)
		score_n = score_n + 1
	end
	if s.failed then failed = failed + 1 end
end
local misses = weight > 0 and hearts / weight or 0
local score = score_n > 0 and score_sum / score_n or nil

print(("%d runs, %d songs (%d failed)%s."):format(runs, #samples, failed,
	skipped > 0 and (", %d runs skipped without per-song data"):format(skipped) or ""))
print(("Best fit: misses %.2f (hearts a song at the band's floor costs)%s."):format(misses,
	score and (", score %.3f at the floor"):format(score) or ""))

local closest, gap
for _, p in ipairs(sim.PROFILES) do
	if p.misses > 0 then
		local d = math.abs(math.log((misses + 0.01) / p.misses))
		if not gap or d < gap then closest, gap = p, d end
	end
end
print(("Closest profile: %s (misses %.2f, score %.2f)."):format(closest.name, closest.misses, closest.score))

-- how each kind's losses compare with the fitted model
print("")
print("| Kind | Steps above floor | Songs | Hearts lost (avg) | Model (avg) |")
print("|---|---|---|---|---|")
for _, kind in ipairs(KINDS) do
	local by = {}
	for _, s in ipairs(samples) do
		if s.kind == kind then
			local k = math.max(0, math.floor(s.step + 0.5))
			by[k] = by[k] or { n = 0, h = 0, m = 0 }
			by[k].n, by[k].h, by[k].m = by[k].n + 1, by[k].h + s.hearts, by[k].m + misses * factor(kind, s.step)
		end
	end
	local steps = {}
	for k in pairs(by) do steps[#steps + 1] = k end
	table.sort(steps)
	for _, k in ipairs(steps) do
		local b = by[k]
		print(("| %s | %d | %d | %.2f | %.2f |"):format(kind, k, b.n, b.h / b.n, b.m / b.n))
	end
end

-- the multipliers the runs suggest, each fitted on its own
local ratio = function(pick)
	local h, w = 0, 0
	for _, s in ipairs(samples) do
		if pick(s) then h, w = h + s.hearts, w + misses * factor(s.kind, s.step) end
	end
	return w > 0 and h / w or nil
end
print("")
local bosses = ratio(function(s) return s.kind == "miniboss" or s.kind == "boss" end)
local elites = ratio(function(s) return s.kind == "elite" end)
if bosses then print(("Bosses lose %.2fx what the model expects (model: %.1fx a song)."):format(bosses, BOSS)) end
if elites then print(("Elites lose %.2fx what the model expects (model: %.1fx a song)."):format(elites, ELITE)) end
