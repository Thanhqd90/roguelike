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

-- The master player's folder choice: the profile's, or for a guest the
-- one picked since the game started.
local guest_folders = nil
Session.Folders = function()
	local player = Session.Player()
	if not PROFILEMAN:IsPersistentProfile(player) then
		return guest_folders or Roguelike.Folders.Default()
	end
	return Roguelike.Game.SaveFile.Folders(player)
end

Session.SetFolders = function(choice)
	local player = Session.Player()
	if not PROFILEMAN:IsPersistentProfile(player) then
		guest_folders = choice
		return
	end
	Roguelike.Game.SaveFile.WriteFolders(player, choice)
end

-- The style the master player picked last: the profile's, or for a guest
-- the one picked since the game started.
local guest_style = nil
Session.Style = function()
	local player = Session.Player()
	if not PROFILEMAN:IsPersistentProfile(player) then return guest_style or "full" end
	return Roguelike.Game.SaveFile.Style(player)
end

Session.SetStyle = function(style)
	local player = Session.Player()
	if not PROFILEMAN:IsPersistentProfile(player) then
		guest_style = style
		return
	end
	Roguelike.Game.SaveFile.WriteStyle(player, style)
end

-- The pool spec for a folder choice (default: the master player's). A
-- song list's charts come from its file; a list that's gone is empty.
Session.Spec = function(choice)
	choice = choice or Session.Folders()
	local ids, joins = nil, nil
	if choice.mode == "list" then
		local player = Session.Player()
		if PROFILEMAN:IsPersistentProfile(player) then ids, joins = Roguelike.Game.SaveFile.ListIds(player, choice.list) end
		ids = ids or {}
	end
	return Roguelike.Folders.Spec(choice, Roguelike.Game.Songs.Installed(), ids, joins)
end

-- Start a new run for the master player and save it.
--   options: { mode, lifebar, bandFloor, bandCeiling, seed = code or nil,
--              loadout, rules = "songs" or nil, spec = pool spec (see Folders.lua) }
-- Returns the session, or nil and a reason.
Session.New = function(options, pool)
	local spec = options.spec or Session.Spec()
	local player = Session.Player()
	local seed = options.seed and Roguelike.Seed.Decode(options.seed) or Session.NewSeed()
	local run = Roguelike.Run.New({
		seed = seed,
		mode = options.mode,
		lifebar = options.lifebar,
		songListVersion = spec.version,
		folders = spec.packs,
		maxLength = spec.maxLength,
		scales = spec.scales,
		charts = spec.charts,
		chartIds = spec.ids,
		listName = spec.listName,
		-- Roguelike: a setlist's charts in order (Folders.lua)
		setlist = spec.setlist,
		bandFloor = options.bandFloor,
		bandCeiling = options.bandCeiling,
		loadout = options.loadout,
		rules = options.rules,
		heat = options.heat,
		finalBoss = options.finalBoss,
		songs = pool,
		players = { Session.Key(player) },
		-- a chosen seed (typed, or a retry) doesn't count toward achievements,
		-- and draws from every power-up so a shared seed plays the same for
		-- all; the daily's first try is a chosen seed that counts
		-- (a setlist run doesn't count either: the player chose every song)
		seeded = (options.seed ~= nil and not (options.daily and options.dailyFirst)) or spec.setlist ~= nil,
		powerupPool = not options.seed and Roguelike.Achievements.PowerupPool(
			Roguelike.Game.SaveFile.Progress(player)) or nil,
		-- elites are on from the first run
		elites = true,
	})
	if run.map.missing > 0 then
		return nil, "The band doesn't have enough songs for this map. Pick a wider or lower band."
	end
	-- the daily: use today's counted try, if this is it (so quitting
	-- doesn't give another), or mark the run as practice
	if options.daily then
		run.daily = options.daily
		local first = false
		if options.dailyFirst then
			local progress = Roguelike.Game.SaveFile.Progress(player)
			first = Roguelike.Daily.Start(progress, options.daily)
			if first then Roguelike.Game.SaveFile.WriteProgress(player, progress) end
		end
		run.dailyPractice = not first or nil
		if not first then run.seeded = true end
	end
	-- the band of a normal new run, for the daily run on the main menu
	if not options.daily then Roguelike.Game.SaveFile.WriteBand(player, options.bandFloor, options.bandCeiling) end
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
