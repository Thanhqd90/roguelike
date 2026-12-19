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

-- Version 1 modes. When Long and Endless arrive they start with 0 coins,
-- like Standard. Quick also starts with a common power-up, granted at run
-- setup from the rewards stream.
RunState.Modes = {
	quick    = { stages = 4, bosses = { [4] = "boss" },               startCoins = 30 },
	standard = { stages = 6, bosses = { [3] = "mini", [6] = "boss" }, startCoins = 0  },
}

-- Battery starts at 10 hearts (max 15). Gauge starts at the normal bar
-- (20 hearts of 5%) and can grow to 150% of it.
RunState.Lifebars = {
	battery = { start = 10,   cap = 15,   perHeart = 1  },
	gauge   = { start = 1000, cap = 1500, perHeart = 50 },
}

-- What the engine charges during a song; the gameplay layer sets these up.
--   battery: lives lost per judgment
--   gauge:   lifebar change per judgment, as a fraction of the bar; the
--            judgments not listed keep Simply Love's ITG values
RunState.SongLifeRules = {
	battery = { Miss = 1, W4 = 1, HitMine = 1, LetGo = 1 },
	gauge   = { W4 = -0.02 },
}

-- Every heart amount the run uses, in one place for balancing.
RunState.HeartAmounts = {
	interrupt     = 2,  -- continuing after pausing or quitting mid-song
	levelUp       = 2,  -- max hearts gained for beating a boss
	extraLife     = 2,  -- Extra Life: max hearts gained, and healed
	shopHeal      = 2,
	fullComboHeal = 2,
	secondWind    = 4,  -- Second Wind: healed, or...
	vampirePer100 = 2,  -- Vampire: per 100 max combo...
	vampireMax    = 4,  -- ...up to this
	phoenix       = 4,  -- Phoenix replays the song at this many hearts
	tightBelt     = 2,  -- Tight Belt: max hearts taken
	clutch        = 2,  -- Clutch Bonus pays at this many hearts or fewer
}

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
--   options.scales    with version 0: { [folder] = scale } for folders
--                     rated on a DDR scale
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
	local bf, bc = options.bandFloor or 9, options.bandCeiling or 11
	assert(bf == floor(bf) and bc == floor(bc) and bf >= 1 and bf <= bc,
		"RunState.New: the band must be whole meters with floor <= ceiling")
	local slv = options.songListVersion
	assert(type(slv) == "number" and slv == floor(slv) and slv >= 0 and slv <= 999,
		"RunState.New: songListVersion must be a whole number from 0 to 999")
	assert(slv > 0 or type(options.folders) == "table",
		"RunState.New: a run on the player's own folders (version 0) needs its folder names")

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
		loadout = options.loadout or "Standard",
		-- the band at the start; it rises by 1 after each boss, see Band()
		band = { floor = bf, ceiling = bc },
		players = {},
	}

	for _, pn in ipairs(options.players or { "P1" }) do
		local streams = {}
		for _, name in ipairs(RunState.StreamNames) do
			streams[name] = Roguelike.Random.NewState(options.seed, name)
		end

		run.players[pn] = {
			lifebar = options.lifebar,
			life = bar.start,
			maxLife = bar.start,
			coins = mode.startCoins,
			-- list of { id = "Interest", paid = 20 }, in the order bought
			powerups = {},
			stage = 0,
			bossesBeaten = 0,
			levelUps = 0,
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
			glassCannonUnits = 0,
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
	return Seed.FormatRunCode(Seed.Encode(run.seed), run.mode, run.lifebar, run.songListVersion, run.band)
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

-- Low enough for Second Wind: 2 hearts or fewer on Battery, under 20% of
-- the starting bar on Gauge.
RunState.SecondWindLow = function(player)
	if player.lifebar == "gauge" then return player.life < RunState.Lifebars.gauge.start * 0.2 end
	return player.life <= 2 * bar_of(player).perHeart
end

RunState.IsDead = function(player)
	return player.life <= 0
end

-- Grow max life by some hearts (a level up's worth if not given) and fill
-- the new space; damage already taken stays. Used for boss level ups and
-- Extra Life, which share one cap. Returns false if the bar is already at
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

-- Beating any boss levels the player up.
RunState.LevelUp = function(player)
	player.levelUps = player.levelUps + 1
	return RunState.GrowMaxLife(player)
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

-- Returns true, or false and "held" or "full".
RunState.CanAddPowerup = function(player, id)
	if RunState.HasPowerup(player, id) then return false, "held" end
	if #player.powerups >= RunState.MaxPowerups then return false, "full" end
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
	-- counted for Untouchable, since it isn't in the song history
	player.interrupts = (player.interrupts or 0) + 1
	RunState.Damage(player, RunState.HeartAmounts.interrupt)
	return true
end

-- -----------------------------------------------------------------------
-- Band and pressure, both of which step up after each boss.

-- The player's current band: the starting band plus 1 per boss beaten.
RunState.Band = function(run, player)
	return run.band.floor + player.bossesBeaten, run.band.ceiling + player.bossesBeaten
end

-- Gauge pressure after n bosses (Endless keeps going: +0.25x drain and
-- 5 points less refill per boss, down to 0%).
--   level:   1, 2, 3... (shown as I, II, III)
--   drain:   multiplier on misses
--   refill:  in-song refill, as a percentage of normal
RunState.GaugePressure = function(player)
	local n = player.bossesBeaten
	if n == 0 then return { level = 1, drain = 1, refill = 25 } end
	if n == 1 then return { level = 2, drain = 1.25, refill = 15 } end
	return { level = n + 1, drain = 1.5 + 0.25 * (n - 2), refill = max(0, 10 - 5 * (n - 2)) }
end

-- Gauge pressure as a Roman numeral, for the screens.
RunState.PressureName = function(level)
	local names = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X" }
	return names[level] or tostring(level)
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
-- every gain by its refill percentage. options.noRefill (Tornado's Drain
-- twist) stops every gain.
-- Returns { start = the bar's starting level (0 to 1), values = { W1 = ...,
-- ... }, pressure = RunState.GaugePressure(player) }.
RunState.GaugeSong = function(player, base, options)
	options = options or {}
	local bar = RunState.Lifebars.gauge
	local pressure = RunState.GaugePressure(player)
	local scale = bar.start / player.maxLife
	local values = {}
	for k, v in pairs(base) do
		v = RunState.SongLifeRules.gauge[k] or v
		if v < 0 then
			v = v * pressure.drain * scale
		elseif v > 0 then
			v = options.noRefill and 0 or v * pressure.refill / 100 * scale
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
	if duration == "boss" then c.untilBoss = true else c.songsLeft = duration end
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
-- last until the boss end too. Returns the ids that ended.
RunState.TickCurses = function(player, wasBoss)
	local ended, kept = {}, {}
	for _, c in ipairs(player.curses) do
		if c.songsLeft then c.songsLeft = c.songsLeft - 1 end
		if (c.songsLeft and c.songsLeft <= 0) or (c.untilBoss and wasBoss) then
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
