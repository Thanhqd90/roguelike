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

-- After the title menu's Play: profile select, if the operator allows it.
RoguelikeAllowSelectProfile = function()
	if ThemePrefs.Get("AllowScreenSelectProfile") then return "ScreenSelectProfile" end
	return RoguelikeAfterProfile()
end

-- After profile select: one player, single style, ITG timing and the
-- Regular play mode, then the roguelike's profile load.
RoguelikeAfterProfile = function()
	-- runs are single player: keep the master player, or join player 1
	local master = GAMESTATE:GetMasterPlayerNumber()
	if GAMESTATE:GetNumSidesJoined() == 0 then
		master = PLAYER_1
		GAMESTATE:JoinPlayer(master)
	end
	for pn in ivalues(PlayerNumber) do
		if pn ~= master and GAMESTATE:IsSideJoined(pn) then GAMESTATE:UnjoinPlayer(pn) end
	end
	GAMESTATE:SetCurrentStyle("single")
	GAMESTATE:SetCurrentPlayMode("PlayMode_Regular")
	-- ITG timing, as the Casual/ITG/FA+ screen would set it
	SL.Global.GameMode = "ITG"
	SetGameModePreferences()
	THEME:ReloadMetrics()
	Trace(("[Roguelike] start flow: %s joined, style %s, game mode %s"):format(ToEnumShortString(master),
		tostring(GAMESTATE:GetCurrentStyle() and GAMESTATE:GetCurrentStyle():GetName()), SL.Global.GameMode))
	return "ScreenProfileLoadRoguelike"
end
