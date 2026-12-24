-- -----------------------------------------------------------------------
-- Roguelike: the main menu, the first screen after the title menu's Play
-- and profile select (docs/start-flow.md). Continue a saved run, set up a
-- Roguelike or Song Path run, play today's daily, or open achievements,
-- the collection, mods or profile select. The menu's logic is
-- Scripts/Roguelike/StyleView.lua; this file draws it and passes it the
-- player's button presses. (The screen keeps its first name,
-- ScreenRoguelikeStyle.)
--
-- Backing out of a run's song, or quitting from the map, comes back here,
-- so this screen also settles that song first.
-- -----------------------------------------------------------------------

local View, Setup = Roguelike.StyleView, Roguelike.Setup
local Game = Roguelike.Game
local UI = Game.UI
local C = UI.C
local Folders, Daily = Roguelike.Folders, Roguelike.Daily

local player = Game.Session.Player()
local pn = Game.Session.Key(player)
local guest = not PROFILEMAN:IsPersistentProfile(player)

-- a run's song left by backing out: finish it if it was failed, otherwise
-- leave it interrupted (Continue restarts it for 2 hearts)
local message, warn = nil, false
if Game.Current then
	Game.Gameplay.Settle(Game.Current)
	Game.Current.inSong = nil
	-- a run's song given up by holding Start (see Gameplay.SongEnded)
	if Game.Current.gaveUp then
		Game.Current.gaveUp = nil
		message, warn = "You gave up the song. Continue restarts it for 2 hearts.", true
	end
end
-- back from the options screen: put Simply Love's settings back
if Game.Options.Close() then Game.Options.SaveToProfile(player) end
-- run setup starts from scratch each time a style is picked here
Game.SetupKept = nil

local progress = Game.SaveFile.Progress(player)
local today = Daily.Key(Year(), MonthOfYear() + 1, DayOfMonth())

local mods_line = function()
	local lines = Game.Options.Lines(player)
	return (lines[1] and lines[1][2] or "") .. (lines[3] and (" \194\183 " .. lines[3][2]) or "")
end

local seen, total = Roguelike.Collection.Count(progress)
local profile_name = guest and "guest" or PROFILEMAN:GetPlayerName(player)

-- a guest's run isn't saved, so theirs is the one in memory
local saved = Game.SaveFile.Read(player) or (guest and Game.Current and Game.Current.run) or nil
local view = View.New({
	saved = saved, pn = pn, last = Game.Session.Style(), message = message, warn = warn,
	daily = { key = today, label = Daily.Label(today), first = not guest and Daily.FirstTry(progress, today), guest = guest },
	counts = {
		achievements = guest and "Guests don't earn them"
			or ("%d of %d earned"):format(Roguelike.Achievements.EarnedCount(progress), Roguelike.Achievements.Goals),
		collection = guest and "Guests don't keep one" or ("%d of %d seen"):format(seen, total),
	},
	mods = mods_line(),
	profile = ThemePrefs.Get("AllowScreenSelectProfile") and profile_name or nil,
})

local blocked = Game.Session.Blocked()

local MAX_ROWS = 8
local ROW_TOP, ROW_H, ROW_GAP = 122, 50, 5
local ROW_X, ROW_W = 40, 748
local row_y = function(i) return ROW_TOP + (i - 1) * (ROW_H + ROW_GAP) end

-- -----------------------------------------------------------------------
-- acting on the menu

local refresh = function() MESSAGEMAN:Broadcast("RoguelikeStyleRefresh") end
-- Simply Love's names to the run's 8-bit sounds
local SOUND_NAMES = { start = "select", invalid = "deny" }
local play = function(name) Game.Sound.Play(SOUND_NAMES[name] or name) end
local leaving = false

local refuse = function(reason)
	play("invalid")
	view.message, view.warn = reason, true
end

local go = function(screen_name)
	play("start")
	leaving = true
	SCREENMAN:GetTopScreen():SetNextScreenName(screen_name):StartTransitioningScreen("SM_GoToNextScreen")
end

