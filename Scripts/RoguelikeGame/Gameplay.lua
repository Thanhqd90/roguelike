-- -----------------------------------------------------------------------
-- Roguelike game layer: playing a run's song
--
-- The run being played this session is Roguelike.Game.Current:
--   { run = <run>, pn = "P1", player = PLAYER_1 }
-- The run's screens set it; nothing here runs without it.
--
-- How a song is set up, as confirmed in the game (docs/engine-notes.md):
--   1. Gameplay.Prepare, just before going to ScreenGameplay: the song and
--      chart are chosen, and the life type and lives go on the player's
--      Preferred options, because the gameplay screen copies Preferred
--      over the per-song levels before it builds the life meter. The
--      profile never saves these two, so nothing leaks into it.
--   2. Gameplay.SongStarted, from the gameplay underlay's OnCommand, once
--      the meter exists: Preferred is put back (with Simply Love's copy of
--      it), Way Offs go off for this song only, and the meter is set to
--      the run's hearts. Way Offs aren't turned off on Preferred because
--      the profile saves disabled timing windows.
--   3. Gameplay.LifeChanged keeps track of the lives during the song.
--   4. Gameplay.SongEnded, from the underlay's OffCommand (the song ended
--      or was failed), reads the result and hands it to Run.SongFinished.
--      A song given up by holding Start counts as quitting mid-song: it's
--      left interrupted, like backing out, and session.gaveUp is set so
--      the results screen sends the player to run setup instead.
--   5. Gameplay.Settle, from whatever screen comes next: failing and then
--      backing out skips OffCommand, so this finishes the song if needed.
--
-- The song speed: a run's songs play at 1x whatever the player's own rate
-- mod is, or at the run's rate (Speed Demon 1.2x, the Tempo twist 1.1x).
-- Prepare puts it on every song options level; Settle, when the map or run
-- setup loads, puts the player's own rate back, so the results screen
-- still shows the speed the song was played at and nothing carries out of
-- the run.
--
-- The run's mods (Run.SongMods): Mine Sweeper's NoMines, Hidden and
-- Sudden (Blindfold, the Hidden curse), Drunk and Shuffle (curses) go on
-- Preferred in Prepare with the life type, so the gameplay screen copies
-- them in before it loads the notes (NoMines and Shuffle change the notes
-- as they load). SongStarted puts the player's own values back on
-- Preferred; the song keeps the run's. Blackout (Ghost's twist) turns
-- Hidden on in the song's final seconds: Gameplay.Update, every frame from
-- the gameplay underlay, sets it on the Song level when the time comes.
-- Not yet confirmed in the game: see docs/engine-notes.md.
--
-- Battery only for now: Gauge runs need their own engine check first.
--
-- Engine layer: calls GAMESTATE, SCREENMAN and STATSMAN, so it isn't
-- loaded by the tests.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}
Roguelike.Game = Roguelike.Game or {}

local Gameplay = {}

local PER_SONG_LEVELS = { "ModsLevel_Stage", "ModsLevel_Song", "ModsLevel_Current" }

local SONG_LEVELS = { "ModsLevel_Preferred", "ModsLevel_Stage", "ModsLevel_Song", "ModsLevel_Current" }

local set_rate = function(rate)
	for level in ivalues(SONG_LEVELS) do
		GAMESTATE:GetSongOptionsObject(level):MusicRate(rate)
	end
	SL.Global.ActiveModifiers.MusicRate = rate
end

-- Put the player's own song speed back after a run's song.
local restore_rate = function(session)
	if session.ownRate == nil then return end
	set_rate(session.ownRate)
	session.ownRate = nil
end

-- The run's mods that go on Preferred: the option's name, and the value
-- for "on". Their old values are saved and put back in SongStarted.
local RUN_MODS = {
	{ mod = "noMines", option = "NoMines", on = true },
	{ mod = "hidden", option = "Hidden", on = 1 },
	{ mod = "sudden", option = "Sudden", on = 1 },
	{ mod = "drunk", option = "Drunk", on = 1 },
	{ mod = "shuffle", option = "Shuffle", on = true },
}

local preferred_of = function(session)
	return GAMESTATE:GetPlayerState(session.player):GetPlayerOptions("ModsLevel_Preferred")
end

-- Put the player's own life type and lives back on Preferred, and keep
-- Simply Love's copy of Preferred (taken while ScreenGameplay loads, put
-- back on song select) in step with it.
local restore_preferred = function(session)
	local saved = session.playing and session.playing.preferred
	if not saved or saved.restored then return end
	local po = preferred_of(session)
	po:LifeSetting(saved.life)
	po:BatteryLives(saved.lives)
	for option, value in pairs(saved.mods or {}) do po[option](po, value) end
	SL[ToEnumShortString(session.player)].PlayerOptionsString =
		GAMESTATE:GetPlayerState(session.player):GetPlayerOptionsString("ModsLevel_Preferred")
	saved.restored = true
end

