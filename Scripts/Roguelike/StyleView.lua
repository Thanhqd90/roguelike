-- -----------------------------------------------------------------------
-- Roguelike: the main menu, the first screen after the title menu's Play
-- and profile select (docs/start-flow.md). Everything a player does with
-- their profile starts here. (The screen is still ScreenRoguelikeStyle:
-- it began as the style screen that asked Roguelike or Song Path.)
--
-- Rows, top to bottom:
--   continue      only when the profile has a saved run that isn't over;
--                 Start continues it, whatever its style
--   full          Roguelike: run setup for a full run
--   songs         Song Path: run setup for just the songs (rules "songs")
--   daily         today's daily run (Daily.lua), started right away at the
--                 band last used
--   achievements  the achievements screen
--   collection    the collection screen
--   mods          Simply Love's options screen (speed mod, noteskin...)
--   profile       back to profile select; only when the screen allows it
--
-- The cursor starts on Continue when there is a saved run, else on the
-- style picked last. Back asks first; a second Back leaves for the title
-- menu.
--
-- The screen passes each button press to StyleView.Input and draws the
-- view; Input returns what to do when the screen has to act, otherwise
-- nil.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local StyleView = {}

StyleView.Styles = { "full", "songs" }

local DOT = "\194\183"

StyleView.Text = {
	full = {
		name = "Roguelike",
		line = "Shops, power-ups, curses and levels, and bosses that attack mid-song.",
		short = "Shops, power-ups and bosses",
	},
	songs = {
		name = "Song Path",
		line = "Just the songs: pick your way through stages and bosses. No shops or effects.",
		short = "Just the songs",
	},
}

