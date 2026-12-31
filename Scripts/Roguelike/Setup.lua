-- -----------------------------------------------------------------------
-- Roguelike run setup: the settings for a new run, opened from the main
-- menu (StyleView.lua) once the player has picked Roguelike or Song Path.
-- The style is fixed here; Back goes back to change it. Continuing a
-- saved run, the daily run, achievements, the collection and mods are on
-- the main menu.
--
-- Rows, top to bottom:
--   quick      start a new Quick run
--   standard   start a new Standard run
--   lifebar    Battery (hearts) or Gauge (the ITG lifebar); Left, Right or
--              Start switch it
--   band       the difficulty band, its lowest and highest meter; Left
--              and Right change one end, Start switches between them.
--              With a setlist the band is the list's lowest and highest
--              meter and can't be changed
--   songs      which song folders runs use and the longest song; Start
--              opens the folder screen (see FoldersView.lua)
--   loadout    the starting loadout; Left and Right pick among the
--              unlocked ones (see Loadouts.lua); not shown for Song Path
--   heat       the heat to play at (see Heat.lua); Left and Right choose
--              from 0 up to the highest either mode has unlocked, and a
--              mode's run starts at that or its own highest, if lower;
--              not shown for Song Path
--   boss       the final boss: Random, or one picked with Left and Right
--              (any boss; ones not met yet show as ???); not shown for
--              Song Path
--   seed       Random, or a seed the player entered; Start edits it
--
-- Entering a seed works on a pad: Left and Right move between the 8
-- slots, Up and Down change the character, Start keeps it and Back goes
-- back up to the list without changing the seed. Left or Right on the
-- Seed row goes back to a random seed. Starting a new run replaces a
-- saved one (one run per profile): picking Roguelike or Song Path on the
-- main menu over Continue already says so, so it doesn't ask again.
--
-- Back on the list goes back to the main menu.
--
-- The screen passes each button press to Setup.Input and draws the state;
-- Input returns what to do when the screen has to act (continue, start a
-- run, leave), otherwise nil.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Setup = {}

-- A band covers 2 to 5 meters, 3 to start with (9 to 11).
Setup.BandMinWidth = 2
Setup.BandMaxWidth = 5
Setup.DefaultFloor = 9
Setup.DefaultWidth = 3
-- A run needs this many charts in its band.
Setup.MinCharts = 30

Setup.ModeNames = { quick = "Quick", standard = "Standard", long = "Long", endless = "Endless" }
Setup.Lifebars = { "gauge", "battery" }
Setup.LifebarNames = { battery = "Battery", gauge = "Gauge" }
-- The two styles: the full roguelike, and just the songs (internally
-- rules "songs", which run codes and saves keep).
Setup.RulesNames = { full = "Roguelike", songs = "Song Path" }


-- -----------------------------------------------------------------------
-- options.saved    the profile's saved run, or nil; starting a new run
--                  asks first, since there's one run per profile
-- options.pn       the run's player key, such as "P1"
-- options.counts   charts in the pool per meter, see SongPool.CountByMeter
-- options.floor    the band floor to start on; default 9
-- options.ceiling  the band ceiling to start on; default 2 above the floor
-- options.blocked  a reason no run can start (such as two players), or nil
-- options.loadouts the loadout ids the profile can pick; default Standard
-- options.loadout  the loadout to start on, if it's one of them
-- options.lifebar  "gauge" or "battery" to start on; default Gauge
-- options.rules    the style, "full" (Roguelike) or "songs" (Song Path);
--                  default full
-- options.heats    the highest heat unlocked per mode: { quick = n,
--                  standard = n }; default none
-- options.heat     the heat wanted; default the highest unlocked
-- options.bosses   the boss ids the Final boss row picks from; default
--                  Curses.BossIds
-- options.seenBosses  { [id] = true } for bosses the player has met
-- options.finalBoss   the final boss to start on, or nil for Random
-- options.setlist  true when the songs are a setlist (Folders.lua): runs
--                  play its charts in order, so the band is its meters and
--                  one chart is enough to start

