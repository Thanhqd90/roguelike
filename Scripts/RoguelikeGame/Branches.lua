-- -----------------------------------------------------------------------
-- Roguelike game layer: which screen comes next while a run's song is
-- being played. metrics.ini calls RoguelikeBranch where Simply Love's
-- own branch would send the player on to song select:
--
--   after the song's results    ScreenProfileSave  -> the map
--   backing out of the song     ScreenGameplay     -> run setup, where
--                               Continue restarts the song for 2 hearts
--
-- Engine layer: reads the session only, but lives with the game layer.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}
Roguelike.Game = Roguelike.Game or {}

-- True from the moment the map sends the player to a run's song until a
-- run screen loads again.
Roguelike.Game.InRun = function()
	local session = Roguelike.Game.Current
	return session ~= nil and session.inSong == true
end

-- in_run: the screen to go to during a run's song. otherwise: Simply
-- Love's branch, as a function, so it only runs outside a run.
RoguelikeBranch = function(in_run, otherwise)
	if Roguelike.Game.InRun() then return in_run end
	if type(otherwise) == "function" then return otherwise() end
	return otherwise
end

-- -----------------------------------------------------------------------
-- The start flow (docs/start-flow.md): the title menu's Play goes to
-- profile select, then straight into the roguelike. Simply Love's color,
-- style and play mode screens are skipped; their jobs are done here, the
-- way Simply Love does them when an operator turns those screens off.

-- Runs are single player: keep one player (keep, or the master player;
-- player 1 if nobody has joined), unjoin the other, and set up single
-- style, the Regular play mode and ITG timing, as the Casual/ITG/FA+
-- screen would.
RoguelikeSinglePlayer = function(keep)
	local master = keep
	if not master or master == "PlayerNumber_Invalid" then
		master = GAMESTATE:GetNumSidesJoined() > 0 and GAMESTATE:GetMasterPlayerNumber() or PLAYER_1
	end
	if not GAMESTATE:IsSideJoined(master) then GAMESTATE:JoinPlayer(master) end
	for pn in ivalues(PlayerNumber) do
		if pn ~= master and GAMESTATE:IsSideJoined(pn) then GAMESTATE:UnjoinPlayer(pn) end
	end
	GAMESTATE:SetCurrentStyle("single")
	GAMESTATE:SetCurrentPlayMode("PlayMode_Regular")
	SL.Global.GameMode = "ITG"
	SetGameModePreferences()
	THEME:ReloadMetrics()
	Trace(("[Roguelike] start flow: %s joined, style %s, game mode %s"):format(ToEnumShortString(master),
		tostring(GAMESTATE:GetCurrentStyle() and GAMESTATE:GetCurrentStyle():GetName()), SL.Global.GameMode))
end

-- The title menu's Play, as a lua game command (metrics.ini): the
-- player who pressed Start is the run's player, whichever side they're
-- on. The engine passes the player as a number (0 for player 1).
RoguelikeStartPlay = function(pn)
	if type(pn) == "number" then pn = PlayerNumber[pn + 1] end
	Trace("[Roguelike] Play pressed by " .. tostring(pn and ToEnumShortString(pn)))
	RoguelikeSinglePlayer(pn)
end

-- After the title menu's Play: profile select, if the operator allows it.
-- The metric that calls this is read when the title menu loads, before
-- anyone presses Start, so it must not join or unjoin players: Play's
-- lua game command does that (RoguelikeStartPlay).
RoguelikeAllowSelectProfile = function()
	if ThemePrefs.Get("AllowScreenSelectProfile") then return "ScreenSelectProfile" end
	return "ScreenProfileLoadRoguelike"
end

-- After profile select: keep the player who picked a profile, then the
-- roguelike's profile load. If nobody has joined yet (the metric may be
-- read when profile select loads), Play's game command already set up.
RoguelikeAfterProfile = function()
	if GAMESTATE:GetNumSidesJoined() > 0 then RoguelikeSinglePlayer() end
	return "ScreenProfileLoadRoguelike"
end

-- After the roguelike's profile load: the main menu. If nobody has joined
-- (Play's game command didn't run), player 1 plays, as before.
RoguelikeBeforeMenu = function()
	if GAMESTATE:GetNumSidesJoined() == 0 then RoguelikeSinglePlayer(PLAYER_1) end
	return "ScreenRoguelikeStyle"
end
