-- Song Path simulator: how Song Path runs go for each kind of player and
-- each way of picking songs, next to Roguelike runs.
--
--   lua5.1 tools/sim/songpath.lua [runs]
--
-- Plays whole runs with tools/sim/sim.lua's players and heart model
-- (hearts lost per song grow with the meter above the band's floor, and
-- bosses cost more), band 9-11, Battery. Picking styles:
--   easy     always the lowest meter offered
--   random   any song offered
--   hard     always the highest meter offered

local here = (arg and arg[0] or ""):match("^(.-)[^/\\]*$")
local RUNS = tonumber(arg and arg[1]) or 300
SIM_LIBRARY = true
local sim = dofile(here .. "sim.lua")
-- OLD_RULES=1: Song Path heals 2 for every song and Standard starts at 4
-- hearts, as before Beta 0.2's changes
local OLD = os.getenv("OLD_RULES")
local load = function()
	local R = sim.load_modules()
	if OLD then
		R.RunState.HeartAmounts.songsHealByTier = nil
		R.RunState.Modes.standard.extraHearts = nil
	end
	return R
end

local by_meter = function(want_high)
	return function(run, choices)
		local best, best_m
		for _, id in ipairs(choices) do
			local n = run.map.nodes[id]
			local m = n.meter or 0
			if not best or (want_high and m > best_m) or (not want_high and m < best_m) then best, best_m = id, m end
		end
		return best
	end
end
local STYLES = {
	{ name = "easy", pick = by_meter(false) },
	{ name = "random", pick = nil },
	{ name = "hard", pick = by_meter(true) },
}

local pct = function(x) return ("%d%%"):format(math.floor(x * 100 + 0.5)) end

-- one row of numbers for a batch of runs
local summarize = function(results)
	local n = #results
	local won, stages, songs, at_full, low, healed_waste, ended = 0, 0, 0, 0, 0, 0, {}
	local close = 0
	for _, r in ipairs(results) do
		if r.won then won = won + 1 end
		stages = stages + r.stages
		local min_hearts = 99
		for _, s in ipairs(r.songs) do
			songs = songs + 1
			-- started the song at full hearts: no pressure
			if s.before >= s.max then at_full = at_full + 1 end
			-- the lowest point: before the song's own heal
			local bottom = s.before - (s.lostHearts or 0)
			if bottom < min_hearts then min_hearts = bottom end
		end
		if min_hearts <= 2 then low = low + 1 end
		if r.won and min_hearts <= 2 then close = close + 1 end
		if not r.won then
			local where = #r.songs
			ended[where] = (ended[where] or 0) + 1
		end
	end
	-- the stage most losses end on
	local worst, worst_n = nil, 0
	for k, v in pairs(ended) do if v > worst_n then worst, worst_n = k, v end end
	return {
		won = won / n, stages = stages / n,
		atFull = songs > 0 and at_full / songs or 0,
		low = low / n, close = won > 0 and close / won or 0,
		worst = worst and ("stage %d (%s of losses)"):format(worst, pct(worst_n / math.max(1, n - won))) or "-",
	}
end

