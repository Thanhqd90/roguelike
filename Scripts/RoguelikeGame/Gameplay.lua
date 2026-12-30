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
-- mod is, or at the run's rate (the Tempo twist 1.1x).
-- Prepare puts it on every song options level; Settle, when the map or run
-- setup loads, puts the player's own rate back, so the results screen
-- still shows the speed the song was played at and nothing carries out of
-- the run.
--
-- The run's mods (Run.SongMods): Mine Sweeper's NoMines, the Hidden,
-- Sudden, Drunk and Shuffle curses, and the boss twists' turn (Mirror,
-- Left, Right) and Tipsy go on Preferred in Prepare with the life type,
-- so the gameplay screen copies them in before it loads the notes
-- (NoMines, Shuffle and turns change the notes as they load).
--
-- What costs a life on Battery (Brittle, Soft Step, Grip): metrics.ini's
-- [LifeMeterBattery] values are calls to RoguelikeBatteryRule, which
-- reads Gameplay.batteryRules. Prepare sets it from the song's life rules
-- and SongStarted clears it once the meter is built, so normal play keeps
-- the default. Shield gives the meter one spare life for the song; the
-- result takes it off again (SongResult).
--
-- Winning hearts back on Battery (Recovery.lua): Judgment scores each
-- judgment, and every 900 points adds a life to the meter with
-- LifeMeterBattery:ChangeLives(1), up to max hearts. Not yet confirmed in
-- the game: "[Roguelike] heart won back" lines show each one. SongStarted puts the player's own values back on
-- Preferred; the song keeps the run's. Blackout (Ghost's twist) turns
-- Hidden on in the song's final seconds: Gameplay.Update, every frame from
-- the gameplay underlay, sets it on the Song level when the time comes.
-- Boss attacks (BossFight.lua) work the same way: Update asks the fight
-- what changes at the current beat and sets or restores the attack's mods
-- on the Song level; Judgment feeds the counter meter.
-- Not yet confirmed in the game: see docs/engine-notes.md.
--
-- Gauge runs (not yet confirmed in the game): the life type goes on
-- Preferred as LifeType_Bar. The bar's drain and refill come from Simply
-- Love's LifePercentChange metrics, which metrics.ini reads from
-- SL.Metrics[game mode]: Prepare puts the run's values there
-- (RunState.GaugeSong: Decents 2%, pressure, a full bar standing for the
-- player's max life) and reloads the metrics before the gameplay screen
-- builds its life meter. SongStarted sets the bar to the run's life with
-- Player:SetLife. SongEnded reads the bar's level. Simply Love's own
-- values go back (RestoreGauge) when the next run screen loads, so normal
-- play is never affected. Every step is written to the log as
-- "[Roguelike] gauge" lines.
--
-- Engine layer: calls GAMESTATE, SCREENMAN and STATSMAN, so it isn't
-- loaded by the tests.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}
Roguelike.Game = Roguelike.Game or {}

local Gameplay = {}

-- -----------------------------------------------------------------------
-- Gauge: the lifebar's values per judgment

local GAUGE_KEYS = { "W1", "W2", "W3", "W4", "W5", "Miss", "HitMine", "Held", "LetGo" }
-- Simply Love's own values while a Gauge song's are in: { mode, values }
local gauge_saved = nil

-- Simply Love's values for the game mode, before any Gauge song changed
-- them.
local gauge_base = function()
	local metrics = SL.Metrics[SL.Global.GameMode]
	local out = {}
	for k in ivalues(GAUGE_KEYS) do
		local v = gauge_saved and gauge_saved.values[k]
		if v == nil then v = metrics["LifePercentChange" .. k] end
		if v ~= nil then out[k] = v end
	end
	return out
end

local gauge_apply = function(values)
	local mode = SL.Global.GameMode
	local metrics = SL.Metrics[mode]
	if not gauge_saved then
		gauge_saved = { mode = mode, values = {} }
		for k in ivalues(GAUGE_KEYS) do gauge_saved.values[k] = metrics["LifePercentChange" .. k] end
	end
	for k, v in pairs(values) do metrics["LifePercentChange" .. k] = v end
	THEME:ReloadMetrics()
end

-- Put Simply Love's own lifebar values back. Safe to call any time; does
-- nothing unless a Gauge song changed them.
Gameplay.RestoreGauge = function()
	if not gauge_saved then return end
	local metrics = SL.Metrics[gauge_saved.mode]
	for k, v in pairs(gauge_saved.values) do metrics["LifePercentChange" .. k] = v end
	gauge_saved = nil
	THEME:ReloadMetrics()
	Trace("[Roguelike] gauge: Simply Love's lifebar values are back")
end

-- the mod probe's file, in the Save folder (docs/bosses-proposal.md):
-- delete it to play normally
local PROBE_FILE = "/Save/Roguelike-modprobe.txt"

