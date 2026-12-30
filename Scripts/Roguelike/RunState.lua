-- -----------------------------------------------------------------------
-- Roguelike: run state
--
-- A run is a plain table with no functions or metatables, so it can be
-- saved and loaded as-is. Run-wide settings (seed, mode, lifebar, step
-- type) sit at the top; everything that belongs to one player (life,
-- coins, power-ups, position, random streams) sits in run.players[pn],
-- keyed by "P1" (and "P2" later), never in shared globals.
--
-- Life is stored in whole units so heals never drift:
--   Battery: 1 unit = 1 life,                         1 heart = 1 unit
--   Gauge:   1 unit = 0.1% of the starting bar (1000), 1 heart = 50 units
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local RunState = {}

-- Bump when the saved shape changes, so old saves can be upgraded.
--   1  maps with rest stops
--   2  no rest stops: the shop follows every song; songs have difficulty
--      labels (node.tier)
RunState.Version = 2

RunState.MaxPowerups = 5
-- Standard, Long and Endless (growSlots below) open one more slot for each
-- mini boss beaten, up to this many. Quick stays at MaxPowerups.
RunState.MaxSlots = 7

-- Version 1 modes. When Long and Endless arrive they start with 0 coins,
-- like Standard. Every mode also starts with a common power-up, granted at
-- run setup from the rewards stream (not on Song Path).
--   quick     5 stages: a mini boss at 3, the boss at 5
--   standard  10 stages: mini bosses at 4 and 7, the boss at 10
--   long      14 stages: mini bosses at 4, 7 and 10, the boss at 14
RunState.Modes = {
	quick    = { stages = 5,  bosses = { [3] = "mini", [5] = "boss" },                 startCoins = 30 },
	-- extraHearts: max hearts on top of the lifebar's start (Gauge: 10% each,
	-- like a max heart reward); full runs only, not Song Path
	standard = { stages = 10, bosses = { [4] = "mini", [7] = "mini", [10] = "boss" }, startCoins = 0, extraHearts = 1, growSlots = true },
	-- long: Standard with a third mini boss and a longer last stretch
	long     = { stages = 14, bosses = { [4] = "mini", [7] = "mini", [10] = "mini", [14] = "boss" }, startCoins = 0, extraHearts = 1, growSlots = true },
	-- endless: no last stage; stages and bosses describe one cycle, built
	-- again and again (Map.AddCycle) until the hearts run out
	endless  = { stages = 12, bosses = { [4] = "mini", [8] = "mini", [12] = "boss" }, startCoins = 0, extraHearts = 1, endless = true, growSlots = true },
}

-- Battery starts at 4 hearts (max 8), like ITG's 4-life battery; level
-- ups grow it. Gauge starts at the normal bar (20 hearts of 5%) and can
-- grow to 150% of it.
RunState.Lifebars = {
	battery = { start = 4,    cap = 8,    perHeart = 1  },
	gauge   = { start = 1000, cap = 1500, perHeart = 50 },
}

-- What the engine charges during a song; the gameplay layer sets these up.
--   battery: lives lost per judgment
--   gauge:   lifebar change per judgment, as a fraction of the bar; the
--            judgments not listed keep Simply Love's ITG values
RunState.SongLifeRules = {
	battery = { Miss = 1, W3 = 0, W4 = 1, HitMine = 1, LetGo = 1 },
	gauge   = { W4 = -0.02 },
}

-- A song's life rules after power-ups, curses and the twist change them.
--   changes: brittle (Greats cost like a Decent), softStep (Decents free),
--            grip (dropped holds and rolls free), gripMines (hit mines
--            free too, Grip+); Run.SongMods works these
--            out, with Brittle and Soft Step cancelling each other
-- Battery: the full table of lives lost per judgment. Gauge: the values
-- that differ from SongLifeRules.gauge.
RunState.LifeRules = function(lifebar, changes)
	changes = changes or {}
	if lifebar == "gauge" then
		local out = {}
		for k, v in pairs(RunState.SongLifeRules.gauge) do out[k] = v end
		if changes.brittle then out.W3 = RunState.SongLifeRules.gauge.W4 end
		if changes.softStep then out.W4 = 0 end
		if changes.grip then out.LetGo = 0 end
		if changes.gripMines then out.HitMine = 0 end
		return out
	end
	local out = {}
	for k, v in pairs(RunState.SongLifeRules.battery) do out[k] = v end
	if changes.brittle then out.W3 = 1 end
	if changes.softStep then out.W4 = 0 end
	if changes.grip then out.LetGo = 0 end
	if changes.gripMines then out.HitMine = 0 end
	return out
