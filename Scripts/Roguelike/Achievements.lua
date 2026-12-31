-- -----------------------------------------------------------------------
-- Roguelike achievements: one-run goals checked when a run ends (won or
-- lost), and the player's progress toward them. Two groups: "roguelike"
-- (the 10 version-1 goals, 3 boss HP goals and 2 secrets, for full runs) and "songpath"
-- (Song Path runs). The lifetime ladders are in Lifetime.lua; titles
-- earned from both are in Titles.lua.
--
-- Progress is kept per profile, in Roguelike/progress.json (the game layer
-- reads and writes it):
--   { version, runs, earned = { [id] = date }, new = { [id] = true },
--     wins = { battery = n, gauge = n }, bosses = { [bossId] = true },
--     heat = { quick = n, standard = n } }  (see Heat.lua)
--   songPathRuns = n, title = the worn title's id (Titles.lua),
--   lifetime (Lifetime.lua), collection (Collection.lua)
--
-- What counts: normal runs. Seeded runs (a typed seed or run code) and
-- retries never count, and guests have no progress to add to. A full run
-- checks only the roguelike goals; a Song Path run only the songpath ones.
--
-- Unlocks: power-ups. A new profile's runs draw from Achievements.BasePool
-- (10 power-ups); First Steps, Mini Menace, Clutch and Hoarder add the
-- other 6 (see PowerupPool). Boss Hunter and Precision Run unlock loadouts (Loadouts.lua); modes and titles are named but not
-- built yet. Seeded runs use all 16, so a shared seed plays the same for
-- everyone.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Achievements = {}
Achievements.BossHunterGoal = 5

Achievements.Version = 1

