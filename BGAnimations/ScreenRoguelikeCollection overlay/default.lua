-- -----------------------------------------------------------------------
-- Roguelike: the collection screen, reached from run setup. Four pages
-- (power-ups, bosses, events, curses) of tiles, and a panel for the
-- highlighted one. The arrows browse, Start turns the page, Back goes
-- back to run setup.
--
-- The screen's logic is Scripts/Roguelike/CollectionView.lua; what fills
-- it in is Scripts/Roguelike/Collection.lua. Its look follows the
-- achievements screen (docs/ui/mockups/Achievements.dc.html).
-- -----------------------------------------------------------------------

local View = Roguelike.CollectionView
local Game = Roguelike.Game
local UI = Game.UI
local C = UI.C

local player = GAMESTATE:GetMasterPlayerNumber()
local progress = Game.SaveFile.Progress(player)
local guest = not Game.SaveFile.Path(player)
local lifebar = Game.CollectionLifebar or "gauge"
local view = View.New()
local leaving = false

local hex = function(h) return color(h) end
local OFF_FILL, OFF_BORDER, OFF_TEXT = hex("#14152A"), C.panel, hex("#6E7E96")
local SEL_FILL = hex("#1E2A3A")
local COLORS = { red = C.redText, green = C.green, purple = C.purple, gold = C.gold, cyan = C.cyan, muted = C.muted }

local refresh = function() MESSAGEMAN:Broadcast("RoguelikeCollectionRefresh") end

-- -----------------------------------------------------------------------
-- acting

local leave = function()
	if leaving then return end
	leaving = true
	Game.Sound.Play("back")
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
	local page, index = view.page, view.index
	local action = View.Input(view, button)
	if action and action.go == "back" then leave() return false end
	if view.page ~= page then
		Game.Sound.Play("select")
		refresh()
	elseif view.index ~= index then
		Game.Sound.Play("move")
		refresh()
	end
	return false
end

-- -----------------------------------------------------------------------
-- actors

local t = Def.ActorFrame{
	OnCommand = function(self)
		SCREENMAN:GetTopScreen():AddInputCallback(input)
		for p in ivalues(PlayerNumber) do SCREENMAN:set_input_redirected(p, true) end
		refresh()
	end,
	OffCommand = function(self)
		for p in ivalues(PlayerNumber) do SCREENMAN:set_input_redirected(p, false) end
	end,
	Def.Quad{ InitCommand = function(self) self:FullScreen():diffuse(C.bg) end },
}