end

-- How an amount of hearts reads to the player: "1 heart", "2 hearts", or
-- on Gauge, where nobody sees hearts, a share of the gauge ("5%").
RunState.HeartText = function(lifebar, n)
	if lifebar == "gauge" then return (n * RunState.Lifebars.gauge.perHeart / 10) .. "%" end
	return n .. " heart" .. (n == 1 and "" or "s")
end

-- Every heart amount the run uses, in one place for balancing.
-- Tuned for Battery's 4 starting hearts; on Gauge a heart is 5%, but max
-- gauge grows 10% at a time from level-ups and Extra Life (GrowScale).
RunState.HeartAmounts = {
	interrupt     = 1,  -- continuing after pausing or quitting mid-song
	levelUp       = 1,  -- a level up's +1 max heart (Levels.lua)
	extraLife     = 1,  -- Extra Life: max hearts gained, and healed
	shopHeal      = 1,
	restHeal      = 2,  -- a rest stop's heal
	fullComboHeal = 2,
	mender        = 1,  -- Mender: healed after every cleared song
	shield        = 1,  -- Shield: lives blocked per song
	secondWind    = 2,  -- Second Wind: healed, or...
	secondWindLow = 1,  -- ...offered at this many hearts or fewer
	vampirePer100 = 1,  -- Vampire: per 100 max combo...
	vampireMax    = 2,  -- ...up to this
	phoenix       = 2,  -- Phoenix replays the song at this many hearts
	tightBelt     = 1,  -- Tight Belt: max hearts taken
	clutch        = 1,  -- the Clutch achievement: a boss beaten at this many hearts or fewer
	songsHeal     = 2,  -- songs only: healed after each cleared song...
	-- ...by the song's label: harder songs heal more, so a pick is a choice
	songsHealByTier = { easy = 1, normal = 2, hard = 3, miniboss = 3, boss = 3 },
	songsBoss     = 1,  -- songs only: max hearts gained (and filled) per boss beaten
	-- songs only: a heal with at least a heart to spare past full adds
	-- this many max hearts instead (once a song, up to the cap), so clean
	-- play builds a cushion for the bosses
	songsOverflow = 1,
}

-- Max life growth from the level-up reward and Extra Life counts double
-- on Gauge: the bar grows 10% at a time, since 5% was too small to notice.
-- Heals and everything else stay at 5% a heart.
RunState.GrowScales = { battery = 1, gauge = 2 }
RunState.GrowScale = function(lifebar)
	return RunState.GrowScales[lifebar] or 1
end

-- Rules: "full" (shops, power-ups, curses, boss effects, levels) or
-- "songs" (songs only: the branching map and the boss bands, nothing else)
RunState.Rules = { full = true, songs = true }

-- True for a songs-only run.
RunState.SongsOnly = function(run)
	return run.rules == "songs"
end

RunState.StepTypes = { singles = true }

-- Each player gets their own copy of these streams, all made from the run's
-- seed. Streams for one shop or one reward are made on demand from a key,
-- see RunState.Stream().
RunState.StreamNames = { "map", "shop", "rewards", "events" }

local floor, ceil, min, max = math.floor, math.ceil, math.min, math.max

local is_stream_name = {}
for _, name in ipairs(RunState.StreamNames) do is_stream_name[name] = true end