-- Earned when a run that counts ends. check(run, player, s, progress):
-- s is Run.Summary; progress already includes this run.
Achievements.List = {
	{ id = "FirstSteps", name = "First Steps", goal = "Finish your first run, win or lose.",
		unlocks = "Shield, Soft Step and Difficulty Dial", powerups = { "Shield", "SoftStep", "DifficultyDial" },
		check = function() return true end },
	{ id = "MiniMenace", name = "Mini Menace", goal = "Beat a mini boss.", unlocks = "Phoenix", powerups = { "Phoenix" },
		check = function(run, player, s)
			for _, b in ipairs(s.bossesBeaten) do if b.mini then return true end end
			return false
		end },
	{ id = "Champion", name = "Champion", goal = "Win a Standard run.", unlocks = "Title: Champion", title = "Champion",
		check = function(run, player, s) return s.outcome == "won" and run.mode == "standard" end },
	{ id = "Untouchable", name = "Untouchable", goal = "Win a run without losing a heart.", unlocks = "Title: Untouchable", title = "Untouchable",
		check = function(run, player, s)
			if s.outcome ~= "won" or (player.interrupts or 0) > 0 then return false end
			for _, h in ipairs(player.history) do
				if (h.lost or 0) > 0 then return false end
			end
			return true
		end },
	{ id = "Clutch", name = "Clutch", goal = "Beat a boss at 1 heart.", unlocks = "Mender",
		powerups = { "Mender" },
		check = function(run, player)
			local per = Roguelike.RunState.Lifebars[player.lifebar].perHeart
			for _, h in ipairs(player.history) do
				if h.cleared and (h.kind == "boss" or h.kind == "miniboss") and h.lifeEnd
				and h.lifeEnd <= Roguelike.RunState.HeartAmounts.clutch * per then
					return true
				end
			end
			return false
		end },
	{ id = "PrecisionRun", name = "Precision Run", goal = "Win with every song at Full Excellent Combo or better.",
		unlocks = "Precision loadout", loadout = "Precision",
		check = function(run, player, s)
			if s.outcome ~= "won" then return false end
			for _, h in ipairs(player.history) do
				if not (h.cleared and (h.plate == "quad" or h.plate == "fec")) then return false end
			end
			return #player.history > 0
		end },
	{ id = "QuadSquad", name = "Quad Squad", goal = "Quad 3 songs in one run.", unlocks = "Title: Quad Squad", title = "Quad Squad",
		check = function(run, player)
			local n = 0
			for _, h in ipairs(player.history) do
				if h.cleared and h.plate == "quad" then n = n + 1 end
			end
			return n >= 3
		end },
	{ id = "Hoarder", name = "Hoarder", goal = "End a run with 300 or more coins.", unlocks = "Interest",
		powerups = { "Interest" },
		check = function(run, player) return player.coins >= 300 end },
	{ id = "BothBars", name = "Both Bars", goal = "Win once with Battery and once with Gauge.", unlocks = "Title: Ambidextrous", title = "Ambidextrous",
		progress = function(progress)
			local n = 0
			if (progress.wins.battery or 0) > 0 then n = n + 1 end
			if (progress.wins.gauge or 0) > 0 then n = n + 1 end
			return n, 2
		end },
	{ id = "BossHunter", name = "Boss Hunter", goal = "Beat 5 different bosses.", unlocks = "Tank loadout", loadout = "Tank",
		progress = function(progress)
			local n = 0
			for _, id in ipairs(Roguelike.Curses.BossIds) do
				if progress.bosses[id] then n = n + 1 end
			end
			return math.min(n, Achievements.BossHunterGoal), Achievements.BossHunterGoal
		end },

	-- boss HP (docs/boss-hp.md): knockouts and parries
	{ id = "HeavyHitter", name = "Heavy Hitter", goal = "Knock out a final boss.", unlocks = "Title: Heavy Hitter", title = "Heavy Hitter",
		check = function(run, player)
			for _, h in ipairs(player.history) do
				if h.kind == "boss" and h.knockout then return true end
			end
			return false
		end },
	{ id = "Sweep", name = "Sweep", goal = "Win a Standard run knocking out every boss.", unlocks = "Title: Unstoppable", title = "Unstoppable",
		check = function(run, player, s)
			if s.outcome ~= "won" or run.mode ~= "standard" or #s.bossesBeaten == 0 then return false end
			for _, b in ipairs(s.bossesBeaten) do
				if not b.knockout then return false end
			end
			return true
		end },
	{ id = "Riposte", name = "Riposte", goal = "Parry 10 attacks in one boss song.", unlocks = "Title: Riposte", title = "Riposte",
		check = function(run, player)
			for _, h in ipairs(player.history) do
				if (h.parried or 0) >= 10 then return true end
			end
			return false
		end },

	-- Endless (from Beta 0.2)
	{ id = "DeepEnd", name = "Deep End", goal = "Clear 25 stages in one Endless run.", unlocks = "Title: Deep Diver", title = "Deep Diver",
		check = function(run, player, s) return run.map ~= nil and run.map.endless == true and s.stagesCleared >= 25 end },
	-- Long: open from the start, so finishing it is the reward
	{ id = "LongHauler", name = "Long Hauler", goal = "Win a Long run.", unlocks = "Title: Long Hauler", title = "Long Hauler",
		check = function(run, player, s) return s.outcome == "won" and run.mode == "long" end },

	-- secrets: shown as "???" with only the hint until earned
	{ id = "WindowShopper", name = "Window Shopper", secret = true, hint = "Some shops are just for looking.",
		goal = "Win a run without buying anything in a shop.", unlocks = "Title: Window Shopper", title = "Window Shopper",
		check = function(run, player, s) return s.outcome == "won" and (player.shopBuys or 0) == 0 end },
	{ id = "ByAThread", name = "By a Thread", secret = true, hint = "Hang on until the very end.",
		goal = "Beat the final boss with exactly 1 heart left.", unlocks = "Title: Hanging On", title = "Hanging On",
		check = function(run, player, s)
			-- the hearts the boss song ended on, before any healing
			local last = player.history[#player.history]
			local per = Roguelike.RunState.Lifebars[player.lifebar].perHeart
			return s.outcome == "won" and last ~= nil and last.lifeEnd ~= nil
				and last.lifeEnd > 0 and last.lifeEnd <= per
		end },

	-- Song Path: earned only in Song Path runs, each with a title
	{ id = "PathFinder", group = "songpath", name = "Path Finder", goal = "Win a Song Path run.",
		unlocks = "Title: Wayfarer", title = "Wayfarer",
		check = function(run, player, s) return s.outcome == "won" end },
	{ id = "LongWayRound", group = "songpath", name = "Long Way Round", goal = "Win a Standard Song Path run.",
		unlocks = "Title: Pathmaker", title = "Pathmaker",
		check = function(run, player, s) return s.outcome == "won" and run.mode == "standard" end },
	{ id = "CleanPath", group = "songpath", name = "Clean Path", goal = "Win a Song Path run with no misses in any song.",
		unlocks = "Title: Spotless", title = "Spotless",
		check = function(run, player, s)
			if s.outcome ~= "won" then return false end
			for _, h in ipairs(player.history) do
				if h.misses ~= 0 then return false end
			end
			return #player.history > 0
		end },
	{ id = "GoldenPath", group = "songpath", name = "Golden Path",
		goal = "Win a Song Path run with every song at Full Excellent Combo or better.",
		unlocks = "Title: Golden", title = "Golden",
		check = function(run, player, s)
			if s.outcome ~= "won" then return false end
			for _, h in ipairs(player.history) do
				if not (h.cleared and (h.plate == "quad" or h.plate == "fec")) then return false end
			end
			return #player.history > 0
		end },
	{ id = "HighRoad", group = "songpath", name = "High Road",
		goal = "Win a Song Path run taking the hardest song offered at every stage.",
		unlocks = "Title: Climber", title = "Climber",
		check = function(run, player, s) return s.outcome == "won" and not player.tookEasier end },
	{ id = "NoSecondGuess", group = "songpath", name = "No Second Guess",
		goal = "Win a Song Path run without using its free reroll.",
		unlocks = "Title: Decisive", title = "Decisive",
		check = function(run, player, s) return s.outcome == "won" and (player.rerollsUsed or 0) == 0 end },
	{ id = "SteadyPace", group = "songpath", name = "Steady Pace", secret = true, hint = "Not too fast, not too slow.",
		goal = "Win a Song Path run with every song between 90% and 95%.", unlocks = "Title: Even Keel", title = "Even Keel",
		check = function(run, player, s)
			if s.outcome ~= "won" then return false end
			for _, h in ipairs(player.history) do
				if not (h.score and h.score >= 0.90 and h.score <= 0.95) then return false end
			end
			return #player.history > 0
		end },
}

-- The group an achievement belongs to: "roguelike" or "songpath".
Achievements.Group = function(a) return a.group or "roguelike" end
Achievements.Groups = { "roguelike", "songpath" }

-- The power-ups a new profile's runs draw from.
Achievements.BasePool = {
	"ExtraLife", "FullComboHeal", "Grip", "MineSweeper", "Reroll",
	"Vampire", "Bargain", "GradeInsurance", "StreakFever", "PlateUpgrade",
	"SteadyEyes", "ChargedUp", "CalmWaters", "ThrillSeeker",
	-- build themes (Themes.lua)
	"CleanSweep", "LightningRod", "StormChaser", "PiggyBank", "SpareParts",
	"Lifeline",
}

-- Goals and Secrets count every group; GroupGoals and GroupSecrets one each.
Achievements.Secrets, Achievements.Goals = 0, 0
Achievements.GroupGoals, Achievements.GroupSecrets = {}, {}
for _, g in ipairs(Achievements.Groups) do Achievements.GroupGoals[g], Achievements.GroupSecrets[g] = 0, 0 end
for _, a in ipairs(Achievements.List) do
	local g = Achievements.Group(a)
	if a.secret then
		Achievements.Secrets = Achievements.Secrets + 1
		Achievements.GroupSecrets[g] = Achievements.GroupSecrets[g] + 1
	else
		Achievements.Goals = Achievements.Goals + 1
		Achievements.GroupGoals[g] = Achievements.GroupGoals[g] + 1
	end
end

Achievements.ById = {}
for _, a in ipairs(Achievements.List) do Achievements.ById[a.id] = a end

-- An empty progress record.
Achievements.NewProgress = function()
	return { version = Achievements.Version, runs = 0, earned = {}, new = {},
		wins = { battery = 0, gauge = 0 }, bosses = {}, heat = {}, songPathRuns = 0,
		-- Endless: the most stages cleared in one run, by style ("full", "songs")
		endless = {} }
end

-- A progress record read from a file, filled in where it's missing.
Achievements.Normalize = function(progress)
	local p = type(progress) == "table" and progress or {}
	local fresh = Achievements.NewProgress()
	for k, v in pairs(fresh) do
		if type(p[k]) ~= type(v) then p[k] = v end
	end
	p.wins.battery = p.wins.battery or 0
	p.wins.gauge = p.wins.gauge or 0
	return p
end

-- n, total for an achievement with a counting goal; nil otherwise.
Achievements.Progress = function(progress, id)
	local a = Achievements.ById[id]
	if not (a and a.progress) then return nil end
	return a.progress(Achievements.Normalize(progress))
end

-- Add a finished run to the progress and return the ids of achievements
-- it earned, in list order. A run that doesn't count returns {} and
-- "seeded". Call once per run.
Achievements.Record = function(progress, run, pn, date)
	local RunState = Roguelike.RunState
	local player = RunState.GetPlayer(run, pn)
	assert(player.outcome, "Achievements.Record: the run hasn't ended")
	if run.seeded then return {}, "seeded" end

	progress = Achievements.Normalize(progress)
	local s = Roguelike.Run.Summary(run, pn)
	-- Song Path runs have no shops or power-ups: they check their own goals
	local group = Roguelike.RunState.SongsOnly(run) and "songpath" or "roguelike"
	-- Endless: the best run, by style (kept on the run for the summary)
	if run.map and run.map.endless then
		local key = group == "songpath" and "songs" or "full"
		local previous = progress.endless[key] or 0
		run.endlessBest = { previous = previous, new = s.stagesCleared > previous or nil }
		progress.endless[key] = math.max(previous, s.stagesCleared)
	end
	if group == "songpath" then
		progress.songPathRuns = progress.songPathRuns + 1
	else
		progress.runs = progress.runs + 1
		if s.outcome == "won" then
			progress.wins[player.lifebar] = (progress.wins[player.lifebar] or 0) + 1
		end
		for _, b in ipairs(s.bossesBeaten) do progress.bosses[b.id] = true end
		-- a win at the highest heat unlocks the next (kept on the run for the summary)
		run.heatUnlocked = Roguelike.Heat.Record(progress, run, s.outcome == "won")
	end

	local earned = {}
	for _, a in ipairs(Achievements.List) do
		if not progress.earned[a.id] and Achievements.Group(a) == group then
			local got
			if a.progress then
				local n, total = a.progress(progress)
				got = n >= total
			else
				got = a.check(run, player, s, progress)
			end
			if got then
				progress.earned[a.id] = date or true
				progress.new[a.id] = true
				earned[#earned + 1] = a.id
			end
		end
	end
	return earned
end

-- How many of the non-secret achievements are earned, in one group or
-- (group nil) in all.
Achievements.EarnedCount = function(progress, group)
	local n = 0
	for _, a in ipairs(Achievements.List) do
		if not a.secret and (group == nil or Achievements.Group(a) == group)
		and progress and progress.earned and progress.earned[a.id] then n = n + 1 end
	end
	return n
end

-- The power-ups a profile's runs can offer: the base pool plus what its
-- achievements unlocked, in Powerups.List order. nil progress (a guest)
-- gives the base pool.
Achievements.PowerupPool = function(progress)
	local open = {}
	for _, id in ipairs(Achievements.BasePool) do open[id] = true end
	local earned = progress and progress.earned or {}
	for _, a in ipairs(Achievements.List) do
		if earned[a.id] then
			for _, id in ipairs(a.powerups or {}) do open[id] = true end
		end
	end
	local pool = {}
	for _, p in ipairs(Roguelike.Powerups.List) do
		if open[p.id] then pool[#pool + 1] = p.id end
	end
	return pool
end

Roguelike.Achievements = Achievements
return Achievements