-- options.saved     the profile's saved run, or nil
-- options.pn        the run's player key, such as "P1"
-- options.last      the style picked last, "full" or "songs"; default full
-- options.message   a line to show when the screen opens, or nil
-- options.warn      true when message is a warning
-- options.daily     today's daily: { key, label ("Dec 24"), first = true if
--                   today's counted try is unused, guest }, or nil for no row
-- options.counts    { achievements = "4 of 16 earned", collection = "28 of
--                   58 seen" } for those rows' values
-- options.mods      a few words for the Mods row, such as "M650 · cel"
-- options.profile   the profile's name, when Switch profile is offered
StyleView.New = function(options)
	local saved = options.saved
	if saved and saved.players[options.pn] == nil then saved = nil end
	if saved and saved.players[options.pn].outcome then saved = nil end
	local view = {
		saved = saved,
		pn = options.pn,
		daily = options.daily,
		counts = options.counts or {},
		mods = options.mods,
		profile = options.profile,
		confirm = nil,
		message = options.message,
		warn = options.warn or false,
		index = 1,
	}
	if not saved then
		for i, row in ipairs(StyleView.Rows(view)) do
			if row == (options.last == "songs" and "songs" or "full") then view.index = i end
		end
	end
	return view
end

StyleView.Rows = function(view)
	local rows = {}
	if view.saved then rows[#rows + 1] = "continue" end
	for _, style in ipairs(StyleView.Styles) do rows[#rows + 1] = style end
	if view.daily then rows[#rows + 1] = "daily" end
	rows[#rows + 1] = "achievements"
	rows[#rows + 1] = "collection"
	rows[#rows + 1] = "mods"
	if view.profile then rows[#rows + 1] = "profile" end
	return rows
end

-- What row i shows: { id, label, value, desc, selected }
StyleView.Row = function(view, i)
	local id = StyleView.Rows(view)[i]
	if not id then return nil end
	local out = { id = id, selected = view.index == i }
	if id == "continue" then
		local Setup = Roguelike.Setup
		local s = Setup.SavedSummary({ saved = view.saved, pn = view.pn })
		out.label = "Continue"
		out.value = ("%s %s %s %s Stage %d"):format(
			Setup.RulesNames[s.songsOnly and "songs" or "full"], DOT, s.mode, DOT,
			s.stages and math.min(s.stage + 1, s.stages) or (s.stage + 1))
			.. (s.stages and (" of " .. s.stages) or "")
		out.desc = s.songsOnly and s.life or (s.life .. " " .. DOT .. " " .. s.coins .. (s.coins == 1 and " coin" or " coins"))
		if s.interrupted then out.desc = out.desc .. " " .. DOT .. " song restarts" end
	elseif id == "full" or id == "songs" then
		out.label = StyleView.Text[id].name
		out.value = ""
		out.desc = StyleView.Text[id].line
	elseif id == "daily" then
		local d = view.daily
		out.label = "Daily run"
		out.value = (d.label or d.key) .. " " .. DOT .. " Quick"
		out.desc = d.guest and "Guests play for practice" or (d.first and "First try counts" or "Played today: practice")
	elseif id == "achievements" then
		out.label, out.value, out.desc = "Achievements", view.counts.achievements or "", "Goals, lifetime totals, titles"
	elseif id == "collection" then
		out.label, out.value, out.desc = "Collection", view.counts.collection or "", "Everything you've met"
	elseif id == "mods" then
		out.label, out.value, out.desc = "Mods", view.mods or "", "Speed, noteskin, Mini and more"
	elseif id == "profile" then
		out.label, out.value, out.desc = "Switch profile", view.profile or "", "Play as someone else"
	end
	return out
end

-- The help for the highlighted row: heading, text, a tip or nil, and
-- true when the tip is a warning (a new run would replace the saved one).
StyleView.Help = function(view)
	local id = StyleView.Rows(view)[view.index]
	if view.saved and (id == "full" or id == "songs" or id == "daily") then
		local heading, text = StyleView.HelpFor(view, id)
		return heading, text, "Starting a new run replaces your saved run.", true
	end
	return StyleView.HelpFor(view, id)
end

StyleView.HelpFor = function(view, id)
	if id == "continue" then
		return "CONTINUE", "Pick up your saved run where you left it.",
			"A song you left partway restarts, and costs hearts."
	elseif id == "full" then
		return "ROGUELIKE", StyleView.Text.full.line .. " Next: pick how long a run is, the difficulty and the songs.",
			"Win to unlock heat levels and more power-ups."
	elseif id == "songs" then
		return "SONG PATH", StyleView.Text.songs.line .. " Next: pick how long a run is, the difficulty and the songs.",
			"Song Path has achievements of its own."
	elseif id == "daily" then
		return "DAILY RUN", "Today's Quick run, the same for everyone: the starter list, Gauge and fixed rules, at the difficulty you last played.",
			"Friends on the same difficulty play the exact same songs."
	elseif id == "achievements" then
		return "ACHIEVEMENTS", "Goals for Roguelike and Song Path runs, lifetime totals that grow with every song, and the titles they earn.",
			"Wear a title from there: it shows on your runs."
	elseif id == "collection" then
		return "COLLECTION", "Every power-up, boss, event and curse you've come across, and how often.", nil
	elseif id == "mods" then
		return "MODS", "Set your scroll speed, noteskin, Mini and the rest. During a run, press Start again just after picking a song to change them.", nil
	elseif id == "profile" then
		return "SWITCH PROFILE", "Back to profile select, to play as someone else.", nil
	end
	return "", "", nil
end

-- The options for today's daily run (for Session.New), at the band of the
-- player's last new run, { floor, ceiling }, or Setup's default band when
-- there's none. counts: charts per meter in the starter list. Returns the
-- options, or nil and a reason when the band has too few charts.
StyleView.DailyRun = function(view, band, counts)
	local Setup = Roguelike.Setup
	local s = Setup.New({ counts = counts, floor = band and band.floor, ceiling = band and band.ceiling })
	local lo, hi = Setup.Band(s)
	local n = Setup.BandCount(s)
	if n < Setup.MinCharts then
		return nil, ("The daily needs %d charts at meters %s in the starter list, and there are %d. Start a run at another difficulty first: the daily uses the last one."):format(
			Setup.MinCharts, Setup.BandLabel(s), n)
	end
	return Roguelike.Daily.Options(view.daily.key, view.daily.first, lo, hi)
end

-- button: "Up", "Down", "Left", "Right", "Start" or "Back". Returns
--   { go = "continue" }               continue the saved run
--   { go = "setup", rules = style }   run setup for "full" or "songs"
--   { go = "daily" }                  start today's daily run
--   { go = "achievements" }, { go = "collection" }, { go = "mods" },
--   { go = "profile" }                open that screen
--   { go = "leave" }                  back to the title menu
-- otherwise nil. A new run or the daily replaces a saved run without
-- asking: the menu says so while one of them is highlighted.
StyleView.Input = function(view, button)
	local rows = StyleView.Rows(view)
	if button == "Back" then
		if view.confirm == "back" then
			view.confirm = nil
			return { go = "leave" }
		end
		view.confirm = "back"
		view.message, view.warn = "Press Back again to go back to the title menu.", false
		return nil
	end

	if button == "Up" or button == "Down" then
		local delta = button == "Up" and -1 or 1
		view.index = (view.index - 1 + delta) % #rows + 1
		view.confirm, view.message = nil, nil
	elseif button == "Start" then
		local row = rows[view.index]
		view.confirm = nil
		if row == "continue" then return { go = "continue" } end
		if row == "full" or row == "songs" then return { go = "setup", rules = row } end
		return { go = row }
	else
		-- Left and Right do nothing, but cancel a waiting second press
		if view.confirm then view.confirm, view.message = nil, nil end
	end
	return nil
end

Roguelike.StyleView = StyleView
return StyleView