-- -----------------------------------------------------------------------
-- Make a new run.
--   options.seed      whole number from 0 to 2^40-1 (see Seed.lua)
--   options.mode      "quick" or "standard"
--   options.lifebar   "battery" or "gauge"
--   options.stepType  "singles" (default)
--   options.songListVersion  version of the starter song list the run
--                     draws from, 1 to 999; 0 for the player's own folders
--   options.folders   with version 0: the folder names the run draws from
--   options.maxLength with version 0: the longest song in seconds, or nil
--   options.charts    with version 0: a SongPool.ChartSets id, or nil for
--                     every chart
--   options.scales    with version 0: { [folder] = scale } for folders
--                     rated on a DDR scale
--   options.chartIds, options.listName
--                     with version 0, for a song list: its chart ids and
--                     name; the run keeps them, so editing the list later
--                     doesn't change the run
--   options.bandFloor, options.bandCeiling
--                     the difficulty band the player picked, e.g. 9 and 11;
--                     default 9 to 11
--   options.players   list of player keys, default { "P1" }
--   options.loadout   a Loadouts id, default "Standard"; Run.New applies it

RunState.New = function(options)
	local mode = RunState.Modes[options.mode]
	local bar = RunState.Lifebars[options.lifebar]
	local stepType = options.stepType or "singles"
	assert(type(options.seed) == "number", "RunState.New: seed must be a number")
	assert(mode, "RunState.New: unknown mode '" .. tostring(options.mode) .. "'")
	assert(bar, "RunState.New: unknown lifebar '" .. tostring(options.lifebar) .. "'")
	assert(RunState.StepTypes[stepType], "RunState.New: unknown step type '" .. tostring(stepType) .. "'")
	assert(options.rules == nil or RunState.Rules[options.rules], "RunState.New: unknown rules '" .. tostring(options.rules) .. "'")
	local bf, bc = options.bandFloor or 9, options.bandCeiling or 11
	assert(bf == floor(bf) and bc == floor(bc) and bf >= 1 and bf <= bc,
		"RunState.New: the band must be whole meters with floor <= ceiling")
	local slv = options.songListVersion
	assert(type(slv) == "number" and slv == floor(slv) and slv >= 0 and slv <= 999,
		"RunState.New: songListVersion must be a whole number from 0 to 999")
	assert(slv > 0 or type(options.folders) == "table",
		"RunState.New: a run on the player's own folders (version 0) needs its folder names")
	-- heat (Heat.lua): 0 to Heat.Max; Song Path has none
	local heat = options.rules == "songs" and 0 or (options.heat or 0)
	assert(type(heat) == "number" and heat == floor(heat) and heat >= 0 and heat <= Roguelike.Heat.Max,
		"RunState.New: heat must be a whole number from 0 to " .. Roguelike.Heat.Max)

	local run = {
		version = RunState.Version,
		seed = options.seed,
		mode = options.mode,
		lifebar = options.lifebar,
		stepType = stepType,
		songListVersion = slv,
		-- version 0 only: the folders and length limit the run draws from
		folders = slv == 0 and options.folders or nil,
		maxLength = slv == 0 and options.maxLength or nil,
		scales = slv == 0 and options.scales and next(options.scales) and options.scales or nil,
		charts = slv == 0 and options.charts ~= "all" and options.charts or nil,
		chartIds = slv == 0 and options.chartIds or nil,
		listName = slv == 0 and options.chartIds and options.listName or nil,
		loadout = options.rules == "songs" and "Standard" or options.loadout or "Standard",
		-- nil for the full rules, "songs" for songs only
		rules = options.rules == "songs" and "songs" or nil,
		heat = heat,
		-- the band; it stays the same all run
		band = { floor = bf, ceiling = bc },
		players = {},
	}

	-- Standard's extra starting heart (full runs only)
	local extra = options.rules ~= "songs" and (mode.extraHearts or 0) * bar.perHeart * RunState.GrowScale(options.lifebar) or 0
	for _, pn in ipairs(options.players or { "P1" }) do
		local streams = {}
		for _, name in ipairs(RunState.StreamNames) do
			streams[name] = Roguelike.Random.NewState(options.seed, name)
		end

		run.players[pn] = {
			lifebar = options.lifebar,
			-- the run's heat, for rules that only see the player
			heat = heat,
			life = bar.start + extra,
			maxLife = bar.start + extra,
			coins = options.rules == "songs" and 0 or mode.startCoins,
			-- list of { id = "Interest", paid = 20 }, in the order bought
			powerups = {},
			stage = 0,
			bossesBeaten = 0,
			levelUps = 0,
			-- XP toward the next level (Levels.lua); levelUps counts levels gained
			xp = 0,
			-- level-up picks that stack for the run (see BossFight.Tweaks):
			-- each Thick Skin shortens attacks, each Focus fills the meter
			thickSkin = 0,
			focus = 0,
			-- true from the moment a song starts until its result is in;
			-- if a saved run is continued with this set, the song was
			-- interrupted and costs a heart
			songInProgress = false,
			streams = streams,
			-- map node the player is on; nil before the first choice
			position = nil,
			-- every node moved to, in order, for drawing the path taken
			path = {},
			-- per-song choices made before a song, e.g. { DifficultyDial = "up" }
			armed = {},
			-- armed power-ups used this stretch: { [id] = true }; cleared
			-- after each boss
			spent = {},
			-- list of { id = "Hidden", songsLeft = 3 } or { id = ..., untilBoss = true }
			curses = {},
			-- one entry per song played, for the results and summary screens
			history = {},
			coinsEarned = 0,
			-- the shop the player is in, see Shop.lua
			shop = nil,
			-- rewards waiting to be taken, see Rewards.lua
			rewards = {},
			-- songs swapped by Reroll: { [node id] = song }
			songOverrides = {},
			-- nil while the run goes on, then "won" or "lost"
			outcome = nil,
			-- rare odds: +3 points per shop without a rare; an elite win
			-- lifts the next shop's rare odds to 20%
			rarePity = 0,
			eliteRareBoost = false,
			-- seconds of Break Time bought, up to 180
			breakSeconds = 0,
			-- life units Glass Cannon took away, given back if it's sold
			-- life units the Tight Belt curse took away, given back when it ends
			tightBeltUnits = 0,
		}
	end

	return run
