-- -----------------------------------------------------------------------
-- Roguelike run summary: the screen a run ends on, won or lost. It shows
-- the outcome, the seed, the totals, the final build, the bosses beaten
-- and a song-by-song table, and offers Retry Same Seed or New Run (same
-- mode, lifebar and band, a fresh seed). Back goes to the title.
--
-- The run is also added to the profile's run history, once (see
-- HistoryEntry and AddToHistory; the game layer reads and writes the file).
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local SummaryView = {}

-- runs kept in the history file
SummaryView.HistoryMax = 100

SummaryView.PlateShort = {
	quad = "Quad",
	fec = "Full Excellent Combo",
	fc = "Full Combo",
	fewbreaks = "1-2 breaks",
	clear = "Clear",
}

SummaryView.ModeNames = { quick = "Quick", standard = "Standard", long = "Long", endless = "Endless", path = "Path" }
SummaryView.LifebarNames = { battery = "Battery", gauge = "Gauge" }

local floor = math.floor

local pct = function(score)
	if not score then return "-" end
	return ("%.2f%%"):format(floor(score * 10000) / 100)
end

local signed = function(n)
	if n > 0 then return "+" .. n end
	return tostring(n)
end

local boss_name = function(id, mini)
	local b = id and Roguelike.Curses.BossById[id]
	if b then return b.name end
	return mini and "Mini boss" or "Boss"
end