local act = function(action)
	local screen = SCREENMAN:GetTopScreen()
	if action.go == "leave" then
		play("back")
		leaving = true
		screen:StartTransitioningScreen("SM_GoToPrevScreen")
		return
	end

	-- screens that don't start a run
	if action.go == "achievements" or action.go == "collection" then
		-- the collection words hearts the way the last run's lifebar does
		Game.CollectionLifebar = saved and saved.lifebar or "gauge"
		go(action.go == "achievements" and "ScreenRoguelikeAchievements" or "ScreenRoguelikeCollection")
		return
	end
	if action.go == "profile" then
		go("ScreenSelectProfile")
		return
	end
	if action.go == "mods" then
		-- a chart from the player's songs, in the last band, for the
		-- options screen's preview
		local pool = Game.Songs.Cached(Folders.Spec(Game.Session.Folders(), Game.Songs.Installed()))
		local band = Game.SaveFile.Band(player)
		local done, why = Game.Options.Open(player, pool, band and band.floor or Setup.DefaultFloor, "ScreenRoguelikeStyle")
		if not done then refuse(why) return end
		go("ScreenPlayerOptions")
		return
	end

	if blocked then refuse(blocked) return end

	if action.go == "setup" then
		Game.SetupStyle = action.rules
		Game.Session.SetStyle(action.rules)
		go("ScreenRoguelikeSetup")
		return
	end
	if action.go == "continue" then
		local pool = Game.Songs.Cached(Folders.RunSpec(view.saved))
		local session, reason = Game.Session.Continue(view.saved, pool)
		if not session then refuse(reason) return end
		go("ScreenRoguelikeMap")
		return
	end
	if action.go == "daily" then
		-- the daily draws from the starter list, whatever folders are picked
		local spec = Folders.Spec(Folders.Default(), Game.Songs.Installed())
		local pool = Game.Songs.Cached(spec)
		if #pool == 0 then
			refuse("The daily plays the starter list: install the Club Fantastic Season 1 and 2 packs.")
			return
		end
		local options, why = View.DailyRun(view, Game.SaveFile.Band(player), Roguelike.SongPool.CountByMeter(pool))
		if not options then refuse(why) return end
		options.spec = spec
		local session, reason = Game.Session.New(options, pool)
		if not session then refuse(reason) return end
		go("ScreenRoguelikeMap")
	end
end

local BUTTONS = {
	MenuUp = "Up", MenuDown = "Down", MenuLeft = "Left", MenuRight = "Right",
	Start = "Start", Back = "Back",
}

local input = function(event)
	if leaving or event.type == "InputEventType_Release" then return false end
	if not event.PlayerNumber or event.PlayerNumber ~= player then return false end
	local button = BUTTONS[event.GameButton]
	if not button then return false end
	-- holding a direction repeats it; Start and Back don't repeat
	if event.type == "InputEventType_Repeat" and (button == "Start" or button == "Back") then return false end

	local before = view.message
	local action = View.Input(view, button)
	if action then
		act(action)
	else
		Game.Sound.Menu(view, button, nil, before)
	end
	refresh()
	return false
end

local default_message = function()
	if blocked then return blocked, true end
	if guest then return "Playing as a guest: runs and progress aren't saved.", true end
	if view.saved then return "You have a run in progress: Continue picks it up.", false end
	return "New here? Pick Roguelike, then a Quick run.", false
end

-- -----------------------------------------------------------------------
-- actors

local t = Def.ActorFrame{
	OnCommand = function(self)
		-- which build this is, for bug reports
		Trace("[Roguelike] " .. Roguelike.Version.name .. " (" .. Roguelike.Version.number .. ")")
		SCREENMAN:GetTopScreen():AddInputCallback(input)
		for p in ivalues(PlayerNumber) do SCREENMAN:set_input_redirected(p, true) end
		refresh()
	end,
	OffCommand = function(self)
		for p in ivalues(PlayerNumber) do SCREENMAN:set_input_redirected(p, false) end
	end,
	Def.Quad{ InitCommand = function(self) self:FullScreen():diffuse(C.bg) end },
}

t[#t + 1] = UI.TopBar({
	title = "ROGUELIKE",
	subtitleX = 236,
	-- Roguelike: the profile's worn title after its name (Titles.lua)
	subtitle = Roguelike.Titles.Append((player == PLAYER_1 and "Player 1" or "Player 2") .. " \194\183 " .. profile_name,
		not guest and progress or nil),
})