end

RunState.GetPlayer = function(run, pn)
	local player = run.players[pn]
	assert(player, "RunState: no player '" .. tostring(pn) .. "' in this run")
	return player
end

-- The code players share, e.g. "7F3K-92QD-SB1" (see Seed.lua).
RunState.RunCode = function(run)
	local Seed = Roguelike.Seed
	return Seed.FormatRunCode(Seed.Encode(run.seed), run.mode, run.lifebar, run.songListVersion, run.band, run.rules)
end

-- -----------------------------------------------------------------------
-- Life. "Hearts" are the unit power-ups use on both lifebars.

local bar_of = function(player)
	return RunState.Lifebars[player.lifebar]
end

-- Current life in hearts (can be fractional on Gauge, e.g. 7.5).
RunState.Hearts = function(player)
	return player.life / bar_of(player).perHeart
end

RunState.MaxHearts = function(player)
	return player.maxLife / bar_of(player).perHeart
end

-- The most max life can grow to, in life units: the lifebar's cap, moved
-- by the loadout (Tank raises it, Precision lowers it).
RunState.Cap = function(player)
	return bar_of(player).cap + (player.capBonus or 0)
end

-- Heal up to max life. Returns the units actually healed.
RunState.Heal = function(player, hearts)
	local before = player.life
	player.life = min(player.maxLife, player.life + floor(hearts * bar_of(player).perHeart + 0.5))
	return player.life - before
end

-- Lose life, stopping at 0. Returns the units actually lost.
RunState.Damage = function(player, hearts)
	local before = player.life
	player.life = max(0, player.life - floor(hearts * bar_of(player).perHeart + 0.5))
	return before - player.life
end

-- Low enough for Second Wind: 1 heart or fewer on Battery, under 20% of
-- the starting bar on Gauge.
RunState.SecondWindLow = function(player)
	if player.lifebar == "gauge" then return player.life < RunState.Lifebars.gauge.start * 0.2 end
	return player.life <= RunState.HeartAmounts.secondWindLow * bar_of(player).perHeart
