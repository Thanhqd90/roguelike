-- -----------------------------------------------------------------------
-- Roguelike: the achievements screen, reached from run setup. Three pages
-- (Roguelike, Song Path, Lifetime) of tiles, and a panel with the
-- highlighted one's goal, progress and title. The arrows browse; Up from
-- the top row moves onto the tabs, where Left and Right turn the page.
-- Start on a tile with an earned title wears it (or takes it off). Back
-- goes back to run setup. "New" marks are cleared on the way out, once
-- the player has seen them.
--
-- The screen's logic is Scripts/Roguelike/AchievementsView.lua.
-- Layout follows docs/ui/mockups/Achievements.dc.html, with page tabs
-- like the collection screen's.
-- -----------------------------------------------------------------------

local View, A, L = Roguelike.AchievementsView, Roguelike.Achievements, Roguelike.Lifetime
local Game = Roguelike.Game
local UI = Game.UI
local C = UI.C

local player = GAMESTATE:GetMasterPlayerNumber()
local progress = A.Normalize(Game.SaveFile.Progress(player))
local guest = not Game.SaveFile.Path(player)
local view = View.New()
local leaving = false
local dirty = false

local hex = function(h) return color(h) end
local OFF_FILL, OFF_BORDER, OFF_TEXT = hex("#14152A"), C.panel, hex("#6E7E96")
local SEL_FILL, SEL_ICON = hex("#1E2A3A"), C.cyanDeep

local tiles = function() return View.Tiles(progress, view.page) end
local detail = function() return View.Detail(view, progress) end
local refresh = function() MESSAGEMAN:Broadcast("RoguelikeAchievementsRefresh") end

-- -----------------------------------------------------------------------
-- acting

local leave = function()
	if leaving then return end
	leaving = true
	if not guest and (dirty or next(progress.new)) then
		Game.SaveFile.WriteProgress(player, View.Seen(progress))
	end
	Game.Sound.Play("back")
	SCREENMAN:GetTopScreen():SetNextScreenName("ScreenRoguelikeStyle"):StartTransitioningScreen("SM_GoToNextScreen")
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
	local before = view.page .. ":" .. view.index .. ":" .. tostring(view.onTabs)
	local action = View.Input(view, button, progress)
	if action and action.go == "back" then leave() return false end
	if action and action.wear then
		if guest then
			Game.Sound.Play("deny")
		else
			Roguelike.Titles.Toggle(progress, action.wear)
			dirty = true
			Game.Sound.Play("select")
			refresh()
		end
		return false
	end
	if action and action.deny then Game.Sound.Play("deny") return false end
	if before ~= view.page .. ":" .. view.index .. ":" .. tostring(view.onTabs) then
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

