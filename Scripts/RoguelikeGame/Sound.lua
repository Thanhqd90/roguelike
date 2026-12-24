-- -----------------------------------------------------------------------
-- Roguelike game layer: the run's 8-bit sound effects.
--
-- The sounds are Sounds/Roguelike <name>.wav, made by
-- tools/sounds/make-sounds.js:
--   move select back deny      menus
--   buy sell heal powerup reroll curse levelup    the shop and rewards
--   event                      an event opening on the map
--   won over trophy            the run
--   attack                     an attack's warning, during a song
--   hit parry ko               boss HP: a counter hit, a parry, a knockout
--
-- The map and shop music, Sounds/Roguelike music (loop).wav (from
-- tools/sounds/make-music.js), plays as each screen's music through
-- Sounds/ScreenRoguelikeMap music.redir and ScreenRoguelikeShop
-- music.redir; the engine loops it because of "(loop)" in its name.
--
--   Sound.Play(name)           plays one
--   Sound.Menu(view, button, action, before)
--       after a screen's view handled a button press: plays the sound
--       the view asked for (view.sound), else "deny" for a new warning,
--       else the plain menu sound for the button. Clears view.sound.
--
-- Engine layer: calls SOUND, so it isn't loaded by the tests.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}
Roguelike.Game = Roguelike.Game or {}

local Sound = {}

Sound.Play = function(name)
	if not name then return end
	local path = THEME:GetPathS("Roguelike", name)
	if path and path ~= "" then SOUND:PlayOnce(path) end
end

-- before: the view's message before the press, so a warning that was
-- already showing doesn't buzz again
Sound.Menu = function(view, button, action, before)
	local name = view.sound
	view.sound = nil
	if not name then
		if view.warn and view.message ~= before then
			name = "deny"
		elseif button == "Back" then
			name = "back"
		elseif button == "Start" then
			name = "select"
		elseif button == "Up" or button == "Down" or button == "Left" or button == "Right" then
			name = "move"
		end
	end
	Sound.Play(name)
end

Roguelike.Game.Sound = Sound