-- The Fantastic window, for Precision Lens (concept.md). The engine has no
-- per-player window, only this preference, so a run song tightens it and
-- Settle puts it back; Simply Love also sets it again at every game start.
-- For now only the mod probe tightens it, to confirm the engine reads the
-- change in time (the "lens probe" lines in the log).
local LENS_KEY = "TimingWindowSecondsW1"
local LENS_PROBE_SCALE = 0.75
local window_saved = nil

local tighten_window = function(scale)
	if window_saved == nil then window_saved = PREFSMAN:GetPreference(LENS_KEY) end
	PREFSMAN:SetPreference(LENS_KEY, window_saved * scale)
	return window_saved, PREFSMAN:GetPreference(LENS_KEY)
end

-- Put the Fantastic window back. Safe to call any time.
Gameplay.RestoreWindow = function()
	if window_saved == nil then return end
	PREFSMAN:SetPreference(LENS_KEY, window_saved)
	Trace(("[Roguelike] lens: the Fantastic window is back to %.1f ms"):format(window_saved * 1000))
	window_saved = nil
end

local PER_SONG_LEVELS = { "ModsLevel_Stage", "ModsLevel_Song", "ModsLevel_Current" }

-- what each attack sets: Roguelike.BossFight.AttackMods (plain data, so the
-- planner can keep two paired attacks off the same mod)
local ATTACK_MODS = setmetatable({}, { __index = function(_, k) return Roguelike.BossFight.AttackMods[k] end })
-- attacks ease in and out over half a second. The engine's approach speed
-- is in the option's own units per second, so it's set from the change:
-- Hidden 0 to 1 eases at 2, a C-mod 600 to 900 at 600.
local EASE_SECONDS = 0.5
local ease = function(from, to)
	return math.max(math.abs((to or 0) - (from or 0)), 0.01) / EASE_SECONDS
end
local SPEED_MODS = { "CMod", "MMod", "XMod" }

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
	{ mod = "suddenOffset", option = "SuddenOffset", value = true },
	{ mod = "drunk", option = "Drunk", on = 1 },
	{ mod = "shuffle", option = "Shuffle", on = true },
	{ mod = "tipsy", option = "Tipsy", value = true },
	{ mod = "dark", option = "Dark", value = true },
	{ mod = "sway", option = "Drunk", value = true },
	{ turn = "Mirror", option = "Mirror", on = true },
	{ turn = "Left", option = "Left", on = true },
	{ turn = "Right", option = "Right", on = true },
}

-- -----------------------------------------------------------------------
-- Battery: what costs a life this song. metrics.ini's [LifeMeterBattery]
-- calls this while the meter is built; outside a run song it gives the
-- default back.
Gameplay.batteryRules = nil

function RoguelikeBatteryRule(name, default)
	local r = Gameplay.batteryRules
	if r and r[name] ~= nil then return r[name] end
	return default
end

-- The metric values for a song's life rules (RunState.LifeRules).
local battery_metrics = function(rules)
	local keep = "TapNoteScore_W3"
	if (rules.W3 or 0) > 0 then keep = "TapNoteScore_W2" end
	if (rules.W4 or 1) == 0 then keep = "TapNoteScore_W4" end
	return { MinScoreToKeepLife = keep, MinesSubtractLives = rules.HitMine or 1, LetGoSubtractLives = rules.LetGo or 1 }
end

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
	if saved.drain then po:DrainSetting(saved.drain) end
	for option, value in pairs(saved.mods or {}) do po[option](po, value) end
	SL[ToEnumShortString(session.player)].PlayerOptionsString =
		GAMESTATE:GetPlayerState(session.player):GetPlayerOptionsString("ModsLevel_Preferred")
	saved.restored = true
	Trace("[Roguelike] own options back: " .. SL[ToEnumShortString(session.player)].PlayerOptionsString)
end

-- After a run's song: the per-song levels go back to the player's own
-- options, so nothing the run or a boss set (Hidden, attacks) lingers on
-- the next screens.
local clear_song_levels = function(session)
	local ps = GAMESTATE:GetPlayerState(session.player)
	ps:ApplyPreferredOptionsToOtherLevels()
	Trace("[Roguelike] song levels cleared: " .. ps:GetPlayerOptionsString("ModsLevel_Song"))
end

