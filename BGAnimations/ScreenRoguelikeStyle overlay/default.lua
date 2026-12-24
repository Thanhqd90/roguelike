-- -----------------------------------------------------------------------
-- Roguelike: the main menu, the first screen after the title menu's Play
-- and profile select (docs/start-flow.md). Continue a saved run, set up a
-- Roguelike or Song Path run, play today's daily, or open achievements,
-- the collection, mods or profile select, on centered cards like the
-- style screen it grew from. The menu's logic is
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

-- the cards, centered; the help box sits under the last one
local MAX_CARDS = 8
-- (46 high: eight cards and the help box's three lines fit above the prompt bar)
local CARD_X, CARD_W, CARD_H, CARD_GAP = 240, 800, 46, 6
local CARD_TOP = 136
local card_y = function(i) return CARD_TOP + (i - 1) * (CARD_H + CARD_GAP) end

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

-- the help box's two lines: a refusal or question if there is one,
-- otherwise what the highlighted card does and a tip
local help_lines = function()
	if view.message then return view.message, view.warn, nil, false end
	if blocked then return blocked, true, nil, false end
	local _, text, tip, tip_warn = View.Help(view)
	if guest and not tip then tip, tip_warn = "Playing as a guest: runs and progress aren't saved.", true end
	return text, false, tip, tip_warn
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

t[#t + 1] = UI.Text{ font = "heading", size = 12, x = CARD_X, y = 118, color = C.muted, text = "WHAT WOULD YOU LIKE TO DO?" }

-- the cards: an arrow on the chosen one, the name and its value on top,
-- a line under them
for i = 1, MAX_CARDS do
	local y = card_y(i)
	t[#t + 1] = Def.ActorFrame{
		Name = "Row" .. i,
		RoguelikeStyleRefreshMessageCommand = function(self)
			local r = View.Row(view, i)
			self:visible(r ~= nil)
			if not r then return end
			local sel = r.selected
			UI.ColorPanel(self:GetChild("Panel"), sel and C.goldFill or C.panel, sel and C.gold or C.border)
			self:GetChild("Label"):settext(r.label:upper()):diffuse(sel and C.gold or (r.id == "continue" and C.green or C.text))
			UI.Fit(self:GetChild("Value"), r.value or "", { font = "body", size = 17, min = 14, width = 420 })
				:diffuse(sel and C.goldText or C.text)
			UI.Fit(self:GetChild("Desc"), r.desc or "", { font = "body", size = 16, min = 13, width = CARD_W - 80 })
				:diffuse(sel and C.goldText or C.muted)
			self:GetChild("Arrow"):visible(sel):diffuse(C.gold)
		end,
		UI.Panel{ Name = "Panel", x = CARD_X, y = y, w = CARD_W, h = CARD_H, fill = C.panel, border = C.border },
		UI.Icon{ Name = "Arrow", name = "arrow", x = CARD_X + 28, y = y + CARD_H / 2, size = 2, rot = 90 },
		UI.Text{ Name = "Label", font = "heading", size = 15, x = CARD_X + 56, y = y + 15, maxwidth = 320 },
		UI.Text{ Name = "Value", font = "body", size = 17, x = CARD_X + CARD_W - 24, y = y + 15, align = 1, maxwidth = 420 },
		UI.Text{ Name = "Desc", font = "body", size = 16, x = CARD_X + 56, y = y + 33, maxwidth = CARD_W - 80 },
	}
end

-- the help box under the cards
t[#t + 1] = Def.ActorFrame{
	RoguelikeStyleRefreshMessageCommand = function(self)
		local box = self:GetChild("Box")
		box:y(UI.Y(card_y(#View.Rows(view) + 1) + 6) - UI.Y(0))
		local text, warn, tip, tip_warn = help_lines()
		box:GetChild("Message"):settext(text or ""):diffuse(warn and C.redText or C.soft)
		box:GetChild("Tip"):settext(tip or ""):diffuse(tip_warn and C.redText or C.green)
	end,
	Def.ActorFrame{
		Name = "Box",
		UI.Text{ Name = "Message", font = "body", size = 16, x = CARD_X, y = 8, color = C.soft,
			InitCommand = function(self)
				self:valign(0):wrapwidthpixels(UI.P(CARD_W) / UI.Zoom("body", 16)):maxheight(UI.P(40) / UI.Zoom("body", 16))
			end },
		UI.Text{ Name = "Tip", font = "body", size = 16, x = CARD_X, y = 56, color = C.green, maxwidth = CARD_W },
	},
}

t[#t + 1] = UI.PromptBar({
	{ keys = { "up", "down" }, label = "Choose" },
	{ keys = { "START" }, label = "Select" },
	{ keys = { "BACK" }, label = "Title menu" },
})

-- the build, bottom right, so screenshots in bug reports show it
t[#t + 1] = UI.Text{ font = "body", size = 16, x = 1248, y = 692, align = 1, color = C.muted,
	text = Roguelike.Version.name }

return t