Setup.New = function(options)
	local saved = options.saved
	if saved and saved.players[options.pn] == nil then saved = nil end
	if saved and saved.players[options.pn].outcome then saved = nil end

	local state = {
		saved = saved,
		pn = options.pn,
		counts = options.counts or {},
		floor = options.floor or Setup.DefaultFloor,
		ceiling = nil,
		bandEnd = "low", -- the end of the band Left and Right change
		blocked = options.blocked,
		loadouts = options.loadouts or { "Standard" },
		loadout = 1,
		lifebar = options.lifebar == "battery" and "battery" or "gauge",
		rules = options.rules == "songs" and "songs" or "full",
		heats = { quick = 0, standard = 0 },
		heat = 0,
		bosses = options.bosses or Roguelike.Curses.BossIds,
		seenBosses = options.seenBosses or {},
		boss = 0,        -- index into bosses for the final boss; 0 is Random
		seed = nil,      -- an 8-character seed code, or nil for random
		editing = nil,   -- { slot = 1..8, chars = { "2", ... } } while entering a seed
		confirm = nil,   -- the row waiting for a second Start
		message = nil,   -- a line for the screen to show, or nil
		warn = false,    -- true when message is a refusal or a warning
		index = 1,
		setlist = options.setlist or nil,
	}
	state.ceiling = options.ceiling or (state.floor + Setup.DefaultWidth - 1)
	if state.setlist then
		Setup.SetlistBand(state)
	else
		Setup.FitBand(state)
	end
	for i, id in ipairs(state.loadouts) do
		if id == options.loadout then state.loadout = i end
	end
	local Heat = Roguelike.Heat
	for _, mode in ipairs(Heat.Modes) do
		state.heats[mode] = math.max(0, math.min(Heat.Max, (options.heats and options.heats[mode]) or 0))
	end
	state.heat = math.max(0, math.min(Setup.MaxHeat(state), options.heat or Setup.MaxHeat(state)))
	for i, id in ipairs(state.bosses) do
		if id == options.finalBoss then state.boss = i end
	end
	return state
end

-- -----------------------------------------------------------------------
-- heat

-- The highest heat either mode has unlocked: the Heat row's top.
Setup.MaxHeat = function(state)
	local top = 0
	for _, h in pairs(state.heats) do top = math.max(top, h) end
	return top
end

-- The heat a new run in this mode starts at: the one chosen, or the
-- mode's highest if that's lower. Song Path has none.
Setup.HeatFor = function(state, mode)
	if state.rules == "songs" then return 0 end
	return math.min(state.heat, state.heats[mode] or 0)
end

