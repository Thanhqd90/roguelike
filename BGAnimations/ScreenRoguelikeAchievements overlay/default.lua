-- -----------------------------------------------------------------------
-- Roguelike: the achievements screen, reached from run setup. A grid of
-- tiles for the 10 achievements and the secrets, and a panel with the
-- highlighted one's goal, progress and what it unlocks. The arrows browse;
-- Back (or Start) goes back to run setup. "New" marks are cleared on the
-- way out, once the player has seen them.
--
-- The screen's logic is Scripts/Roguelike/AchievementsView.lua.
-- Layout follows docs/ui/mockups/Achievements.dc.html.
-- -----------------------------------------------------------------------

local View, A = Roguelike.AchievementsView, Roguelike.Achievements
local Game = Roguelike.Game
local UI = Game.UI
local C = UI.C

local player = GAMESTATE:GetMasterPlayerNumber()
local progress = Game.SaveFile.Progress(player)
local guest = not Game.SaveFile.Path(player)
local view = View.New()
local tiles = View.Tiles(progress)
local leaving = false

local hex = function(h) return color(h) end
local OFF_FILL, OFF_BORDER, OFF_TEXT = hex("#14152A"), C.panel, hex("#6E7E96")
local SEL_FILL, SEL_ICON = hex("#1E2A3A"), C.cyanDeep

-- -----------------------------------------------------------------------
-- acting

local leave = function()
	if leaving then return end
	leaving = true
	if not guest and next(progress.new) then
		Game.SaveFile.WriteProgress(player, View.Seen(progress))
	end
	SOUND:PlayOnce(THEME:GetPathS("Common", "start"))
	SCREENMAN:GetTopScreen():SetNextScreenName("ScreenRoguelikeSetup"):StartTransitioningScreen("SM_GoToNextScreen")
end

local BUTTONS = {
	MenuUp = "Up", MenuDown = "Down", MenuLeft = "Left", MenuRight = "Right",
	Start = "Start", Back = "Back",
}

local input = function(event)
	if leaving or event.type == "InputEventType_Release" then return false end
	if event.PlayerNumber ~= player then return false end
	local button = BUTTONS[event.GameButton]
	if not button then return false end
	local before = view.index
	local action = View.Input(view, button)
	if action and action.go == "back" then leave() return false end
	if view.index ~= before then
		SOUND:PlayOnce(THEME:GetPathS("ScreenSelectMaster", "change"))
		MESSAGEMAN:Broadcast("RoguelikeAchievementsRefresh")
	end
	return false
end

-- -----------------------------------------------------------------------
-- actors

local t = Def.ActorFrame{
	OnCommand = function(self)
		SCREENMAN:GetTopScreen():AddInputCallback(input)
		for p in ivalues(PlayerNumber) do SCREENMAN:set_input_redirected(p, true) end
		MESSAGEMAN:Broadcast("RoguelikeAchievementsRefresh")
	end,
	OffCommand = function(self)
		for p in ivalues(PlayerNumber) do SCREENMAN:set_input_redirected(p, false) end
	end,
	Def.Quad{ InitCommand = function(self) self:FullScreen():diffuse(C.bg) end },
}