-- Step 1. Returns true, or false and a reason.
Gameplay.Prepare = function(session)
	local Run, RunState = Roguelike.Run, Roguelike.RunState

	local record = Run.Song(session.run, session.pn)
	if not record then return false, "not on a song" end
	local song, steps = Roguelike.Game.Songs.Find(record.id)
	if not song then return false, steps end

	local p = RunState.GetPlayer(session.run, session.pn)
	GAMESTATE:SetCurrentSong(song)
	GAMESTATE:SetCurrentSteps(session.player, steps)

	-- prepared before but the song never started (backed out while it
	-- loaded): put the player's own options back first, or the run's mods
	-- would be saved as theirs and stay on after the run
	if session.playing and not session.playing.started then restore_preferred(session) end

	local mods = Run.SongMods(session.run, session.pn)
	local po = preferred_of(session)
	local node = p.position and session.run.map.nodes[p.position]
	session.playing = {
		startLives = p.life,
		meter = steps:GetMeter(),
		preferred = { life = po:LifeSetting(), lives = po:BatteryLives(), drain = po:DrainSetting(), mods = {} },
		started = false,
		lives = nil,
		rate = mods.rate or 1,
		hiddenFinalSeconds = mods.hiddenFinalSeconds,
		mods = mods,
		-- songs-only bosses have no character, so no card or attacks
		bossNode = node and Roguelike.Map.IsBoss(node) and node.boss and node or nil,
	}
	-- Hard songs and elites throw a few mild attacks too (not in songs only)
	local throws = node and not RunState.SongsOnly(session.run) and Roguelike.BossFight.Throws(node)
	session.playing.attackNode = session.playing.bossNode or (throws and node or nil)
	if session.ownRate == nil then session.ownRate = SL.Global.ActiveModifiers.MusicRate or 1 end
	set_rate(mods.rate or 1)
	if session.run.lifebar == "gauge" then
		local g = RunState.GaugeSong(p, gauge_base(), { halfHeal = mods.halfHeal, rules = mods.lifeRules })
		gauge_apply(g.values)
		po:LifeSetting("LifeType_Bar")
		po:DrainSetting("DrainType_Normal")
		session.playing.gauge = { start = g.start, level = g.start, maxLife = p.maxLife }
		local v = g.values
		Trace(("[Roguelike] gauge song: start %.3f of a max of %d%%, pressure %s; Miss %.4f, Decent %.4f, mine %.4f, dropped hold %.4f, Fantastic %+.4f, held %+.4f"):format(
			g.start, select(2, RunState.GaugePercent(p)), RunState.PressureName(g.pressure.level),
			v.Miss or 0, v.W4 or 0, v.HitMine or 0, v.LetGo or 0, v.W1 or 0, v.Held or 0))
	else
		local shield = mods.shield or 0
		po:LifeSetting("LifeType_Battery")
		po:BatteryLives(p.maxLife + shield)
		session.playing.shield = shield
		session.playing.meterStart = p.life + shield
		session.playing.rules = mods.lifeRules
		session.playing.recovery = Roguelike.Recovery.New()
		session.playing.shieldUp = shield > 0
		-- Shield+ adds 2: count down as lives go, so a part-used shield is right
		session.playing.shieldLeft = shield
		session.playing.maxHearts = p.maxLife
		Gameplay.batteryRules = battery_metrics(mods.lifeRules or RunState.SongLifeRules.battery)
		local r = Gameplay.batteryRules
		Trace(("[Roguelike] battery rules: keep a life at %s or better, mines %d, dropped holds %d, shield %d; the metric now reads %s"):format(
			r.MinScoreToKeepLife, r.MinesSubtractLives, r.LetGoSubtractLives, shield,
			tostring(THEME:GetMetric("LifeMeterBattery", "MinScoreToKeepLife"))))
	end
	local applied, by_run = {}, {}
	for m in ivalues(RUN_MODS) do
		local on = m.turn and (mods.turn == m.turn) or (not m.turn and mods[m.mod])
		if on and type(po[m.option]) ~= "function" then
			Trace(("[Roguelike] the engine has no %s option, skipped"):format(m.option))
		elseif on then
			session.playing.preferred.mods[m.option] = (po[m.option](po))
			po[m.option](po, m.value and mods[m.mod] or m.on)
			applied[#applied + 1] = m.option
			by_run[m.option] = true
		end
	end
	-- an aura (Curses.NodeAura): light mods for the whole song, added to
	-- the player's own, unless the run already set the option
	for m in ivalues(mods.aura and mods.aura.mods or {}) do
		local option, value = m[1], m[2]
		if by_run[option] then
		elseif type(po[option]) ~= "function" then
			Trace(("[Roguelike] aura %s: the engine has no %s option, skipped"):format(mods.aura.id, option))
		else
			-- on top of the player's own (their Mini, say)
			local own = (po[option](po)) or 0
			session.playing.preferred.mods[option] = own
			po[option](po, own + value)
			applied[#applied + 1] = ("%s %g (%s)"):format(option, own + value, mods.aura.name)
			by_run[option] = true
		end
	end
	-- the player's own No Mines, Little, No Holds and the like take notes
	-- out of the chart: off for run songs, and back after
	for option in ivalues(Roguelike.Setup.RunOffMods) do
		if not by_run[option] and po[option](po) then
			session.playing.preferred.mods[option] = true
			po[option](po, false)
			applied[#applied + 1] = "no " .. option
		end
	end
	-- the lens probe: with the mod probe's file in place, the Fantastic
	-- window is tightened and the song's offsets are logged
	if FILEMAN:DoesFileExist(PROBE_FILE) then
		local old, now = tighten_window(LENS_PROBE_SCALE)
		local add = PREFSMAN:GetPreference("TimingWindowAdd") or 0
		session.playing.lens = { old = old + add, now = now + add, maxW1 = 0, w2Inside = 0, w1 = 0 }
		Trace(("[Roguelike] lens probe: Fantastic window %.1f ms, now %.1f ms (both with the %.1f ms added)"):format(
			(old + add) * 1000, (now + add) * 1000, add * 1000))
	end

	-- the boss's attacks, planned from the seed and the song's length;
	-- the boss card reads the plan as the gameplay screen loads
	if session.playing.attackNode then
		local BossFight = Roguelike.BossFight
		-- attack lengths are in real seconds: the song's timing turns them
		-- into beats, and the song rate makes the music run faster
		local timing
		local td = song.GetTimingData and song:GetTimingData()
		if td and td.GetElapsedTimeFromBeat and td.GetBeatFromElapsedTime then
			local rate = mods.rate or 1
			timing = {
				toSeconds = function(beat) return td:GetElapsedTimeFromBeat(beat) / rate end,
				toBeat = function(seconds) return td:GetBeatFromElapsedTime(seconds * rate) end,
			}
		end
		local tweaks = BossFight.Tweaks(RunState.GetPlayer(session.run, session.pn))
		local plan = BossFight.Plan(session.run.seed, session.playing.attackNode, song:GetLastBeat(), timing, tweaks)
		-- the mod probe (docs/bosses-proposal.md): with this file in place,
		-- the song throws each untried engine mod in turn instead
		if FILEMAN:DoesFileExist(PROBE_FILE) then
			plan = BossFight.ProbePlan(song:GetLastBeat(), timing)
			Trace(("[Roguelike] mod probe: %d of %d mods fit this song"):format(#plan.attacks, #BossFight.Probe))
		end
		-- a boss's HP comes from the chart's tap count (docs/boss-hp.md), read
		-- the way Simply Love reads it (SL-Helpers.lua); guessed if it can't be
		local taps
		local okRadar, value = pcall(function()
			return steps:GetRadarValues(session.player):GetValue("RadarCategory_TapsAndHolds")
		end)
		if okRadar and type(value) == "number" and value > 0 then taps = value end
		session.playing.fight = BossFight.New(plan, taps)
		local fight = session.playing.fight
		if fight.hp then
			Trace(("[Roguelike] boss HP: %d (%s of the most damage %d); chart taps %s%s"):format(fight.hp,
				tostring(plan.hpShare), math.floor(BossFight.MostDamage(plan, taps)), okRadar and tostring(value) or "unreadable",
				fight.tapsGuessed and ", so guessed from the length" or ""))
		end
		local list = {}
		for a in ivalues(plan.attacks) do list[#list + 1] = ("%s %d-%d"):format(a.kind, a.start, a.stop) end
		Trace("[Roguelike] boss attacks (beats): " .. (#list > 0 and table.concat(list, ", ") or "none"))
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

-- During a Battery run song, the hearts meter (Roguelike/Hearts.lua)
-- replaces Simply Love's lifebar for this player. Not on Gauge, and not
-- when the player hides the lifebar.
Gameplay.ShowsHearts = function(player)
	local session = Roguelike.Game.Current
	if not (session and session.playing and session.player == player) then return false end
	if session.run.lifebar == "gauge" then return false end
	return not SL[ToEnumShortString(player)].ActiveModifiers.HideLifebar
end

-- The Gauge pressure tag under Simply Love's Standard lifebar, loaded from
-- PerPlayer/LifeMeter/default.lua (so it draws above the header), or nil:
-- not this player's run song, Battery, or Pressure I.
Gameplay.PressureTag = function(player)
	local session = Roguelike.Game.Current
	if not (session and session.playing and session.player == player) then return nil end
	local line = Roguelike.RunState.PressureTag(Roguelike.RunState.GetPlayer(session.run, session.pn))
	if not line then return nil end
	local ok, tag = pcall(LoadActor, "/" .. THEME:GetCurrentThemeDirectory() .. "BGAnimations/ScreenGameplay underlay/Roguelike/PressureTag.lua", session, line)
	if ok then return tag end
	Warn("Roguelike: the pressure tag didn't load: " .. tostring(tag))
	return nil
end

-- The song's place in the profile's scores for the chart, for the
-- results screen's NEW BEST (ResultsView.Best): { index, count, previous }
-- or nil for a guest or when the engine can't say. Read on the results
-- screen, after the engine has saved the score (as Simply Love's own
-- evaluation screen reads it).
Gameplay.PersonalBest = function(player)
	if not PROFILEMAN:IsPersistentProfile(player) then return nil end
	local ok, best = pcall(function()
		local pss = STATSMAN:GetCurStageStats():GetPlayerStageStats(player)
		local index = pss:GetPersonalHighScoreIndex()
		local song, steps = GAMESTATE:GetCurrentSong(), GAMESTATE:GetCurrentSteps(player)
		local scores = PROFILEMAN:GetProfile(player):GetHighScoreList(song, steps):GetHighScores()
		local previous
		-- the top score is this one: the old best is the next
		if index == 0 and scores[2] then previous = scores[2]:GetPercentDP() end
		return { index = index, count = #scores, previous = previous }
	end)
	if not ok or type(best) ~= "table" or type(best.index) ~= "number" then
		Trace("[Roguelike] personal best: couldn't read it" .. (ok and "" or (": " .. tostring(best))))
		return nil
	end
	Trace(("[Roguelike] personal best: this score is %s of %d saved for the chart%s"):format(
		best.index >= 0 and ("#" .. (best.index + 1)) or "not in the list", best.count,
		best.previous and (", the old best " .. ("%.2f%%"):format(best.previous * 100)) or ""))
	return best
end

-- Step 2.
Gameplay.SongStarted = function(session)
	local playing = session.playing
	if not playing or playing.started then return end
	playing.started = true

	restore_preferred(session)
	-- the meter is built: back to the default rules for anything after
	Gameplay.batteryRules = nil
	for level in ivalues(PER_SONG_LEVELS) do
		GAMESTATE:GetPlayerState(session.player):GetPlayerOptions(level):DisableTimingWindow("TimingWindow_W5")
	end

	-- Blackout: when Hidden comes on, in song seconds (the rate shortens
	-- real time, so the final seconds are counted at the song's speed)
	if playing.hiddenFinalSeconds then
		local song = GAMESTATE:GetCurrentSong()
		playing.blackoutAt = song:GetLastSecond() - playing.hiddenFinalSeconds * playing.rate
	end

	local screen = SCREENMAN:GetTopScreen()
	local meter = screen:GetLifeMeter(session.player)
	if playing.gauge then
		local g = playing.gauge
		local actor = screen:GetChild("Player" .. ToEnumShortString(session.player))
		local before = meter and meter.GetLife and meter:GetLife()
		if actor and actor.SetLife then actor:SetLife(g.start) else Warn("Roguelike: no player to set the gauge on") end
		local after = meter and meter.GetLife and meter:GetLife()
		g.level = after or g.start
		Trace(("[Roguelike] gauge song started: bar %s, after SetLife(%.3f) %s; the engine reads Miss %s, Decent %s, Fantastic %s"):format(
			tostring(before), g.start, tostring(after),
			tostring(THEME:GetMetric("LifeMeterBar", "LifePercentChangeMiss")),
			tostring(THEME:GetMetric("LifeMeterBar", "LifePercentChangeW4")),
			tostring(THEME:GetMetric("LifeMeterBar", "LifePercentChangeW1"))))
		if meter and meter.GetLivesLeft then Warn("Roguelike: a Gauge song got a battery") end
	elseif meter and meter.GetLivesLeft then
		meter:ChangeLives((playing.meterStart or playing.startLives) - meter:GetLivesLeft())
		playing.lives = meter:GetLivesLeft()
		Trace(("[Roguelike] battery song started: %d lives on the meter (%d hearts, shield %d)"):format(
			playing.lives, playing.startLives, playing.shield or 0))
	else
		Warn("Roguelike: the life meter isn't a battery")
	end
end

-- What reads as 1x for this kind of speed mod (Throwback): XMod 1, a
-- CMod of the BPM playing now, an MMod of the song's top BPM.
local one_x = function(kind)
	if kind == "XMod" then return 1 end
	local bpm = GAMESTATE:GetSongPosition():GetCurBPS() * 60
	if kind == "MMod" then
		local song = GAMESTATE:GetCurrentSong()
		local shown = song and song:GetDisplayBpms()
		if shown and shown[2] and shown[2] > 0 then bpm = shown[2] end
	end
	return math.max(1, math.floor(bpm + 0.5))
end

-- mods: what to set (default the attack's own; a turn attack's current
-- state, from BossFight.ModsAt)
local start_attack = function(po, attack, mods)
	attack.saved = {}
	for m in ivalues(mods or ATTACK_MODS[attack.kind]) do
		local option, value = m[1], m[2]
		if option ~= "speed" and type(po[option]) ~= "function" then
			-- the engine has no such option (the mod probe finds these)
			Trace(("[Roguelike] attack %s: the engine has no %s option, skipped"):format(attack.kind, option))
		elseif option == "speed" then
			-- the player's speed mod: the first kind that's set
			for kind in ivalues(SPEED_MODS) do
				local own = (po[kind](po))
				if own then
					local to = value == "1x" and one_x(kind) or own * (1 + value * Roguelike.BossFight.SpeedChange)
					attack.saved[kind] = own
					po[kind](po, to, ease(own, to))
					break
				end
			end
		else
			local own = (po[option](po)) or 0
			attack.saved[option] = own
			if value == "flip" then value = own >= 0.5 and 0 or 1 end
			po[option](po, value, ease(own, value))
		end
	end
end

local end_attack = function(po, attack)
	for option, own in pairs(attack.saved or {}) do
		local now = (po[option](po)) or own
		po[option](po, own, ease(now, own))
	end
end

-- Every frame during the song, from the gameplay underlay: Blackout and
-- boss attacks. Events for the boss card go out as RoguelikeBoss messages.
Gameplay.Update = function(session)
	local playing = session.playing
	if not (playing and playing.started) then return end
	local position = GAMESTATE:GetSongPosition()
	-- the Current level eases toward the Song level
	local po = GAMESTATE:GetPlayerState(session.player):GetPlayerOptions("ModsLevel_Song")

	if playing.blackoutAt and position:GetMusicSeconds() >= playing.blackoutAt then
		playing.blackoutAt = nil
		playing.blackoutOn = true
		po:Hidden(1, 2)
		Trace(("[Roguelike] Blackout: Hidden on at %.1f s"):format(position:GetMusicSeconds()))
	end

	local fight = playing.fight
	if not fight then return end
	local BossFight = Roguelike.BossFight
	local beat = position:GetSongBeat()
	playing.others = BossFight.OtherEffects(playing.mods, playing.blackoutOn)
	if not playing.fightLogged then
		playing.fightLogged = true
		Trace(("[Roguelike] boss fight running: beat %.1f, %d attacks planned"):format(beat, #fight.plan.attacks))
	end
	local check = playing.check
	if check and position:GetMusicSeconds() >= check.at then
		playing.check = nil
		local cur = GAMESTATE:GetPlayerState(session.player):GetPlayerOptions("ModsLevel_Current")
		if type(po[check.option]) == "function" then
			Trace(("[Roguelike] boss attack check: %s %s on the Song level, %s on the Current level"):format(
				check.option, tostring((po[check.option](po))), tostring((cur[check.option](cur)))))
		end
	end
	-- turn attacks (Mirror Twins): swap to the other state each measure
	for a in ivalues(fight.active) do
		local turn = BossFight.TurnOf(a, beat)
		if turn and a.turn and turn ~= a.turn then
			end_attack(po, a)
			a.turn = turn
			start_attack(po, a, BossFight.ModsAt(a, beat))
		end
	end
	for e in ivalues(BossFight.Update(fight, beat, playing.others)) do
		local kind = e.attack and e.attack.kind
		if e.type == "start" then
			e.attack.turn = BossFight.TurnOf(e.attack, beat)
			start_attack(po, e.attack, BossFight.ModsAt(e.attack, beat))
			local first = ATTACK_MODS[e.attack.kind][1]
			first = first and first[1]
			-- fight attacks set no mods, so there's nothing to check
			if first and first ~= "speed" then playing.check = { at = position:GetMusicSeconds() + 1, option = first } end
		elseif e.type == "end" then end_attack(po, e.attack) end
		if e.type == "hit" then
			Trace(("[Roguelike] boss hit for %d%s at beat %.1f: %d of %d HP dealt"):format(e.amount,
				e.parry and " (parry)" or "", beat, fight.damage, fight.hp))
		elseif e.type == "ko" or e.type == "enrage" then
			Trace(("[Roguelike] boss %s at beat %.1f"):format(e.type == "ko" and "knocked out" or "enraged", beat))
		elseif e.type ~= "warn" then
			Trace(("[Roguelike] boss attack %s: %s at beat %.1f%s%s"):format(e.type, tostring(kind), beat,
				(e.attack.cut or 0) > 0 and (", the meter cut " .. e.attack.cut .. "%") or "",
				e.parried and ", parried" or ""))
		end
		MESSAGEMAN:Broadcast("RoguelikeBoss", { event = e.type, kind = kind, ready = e.ready,
			cut = e.attack and e.attack.cut, amount = e.amount, parry = e.parry, parried = e.parried })
	end
end

-- From JudgmentMessageCommand: taps fill or drain the boss's counter
-- meter, and on Battery every judgment counts toward a heart back.
Gameplay.Judgment = function(session, params)
	local playing = session.playing
	if not (playing and playing.started and params.Player == session.player) then return end
	local kind
	if params.HoldNoteScore then
		kind = ToEnumShortString(params.HoldNoteScore)
	elseif params.TapNoteScore then
		kind = ToEnumShortString(params.TapNoteScore)
		-- the lens probe: where Fantastics and Excellents landed
		local lens, offset = playing.lens, tonumber(params.TapNoteOffset)
		if lens and offset then
			offset = math.abs(offset)
			if kind == "W1" then
				lens.w1 = lens.w1 + 1
				if offset > lens.maxW1 then lens.maxW1 = offset end
			elseif kind == "W2" and offset <= lens.old then
				lens.w2Inside = lens.w2Inside + 1
			end
		end
		if playing.fight then
			local _, healed = Roguelike.BossFight.Judge(playing.fight, kind)
			-- Siphon: a Miss healed the boss
			if healed and healed > 0 then
				Trace(("[Roguelike] boss healed %d by Siphon: %d of %d HP dealt"):format(healed, playing.fight.damage, playing.fight.hp))
				MESSAGEMAN:Broadcast("RoguelikeBoss", { event = "heal", amount = healed })
			end
		end
	end

	local recovery = playing.recovery
	if not (recovery and kind) then return end
	local meter = SCREENMAN:GetTopScreen():GetLifeMeter(session.player)
	if not (meter and meter.GetLivesLeft) then return end
	local spare = playing.shieldLeft or (playing.shieldUp and (playing.shield or 0)) or 0
	local room = meter:GetLivesLeft() - spare < playing.maxHearts
	local got = Roguelike.Recovery.Judge(recovery, kind, playing.rules, room)
	if got > 0 then
		meter:ChangeLives(got)
		playing.lives = meter:GetLivesLeft()
		Trace(("[Roguelike] heart won back: the meter now has %d lives (%d won back this song)"):format(playing.lives, recovery.earned))
	end
	MESSAGEMAN:Broadcast("RoguelikeRecovery", { fill = Roguelike.Recovery.Fill(recovery), healed = got > 0 })
end

-- Step 3. params from LifeChangedMessageCommand.
Gameplay.LifeChanged = function(session, params)
	local playing = session.playing
	if not (playing and playing.started and params.Player == session.player) then return end
	local meter = params.LifeMeter
	if playing.gauge then
		if meter and meter.GetLife then playing.gauge.level = meter:GetLife() end
	elseif meter and meter.GetLivesLeft then
		local now = meter:GetLivesLeft()
		-- the shield's spare life is the first to go
		if playing.lives and now < playing.lives then
			playing.shieldLeft = math.max(0, (playing.shieldLeft or 0) - (playing.lives - now))
			playing.shieldUp = playing.shieldLeft > 0
		end
		playing.lives = now
	end
	Gameplay.Lifeline(session, meter)
end

-- Lifeline (Powerups.LifelineFor): once a song, falling low heals right
-- away. Gauge: below its line, Player:SetLife raises the bar. Battery:
-- down to the last heart (the shield's spare lives don't count),
-- LifeMeterBattery:ChangeLives adds hearts, up to max. Not yet confirmed
-- in the game: "[Roguelike] Lifeline" lines show the meter before and
-- after.
Gameplay.Lifeline = function(session, meter)
	local playing = session.playing
	local lifeline = playing.mods and playing.mods.lifeline
	if not lifeline or playing.lifeline or not meter then return end
	local healed
	if playing.gauge and meter.GetLife then
		local level = meter:GetLife()
		local max_life = playing.gauge.maxLife
		local units = level * max_life
		if level <= 0 or units >= lifeline.below then return end
		playing.lifeline = 0
		local to = math.min(1, (units + lifeline.heal) / max_life)
		local actor = SCREENMAN:GetTopScreen():GetChild("Player" .. ToEnumShortString(session.player))
		if actor and actor.SetLife then actor:SetLife(to) end
		local after = meter:GetLife()
		playing.gauge.level = after
		healed = math.floor((after - level) * max_life + 0.5)
		Trace(("[Roguelike] Lifeline: the bar was %.3f (%d units, line %d), SetLife(%.3f), now %.3f"):format(
			level, math.floor(units), lifeline.below, to, after))
	elseif not playing.gauge and meter.GetLivesLeft then
		local now = meter:GetLivesLeft()
		local real = now - (playing.shieldLeft or 0)
		if now <= 0 or real > 1 then return end
		playing.lifeline = 0
		local got = math.min(lifeline.heal, (playing.maxHearts or real) - real)
		if got <= 0 then return end
		meter:ChangeLives(got)
		playing.lives = meter:GetLivesLeft()
		healed = playing.lives - now
		Trace(("[Roguelike] Lifeline: %d lives (%d hearts), ChangeLives(%d), now %d"):format(now, real, got, playing.lives))
	else
		return
	end
	playing.lifeline = math.max(0, healed or 0)
	if playing.lifeline > 0 then
		Roguelike.Game.Sound.Play("heal")
		MESSAGEMAN:Broadcast("RoguelikeLifeline", { player = session.player, amount = playing.lifeline })
	end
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
		attacks = playing.fight and playing.fight.landed or 0,
		charged = playing.fight and playing.fight.charged or 0,
		knockout = playing.fight and playing.fight.ko and true or nil,
		parried = playing.fight and playing.fight.parried,
		attackLog = playing.fight and Roguelike.BossFight.AttackLog(playing.fight) or nil,
		failed = pss:GetFailed(),
		lives = playing.lives,
		startLives = playing.startLives,
		shield = playing.shield,
		shieldUp = playing.shieldUp,
		shieldLeft = playing.shieldLeft,
		recovered = playing.recovery and playing.recovery.earned or 0,
		lifeline = playing.lifeline,
		rules = playing.rules,
		meter = playing.meter,
		gauge = playing.gauge and { level = pss:GetCurrentLife() or playing.gauge.level, maxLife = playing.gauge.maxLife } or nil,
	})
	if playing.gauge then
		Trace(("[Roguelike] gauge song ended: the bar reads %s (last seen %.3f), failed %s: %d of %d units"):format(
			tostring(pss:GetCurrentLife()), playing.gauge.level, tostring(pss:GetFailed()), result.life, playing.gauge.maxLife))
	end
	if playing.recovery then
		local r = playing.recovery
		Trace(("[Roguelike] winning hearts back: best streak %d of %d points, %d won back, %d at the end"):format(
			r.best or 0, Roguelike.Recovery.Goal, r.earned, r.points))
	end
	if note then Warn("Roguelike: " .. note) end
	local lens = playing.lens
	if lens then
		local verdict
		if lens.w1 == 0 then
			verdict = "no Fantastics, so it can't tell"
		elseif lens.maxW1 <= lens.now + 0.0005 and lens.w2Inside > 0 then
			verdict = "the tighter window took effect"
		elseif lens.maxW1 > lens.now + 0.0005 then
			verdict = "a Fantastic landed outside the tighter window, so the engine kept the old one"
		else
			verdict = "no Excellent landed inside the old window, so it can't tell yet"
		end
		Trace(("[Roguelike] lens probe: %d Fantastics, the widest %.1f ms; %d Excellents inside the old %.1f ms window: %s"):format(
			lens.w1, lens.maxW1 * 1000, lens.w2Inside, lens.old * 1000, verdict))
	end
	-- for tuning boss HP (tools/sim/bosshp.lua): how much harder attacks
	-- make the chart, and how the fight went
	local fight = playing.fight
	if fight then
		local line = function(t)
			local n = 0
			for _, k in ipairs({ "W1", "W2", "W3", "W4", "W5", "Miss" }) do n = n + (t[k] or 0) end
			return ("%d taps (W1 %d, W2 %d, W3 %d, W4 %d, W5 %d, Miss %d)"):format(n, t.W1 or 0, t.W2 or 0,
				t.W3 or 0, t.W4 or 0, t.W5 or 0, t.Miss or 0)
		end
		Trace("[Roguelike] attack log: during attacks " .. line(fight.inside) .. "; outside " .. line(fight.outside))
		-- each attack: kind, paired, taps, Fantastics, Greats or worse, Misses
		local each = {}
		for a in ivalues(Roguelike.BossFight.AttackLog(fight)) do
			each[#each + 1] = ("%s%s %d/%d/%d/%d%s"):format(a.kind, a.paired and "(pair)" or "", a.taps, a.w1, a.off, a.miss,
				a.clean and "" or " missed")
		end
		if #each > 0 then Trace("[Roguelike] each attack (taps/Fantastic/Great or worse/Miss): " .. table.concat(each, ", ")) end
		if fight.hp then
			Trace(("[Roguelike] boss HP log: %d of %d dealt, %d of %d attacks parried, %s"):format(fight.damage, fight.hp,
				fight.parried, fight.landed, fight.ko and ("knocked out at beat " .. math.floor(fight.ko)) or "not knocked out"))
		end
	end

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
	Gameplay.RestoreGauge()
	Gameplay.RestoreWindow()
	Gameplay.batteryRules = nil
	if session then restore_rate(session) end
	local playing = session and session.playing
	if not playing then
		if session then clear_song_levels(session) end
		return nil
	end
	restore_preferred(session)
	clear_song_levels(session)
	if playing.started and STATSMAN:GetCurStageStats():GetPlayerStageStats(session.player):GetFailed() then
		return Gameplay.SongEnded(session)
	end
	session.playing = nil
	return nil
end

Roguelike.Game.Gameplay = Gameplay