-- WALL=1: compare two fixes for the first mini boss "wall", instead of
-- the usual tables. Neither is in the game.
--   cap       a heal that lands on full hearts adds a max heart instead
--             (once a song, up to the cap of 8)
--   breather  the stage before each boss heals 1 more heart
local VARIANTS = {
	{ name = "now" },
	{ name = "cap", apply = function(R)
		local RunState, heal = R.RunState, R.RunState.Heal
		RunState.Heal = function(player, hearts)
			local missing = (player.maxLife - player.life) / RunState.Lifebars[player.lifebar].perHeart
			local healed = heal(player, hearts)
			if hearts - missing >= 1 and RunState.GrowMaxLife(player) then
				healed = healed + RunState.Lifebars[player.lifebar].perHeart
			end
			return healed
		end
	end },
	-- cap, but only a Hard song's (or a boss's) heal grows the max
	{ name = "cap, Hard only", apply = function(R)
		local Run, RunState, finished = R.Run, R.RunState, R.Run.SongFinished
		local heal, hard = RunState.Heal, false
		RunState.Heal = function(player, hearts)
			local missing = (player.maxLife - player.life) / RunState.Lifebars[player.lifebar].perHeart
			local healed = heal(player, hearts)
			if hard and hearts - missing >= 1 and RunState.GrowMaxLife(player) then
				healed = healed + RunState.Lifebars[player.lifebar].perHeart
			end
			return healed
		end
		Run.SongFinished = function(run, pn, result)
			local node = run.map.nodes[RunState.GetPlayer(run, pn).position]
			hard = node ~= nil and (node.tier == "hard" or R.Map.IsBoss(node))
			local report = finished(run, pn, result)
			hard = false
			return report
		end
	end },
	{ name = "breather", apply = function(R)
		local Run, RunState, Map, finished = R.Run, R.RunState, R.Map, R.Run.SongFinished
		Run.SongFinished = function(run, pn, result)
			local report = finished(run, pn, result)
			local p = RunState.GetPlayer(run, pn)
			local rec = p.history[#p.history]
			if report and report.cleared and not p.outcome and rec then
				for _, node in pairs(run.map.nodes) do
					if node.stage == rec.stage + 1 and Map.IsBoss(node) then
						report.healed = (report.healed or 0) + RunState.Heal(p, 1)
						break
					end
				end
			end
			return report
		end
	end },
}
if os.getenv("WALL") then
	print(("Song Path mini boss wall: %d runs per row, band %d-%d, Battery."):format(RUNS, sim.FLOOR, sim.CEILING))
	print("")
	print("| Mode | Player | Picks | Fix | Won | Stages cleared | Songs started at full hearts | Wins that got close | Most losses end on |")
	print("|---|---|---|---|---|---|---|---|---|")
	for _, mode in ipairs({ "quick", "standard" }) do
		for _, profile in ipairs(sim.PROFILES) do
			if profile.name == "casual" or profile.name == "solid" then
				for _, style in ipairs(STYLES) do
					for _, v in ipairs(VARIANTS) do
						-- WALL_ONLY=<fix name>: just that fix's rows
						local only = os.getenv("WALL_ONLY")
						if not only or only == v.name then
						local results = {}
						local R = load()
						if v.apply then v.apply(R) end
						for i = 1, RUNS do
							results[i] = sim.play(R, mode, 3000 + i, profile, false, nil, { rules = "songs", pick = style.pick })
						end
						local s = summarize(results)
						print(("| %s | %s | %s | %s | %s | %.1f | %s | %s | %s |"):format(mode, profile.name, style.name, v.name,
							pct(s.won), s.stages, pct(s.atFull), pct(s.close), s.worst))
						end
					end
				end
			end
		end
	end
	return
end

print(("Song Path simulator: %d runs per row, band %d-%d, Battery."):format(RUNS, sim.FLOOR, sim.CEILING))
print("")
print("| Mode | Player | Picks | Won | Stages cleared | Songs started at full hearts | Runs down to 2 hearts or less | Wins that got close | Most losses end on |")
print("|---|---|---|---|---|---|---|---|---|")
for _, mode in ipairs({ "quick", "standard" }) do
	for _, profile in ipairs(sim.PROFILES) do
		if profile.name ~= "solid, no losses" then
			for _, style in ipairs(STYLES) do
				local R = load()
				local results = {}
				for i = 1, RUNS do
					results[i] = sim.play(R, mode, 3000 + i, profile, false, nil, { rules = "songs", pick = style.pick })
				end
				local s = summarize(results)
				print(("| %s | %s | %s | %s | %.1f | %s | %s | %s | %s |"):format(mode, profile.name, style.name,
					pct(s.won), s.stages, pct(s.atFull), pct(s.low), pct(s.close), s.worst))
			end
		end
	end
end

print("")
print("Roguelike runs, for comparison (the simulator's usual buying, random song picks):")
print("")
print("| Mode | Player | Won | Stages cleared | Songs started at full hearts | Runs down to 2 hearts or less | Wins that got close | Most losses end on |")
print("|---|---|---|---|---|---|---|---|")
for _, mode in ipairs({ "quick", "standard" }) do
	for _, profile in ipairs(sim.PROFILES) do
		if profile.name ~= "solid, no losses" then
			local R = load()
			local results = {}
			for i = 1, RUNS do results[i] = sim.play(R, mode, 3000 + i, profile, false) end
			local s = summarize(results)
			print(("| %s | %s | %s | %.1f | %s | %s | %s | %s |"):format(mode, profile.name,
				pct(s.won), s.stages, pct(s.atFull), pct(s.low), pct(s.close), s.worst))
		end
	end
end