-- Step 1. Returns true, or false and a reason.
Gameplay.Prepare = function(session)
	local Run, RunState = Roguelike.Run, Roguelike.RunState
	if session.run.lifebar ~= "battery" then return false, "only Battery runs can be played so far" end

	local record = Run.Song(session.run, session.pn)
	if not record then return false, "not on a song" end
	local song, steps = Roguelike.Game.Songs.Find(record.id)
	if not song then return false, steps end

	local p = RunState.GetPlayer(session.run, session.pn)
	GAMESTATE:SetCurrentSong(song)
	GAMESTATE:SetCurrentSteps(session.player, steps)

	local mods = Run.SongMods(session.run, session.pn)
	local po = preferred_of(session)
	session.playing = {
		startLives = p.life,
		meter = steps:GetMeter(),
		preferred = { life = po:LifeSetting(), lives = po:BatteryLives(), mods = {} },
		started = false,
		lives = nil,
		rate = mods.rate or 1,
		hiddenFinalSeconds = mods.hiddenFinalSeconds,
	}
	if session.ownRate == nil then session.ownRate = SL.Global.ActiveModifiers.MusicRate or 1 end
	set_rate(mods.rate or 1)
	po:LifeSetting("LifeType_Battery")
	po:BatteryLives(p.maxLife)
	local applied = {}
	for m in ivalues(RUN_MODS) do
		if mods[m.mod] then
			session.playing.preferred.mods[m.option] = (po[m.option](po))
			po[m.option](po, m.on)
			applied[#applied + 1] = m.option
		end
	end
	Trace(("[Roguelike] song mods: rate %.2f%s%s"):format(mods.rate or 1,
		#applied > 0 and (", " .. table.concat(applied, ", ")) or "",
		mods.twist and (", twist " .. mods.twist) or ""))

	-- saved as started, so quitting from here on costs the restart
	RunState.StartSong(p)
	-- the screens after the song come back to the run (see Branches.lua)
	session.inSong = true
	Roguelike.Game.SaveFile.Write(session.player, session.run)
	return true
end

-- Step 2.
Gameplay.SongStarted = function(session)
	local playing = session.playing
	if not playing or playing.started then return end
	playing.started = true

	restore_preferred(session)
	for level in ivalues(PER_SONG_LEVELS) do
		GAMESTATE:GetPlayerState(session.player):GetPlayerOptions(level):DisableTimingWindow("TimingWindow_W5")
	end

	-- Blackout: when Hidden comes on, in song seconds (the rate shortens
	-- real time, so the final seconds are counted at the song's speed)
	if playing.hiddenFinalSeconds then
		local song = GAMESTATE:GetCurrentSong()
		playing.blackoutAt = song:GetLastSecond() - playing.hiddenFinalSeconds * playing.rate
	end

	local meter = SCREENMAN:GetTopScreen():GetLifeMeter(session.player)
	if meter and meter.GetLivesLeft then
		meter:ChangeLives(playing.startLives - meter:GetLivesLeft())
		playing.lives = meter:GetLivesLeft()
	else
		Warn("Roguelike: the life meter isn't a battery")
	end
end

-- Every frame during the song, from the gameplay underlay: Blackout.
Gameplay.Update = function(session)
	local playing = session.playing
	if not (playing and playing.started and playing.blackoutAt) then return end
	local now = GAMESTATE:GetSongPosition():GetMusicSeconds()
	if now < playing.blackoutAt then return end
	playing.blackoutAt = nil
	local ps = GAMESTATE:GetPlayerState(session.player)
	-- the Current level eases toward the Song level; half a second to fade
	ps:GetPlayerOptions("ModsLevel_Song"):Hidden(1, 2)
	Trace(("[Roguelike] Blackout: Hidden on at %.1f s"):format(now))
end

-- Step 3. params from LifeChangedMessageCommand.
Gameplay.LifeChanged = function(session, params)
	local playing = session.playing
	if not (playing and playing.started and params.Player == session.player) then return end
	local meter = params.LifeMeter
	if meter and meter.GetLivesLeft then playing.lives = meter:GetLivesLeft() end
end

-- Step 4. Returns Run.SongFinished's report, or nil if no song was being
-- played. The report is also kept in session.lastReport for the results
-- screen.
Gameplay.SongEnded = function(session)
	local playing = session.playing
	if not (playing and playing.started) then return nil end
	session.playing = nil

	local stage = STATSMAN:GetCurStageStats()
	if stage:GaveUp() and not stage:GetPlayerStageStats(session.player):GetFailed() then
		session.gaveUp = true
		return nil
	end

	local pss = STATSMAN:GetCurStageStats():GetPlayerStageStats(session.player)
	local counts = {}
	for k in ivalues(Roguelike.SongResult.Judgments) do
		counts[k] = pss:GetTapNoteScores("TapNoteScore_" .. k)
	end
	local result, note = Roguelike.SongResult.FromStats({
		percent = pss:GetPercentDancePoints(),
		counts = counts,
		letGo = pss:GetHoldNoteScores("HoldNoteScore_LetGo"),
		maxCombo = pss:MaxCombo(),
		endCombo = pss:GetCurrentCombo(),
		failed = pss:GetFailed(),
		lives = playing.lives,
		startLives = playing.startLives,
		meter = playing.meter,
	})
	if note then Warn("Roguelike: " .. note) end

	local report = Roguelike.Run.SongFinished(session.run, session.pn, result)
	session.lastReport = report
	Roguelike.Game.SaveFile.Write(session.player, session.run)
	return report
end

-- Step 5. Call from any screen that can follow ScreenGameplay. Finishes a
-- failed song whose OffCommand never came. A song left without failing
-- stays interrupted: RunState keeps it marked as started, so continuing
-- restarts it at the usual cost. Returns the report if it finished one.
Gameplay.Settle = function(session)
	if session then restore_rate(session) end
	local playing = session and session.playing
	if not playing then return nil end
	restore_preferred(session)
	if playing.started and STATSMAN:GetCurStageStats():GetPlayerStageStats(session.player):GetFailed() then
		return Gameplay.SongEnded(session)
	end
	session.playing = nil
	return nil
end

Roguelike.Game.Gameplay = Gameplay