end

RunState.IsDead = function(player)
	return player.life <= 0
end

-- Grow max life by some hearts (a level up's worth if not given) and fill
-- the new space; damage already taken stays. Used for the level-up reward
-- +1 Max Heart (Levels.lua) and Extra Life, which share one cap. Returns false if the bar is already at
-- its cap.
RunState.GrowMaxLife = function(player, hearts)
	local bar = bar_of(player)
	hearts = hearts or RunState.HeartAmounts.levelUp
	local grown = min(RunState.Cap(player), player.maxLife + hearts * bar.perHeart) - player.maxLife
	if grown <= 0 then return false end
	player.maxLife = player.maxLife + grown
	player.life = player.life + grown
	return true
end

-- -----------------------------------------------------------------------
-- Coins

RunState.AddCoins = function(player, n)
	assert(n >= 0 and n == floor(n), "RunState.AddCoins: expected a whole number >= 0")
	player.coins = player.coins + n
end

-- Returns false, and spends nothing, if the player can't afford it.
RunState.SpendCoins = function(player, n)
	assert(n >= 0 and n == floor(n), "RunState.SpendCoins: expected a whole number >= 0")
	if player.coins < n then return false end
	player.coins = player.coins - n
	return true
end

-- -----------------------------------------------------------------------
-- Power-ups: one of each, up to 5.

local find_powerup = function(player, id)
	for i, entry in ipairs(player.powerups) do
		if entry.id == id then return i, entry end
	end
end

RunState.HasPowerup = function(player, id)
	return find_powerup(player, id) ~= nil
end

-- How many power-ups the player can hold: 5, plus one for each slot a
-- mini boss opened (player.extraSlots; absent in older saves), up to 7.
RunState.Slots = function(player)
	return math.min(RunState.MaxSlots, RunState.MaxPowerups + ((player and player.extraSlots) or 0))
end

-- A mini boss was beaten: open a slot if the run's mode grows them and
-- there's room. Returns the new slot count, or nil.
RunState.OpenSlot = function(run, player)
	local mode = RunState.Modes[run.mode]
	if not (mode and mode.growSlots) or RunState.SongsOnly(run) then return nil end
	if RunState.Slots(player) >= RunState.MaxSlots then return nil end
	player.extraSlots = (player.extraSlots or 0) + 1
	return RunState.Slots(player)
end

-- Returns true, or false and "held" or "full".
RunState.CanAddPowerup = function(player, id)
	if RunState.HasPowerup(player, id) then return false, "held" end
	if #player.powerups >= RunState.Slots(player) then return false, "full" end
	return true
end

-- Adds a power-up the player has already paid for (paid = 0 if free).
-- Returns true, or false and the reason from CanAddPowerup().
RunState.AddPowerup = function(player, id, paid)
	local ok, reason = RunState.CanAddPowerup(player, id)
	if not ok then return false, reason end
	player.powerups[#player.powerups + 1] = { id = id, paid = paid or 0 }
	return true
end

-- Removes a power-up without a refund (used up, or lost). Returns its
-- entry, or nil if the player didn't hold it.
RunState.RemovePowerup = function(player, id)
	local i, entry = find_powerup(player, id)
	if not i then return nil end
	table.remove(player.powerups, i)
	return entry
end

-- Power-ups got for free (rewards, Quick's starting power-up) sell for
-- this, the same as skipping a reward, so taking a reward just to sell it
-- never beats skipping.
RunState.FreeSellPrice = 10

-- Selling returns half the price paid, rounded up; free ones sell for 10.
RunState.SellPrice = function(paid)
	if paid == 0 then return RunState.FreeSellPrice end
	return ceil(paid / 2)
end

-- Sells a power-up. Returns the coins refunded, or nil if not held.
RunState.SellPowerup = function(player, id)
	local entry = RunState.RemovePowerup(player, id)
	if not entry then return nil end
	local refund = RunState.SellPrice(entry.paid)
	RunState.AddCoins(player, refund)
	return refund
end

-- -----------------------------------------------------------------------
-- Interrupted songs. Pausing or quitting mid-song saves and exits; on
-- continue the song restarts and costs 2 hearts.

-- True if the cost of an interrupted song would end the run: at 2 hearts
-- or fewer on Battery, or 10% of the gauge or less on Gauge. The pause
-- warning uses this to say "Pausing now will end your run."
RunState.InterruptWouldEnd = function(player)
	return player.life <= RunState.HeartAmounts.interrupt * bar_of(player).perHeart
end

-- Call (and save) as the song starts.
RunState.StartSong = function(player)
	player.songInProgress = true
end

-- Call when the song's result is in, before saving.
RunState.FinishSong = function(player)
	player.songInProgress = false
end

-- Call when a saved run is continued. If a song was interrupted, charges
-- 2 hearts (which can end the run) and returns true; the song then restarts
-- and StartSong() marks it again.
RunState.ResumeInterrupted = function(player)
	if not player.songInProgress then return false end
	player.songInProgress = false
	-- the song restarts: the map offers only it until it has a result
	-- (MapView.PendingReplay), so quitting can't skip a song or a boss
	player.restart = player.position
	-- counted for Untouchable, since it isn't in the song history
	player.interrupts = (player.interrupts or 0) + 1
	RunState.Damage(player, RunState.HeartAmounts.interrupt)
	return true
end

-- -----------------------------------------------------------------------
-- Band and pressure. The band stays the same all run; pressure steps up
-- after each boss.

-- The player's band (the map keeps each stretch's band; older saves'
-- maps have a risen one, which is kept).
RunState.Band = function(run, player)
	local stretches = run.map and run.map.stretches
	local st = stretches and stretches[math.min(player.bossesBeaten + 1, #stretches)]
	if st and st.band then return st.band[1], st.band[2] end
	return run.band.floor, run.band.ceiling
end

-- Gauge pressure after n bosses (Endless keeps going: +0.25x drain and
-- 5 points less refill per boss, down to 0%).
--   level:   1, 2, 3... (shown as I, II, III)
--   drain:   multiplier on misses
--   refill:  in-song refill, as a percentage of normal
-- Each boss beaten adds PressureStep to the losses and takes 5 off the
-- refill: II x1.15 and 20%, III x1.3 and 15%, IV x1.45 and 10%. (It was
-- +25% a boss: at a Standard final boss 8 Misses from 120% ended a run,
-- and the playtest's final bosses were won at 1-3 Misses or lost at 9-10.)
RunState.PressureStep = 0.15
RunState.GaugePressure = function(player)
	local n = player.bossesBeaten
	-- rounded, so the tag reads "x1.45", not a float's tail
	local drain = floor((1 + RunState.PressureStep * n) * 100 + 0.5) / 100
	return { level = n + 1, drain = drain, refill = max(0, 25 - 5 * n) }
end

-- Gauge pressure as a Roman numeral, for the screens.
RunState.PressureName = function(level)
	local names = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X" }
	return names[level] or tostring(level)
end

-- The tag under the lifebar during a Gauge song, once a boss has raised
-- the pressure: "PRESSURE II · losses x1.25, refill 15%". Nil on Battery
-- and at Pressure I, where every Gauge run starts.
RunState.PressureTag = function(player)
	if player.lifebar ~= "gauge" then return nil end
	local pr = RunState.GaugePressure(player)
	if pr.level < 2 then return nil end
	return ("PRESSURE %s \194\183 losses x%s, refill %d%%"):format(RunState.PressureName(pr.level), tostring(pr.drain), pr.refill)
end

-- Gauge: life and max life as percentages of the starting bar, for the
-- screens (e.g. 73 and 110).
RunState.GaugePercent = function(player)
	local start = RunState.Lifebars.gauge.start
	return floor(player.life * 100 / start + 0.5), floor(player.maxLife * 100 / start + 0.5)
end

-- The lifebar a Gauge song plays with.
--   base: Simply Love's LifePercentChange values for the game mode, keyed
--         W1, W2, W3, W4, W5, Miss, HitMine, Held, LetGo (fractions of
--         the bar; losses are negative)
-- The engine's bar runs from 0 to 1, and 1 stands for the player's max
-- life (a full bar is your max), so every change is scaled by
-- start / maxLife: at 150% max, a Miss takes a smaller slice of the bar
-- and the same share of the starting bar. Decents take 2%
-- (SongLifeRules.gauge). Pressure multiplies every loss by its drain and
-- every gain by its refill percentage. options.halfHeal (Tornado's Drain
-- twist) halves every gain; options.rules replaces SongLifeRules.gauge
-- (RunState.LifeRules: Brittle, Soft Step, Grip).
-- Returns { start = the bar's starting level (0 to 1), values = { W1 = ...,
-- ... }, pressure = RunState.GaugePressure(player) }.
RunState.GaugeSong = function(player, base, options)
	options = options or {}
	local bar = RunState.Lifebars.gauge
	local pressure = RunState.GaugePressure(player)
	local scale = bar.start / player.maxLife
	local values = {}
	local rules = options.rules or RunState.SongLifeRules.gauge
	for k, v in pairs(base) do
		if rules[k] ~= nil then v = rules[k] end
		if v < 0 then
			v = v * pressure.drain * scale
		elseif v > 0 then
			v = v * pressure.refill / 100 * scale * (options.halfHeal and 0.5 or 1)
		end
		values[k] = v
	end
	return { start = min(1, max(0, player.life / player.maxLife)), values = values, pressure = pressure }
end

-- -----------------------------------------------------------------------
-- Curses. Each lasts a number of songs or until the next boss, and can be
-- removed at a shop.

RunState.HasCurse = function(player, id)
	for _, c in ipairs(player.curses) do
		if c.id == id then return true end
	end
	return false
end

-- duration: a number of songs, or "boss" for until the next boss. Taking a
-- curse already held restarts its duration.
RunState.AddCurse = function(player, id, duration)
	RunState.RemoveCurse(player, id)
	local c = { id = id }
	if duration == "boss" then c.untilBoss = true
	elseif duration == "final" then c.untilFinal = true
	else c.songsLeft = duration end
	player.curses[#player.curses + 1] = c
end

RunState.RemoveCurse = function(player, id)
	for i, c in ipairs(player.curses) do
		if c.id == id then
			table.remove(player.curses, i)
			return true
		end
	end
	return false
end

-- After every song: counted curses lose a song; after a boss, curses that
-- last until the boss end too, and after a final boss those that last
-- until it (Endless). Returns the ids that ended.
RunState.TickCurses = function(player, wasBoss, wasFinal)
	local ended, kept = {}, {}
	for _, c in ipairs(player.curses) do
		if c.songsLeft then c.songsLeft = c.songsLeft - 1 end
		if (c.songsLeft and c.songsLeft <= 0) or (c.untilBoss and wasBoss) or (c.untilFinal and wasFinal) then
			ended[#ended + 1] = c.id
		else
			kept[#kept + 1] = c
		end
	end
	player.curses = kept
	return ended
end

-- -----------------------------------------------------------------------
-- Random streams.
--
-- RunState.Stream(run, "P1", "map") gives the player's map stream.
-- RunState.Stream(run, "P1", "shop", "2-3") gives the stream for the shop
-- at map node 2-3. Keyed streams are made from the seed the first time
-- they're asked for and then saved with the run, so rerolling one shop
-- never changes another shop, and two players reaching the same shop see
-- the same stock whatever path they took.

RunState.Stream = function(run, pn, name, key)
	assert(is_stream_name[name], "RunState.Stream: unknown stream '" .. tostring(name) .. "'")
	local streams = RunState.GetPlayer(run, pn).streams
	local full = key and (name .. "/" .. tostring(key)) or name
	if not streams[full] then
		streams[full] = Roguelike.Random.NewState(run.seed, full)
	end
	return Roguelike.Random.Wrap(streams[full])
end

Roguelike.RunState = RunState
return RunState