-- top bar, with a strip of the page's goals (Lifetime: its tiers)
t[#t + 1] = UI.Quad{ x = 0, y = 0, w = 1280, h = 72, color = C.bar }
t[#t + 1] = UI.Quad{ x = 0, y = 72, w = 1280, h = 4, color = C.divider }
t[#t + 1] = UI.Text{ font = "heading", size = 20, x = 32, y = 37, color = C.gold, text = "ACHIEVEMENTS" }
t[#t + 1] = UI.Text{ Name = "Heading", font = "body", size = 18, x = 300, y = 37, color = C.muted, maxwidth = 660,
	text = View.Heading(progress) .. (guest and " \194\183 guests don't earn them" or "") }
local STRIP_X, STRIP_W, STRIP_GAP = 1001, 247, 3
local _, most_tiers = L.Count(progress)
local strip_max = math.max(most_tiers, A.GroupGoals.roguelike, A.GroupGoals.songpath)
local strip = Def.ActorFrame{
	RoguelikeAchievementsRefreshMessageCommand = function(self)
		local tab = View.Tabs(view, progress)[view.page]
		local w = (STRIP_W - (tab.total - 1) * STRIP_GAP) / tab.total
		for i = 1, strip_max do
			local q = self:GetChild("Seg" .. i)
			q:visible(i <= tab.total)
			if i <= tab.total then
				q:x(UI.X(STRIP_X + (i - 1) * (w + STRIP_GAP))):zoomto(UI.P(w), UI.P(16))
					:diffuse(i <= tab.got and C.gold or C.divider)
			end
		end
	end,
}
for i = 1, strip_max do
	strip[#strip + 1] = UI.Quad{ Name = "Seg" .. i, x = STRIP_X, y = 29, w = 10, h = 16, color = C.divider }
end
t[#t + 1] = strip

-- page tabs
local TAB_X, TAB_Y, TAB_W, TAB_H, TAB_GAP = 40, 96, 262, 36, 13 -- as wide as the grid
for i = 1, #View.Pages do
	local x = TAB_X + (i - 1) * (TAB_W + TAB_GAP)
	t[#t + 1] = UI.Panel{ Name = "Tab" .. i, x = x, y = TAB_Y, w = TAB_W, h = TAB_H, fill = C.panel, border = C.border,
		RoguelikeAchievementsRefreshMessageCommand = function(self)
			local tab = View.Tabs(view, progress)[i]
			local border = tab.current and (view.onTabs and C.cyan or C.gold) or C.border
			UI.ColorPanel(self, tab.current and C.goldFill or C.panel, border)
			self:GetChild("Label"):settext(("%s %d/%d"):format(tab.name, tab.got, tab.total))
				:diffuse(tab.current and C.goldText or C.soft)
		end,
		UI.Text{ Name = "Label", font = "heading", size = 10, x = x + TAB_W / 2, y = TAB_Y + TAB_H / 2, align = 0.5,
			maxwidth = TAB_W - 16 },
	}
end

-- the grid: enough tiles for the biggest page, hidden past a page's end
local COLS, TILE_W, TILE_H, GAP = View.Columns, 122, 160, 16
local GRID_Y = 148
local most = 0
for page = 1, #View.Pages do most = math.max(most, #View.Tiles(progress, page)) end
-- three rows: shorter tiles, so the last row clears the bottom bar
local ROW_GAP = GAP
if math.ceil(most / COLS) >= 3 then TILE_H, ROW_GAP = 150, 12 end
for i = 1, most do
	local x = 40 + ((i - 1) % COLS) * (TILE_W + GAP)
	local y = GRID_Y + math.floor((i - 1) / COLS) * (TILE_H + ROW_GAP)
	t[#t + 1] = UI.Panel{ Name = "Tile" .. i, x = x, y = y, w = TILE_W, h = TILE_H, fill = C.panel, border = C.border,
		RoguelikeAchievementsRefreshMessageCommand = function(self)
			local tile = tiles()[i]
			self:visible(tile ~= nil)
			if not tile then return end
			local selected = view.index == i and not view.onTabs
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
			if selected and tile.earned then icon = C.gold end
			UI.ColorPanel(self, fill, border)
			self:GetChild("Secret"):visible(tile.secret)
			self:GetChild("Trophy"):visible(not tile.secret):diffuse(icon)
			UI.Fit(self:GetChild("Name"), tile.name, { font = "body", size = 15, min = 11, width = TILE_W - 12 })
			self:GetChild("Name"):diffuse(text)
			self:GetChild("New"):visible(tile.earned and tile.new)
			-- a ladder's tier, and a worn title's mark
			local tier = tile.ladder and not tile.secret
			self:GetChild("Tier"):visible(tier):settext(tier and (tile.tier > 0 and L.Roman(tile.tier) or "-") or "")
				:diffuse(tile.tier and tile.tier > 0 and C.gold or OFF_TEXT)
			local title = Roguelike.Titles.ForTile(progress, tile.id)
			self:GetChild("Worn"):visible(title ~= nil and progress.title == title)
		end,
		UI.Text{ Name = "Secret", font = "heading", size = 26, x = x + TILE_W / 2, y = y + 38, align = 0.5, color = C.border, text = "?" },
		UI.Icon{ Name = "Trophy", name = "trophy", x = x + TILE_W / 2, y = y + 32, size = 5 },
		UI.Text{ Name = "Name", font = "body", size = 15, x = x + TILE_W / 2, y = y + 72, align = 0.5, maxwidth = TILE_W - 12 },
		UI.Text{ Name = "New", font = "heading", size = 7, x = x + TILE_W / 2, y = y + 92, align = 0.5, color = C.green, text = "NEW" },
		UI.Text{ Name = "Tier", font = "heading", size = 12, x = x + TILE_W / 2, y = y + 104, align = 0.5 },
		UI.Text{ Name = "Worn", font = "heading", size = 7, x = x + TILE_W / 2, y = y + 136, align = 0.5, color = C.cyan, text = "WORN" },
	}
end

-- the panel for the highlighted tile
local PX, PY, PW = 904, 96, 336
t[#t + 1] = UI.Panel{ x = PX, y = PY, w = PW, h = 258, fill = C.panel, border = C.cyan }
t[#t + 1] = UI.Quad{ x = PX + 20, y = PY + 20, w = 74, h = 74, color = C.bar }
t[#t + 1] = UI.Icon{ Name = "DetailTrophy", name = "trophy", x = PX + 57, y = PY + 57, size = 6,
	RoguelikeAchievementsRefreshMessageCommand = function(self)
		local d = detail()
		self:diffuse(d.earned and C.gold or SEL_ICON):visible(d.name ~= "???")
	end }
t[#t + 1] = UI.Text{ Name = "DetailName", font = "heading", size = 14, x = PX + 110, y = PY + 57,
	RoguelikeAchievementsRefreshMessageCommand = function(self)
		local d = detail()
		-- two words go on two lines, as in the mock-up
		self:settext((d.name:gsub(" ", "\n", 1))):vertspacing(6)
	end,
	InitCommand = function(self) self:wrapwidthpixels(UI.P(200) / UI.Zoom("heading", 14)) end }
t[#t + 1] = UI.Text{ Name = "DetailGoal", font = "body", size = 19, x = PX + 20, y = PY + 108, color = hex("#E4EAF0"),
	InitCommand = function(self)
		self:valign(0):wrapwidthpixels(UI.P(PW - 40) / UI.Zoom("body", 19)):maxheight(UI.P(66) / UI.Zoom("body", 19))
	end,
	RoguelikeAchievementsRefreshMessageCommand = function(self)
		local d = detail()
		local line = d.goal
		if d.earned and not d.progress then line = line .. (d.date and ("\nEarned " .. d.date) or "\nEarned") end
		self:settext(line)
	end }

-- progress, for counting goals and ladders; else nothing
local bar = Def.ActorFrame{
	RoguelikeAchievementsRefreshMessageCommand = function(self)
		local d = detail()
		self:visible(d.progress ~= nil)
		if not d.progress then return end
		self:GetChild("Count"):settext(d.progress.text or ("%d/%d"):format(d.progress.n, d.progress.total))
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
	UI.Text{ font = "body", size = 16, x = PX + 20, y = PY + 182, color = C.muted, text = "Progress" },
	UI.Text{ Name = "Count", font = "heading", size = 11, x = PX + PW - 20, y = PY + 182, align = 1 },
}
for i = 1, 4 do
	bar[#bar + 1] = UI.Quad{ Name = "Seg" .. i, x = PX + 20, y = PY + 194, w = 10, h = 12, color = C.divider }
end
t[#t + 1] = bar

-- what it unlocks
t[#t + 1] = Def.ActorFrame{
	RoguelikeAchievementsRefreshMessageCommand = function(self)
		local d = detail()
		self:visible(d.unlocks ~= nil)
		if d.unlocks then UI.Fit(self:GetChild("What"), d.unlocks, { font = "body", size = 17, min = 13, width = PW - 136 }) end
	end,
	UI.Quad{ x = PX + 20, y = PY + 214, w = PW - 40, h = 36, color = C.bar },
	UI.Text{ font = "body", size = 17, x = PX + 32, y = PY + 232, color = C.soft, text = "Unlocks:" },
	UI.Text{ Name = "What", font = "body", size = 17, x = PX + 104, y = PY + 232, color = C.gold, maxwidth = PW - 136 },
}

-- the title: wear it, wearing it, or how to earn it
t[#t + 1] = UI.Text{ Name = "TitleLine", font = "body", size = 17, x = PX + 4, y = PY + 288, maxwidth = PW - 8,
	RoguelikeAchievementsRefreshMessageCommand = function(self)
		local d = detail()
		local line = d.title
		self:visible(line ~= nil)
		if line then
			self:settext(guest and ("Title: " .. line.title) or line.text):diffuse(line.wearing and C.cyan or C.gold)
		end
	end }
t[#t + 1] = UI.Text{ font = "body", size = 16, x = PX + 4, y = PY + 318, color = C.muted,
	text = "Achievements count normal runs; seeded runs and retries don't. Lifetime totals count every song you finish, in both modes.",
	InitCommand = function(self) self:valign(0):wrapwidthpixels(UI.P(PW - 8) / UI.Zoom("body", 16)) end }

-- prompt bar
t[#t + 1] = UI.PromptBar({
	{ keys = { "left", "right", "up", "down" }, label = "Browse (Up: pages)" },
	{ keys = { "START" }, label = "Wear title" },
	{ keys = { "BACK" }, label = "Back" },
})

return t
