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