t[#t + 1] = UI.Text{ font = "heading", size = 12, x = 36, y = 107, color = C.muted, text = "MAIN MENU" }

-- the rows: the label and its value on top, a line under them
for i = 1, MAX_ROWS do
	local y = row_y(i)
	t[#t + 1] = Def.ActorFrame{
		Name = "Row" .. i,
		RoguelikeStyleRefreshMessageCommand = function(self)
			local r = View.Row(view, i)
			self:visible(r ~= nil)
			if not r then return end
			local sel = r.selected
			UI.ColorPanel(self:GetChild("Panel"), sel and C.goldFill or C.panel, sel and C.gold or nil)
			self:GetChild("Label"):settext(r.label):diffuse(sel and C.gold or (r.id == "continue" and C.green or C.text))
			UI.Fit(self:GetChild("Value"), r.value or "", { font = "body", size = 18, min = 14, width = 400 })
				:diffuse(sel and C.gold or C.text)
			UI.Fit(self:GetChild("Desc"), r.desc or "", { font = "body", size = 16, min = 13, width = 700 })
				:diffuse(sel and C.goldText or C.muted)
		end,
		UI.Panel{ Name = "Panel", x = ROW_X, y = y, w = ROW_W, h = ROW_H, fill = C.panel, border = C.gold },
		UI.Text{ Name = "Label", font = "semibold", size = 21, x = 58, y = y + 17, maxwidth = 300 },
		UI.Text{ Name = "Value", font = "body", size = 18, x = 770, y = y + 17, align = 1, maxwidth = 400 },
		UI.Text{ Name = "Desc", font = "body", size = 16, x = 58, y = y + 37, maxwidth = 700, color = C.muted },
	}
end

-- the message box under the rows
t[#t + 1] = Def.ActorFrame{
	RoguelikeStyleRefreshMessageCommand = function(self)
		local rows = #View.Rows(view)
		self:GetChild("Box"):y(UI.Y(row_y(rows + 1) + 4) - UI.Y(0))
		local text, w = view.message, view.warn
		if not text then text, w = default_message() end
		self:GetChild("Box"):GetChild("Message"):settext(text):diffuse(w and C.redText or C.soft)
	end,
	Def.ActorFrame{
		Name = "Box",
		UI.Panel{ x = ROW_X, y = 0, w = ROW_W, h = 56, fill = C.bar, border = C.panel },
		UI.Text{ Name = "Message", font = "body", size = 16, x = 56, y = 28, color = C.soft,
			InitCommand = function(self)
				self:wrapwidthpixels(UI.P(716) / UI.Zoom("body", 16)):maxheight(UI.P(46) / UI.Zoom("body", 16))
			end },
	},
}

-- the help panel on the right
t[#t + 1] = UI.Panel{
	x = 828, y = 106, w = 408, h = 220, fill = C.panel, border = C.border,
	UI.Text{ Name = "InfoTitle", font = "heading", size = 13, x = 846, y = 132, color = C.gold, maxwidth = 372,
		RoguelikeStyleRefreshMessageCommand = function(self)
			self:settext((View.Help(view)))
		end },
	UI.Text{ Name = "InfoBody", font = "body", size = 18, x = 846, y = 148, color = color("#E4EAF0"),
		InitCommand = function(self)
			self:valign(0):wrapwidthpixels(UI.P(372) / UI.Zoom("body", 18)):vertspacing(2)
				:maxheight(UI.P(124) / UI.Zoom("body", 18))
		end,
		RoguelikeStyleRefreshMessageCommand = function(self)
			local _, body = View.Help(view)
			self:settext(body)
		end },
	UI.Text{ Name = "InfoTip", font = "body", size = 16, x = 846, y = 316, color = C.green,
		InitCommand = function(self)
			self:valign(1):wrapwidthpixels(UI.P(372) / UI.Zoom("body", 16)):maxheight(UI.P(40) / UI.Zoom("body", 16))
		end,
		RoguelikeStyleRefreshMessageCommand = function(self)
			local _, _, tip = View.Help(view)
			self:settext(tip or "")
		end },
}

-- your mods, under the help panel, so they can be checked without
-- opening the options
local MOD_ROWS = 10
local mods_panel = UI.Panel{
	x = 828, y = 356, w = 408, h = 284, fill = C.bar, border = C.panel,
	UI.Text{ font = "heading", size = 12, x = 846, y = 382, color = C.muted, text = "YOUR MODS" },
	UI.Text{ font = "body", size = 15, x = 1218, y = 382, align = 1, color = C.muted, maxwidth = 220,
		text = guest and "Guest: not saved" or "Saved to your profile" },
}
for i = 1, MOD_ROWS do
	local y = 412 + (i - 1) * 24
	mods_panel[#mods_panel + 1] = UI.Text{ Name = "ModLabel" .. i, font = "body", size = 17, x = 846, y = y, color = C.muted, maxwidth = 124 }
	mods_panel[#mods_panel + 1] = UI.Text{ Name = "ModValue" .. i, font = "body", size = 17, x = 1218, y = y, align = 1, maxwidth = 236 }
end
mods_panel.OnCommand = function(self)
	local lines = Game.Options.Lines(player)
	for i = 1, MOD_ROWS do
		local line = lines[i]
		self:GetChild("ModLabel" .. i):settext(line and line[1] or "")
		self:GetChild("ModValue" .. i):settext(line and line[2] or "")
	end
end
t[#t + 1] = mods_panel

t[#t + 1] = UI.PromptBar({
	{ keys = { "up", "down" }, label = "Choose" },
	{ keys = { "START" }, label = "Select" },
	{ keys = { "BACK" }, label = "Title menu" },
})

-- the build, bottom right, so screenshots in bug reports show it
t[#t + 1] = UI.Text{ font = "body", size = 16, x = 1248, y = 692, align = 1, color = C.muted,
	text = Roguelike.Version.name }

return t
