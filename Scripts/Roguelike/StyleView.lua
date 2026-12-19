-- -----------------------------------------------------------------------
-- Roguelike: the style screen, the first screen after picking Roguelike
-- in Select Mode. It asks what kind of run to play before run setup shows
-- that run's options.
--
-- Rows, top to bottom:
--   continue   only when the profile has a saved run that isn't over;
--              Start continues it, whatever its style
--   full       Roguelike: shops, power-ups, curses, levels and bosses that
--              attack mid-song
--   songs      Song Path: just the songs (internally rules "songs")
--
-- Start on a style opens run setup for it. The cursor starts on Continue
-- when there is a saved run, else on the style picked last. Back asks
-- first; a second Back leaves for Select Mode.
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

StyleView.Text = {
	full = {
		name = "Roguelike",
		line = "Shops, power-ups, curses and levels, and bosses that attack mid-song.",
	},
	songs = {
		name = "Song Path",
		line = "Just the songs: pick your way through stages and bosses. No shops or effects.",
	},
}

-- options.saved    the profile's saved run, or nil
-- options.pn       the run's player key, such as "P1"
-- options.last     the style picked last, "full" or "songs"; default full
-- options.message  a line to show when the screen opens, or nil
-- options.warn     true when message is a warning
StyleView.New = function(options)
	local saved = options.saved
	if saved and saved.players[options.pn] == nil then saved = nil end
	if saved and saved.players[options.pn].outcome then saved = nil end
	local view = {
		saved = saved,
		pn = options.pn,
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
	return rows
end

-- What row i shows: { id, label, value, desc, selected }
--   continue: value is the saved run in a few words, desc its life
--   a style:  value is empty, desc says what it is
StyleView.Row = function(view, i)
	local id = StyleView.Rows(view)[i]
	if not id then return nil end
	local out = { id = id, selected = view.index == i }
	if id == "continue" then
		local Setup = Roguelike.Setup
		local s = Setup.SavedSummary({ saved = view.saved, pn = view.pn })
		out.label = "Continue"
		out.value = ("%s \194\183 %s \194\183 Stage %d of %d"):format(
			Setup.RulesNames[s.songsOnly and "songs" or "full"], s.mode,
			math.min(s.stage + 1, s.stages), s.stages)
		out.desc = s.songsOnly and s.life or (s.life .. " \194\183 " .. s.coins .. (s.coins == 1 and " coin" or " coins"))
		if s.interrupted then out.desc = out.desc .. " \194\183 song restarts" end
	else
		out.label = StyleView.Text[id].name
		out.value = ""
		out.desc = StyleView.Text[id].line
	end
	return out
end

-- button: "Up", "Down", "Left", "Right", "Start" or "Back". Returns
--   { go = "continue" }               continue the saved run
--   { go = "setup", rules = style }   run setup for "full" or "songs"
--   { go = "leave" }                  back to Select Mode
-- otherwise nil.
StyleView.Input = function(view, button)
	local rows = StyleView.Rows(view)
	if button == "Back" then
		if view.confirm == "back" then
			view.confirm = nil
			return { go = "leave" }
		end
		view.confirm = "back"
		view.message, view.warn = "Press Back again to go back to Select Mode.", false
		return nil
	end
	-- any other button cancels a Back waiting for its second press
	if view.confirm == "back" then view.confirm, view.message = nil, nil end

	if button == "Up" or button == "Down" or button == "Left" or button == "Right" then
		local delta = (button == "Up" or button == "Left") and -1 or 1
		view.index = (view.index - 1 + delta) % #rows + 1
		view.message = nil
	elseif button == "Start" then
		local row = rows[view.index]
		if row == "continue" then return { go = "continue" } end
		return { go = "setup", rules = row }
	end
	return nil
end

Roguelike.StyleView = StyleView
return StyleView
