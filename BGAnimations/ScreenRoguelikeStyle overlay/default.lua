-- -----------------------------------------------------------------------
-- Roguelike: the style screen, the first screen after picking Roguelike
-- in Select Mode. Continue a saved run, or pick Roguelike or Song Path,
-- which opens run setup for that style. The menu's logic is
-- Scripts/Roguelike/StyleView.lua; this file draws it and passes it the
-- player's button presses.
--
-- Backing out of a run's song, or quitting from the map, comes back here,
-- so this screen also settles that song first.
-- -----------------------------------------------------------------------

local View, Setup = Roguelike.StyleView, Roguelike.Setup
local Game = Roguelike.Game
local UI = Game.UI
local C = UI.C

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
-- run setup starts from scratch each time a style is picked here
Game.SetupKept = nil

-- a guest's run isn't saved, so theirs is the one in memory
local saved = Game.SaveFile.Read(player) or (guest and Game.Current and Game.Current.run) or nil
local view = View.New({ saved = saved, pn = pn, last = Game.Session.Style(), message = message, warn = warn })

local blocked = Game.Session.Blocked()

local CARD_X, CARD_W, CARD_H, CARD_GAP = 240, 800, 110, 24
local CARD_TOP = 150
local card_y = function(i) return CARD_TOP + (i - 1) * (CARD_H + CARD_GAP) end

-- -----------------------------------------------------------------------
-- acting on the menu

local refresh = function() MESSAGEMAN:Broadcast("RoguelikeStyleRefresh") end
-- Simply Love's names to the run's 8-bit sounds
local SOUND_NAMES = { start = "select", invalid = "deny" }
local play = function(name) Game.Sound.Play(SOUND_NAMES[name] or name) end
local leaving = false

local act = function(action)
	local screen = SCREENMAN:GetTopScreen()
	if action.go == "leave" then
		play("back")
		leaving = true
		screen:StartTransitioningScreen("SM_GoToPrevScreen")
		return
	end
	if blocked then
		play("invalid")
		view.message, view.warn = blocked, true
		return
	end
	if action.go == "setup" then
		Game.SetupStyle = action.rules
		Game.Session.SetStyle(action.rules)
		play("start")
		leaving = true
		screen:SetNextScreenName("ScreenRoguelikeSetup"):StartTransitioningScreen("SM_GoToNextScreen")
		return
	end
	if action.go == "continue" then
		local pool = Game.Songs.Cached(Roguelike.Folders.RunSpec(view.saved))
		local session, reason = Game.Session.Continue(view.saved, pool)
		if not session then
			play("invalid")
			view.message, view.warn = reason, true
			return
		end
		play("start")
		leaving = true
		screen:SetNextScreenName("ScreenRoguelikeMap"):StartTransitioningScreen("SM_GoToNextScreen")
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

local profile_name = guest and "guest" or PROFILEMAN:GetPlayerName(player)
t[#t + 1] = UI.TopBar({
	title = "ROGUELIKE",
	subtitleX = 236,
	subtitle = (player == PLAYER_1 and "Player 1" or "Player 2") .. " \194\183 " .. profile_name,
})

t[#t + 1] = UI.Text{ font = "heading", size = 12, x = CARD_X, y = 118, color = C.muted, text = "WHAT KIND OF RUN?" }

for i = 1, 3 do
	local y = card_y(i)
	t[#t + 1] = Def.ActorFrame{
		Name = "Card" .. i,
		RoguelikeStyleRefreshMessageCommand = function(self)
			local r = View.Row(view, i)
			self:visible(r ~= nil)
			if not r then return end
			local sel = r.selected
			UI.ColorPanel(self:GetChild("Panel"), sel and C.goldFill or C.panel, sel and C.gold or C.border)
			self:GetChild("Label"):settext(r.label:upper()):diffuse(sel and C.gold or (r.id == "continue" and C.green or C.text))
			local continue = r.id == "continue"
			self:GetChild("Value"):visible(continue):settext(r.value or ""):diffuse(sel and C.goldText or C.text)
			self:GetChild("Desc"):settext(r.desc or ""):diffuse(sel and C.goldText or C.muted)
				:y(UI.Y(y + (continue and 90 or 72)))
			self:GetChild("Arrow"):visible(sel):diffuse(C.gold)
		end,
		UI.Panel{ Name = "Panel", x = CARD_X, y = y, w = CARD_W, h = CARD_H, fill = C.panel, border = C.border },
		UI.Icon{ Name = "Arrow", name = "arrow", x = CARD_X + 28, y = y + CARD_H / 2, size = 2, rot = 90 },
		UI.Text{ Name = "Label", font = "heading", size = 18, x = CARD_X + 56, y = y + 34 },
		UI.Text{ Name = "Value", font = "body", size = 19, x = CARD_X + 56, y = y + 64, maxwidth = CARD_W - 84 },
		UI.Text{ Name = "Desc", font = "body", size = 17, x = CARD_X + 56, y = y + 72, maxwidth = CARD_W - 84 },
	}
end

-- the message line under the cards
t[#t + 1] = UI.Text{ Name = "Message", font = "body", size = 17, x = CARD_X, y = 580, maxwidth = CARD_W,
	RoguelikeStyleRefreshMessageCommand = function(self)
		local text, w = view.message, view.warn
		if not text then
			if blocked then text, w = blocked, true
			elseif guest then text, w = "Playing as a guest: runs can't be saved.", true
			else text = "You can change difficulty, lifebar, songs and seed on the next screen." end
		end
		self:settext(text):diffuse(w and C.redText or C.soft)
	end }

t[#t + 1] = UI.PromptBar({
	{ keys = { "up", "down" }, label = "Choose" },
	{ keys = { "START" }, label = "Select" },
	{ keys = { "BACK" }, label = "Back" },
})

-- the build, bottom right, so screenshots in bug reports show it
t[#t + 1] = UI.Text{ font = "body", size = 16, x = 1248, y = 692, align = 1, color = C.muted,
	text = Roguelike.Version.name }

return t
