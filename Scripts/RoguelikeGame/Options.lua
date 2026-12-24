-- -----------------------------------------------------------------------
-- Roguelike game layer: Simply Love's options screen, opened from the main
-- menu's Mods row, or on the map by pressing Start again just after
-- choosing a song (then it goes on to that song, its chart selected).
--
-- While it's open (Options.IsOpen):
--   - leaving it, by Start or by Back, comes back to the screen that opened
--     it (the main menu, ScreenRoguelikeStyle, or the map):
--     SL.Global.ScreenAfter points there, Branch.BackOutOfPlayerOptions
--     goes there, and the "what comes next" row offers Run Setup instead
--     of Gameplay (Scripts/SL-PlayerOptions.lua); from the map, Play the
--     Song (the map plays it on its return)
--   - Choose a Different Song is hidden (by locking the music wheel)
--   - the Song Speed and Stepchart rows are hidden (metrics.ini): the run
--     picks the charts and sets the song speed itself
--   - a chart from the run's songs is selected, since the screen shows
--     scroll speeds for the selected song
--
-- The main menu, run setup and the map call Options.Close when they load, which puts Simply Love's
-- settings back, and then saves the player's mods to their profile so a
-- change sticks even if no song is played this session.
--
-- Options.Lines gives the mods for the setup screen's YOUR MODS panel.
--
-- Engine layer: calls GAMESTATE and Simply Love's globals.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}
Roguelike.Game = Roguelike.Game or {}

local Options = {}

local saved = nil  -- Simply Love's settings while the screen is open

Options.IsOpen = function() return saved ~= nil end

-- A chart near the middle of the band, so the screen's scroll speed
-- preview shows a typical song. pool: from Songs.Pool. Returns the pool
-- record, or nil.
local pick_chart = function(pool, floor)
	local best
	for _, record in ipairs(pool) do
		if record.meter == floor + 1 then return record end
		if not best or math.abs(record.meter - floor - 1) < math.abs(best.meter - floor - 1) then best = record end
	end
	return best
end

-- The screen the options screen goes back to while open, and the name
-- its "what comes next" row gives it (Languages: ScreenPlayerOptions).
local BACK_NAMES = { ScreenRoguelikeStyle = "Main Menu", ScreenRoguelikeSetup = "Run Setup", ScreenRoguelikeMap = "Run Song" }
local back_to = "ScreenRoguelikeSetup"

-- Get ready to go to ScreenPlayerOptions. player: PLAYER_1 or PLAYER_2;
-- floor: a band floor for the preview chart; back: the screen to come
-- back to, default run setup. Returns true, or false and a reason.
Options.Open = function(player, pool, floor, back)
	local record = pick_chart(pool, floor)
	if not record then return false, "No songs to preview options with." end
	local song, steps = Roguelike.Game.Songs.Find(record.id)
	if not song then return false, steps end

	if not saved then
		saved = {
			after = {
				SL.Global.ScreenAfter.PlayerOptions,
				SL.Global.ScreenAfter.PlayerOptions2,
				SL.Global.ScreenAfter.PlayerOptions3,
			},
			locked = SL.Global.MusicWheelLocked,
		}
	end
	back_to = BACK_NAMES[back] and back or "ScreenRoguelikeSetup"
	GAMESTATE:SetCurrentSong(song)
	GAMESTATE:SetCurrentSteps(player, steps)
	SL.Global.ScreenAfter.PlayerOptions = back_to
	SL.Global.ScreenAfter.PlayerOptions2 = back_to
	SL.Global.ScreenAfter.PlayerOptions3 = back_to
	SL.Global.MusicWheelLocked = true
	return true
end

-- Put Simply Love's settings back. Safe to call when nothing is open.
-- Returns true if the options screen had been opened from setup.
Options.Close = function()
	if not saved then return false end
	SL.Global.ScreenAfter.PlayerOptions = saved.after[1]
	SL.Global.ScreenAfter.PlayerOptions2 = saved.after[2]
	SL.Global.ScreenAfter.PlayerOptions3 = saved.after[3]
	SL.Global.MusicWheelLocked = saved.locked
	saved = nil
	return true
end

local preferred_string = function(player)
	return GAMESTATE:GetPlayerState(player):GetPlayerOptionsString("ModsLevel_Preferred")
end

-- Save the player's mods to their profile (Simply Love's own save, which
-- runs as the profile is saved). Does nothing for a guest.
Options.SaveToProfile = function(player)
	if not PROFILEMAN:IsPersistentProfile(player) then return false end
	SL[ToEnumShortString(player)].PlayerOptionsString = preferred_string(player)
	return PROFILEMAN:SaveProfile(player)
end

-- The player's mods as { label, value } lines, see Setup.ModLines.
Options.Lines = function(player)
	local active = SL[ToEnumShortString(player)].ActiveModifiers
	local po = GAMESTATE:GetPlayerState(player):GetPlayerOptions("ModsLevel_Preferred")
	local noteskin = active.NoteSkin or (po.NoteSkin and po:NoteSkin()) or nil
	return Roguelike.Setup.ModLines(active, preferred_string(player), noteskin)
end

-- For Simply Love's "what comes next" row: the first choice's name and
-- the screen it goes to, or nil outside the run's options.
Options.FirstChoice = function()
	if saved then return BACK_NAMES[back_to] end
	return nil
end
Options.FirstScreen = function()
	if saved then return back_to end
	return nil
end

-- Back on the options screen goes back while it's open from a run screen.
local back_out = Branch.BackOutOfPlayerOptions
Branch.BackOutOfPlayerOptions = function(...)
	if saved then return back_to end
	return back_out(...)
end

Roguelike.Game.Options = Options