Setup.Rows = function(state)
	local rows = {}
	rows[#rows + 1] = "quick"
	rows[#rows + 1] = "standard"
	rows[#rows + 1] = "long"
	rows[#rows + 1] = "endless"
	rows[#rows + 1] = "lifebar"
	rows[#rows + 1] = "band"
	rows[#rows + 1] = "songs"
	if state.rules ~= "songs" then
		rows[#rows + 1] = "loadout"
		rows[#rows + 1] = "heat"
		rows[#rows + 1] = "boss"
	end
	rows[#rows + 1] = "seed"
	return rows
end

Setup.Row = function(state)
	return Setup.Rows(state)[state.index]
end

-- -----------------------------------------------------------------------
-- the band

Setup.MaxMeter = function(state)
	local top = 0
	for meter, n in pairs(state.counts) do
		if n > 0 and meter > top then top = meter end
	end
	return top
end

local clamp = function(x, lo, hi) return math.max(lo, math.min(x, hi)) end

-- Moves a band from a saved run or the last setup inside the meters there
-- are, keeping its width (2 to 5) where it can.
Setup.FitBand = function(state)
	local width = clamp(state.ceiling - state.floor + 1, Setup.BandMinWidth, Setup.BandMaxWidth)
	local top = math.max(Setup.MaxMeter(state), width)
	local f = clamp(state.floor, 1, top - width + 1)
	state.floor, state.ceiling = f, f + width - 1
end

-- Moves one end of the band ("low" or "high") by delta. The other end
-- follows when it has to, so the band stays 2 to 5 meters wide and inside
-- the meters there are.
Setup.MoveBand = function(state, which, delta)
	local top = math.max(Setup.MaxMeter(state), Setup.BandMinWidth)
	local lo, hi = state.floor, state.ceiling
	if which == "high" then
		hi = clamp(hi + delta, Setup.BandMinWidth, top)
		lo = clamp(lo, math.max(1, hi - Setup.BandMaxWidth + 1), hi - Setup.BandMinWidth + 1)
	else
		lo = clamp(lo + delta, 1, top - Setup.BandMinWidth + 1)
		hi = clamp(hi, lo + Setup.BandMinWidth - 1, math.min(top, lo + Setup.BandMaxWidth - 1))
	end
	state.floor, state.ceiling = lo, hi
end

Setup.Band = function(state)
	return state.floor, state.ceiling
end

-- A setlist's band: its lowest and highest meter (one meter wide is fine).
Setup.SetlistBand = function(state)
	local lo, hi
	for meter, n in pairs(state.counts) do
		if n > 0 then
			lo = math.min(lo or meter, meter)
			hi = math.max(hi or meter, meter)
		end
	end
	if lo then state.floor, state.ceiling = lo, hi end
end

Setup.BandCount = function(state)
	local n = 0
	for meter = state.floor, state.ceiling do
		n = n + (state.counts[meter] or 0)
	end
	return n
end

Setup.BandLabel = function(state)
	local lo, hi = Setup.Band(state)
	return lo .. "\226\128\147" .. hi  -- an en dash
end

-- -----------------------------------------------------------------------
-- the loadout

Setup.Loadout = function(state)
	return state.loadouts[state.loadout]
end

-- -----------------------------------------------------------------------
-- the final boss

-- The picked final boss's id, or nil for Random.
Setup.FinalBoss = function(state)
	return state.bosses[state.boss]
end

-- The Final boss row's text: "Random", the boss's name, or "???" for one
-- the player hasn't met.
Setup.BossLabel = function(state)
	local id = Setup.FinalBoss(state)
	if not id then return "Random" end
	if not state.seenBosses[id] then return "???" end
	local boss = Roguelike.Curses.BossById[id]
	return boss and boss.name or id
end

-- -----------------------------------------------------------------------
-- the seed

local ALPHABET = function() return Roguelike.Seed.Alphabet end

local char_index = function(c)
	return ALPHABET():find(c, 1, true)
end

-- The seed row's text: "Random", the code being edited, or the seed.
Setup.SeedLabel = function(state)
	if state.editing then
		return Roguelike.Seed.Format(table.concat(state.editing.chars))
	end
	if state.seed then return Roguelike.Seed.Format(state.seed) end
	return "Random"
end

local start_editing = function(state)
	local chars = {}
	local from = state.seed or string.rep(ALPHABET():sub(1, 1), Roguelike.Seed.Length)
	for i = 1, Roguelike.Seed.Length do chars[i] = from:sub(i, i) end
	state.editing = { slot = 1, chars = chars }
	state.message = nil
end

local turn_char = function(state, delta)
	local e = state.editing
	local alphabet = ALPHABET()
	local i = char_index(e.chars[e.slot]) - 1
	i = (i + delta) % #alphabet
	e.chars[e.slot] = alphabet:sub(i + 1, i + 1)
end

-- A key typed on a keyboard while entering a seed: a seed character goes
-- in the current slot and the cursor moves right. Returns true if used.
-- Typing on the Seed row starts entering a seed with that character.
Setup.Type = function(state, char)
	if type(char) ~= "string" or #char ~= 1 then return false end
	if not state.editing and Setup.Row(state) ~= "seed" then return false end
	char = char:upper()
	if not char_index(char) then return false end
	if not state.editing then start_editing(state) end
	local e = state.editing
	e.chars[e.slot] = char
	e.slot = math.min(Roguelike.Seed.Length, e.slot + 1)
	return true
end

-- Backspace while entering a seed: back one slot. Returns true if used.
Setup.Backspace = function(state)
	local e = state.editing
	if not e or e.slot == 1 then return false end
	e.slot = e.slot - 1
	return true
end

-- Switch between the full rules and songs only. The cursor stays on the
-- Rules row, which doesn't move (the Loadout row comes and goes below it).
-- -----------------------------------------------------------------------
-- the saved run, for the style screen's Continue row

-- { mode = "Quick", stage = 2, stages = 4, hearts = 7, maxHearts = 10,
--   coins = 40, runCode = "7F3K-92QD-QB1", lifebar = "battery", life =
--   "7 hearts" or "73% gauge" }
Setup.SavedSummary = function(state)
	local run = state.saved
	if not run then return nil end
	local RunState = Roguelike.RunState
	local player = RunState.GetPlayer(run, state.pn)
	return {
		mode = Setup.ModeNames[run.mode] or run.mode,
		stage = player.stage,
		-- nil for Endless, which has no last stage
		stages = RunState.Modes[run.mode] and not RunState.Modes[run.mode].endless and RunState.Modes[run.mode].stages or nil,
		hearts = RunState.Hearts(player),
		maxHearts = RunState.MaxHearts(player),
		coins = player.coins,
		lifebar = run.lifebar,
		life = Setup.LifeText(player),
		runCode = RunState.RunCode(run),
		interrupted = player.songInProgress,
		songsOnly = RunState.SongsOnly(run) or nil,
	}
end

-- A player's life in a few words: "7 hearts", "1 heart" or "73% gauge".
Setup.LifeText = function(player)
	local RunState = Roguelike.RunState
	if player.lifebar == "gauge" then
		return RunState.GaugePercent(player) .. "% gauge"
	end
	local n = math.floor(RunState.Hearts(player))
	return n .. (n == 1 and " heart" or " hearts")
end

-- -----------------------------------------------------------------------
-- input

local start_new = function(state, mode)
	if state.blocked then
		state.message, state.warn = state.blocked, true
		return nil
	end
	local n = Setup.BandCount(state)
	if state.setlist and n == 0 then
		state.message, state.warn = "This setlist has no charts that are installed: pick another on the Songs row.", true
		return nil
	end
	if not state.setlist and n < Setup.MinCharts then
		state.message = ("Only %d charts in %s. A run needs %d: pick another band."):format(
			n, Setup.BandLabel(state), Setup.MinCharts)
		state.warn = true
		return nil
	end
	local lo, hi = Setup.Band(state)
	state.confirm = nil
	local songs = state.rules == "songs"
	return { go = "new", mode = mode, lifebar = state.lifebar, bandFloor = lo, bandCeiling = hi, seed = state.seed,
		loadout = songs and "Standard" or Setup.Loadout(state), rules = songs and "songs" or nil,
		heat = Setup.HeatFor(state, mode), finalBoss = not songs and Setup.FinalBoss(state) or nil }
end

-- button: "Up", "Down", "Left", "Right", "Start" or "Back"
Setup.Input = function(state, button)
	local e = state.editing

	if e then
		if button == "Up" then turn_char(state, 1)
		elseif button == "Down" then turn_char(state, -1)
		elseif button == "Left" then e.slot = math.max(1, e.slot - 1)
		elseif button == "Right" then e.slot = math.min(Roguelike.Seed.Length, e.slot + 1)
		elseif button == "Start" then
			state.seed = table.concat(e.chars)
			state.editing = nil
			state.message = "Runs will use seed " .. Roguelike.Seed.Format(state.seed) .. "."
			state.warn = false
		elseif button == "Back" then
			state.editing = nil
			state.message = state.seed and ("Seed unchanged: " .. Roguelike.Seed.Format(state.seed) .. ".")
				or "Seed unchanged: random."
			state.warn = false
		end
		return nil
	end

	local rows = Setup.Rows(state)
	local row = rows[state.index]

	if button == "Back" then
		return { go = "back" }
	end

	if button == "Up" or button == "Down" then
		local delta = button == "Up" and -1 or 1
		state.index = (state.index - 1 + delta) % #rows + 1
		state.confirm = nil
		state.message = nil
	elseif button == "Left" or button == "Right" then
		if row == "band" and state.setlist then
			state.message, state.warn = "A setlist's band is its own charts' meters.", false
		elseif row == "band" then
			Setup.MoveBand(state, state.bandEnd, button == "Left" and -1 or 1)
			state.confirm = nil
			state.message = nil
		elseif row == "loadout" and #state.loadouts > 1 then
			local delta = button == "Left" and -1 or 1
			state.loadout = (state.loadout - 1 + delta) % #state.loadouts + 1
			state.confirm = nil
			state.message = nil
		elseif row == "heat" and Setup.MaxHeat(state) > 0 then
			local delta = button == "Left" and -1 or 1
			state.heat = (state.heat + delta) % (Setup.MaxHeat(state) + 1)
			state.confirm, state.message = nil, nil
		elseif row == "boss" then
			local delta = button == "Left" and -1 or 1
			state.boss = (state.boss + delta) % (#state.bosses + 1)
			state.confirm, state.message = nil, nil
		elseif row == "seed" and state.seed then
			state.seed = nil
			state.message, state.warn = "Runs will use a random seed.", false
		elseif row == "lifebar" then
			state.lifebar = state.lifebar == "battery" and "gauge" or "battery"
			state.confirm, state.message = nil, nil
		end
	elseif button == "Start" then
		if row == "quick" or row == "standard" or row == "long" or row == "endless" then
			return start_new(state, row)
		elseif row == "lifebar" then
			state.lifebar = state.lifebar == "battery" and "gauge" or "battery"
			state.confirm, state.message = nil, nil
		elseif row == "band" and state.setlist then
			state.message, state.warn = "A setlist's band is its own charts' meters.", false
		elseif row == "band" then
			state.bandEnd = state.bandEnd == "low" and "high" or "low"
			state.confirm, state.message = nil, nil
		elseif row == "seed" then
			start_editing(state)
		elseif row == "songs" then
			return { go = "folders" }
		end
	end
	return nil
end

-- -----------------------------------------------------------------------
-- the player's mods, shown on the screen without opening the options

-- Engine mod names in a player options string, grouped by what they do.
Setup.TurnMods = { "Mirror", "LRMirror", "UDMirror", "Left", "Right", "Shuffle", "SoftShuffle", "SuperShuffle", "HyperShuffle", "Backwards" }
Setup.HideMods = { "Hidden", "Sudden", "Stealth", "Blink", "RandomVanish" }
Setup.RemoveMods = { "Little", "NoMines", "NoHolds", "NoRolls", "NoJumps", "NoHands", "NoQuads", "NoStretch", "NoLifts", "NoFakes" }
-- The player's own mods that runs turn off for their songs and put back
-- after: each takes notes out of the chart, making runs easier. (Mine
-- Sweeper's No Mines is the run's own and still works.) No Fakes stays:
-- fake notes aren't scored.
Setup.RunOffMods = { "Little", "NoMines", "NoHolds", "NoRolls", "NoJumps", "NoHands", "NoQuads", "NoStretch", "NoLifts" }
Setup.Perspectives = { "Hallway", "Distant", "Incoming", "Space" }

-- The mods in a player options string such as "1.5x, 50% Reverse,
-- Mirror, Overhead", as a set of names without amounts.
Setup.ParseMods = function(options_string)
	local set = {}
	for token in tostring(options_string or ""):gmatch("[^,]+") do
		local name = token:gsub("^%s+", ""):gsub("%s+$", "")
		name = name:gsub("^%*[%d%.]+%s+", ""):gsub("^[%d%.]+%%%s+", "")
		if name ~= "" then set[name] = true end
	end
	return set
end

local found = function(set, names)
	local out = {}
	for _, n in ipairs(names) do if set[n] then out[#out + 1] = n end end
	return out
end

-- Lines for the mods panel: a list of { label, value }.
-- active: Simply Love's saved mods (SpeedModType, SpeedMod, Mini,
--   JudgmentGraphic, BackgroundFilter, VisualDelay)
-- options_string: the engine's Preferred player options string
-- noteskin: the noteskin's name
Setup.ModLines = function(active, options_string, noteskin)
	active = active or {}
	local set = Setup.ParseMods(options_string)

	local speed
	local kind, n = active.SpeedModType, tonumber(active.SpeedMod)
	if not n then speed = "?"
	elseif kind == "X" then speed = ("%gx"):format(n)
	else speed = (kind or "M") .. ("%d"):format(n) end

	local judgment = tostring(active.JudgmentGraphic or "?")
	judgment = judgment:gsub("%.png$", ""):gsub("%s*%(doubleres%)", ""):gsub("%s+%d+x%d+$", "")

	local perspective = found(set, Setup.Perspectives)[1] or "Overhead"
	local run_off = {}
	for _, m in ipairs(Setup.RunOffMods) do run_off[m] = true end
	local extras, off = {}, {}
	for _, list in ipairs({ found(set, Setup.TurnMods), found(set, Setup.HideMods), found(set, Setup.RemoveMods) }) do
		for _, m in ipairs(list) do
			if run_off[m] then off[#off + 1] = m else extras[#extras + 1] = m end
		end
	end

	local lines = {
		{ "Speed", speed },
		{ "Mini", tostring(active.Mini or "0%") },
		{ "Noteskin", tostring(noteskin or "?") },
		{ "Judgment", judgment },
		{ "Scroll", set.Reverse and "Reverse" or "Standard" },
		{ "Perspective", perspective },
		{ "Filter", tostring(active.BackgroundFilter or "Off") },
		{ "Visual delay", tostring(active.VisualDelay or "0ms") },
		{ "Other", #extras > 0 and table.concat(extras, ", ") or "None" },
	}
	-- mods that take notes out: shown, but runs turn them off
	if #off > 0 then lines[#lines + 1] = { "Off in runs", table.concat(off, ", ") } end
	return lines
end

Roguelike.Setup = Setup
return Setup