-- top bar
t[#t + 1] = UI.Quad{ x = 0, y = 0, w = 1280, h = 72, color = C.bar }
t[#t + 1] = UI.Quad{ x = 0, y = 72, w = 1280, h = 4, color = C.divider }
t[#t + 1] = UI.Text{ font = "heading", size = 20, x = 32, y = 37, color = C.gold, text = "ACHIEVEMENTS" }
t[#t + 1] = UI.Text{ font = "body", size = 18, x = 300, y = 37, color = C.muted,
	text = View.Heading(progress) .. (guest and " \194\183 guests don't earn them" or "") }
local earned = A.EarnedCount(progress)
for i = 1, A.Goals do
	t[#t + 1] = UI.Quad{ x = 1001 + (i - 1) * 25, y = 29, w = 22, h = 16, color = i <= earned and C.gold or C.divider }
end

-- the grid
local COLS, TILE_W, TILE_H, GAP = View.Columns, 122, 160, 16
for i, tile in ipairs(tiles) do
	local x = 40 + ((i - 1) % COLS) * (TILE_W + GAP)
	local y = 110 + math.floor((i - 1) / COLS) * (TILE_H + GAP)
	local frame = UI.Panel{ Name = "Tile" .. i, x = x, y = y, w = TILE_W, h = TILE_H, fill = C.panel, border = C.border,
		RoguelikeAchievementsRefreshMessageCommand = function(self)
			local selected = view.index == i
			local fill, border, text, icon
			if selected then
				fill, border, text, icon = SEL_FILL, C.cyan, C.text, SEL_ICON
			elseif tile.earned and tile.new then
				fill, border, text, icon = C.goldFill, C.gold, C.text, C.gold
			elseif tile.earned then
				fill, border, text, icon = C.panel, C.border, C.text, C.gold
			else
				fill, border, text, icon = OFF_FILL, OFF_BORDER, OFF_TEXT, C.divider
			end
			UI.ColorPanel(self, fill, border)
			self:GetChild("Name"):diffuse(text)
			if not tile.secret then self:GetChild("Trophy"):diffuse(icon) end
		end,
	}
	if tile.secret then
		frame[#frame + 1] = UI.Text{ font = "heading", size = 26, x = x + TILE_W / 2, y = y + 38, align = 0.5, color = C.border, text = "?" }
	else
		frame[#frame + 1] = UI.Icon{ Name = "Trophy", name = "trophy", x = x + TILE_W / 2, y = y + 32, size = 5 }
	end
	frame[#frame + 1] = UI.Text{ Name = "Name", font = "body", size = 15, x = x + TILE_W / 2, y = y + 72, align = 0.5,
		maxwidth = TILE_W - 12, text = tile.name }
	if tile.earned and tile.new then
		frame[#frame + 1] = UI.Text{ font = "heading", size = 7, x = x + TILE_W / 2, y = y + 92, align = 0.5, color = C.green, text = "NEW" }
	end
	t[#t + 1] = frame
end

-- the panel for the highlighted tile
local PX, PY, PW = 904, 110, 336
t[#t + 1] = UI.Panel{ x = PX, y = PY, w = PW, h = 258, fill = C.panel, border = C.cyan }
t[#t + 1] = UI.Quad{ x = PX + 20, y = PY + 20, w = 74, h = 74, color = C.bar }
t[#t + 1] = UI.Icon{ Name = "DetailTrophy", name = "trophy", x = PX + 57, y = PY + 57, size = 6,
	RoguelikeAchievementsRefreshMessageCommand = function(self)
		local d = View.Detail(view, progress)
		self:diffuse(d.earned and C.gold or SEL_ICON):visible(d.name ~= "???")
	end }
t[#t + 1] = UI.Text{ font = "heading", size = 14, x = PX + 110, y = PY + 57,
	RoguelikeAchievementsRefreshMessageCommand = function(self)
		local d = View.Detail(view, progress)
		-- two words go on two lines, as in the mock-up
		self:settext((d.name:gsub(" ", "\n", 1))):vertspacing(6)
	end,
	InitCommand = function(self) self:wrapwidthpixels(UI.P(200) / UI.Zoom("heading", 14)) end }
t[#t + 1] = UI.Text{ font = "body", size = 19, x = PX + 20, y = PY + 118, color = hex("#E4EAF0"),
	InitCommand = function(self) self:valign(0):wrapwidthpixels(UI.P(PW - 40) / UI.Zoom("body", 19)) end,
	RoguelikeAchievementsRefreshMessageCommand = function(self)
		local d = View.Detail(view, progress)
		local line = d.goal
		if d.earned then line = line .. (d.date and ("\nEarned " .. d.date) or "\nEarned") end
		self:settext(line)
	end }

-- progress, for counting goals; else nothing
local bar = Def.ActorFrame{
	RoguelikeAchievementsRefreshMessageCommand = function(self)
		local d = View.Detail(view, progress)
		self:visible(d.progress ~= nil)
		if not d.progress then return end
		self:GetChild("Count"):settext(("%d/%d"):format(d.progress.n, d.progress.total))
		local seg = (PW - 40 - (d.progress.total - 1) * 4) / d.progress.total
		for i = 1, 4 do
			local q = self:GetChild("Seg" .. i)
			q:visible(i <= d.progress.total)
			if i <= d.progress.total then
				q:x(UI.X(PX + 20 + (i - 1) * (seg + 4))):zoomto(UI.P(seg), UI.P(14))
					:diffuse(i <= d.progress.n and C.cyan or C.divider)
			end
		end
	end,
	UI.Text{ font = "body", size = 16, x = PX + 20, y = PY + 172, color = C.muted, text = "Progress" },
	UI.Text{ Name = "Count", font = "heading", size = 11, x = PX + PW - 20, y = PY + 172, align = 1 },
}
for i = 1, 4 do
	bar[#bar + 1] = UI.Quad{ Name = "Seg" .. i, x = PX + 20, y = PY + 186, w = 10, h = 14, color = C.divider }
end
t[#t + 1] = bar

-- what it unlocks
t[#t + 1] = Def.ActorFrame{
	RoguelikeAchievementsRefreshMessageCommand = function(self)
		local d = View.Detail(view, progress)
		self:visible(d.unlocks ~= nil)
		if d.unlocks then UI.Fit(self:GetChild("What"), d.unlocks, { font = "body", size = 17, min = 13, width = PW - 136 }) end
	end,
	UI.Quad{ x = PX + 20, y = PY + 212, w = PW - 40, h = 40, color = C.bar },
	UI.Text{ font = "body", size = 17, x = PX + 32, y = PY + 232, color = C.soft, text = "Unlocks:" },
	UI.Text{ Name = "What", font = "body", size = 17, x = PX + 104, y = PY + 232, color = C.gold, maxwidth = PW - 136 },
}
t[#t + 1] = UI.Text{ font = "body", size = 16, x = PX + 4, y = PY + 290, color = C.muted,
	text = "Normal runs count; seeded runs and retries don't. Power-up unlocks join your shops and rewards.",
	InitCommand = function(self) self:valign(0):wrapwidthpixels(UI.P(PW - 8) / UI.Zoom("body", 16)) end }

-- prompt bar
t[#t + 1] = UI.PromptBar({
	{ keys = { "left", "right", "up", "down" }, label = "Browse" },
	{ keys = { "BACK" }, label = "Back" },
})

return t
