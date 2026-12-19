-- -----------------------------------------------------------------------
-- Roguelike game layer: starting and continuing a run
--
-- A run is played by one player, the master player. Their run is
-- Roguelike.Game.Current, the session the other game-layer files use:
--   { run = <run>, pn = "P1", player = PLAYER_1 }
--
-- Engine layer: calls GAMESTATE and the clock, so it isn't loaded by the
-- tests.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}
Roguelike.Game = Roguelike.Game or {}

local Session = {}

Session.Player = function()
	return GAMESTATE:GetMasterPlayerNumber()
end

Session.Key = function(player)
	return ToEnumShortString(player)
end

-- Why a run can't start with the players and style chosen, or nil.
Session.Blocked = function()
	if GAMESTATE:GetNumSidesJoined() ~= 1 then
		return "Runs are for one player. Go back to the title and join one player."
	end
	local style = GAMESTATE:GetCurrentStyle()
	if style and style:GetStepsType() ~= "StepsType_Dance_Single" then
		return "Runs use singles charts. Go back to the title and pick 1 Player."
	end
	return nil
end

-- A fresh seed from the clock. Nothing in a run uses the clock after this.
Session.NewSeed = function()
	return Roguelike.Seed.FromEntropy(
		Year(), MonthOfYear(), DayOfMonth(), Hour(), Minute(), Second(),
		GetTimeSinceStart(), math.random(0, 1048575))
end

local begin = function(player, run)
	local session = { run = run, pn = Session.Key(player), player = player }
	Roguelike.Game.Current = session
	return session
end

-- Start a new run for the master player and save it.
--   options: { mode, lifebar, bandFloor, bandCeiling, seed = code or nil }
-- Returns the session, or nil and a reason.
Session.New = function(options, pool)
	local player = Session.Player()
	local seed = options.seed and Roguelike.Seed.Decode(options.seed) or Session.NewSeed()
	local run = Roguelike.Run.New({
		seed = seed,
		mode = options.mode,
		lifebar = options.lifebar,
		songListVersion = Roguelike.SongPool.CurrentList,
		bandFloor = options.bandFloor,
		bandCeiling = options.bandCeiling,
		loadout = options.loadout,
		songs = pool,
		players = { Session.Key(player) },
		-- a chosen seed (typed, or a retry) doesn't count toward achievements,
		-- and draws from every power-up so a shared seed plays the same for all
		seeded = options.seed ~= nil,
		powerupPool = not options.seed and Roguelike.Achievements.PowerupPool(
			Roguelike.Game.SaveFile.Progress(player)) or nil,
		-- elites are on from the first run
		elites = true,
	})
	if run.map.missing > 0 then
		return nil, "The band doesn't have enough songs for this map. Pick a wider or lower band."
	end
	local session = begin(player, run)
	Roguelike.Game.SaveFile.Write(player, run)
	return session
end

-- Continue the master player's saved run. An interrupted song costs its
-- hearts here, and the run is saved again.
-- Returns the session, or nil and a reason.
Session.Continue = function(run, pool)
	local player = Session.Player()
	if pool then Roguelike.SongPool.FillStream(run, pool) end
	local session = begin(player, run)
	Roguelike.Run.Resume(run, session.pn)
	Roguelike.Game.SaveFile.Write(player, run)
	return session
end

Roguelike.Game.Session = Session