-- Everything the summary screen shows.
SummaryView.Build = function(run, pn)
	local RunState, Run, Seed = Roguelike.RunState, Roguelike.Run, Roguelike.Seed
	local player = RunState.GetPlayer(run, pn)
	local s = Run.Summary(run, pn)
	local per = RunState.Lifebars[player.lifebar].perHeart
	local stages = RunState.Modes[run.mode] and RunState.Modes[run.mode].stages or 0
	local endless = run.map and run.map.endless
	local won = s.outcome == "won"
	-- Gauge runs show life in percent of the starting bar
	local gauge = player.lifebar == "gauge"

	-- the song table
	local rows, total_hearts, total_coins = {}, 0, 0
	local ended_by
	for i, h in ipairs(s.songs) do
		local prefix
		-- bosses by name (the bosses panel says which was the mini boss)
		if h.kind == "boss" or h.kind == "miniboss" then prefix = boss_name(h.boss, h.kind == "miniboss") .. ": "
		elseif h.kind == "elite" then prefix = "Elite: " end
		local hearts = floor(((h.healed or 0) - (h.lost or 0)) / (gauge and 10 or per) + 0.5)
		local hearts_text = signed(hearts) .. (gauge and "%" or "")
		if h.levelUp then hearts_text = hearts_text .. ", level up" end
		if h.replayed then hearts_text = hearts_text .. ", Phoenix" end
		rows[i] = {
			n = tostring(i),
			prefix = prefix,
			song = h.title or "?",
			score = pct(h.score),
			plate = h.cleared and (SummaryView.PlateShort[h.plate] or "?") or "Failed",
			hearts = hearts_text,
			heartsSign = hearts,
			earned = tostring(h.coins or 0),
			best = h.score ~= nil and h.score == s.bestScore,
			quad = h.cleared and h.plate == "quad",
			failed = not h.cleared,
		}
		total_hearts = total_hearts + hearts
		total_coins = total_coins + (h.coins or 0)
		if not h.cleared and not h.replayed then ended_by = h end
	end

	-- the packs the songs came from, in the order first played, with how
	-- many songs each gave: what a friend needs for the same songs
	local packs, pack_at = {}, {}
	for _, h in ipairs(s.songs) do
		-- runs saved before songs kept their pack: it leads the chart id
		local name = h.pack or (h.song and tostring(h.song):match("^([^/]+)/"))
		if name then
			if not pack_at[name] then
				packs[#packs + 1] = { name = name, songs = 0 }
				pack_at[name] = packs[#packs]
			end
			pack_at[name].songs = pack_at[name].songs + 1
		end
	end

	local bosses = {}
	for _, b in ipairs(s.bossesBeaten) do
		bosses[#bosses + 1] = (b.id and (boss_name(b.id) .. (b.mini and " (mini)" or "")) or boss_name(nil, b.mini))
			.. (b.knockout and " K.O." or "")
	end

	-- boss HP: knockouts and parries over the boss songs (each boss once,
	-- however many times Phoenix replayed it)
	local fought, kos, parries, any_hp = {}, 0, 0, false
	for _, h in ipairs(s.songs) do
		if (h.kind == "boss" or h.kind == "miniboss") and h.node then
			fought[h.node] = true
			if h.knockout then kos = kos + 1 end
			if h.parried then any_hp = true; parries = parries + h.parried end
		end
	end
	local n_fought = 0
	for _ in pairs(fought) do n_fought = n_fought + 1 end
	local fights = any_hp and ("Knocked out %d of %d \194\183 %d %s"):format(kos, n_fought, parries, parries == 1 and "parry" or "parries") or nil

	local build = {}
	for i, id in ipairs(s.build) do
		local p = Roguelike.Powerups.Get(id)
		build[i] = { name = Roguelike.Powerups.Name(id, s.buildPlus and s.buildPlus[id]), rarity = p.rarity }
	end
	-- then the level-up picks that lasted the run, with their stacks
	for _, pick in ipairs({ { s.thickSkin, "Thick Skin" }, { s.focus, "Focus" } }) do
		local n = pick[1] or 0
		if n > 0 then build[#build + 1] = { name = pick[2] .. (n > 1 and (" x" .. n) or ""), rarity = "level" } end
	end

	-- songs only: no coins, so the first tile is the healing
	local songs_only = RunState.SongsOnly(run)
	local healed = 0
	for _, h in ipairs(s.songs) do healed = healed + (h.healed or 0) end
	local healed_text = gauge and ("+%d%%"):format(floor(healed / 10 + 0.5)) or ("+" .. healed)

	local kicker
	if won then kicker = "RUN COMPLETE"
	elseif ended_by then kicker = ("RUN ENDED \194\183 STAGE %d"):format(ended_by.stage or 0)
	else kicker = "RUN ENDED" end

	return {
		won = won,
		kicker = kicker,
		title = won and "RUN WON!" or "RUN OVER",
		subtitle = (run.daily and ("Daily " .. Roguelike.Daily.Label(run.daily)
			.. (run.dailyPractice and " practice" or " first try") .. " \194\183 ") or "")
			.. ("%s \194\183 %s%s"):format(SummaryView.ModeNames[run.mode] or run.mode,
			(run.heat or 0) > 0 and (Roguelike.Heat.Label(run.heat) .. " \194\183 ") or "",
			SummaryView.LifebarNames[run.lifebar] or run.lifebar)
			.. (endless and "" or (" \194\183 " .. stages .. " stages"))
			.. ((run.loadout and run.loadout ~= "Standard") and (" \194\183 " .. run.loadout) or "")
			.. (songs_only and " \194\183 Song Path" or "")
			.. (run.setlist and " \194\183 Setlist (doesn't count)" or "")
			.. (run.finalBoss and " \194\183 Final boss: picked" or ""),
		songsOnly = songs_only or nil,
		seed = Seed.Format(Seed.Encode(run.seed)),
		runCode = s.runCode,
		-- the run code can't hold folder names, so the summary shows them
		folders = Roguelike.Folders.RunLabel(run),
		tiles = {
			songs_only and { label = gauge and "GAUGE HEALED" or "HEARTS HEALED", value = healed_text, color = "gold" }
				or { label = "COINS EARNED", value = tostring(s.coinsEarned), color = "gold" },
			gauge and { label = "GAUGE LEFT", value = ("%d%%/%d%%"):format(RunState.GaugePercent(player)), color = "red" }
				or { label = "HEARTS LEFT", value = ("%d/%d"):format(floor(s.hearts), floor(s.maxHearts)), color = "red" },
			{ label = "BEST SCORE", value = pct(s.bestScore), color = "text" },
			-- Endless: how far, against the profile's best (Achievements.Record)
			{ label = endless and "STAGES CLEARED" or "STAGES", color = (endless and run.endlessBest and run.endlessBest.new) and "gold" or "text",
				value = not endless and ("%d of %d"):format(s.stagesCleared, stages)
					or (run.endlessBest and run.endlessBest.new and run.endlessBest.previous > 0 and ("%d \194\183 NEW BEST"):format(s.stagesCleared))
					or (run.endlessBest and run.endlessBest.previous > s.stagesCleared and ("%d \194\183 best %d"):format(s.stagesCleared, run.endlessBest.previous))
					or tostring(s.stagesCleared) },
		},
		build = build,
		packs = packs,
		bosses = #bosses > 0 and ("Bosses beaten: " .. table.concat(bosses, " \194\183 ")) or "No bosses beaten",
		-- "Knocked out 1 of 2 · 9 parries", or nil without boss HP
		fights = fights,
		endedBy = ended_by and ("Ended on " .. (ended_by.title or "a song")) or nil,
		rows = rows,
		total = { hearts = signed(total_hearts) .. (gauge and "%" or ""), heartsSign = total_hearts, earned = tostring(total_coins) },
		heartsLabel = gauge and "GAUGE" or "HEARTS",
	}
end

-- -----------------------------------------------------------------------
-- run history

-- One run for the history file. date: a string from the engine, such as
-- "2026-12-18 21:40".
SummaryView.HistoryEntry = function(run, pn, date)
	local s = Roguelike.Run.Summary(run, pn)
	return {
		date = date,
		runCode = s.runCode,
		mode = run.mode,
		lifebar = run.lifebar,
		rules = run.rules,
		heat = run.heat,
		daily = run.daily,
		band = { floor = run.band.floor, ceiling = run.band.ceiling },
		outcome = s.outcome,
		stagesCleared = s.stagesCleared,
		coinsEarned = s.coinsEarned,
		bestScore = s.bestScore,
		build = s.build,
		packs = SummaryView.PackNames(run, pn),
		songs = SummaryView.HistorySongs(run, pn),
	}
end

-- Each song of the run, briefly, for tuning (tools/sim/calibrate.lua):
-- stage, kind, meter, score, life lost (hearts on Battery, gauge units of
-- 50 a heart on Gauge), cleared, misses, a boss's id, knockout and
-- parries, and each attack (BossFight.AttackLog), to see which ones a
-- player keeps missing.
SummaryView.HistorySongs = function(run, pn)
	local out = {}
	for i, h in ipairs(Roguelike.RunState.GetPlayer(run, pn).history) do
		out[i] = { stage = h.stage, kind = h.kind, meter = h.meter, score = h.score, lost = h.lost,
			cleared = h.cleared, misses = h.misses, boss = h.boss, knockout = h.knockout, parried = h.parried,
			attacks = h.attacks }
	end
	return out
end

-- The names of the packs a run's songs came from, in the order first played.
SummaryView.PackNames = function(run, pn)
	local out = {}
	for i, p in ipairs(SummaryView.Build(run, pn).packs) do out[i] = p.name end
	return out
end

-- The history with entry added first, keeping at most HistoryMax runs.
SummaryView.AddToHistory = function(history, entry)
	local out = { entry }
	for _, e in ipairs(history or {}) do
		if #out >= SummaryView.HistoryMax then break end
		out[#out + 1] = e
	end
	return out
end

-- -----------------------------------------------------------------------
-- the screen's choices

-- a 2 by 2 grid: Retry and New Run, then View Map and Main Menu
SummaryView.Choices = { "retry", "new", "map", "menu" }
SummaryView.ChoiceNames = { retry = "RETRY SAME SEED", new = "NEW RUN", map = "VIEW MAP", menu = "MAIN MENU" }
SummaryView.ChoiceHelp = {
	retry = "Retry plays the same map, songs and shop rolls again.",
	new = "A new run: same mode and difficulty, a fresh seed.",
	map = "Look back over this run's map, stretch by stretch.",
	menu = "Back to the main menu.",
}

SummaryView.New = function()
	return { index = 1 }
end

SummaryView.Selected = function(view)
	return SummaryView.Choices[view.index]
end

-- button: "Up", "Down", "Left", "Right", "Start" or "Back". Returns
-- { go = "retry" | "new" | "map" | "menu" } or nil.
SummaryView.Input = function(view, button)
	-- the grid: 1 2 / 3 4
	local col, row = (view.index - 1) % 2, math.floor((view.index - 1) / 2)
	if button == "Left" or button == "Right" then
		col = 1 - col
	elseif button == "Up" or button == "Down" then
		row = 1 - row
	end
	view.index = row * 2 + col + 1
	if button == "Start" then
		return { go = SummaryView.Selected(view) }
	elseif button == "Back" then
		return { go = "menu" }
	end
	return nil
end

-- What a retry or new run starts with: the same mode, lifebar, rules and band,
-- and the same seed only for a retry. For Session.New.
SummaryView.NextRun = function(run, choice)
	return {
		go = "new",
		mode = run.mode,
		lifebar = run.lifebar,
		bandFloor = run.band.floor,
		bandCeiling = run.band.ceiling,
		seed = choice == "retry" and Roguelike.Seed.Encode(run.seed) or nil,
		loadout = run.loadout,
		rules = run.rules,
		heat = run.heat,
		-- the final boss the player picked, if any
		finalBoss = run.finalBoss,
		-- a retry of a daily is practice; a new run after one is a normal run
		daily = choice == "retry" and run.daily or nil,
		dailyFirst = false,
		-- the same folders and length limit as this run
		spec = Roguelike.Folders.RunSpec(run),
	}
end

Roguelike.SummaryView = SummaryView
return SummaryView