-- top bar
t[#t + 1] = UI.Quad{ x = 0, y = 0, w = 1280, h = 72, color = C.bar }
t[#t + 1] = UI.Quad{ x = 0, y = 72, w = 1280, h = 4, color = C.divider }
t[#t + 1] = UI.Text{ font = "heading", size = 20, x = 32, y = 37, color = C.gold, text = "COLLECTION" }
t[#t + 1] = UI.Text{ Name = "Heading", font = "body", size = 18, x = 270, y = 37, color = C.muted,
	text = View.Heading(progress) .. (guest and " \194\183 guests don't keep one" or "") }

-- page tabs
local TAB_X, TAB_Y, TAB_W, TAB_H, TAB_GAP = 40, 96, 194, 36, 12
for i = 1, #View.Pages do
	local x = TAB_X + (i - 1) * (TAB_W + TAB_GAP)
	t[#t + 1] = UI.Panel{ Name = "Tab" .. i, x = x, y = TAB_Y, w = TAB_W, h = TAB_H, fill = C.panel, border = C.border,
		RoguelikeCollectionRefreshMessageCommand = function(self)
			local tab = View.Tabs(view, progress)[i]
			UI.ColorPanel(self, tab.current and C.goldFill or C.panel, tab.current and C.gold or C.border)
			self:GetChild("Label"):settext(("%s %d/%d"):format(tab.name, tab.seen, tab.total))
				:diffuse(tab.current and C.goldText or C.soft)
		end,
		UI.Text{ Name = "Label", font = "heading", size = 10, x = x + TAB_W / 2, y = TAB_Y + TAB_H / 2, align = 0.5,
			maxwidth = TAB_W - 16 },
	}
end

-- the grid: enough tiles for the biggest page, hidden past a page's end
local COLS, TILE_W, TILE_H, GAP_X, GAP_Y = View.Columns, 122, 86, 16, 12
local GRID_Y = 148
local most = 0
for _, p in ipairs(View.Pages) do most = math.max(most, #Roguelike.Collection.Entries(p.kind)) end
for i = 1, most do
	local x = 40 + ((i - 1) % COLS) * (TILE_W + GAP_X)
	local y = GRID_Y + math.floor((i - 1) / COLS) * (TILE_H + GAP_Y)
	t[#t + 1] = UI.Panel{ Name = "Tile" .. i, x = x, y = y, w = TILE_W, h = TILE_H, fill = C.panel, border = C.border,
		RoguelikeCollectionRefreshMessageCommand = function(self)
			local tile = View.Tiles(view, progress)[i]
			self:visible(tile ~= nil)
			if not tile then return end
			local selected = view.index == i
			local fill, border, text
			if selected then fill, border, text = SEL_FILL, C.cyan, C.text
			elseif tile.seen then fill, border, text = C.panel, C.border, C.text
			else fill, border, text = OFF_FILL, OFF_BORDER, OFF_TEXT end
			UI.ColorPanel(self, fill, border)
			self:GetChild("Tag"):settext(tile.tag):diffuse(tile.seen and (COLORS[tile.color] or C.muted) or OFF_TEXT)
			UI.Fit(self:GetChild("Name"), tile.name, { font = "body", size = 15, min = 11, width = TILE_W - 12 })
			self:GetChild("Name"):diffuse(text)
		end,
		UI.Text{ Name = "Tag", font = "heading", size = 8, x = x + TILE_W / 2, y = y + 24, align = 0.5, maxwidth = TILE_W - 12 },
		UI.Text{ Name = "Name", font = "body", size = 15, x = x + TILE_W / 2, y = y + 56, align = 0.5, maxwidth = TILE_W - 12 },
	}
end

-- the panel for the highlighted tile
local PX, PY, PW, PH = 904, 96, 336, 528
local detail = function() return View.Detail(view, progress, lifebar) end
t[#t + 1] = UI.Panel{ x = PX, y = PY, w = PW, h = PH, fill = C.panel, border = C.cyan }
t[#t + 1] = UI.Text{ Name = "DetailLabel", font = "heading", size = 10, x = PX + 20, y = PY + 28, maxwidth = PW - 40,
	RoguelikeCollectionRefreshMessageCommand = function(self)
		local d = detail()
		self:settext(d.label):diffuse(d.seen and (COLORS[d.color] or C.muted) or C.muted)
	end }
t[#t + 1] = UI.Text{ Name = "DetailName", font = "heading", size = 14, x = PX + 20, y = PY + 60, maxwidth = PW - 40,
	RoguelikeCollectionRefreshMessageCommand = function(self)
		local d = detail()
		self:settext(d.name):diffuse(d.seen and C.text or OFF_TEXT)
	end }
t[#t + 1] = UI.Text{ Name = "DetailText", font = "body", size = 18, x = PX + 20, y = PY + 92, color = hex("#E4EAF0"),
	InitCommand = function(self)
		self:valign(0):wrapwidthpixels(UI.P(PW - 40) / UI.Zoom("body", 18)):maxheight(UI.P(190) / UI.Zoom("body", 18))
	end,
	RoguelikeCollectionRefreshMessageCommand = function(self) self:settext(detail().text or "") end }
t[#t + 1] = UI.Quad{ x = PX + 20, y = PY + 300, w = PW - 40, h = 2, color = C.divider }
t[#t + 1] = UI.Text{ Name = "DetailStats", font = "body", size = 17, x = PX + 20, y = PY + 324, color = C.gold, maxwidth = PW - 40,
	RoguelikeCollectionRefreshMessageCommand = function(self) self:settext(detail().stats or "") end }
t[#t + 1] = UI.Text{ Name = "DetailHint", font = "body", size = 16, x = PX + 20, y = PY + 352, color = C.muted,
	InitCommand = function(self)
		self:valign(0):wrapwidthpixels(UI.P(PW - 40) / UI.Zoom("body", 16)):maxheight(UI.P(156) / UI.Zoom("body", 16))
	end,
	RoguelikeCollectionRefreshMessageCommand = function(self) self:settext(detail().hint or "") end }

-- prompt bar
t[#t + 1] = UI.PromptBar({
	{ keys = { "left", "right", "up", "down" }, label = "Browse" },
	{ keys = { "START" }, label = "Next page" },
	{ keys = { "BACK" }, label = "Back" },
})

return t
