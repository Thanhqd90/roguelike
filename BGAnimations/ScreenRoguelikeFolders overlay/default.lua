-- -----------------------------------------------------------------------
-- Roguelike: the song folders screen, reached from run setup's Songs row.
-- Max length, which charts, the starter list, all folders, the player's song lists
-- (Right opens one in the builder, ScreenRoguelikeList) and New song list, and every
-- installed folder with a checkbox, its rating scale and its song count. Back goes back to run setup and
-- saves the choice to the profile (a guest's lasts until the game closes).
--
-- The screen's logic is Scripts/Roguelike/FoldersView.lua. There's no
-- mock-up for it; it follows run setup's rows in the pixel style.
-- -----------------------------------------------------------------------

local View, Folders = Roguelike.FoldersView, Roguelike.Folders
local Game = Roguelike.Game
local UI = Game.UI
local C = UI.C

local player = Game.Session.Player()
local installed = Game.Songs.Installed()
local lengths = Game.Songs.FolderLengths(installed)
local guest = not PROFILEMAN:IsPersistentProfile(player)
-- the song lists, { name, count }; a guest has none
local lists = nil
if not guest then
	lists = {}
	for _, list in ipairs(Game.SaveFile.Lists(player)) do lists[#lists + 1] = { name = list.name, count = #list.ids } end
end
local view = View.New(Game.Session.Folders(), installed, lengths, lists)
local leaving = false

local LIST_X, LIST_W, LIST_TOP = 40, 780, 112
local ROW_H, ROW_GAP = 40, 6
local row_y = function(i) return LIST_TOP + (i - 1) * (ROW_H + ROW_GAP) end
local VALUE_X = 560
-- the middle of a setting row's value (Max length, Charts)
local SETTING_X = 400

-- -----------------------------------------------------------------------
-- acting

local leave = function(choice)
	if leaving then return end
	leaving = true
	Game.Session.SetFolders(choice)
	Game.Sound.Play("back")
	SCREENMAN:GetTopScreen():SetNextScreenName("ScreenRoguelikeSetup"):StartTransitioningScreen("SM_GoToNextScreen")
end

-- open a song list in the builder; new makes one first, named List 1,
-- List 2 ..., and picks it for runs
local open_list = function(name, choice, new)
	if leaving then return end
	leaving = true
	if new then
		local names = {}
		for _, list in ipairs(lists) do names[#names + 1] = list.name end
		name = Roguelike.SongLists.NewName(names)
		Game.SaveFile.WriteList(player, name, {})
		Folders.SetMode(choice, "list", name)
	end
	Game.Session.SetFolders(choice)
	Game.ListToEdit = name
	Game.Sound.Play("select")
	SCREENMAN:GetTopScreen():SetNextScreenName("ScreenRoguelikeList"):StartTransitioningScreen("SM_GoToNextScreen")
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
	-- held Up and Down scroll; other buttons act once per press
	if event.type == "InputEventType_Repeat" and button ~= "Up" and button ~= "Down" then return false end
	local action = View.Input(view, button)
	if action and action.go == "back" then leave(action.choice) return false end
	if action and (action.go == "edit" or action.go == "new") then
		open_list(action.name, action.choice, action.go == "new")
		return false
	end
	Game.Sound.Play((button == "Up" or button == "Down") and "move" or "select")
	MESSAGEMAN:Broadcast("RoguelikeFoldersRefresh")
	return false
end

-- -----------------------------------------------------------------------
-- actors

local t = Def.ActorFrame{
	OnCommand = function(self)
		SCREENMAN:GetTopScreen():AddInputCallback(input)
		for p in ivalues(PlayerNumber) do SCREENMAN:set_input_redirected(p, true) end
		MESSAGEMAN:Broadcast("RoguelikeFoldersRefresh")
	end,
	OffCommand = function(self)
		for p in ivalues(PlayerNumber) do SCREENMAN:set_input_redirected(p, false) end
	end,
	Def.Quad{ InitCommand = function(self) self:FullScreen():diffuse(C.bg) end },
}

-- top bar
t[#t + 1] = UI.Quad{ x = 0, y = 0, w = 1280, h = 72, color = C.bar }
t[#t + 1] = UI.Quad{ x = 0, y = 72, w = 1280, h = 4, color = C.divider }
t[#t + 1] = UI.Text{ font = "heading", size = 20, x = 32, y = 37, color = C.gold, text = "SONG FOLDERS" }
t[#t + 1] = UI.Text{ font = "body", size = 18, x = 340, y = 37, color = C.muted, maxwidth = 900,
	text = #installed .. (#installed == 1 and " folder installed" or " folders installed")
		.. (guest and " \194\183 guest: kept until the game closes" or "") }

-- the rows
for i = 1, View.Visible do
	local y = row_y(i)
	local cy = y + ROW_H / 2
	t[#t + 1] = Def.ActorFrame{
		Name = "Row" .. i,
		RoguelikeFoldersRefreshMessageCommand = function(self)
			local r = View.Row(view, view.top + i - 1)
			self:visible(r ~= nil)
			if not r then return end
			local sel = r.selected
			UI.ColorPanel(self:GetChild("Panel"), sel and C.goldFill or C.panel, sel and C.gold or nil)

			local box = self:GetChild("Box")
			local setting = r.kind == "length" or r.kind == "charts"
			box:visible(not setting and r.kind ~= "new")
			if not setting then
				UI.ColorPanel(box, r.on and (sel and C.gold or C.cyan) or C.bg, sel and C.gold or C.border)
			end

			-- settings: a short label, the value in the middle between its
			-- arrows, the note on the right; folders: the name, the scale
			-- chip at VALUE_X, the song count on the right
			-- long folder names step down a size, then are cut, not squeezed
			UI.Fit(self:GetChild("Label"), r.kind == "new" and ("+ " .. r.label) or r.label, { font = "semibold", size = 19, min = 15, width = 440, cut = true })
			self:GetChild("Label"):diffuse(sel and C.gold or (r.on == false and C.muted or C.text))
				:x(UI.X(setting and 60 or 96)):maxwidth(UI.P(setting and 170 or 400) / UI.Zoom("semibold", 19))
			local value = self:GetChild("Value"):settext(r.value or ""):diffuse(sel and C.gold or C.text)
				:x(UI.X(setting and SETTING_X or VALUE_X))
			UI.Fit(self:GetChild("Desc"), r.desc or "", { font = "body", size = 16, min = 13, width = 230, cut = true })
			self:GetChild("Desc"):diffuse(sel and C.goldText or C.muted)
				:maxwidth(UI.P(setting and 200 or ((r.kind == "mode" or r.kind == "list" or r.kind == "new") and 320 or 170)) / UI.Zoom("body", 16))
			local half = setting and (value:GetZoomedWidth() / UI.S / 2 + 18) or 52
			local mid = setting and SETTING_X or VALUE_X
			self:GetChild("ArrowL"):x(UI.X(mid - half))
			self:GetChild("ArrowR"):x(UI.X(mid + half))
			local chip = self:GetChild("Chip")
			chip:visible(r.scale ~= nil)
			if r.scale then
				local ddr = r.scale ~= "ITG"
				UI.ColorPanel(chip, sel and C.goldFill or C.bg, sel and C.gold or (ddr and C.purple or C.border))
				self:GetChild("ChipText"):settext(r.scale):diffuse(sel and C.gold or (ddr and C.purple or C.muted))
			end
			self:GetChild("ChipText"):visible(r.scale ~= nil)
			local arrows = sel and (setting or r.kind == "folder")
			self:GetChild("ArrowL"):visible(arrows):diffuse(C.gold)
			self:GetChild("ArrowR"):visible(arrows):diffuse(C.gold)
		end,

		UI.Panel{ Name = "Panel", x = LIST_X, y = y, w = LIST_W, h = ROW_H, fill = C.panel, border = C.gold },
		UI.Panel{ Name = "Box", x = 62, y = cy - 9, w = 18, h = 18, fill = C.bg, border = C.border },
		UI.Text{ Name = "Label", font = "semibold", size = 19, x = 96, y = cy, maxwidth = 440 },
		UI.Text{ Name = "Value", font = "heading", size = 14, x = VALUE_X, y = cy + 1, align = 0.5, maxwidth = 300 },
		UI.Panel{ Name = "Chip", x = VALUE_X - 44, y = cy - 12, w = 88, h = 24, fill = C.bg, border = C.border },
		UI.Text{ Name = "ChipText", font = "semibold", size = 16, x = VALUE_X, y = cy, align = 0.5, maxwidth = 80 },
		UI.Text{ Name = "Desc", font = "body", size = 16, x = LIST_X + LIST_W - 20, y = cy, align = 1, maxwidth = 230 },
		UI.Icon{ Name = "ArrowL", name = "arrow", x = VALUE_X - 52, y = cy, size = 2, rot = 270 },
		UI.Icon{ Name = "ArrowR", name = "arrow", x = VALUE_X + 52, y = cy, size = 2, rot = 90 },
	}
end

-- more above / below the visible rows
t[#t + 1] = UI.Icon{ name = "arrow", x = LIST_X + LIST_W / 2, y = LIST_TOP - 14, size = 2,
	RoguelikeFoldersRefreshMessageCommand = function(self) self:visible(view.top > 1):diffuse(C.muted) end }
t[#t + 1] = UI.Icon{ name = "arrow", x = LIST_X + LIST_W / 2, y = row_y(View.Visible + 1) + 2, size = 2, rot = 180,
	RoguelikeFoldersRefreshMessageCommand = function(self)
		self:visible(view.top + View.Visible - 1 < #View.Rows(view)):diffuse(C.muted)
	end }

-- the status line: the choice and its songs
t[#t + 1] = UI.Text{ Name = "Status", font = "body", size = 18, x = LIST_X, y = row_y(View.Visible + 1) + 28, maxwidth = LIST_W,
	RoguelikeFoldersRefreshMessageCommand = function(self)
		local text, warn = View.Status(view)
		self:settext(text):diffuse(warn and C.redText or C.soft)
	end }

-- the help panel
local HELP_X, HELP_W = 860, 380
local help = {
	length = { "MAX LENGTH", "Songs longer than this are left out. 2:20 keeps runs quick; 3:00 or Any let in longer songs, so runs take longer." },
	charts = { "CHARTS", "Which charts runs use. Some packs rate Hard and Expert close together, so a band can catch both: Expert only or Hard only keeps one per song, and Hardest per song keeps each song's top chart. Names follow your folders: DDR folders say Expert and Challenge. Edits are never used." },
	starter = { "STARTER LIST", "The Club Fantastic packs that come with ITGmania. Run codes name the starter list, so anyone can play your seed." },
	all = { "ALL FOLDERS", "Every installed folder, and any you install later. Uncheck folders below to leave them out. Start here turns every folder back on." },
	folder = { "FOLDER", "Start checks or unchecks this folder. Left and Right set how its charts are rated:" },
	list = { "SONG LIST", "Your own pick of charts from any folders. Start uses it for runs; Right opens it to add or take off charts, rename it or delete it.\n\nEach list is a file in your profile's Roguelike/lists folder: copy it into a friend's to share it." },
	new = { "NEW SONG LIST", "Makes a new list, picks it for runs and opens it. Pick a folder, then the songs and charts you want from it, from as many folders as you like.\n\nRuns need at least 30 charts in your difficulty band." },
}
-- what each rating scale means, under the folder help
local scale_help = {
	itg = "ITG: old ITG (1-13), ITL and most packs today. Numbers are used as they are.",
	ddr10 = "DDR 1-10: classic DDR feet. 1-6 stay, 7 counts as 8, 8 as 9, 9 as 10, 10 as 12.",
	ddr19 = "DDR 1-19: DDR X to World. 10 counts as 6, 12 as 8, 14 as 9, 15 as 10, 17 as 12, 19 as 14.",
}
local help_text = function()
	local r = View.Row(view, view.index)
	local key = r.kind == "mode" and View.Rows(view)[view.index] or r.kind
	local text = help[key][2]
	if r.kind == "folder" then
		text = text .. "\n\n" .. scale_help[Folders.Scale(view.choice, r.label)]
			.. "\n\nRuns use ITG numbers, so folders rated differently can share a run."
	end
	return text
end
t[#t + 1] = UI.Panel{ x = HELP_X, y = LIST_TOP, w = HELP_W, h = 300, fill = C.panel, border = C.border }
t[#t + 1] = UI.Text{ Name = "HelpTitle", font = "heading", size = 11, x = HELP_X + 20, y = LIST_TOP + 30, color = C.cyan,
	maxwidth = HELP_W - 40,
	RoguelikeFoldersRefreshMessageCommand = function(self)
		local r = View.Row(view, view.index)
		local key = r.kind == "mode" and View.Rows(view)[view.index] or r.kind
		self:settext(help[key][1])
	end }
t[#t + 1] = Def.BitmapText{
	Font = UI.Fonts.body.path,
	InitCommand = function(self)
		local zoom = UI.Zoom("body", 17)
		self:zoom(zoom):halign(0):valign(0):xy(UI.X(HELP_X + 20), UI.Y(LIST_TOP + 52))
			:wrapwidthpixels(UI.P(HELP_W - 40) / zoom):maxheight(UI.P(196) / zoom):diffuse(C.soft)
	end,
	RoguelikeFoldersRefreshMessageCommand = function(self) self:settext(help_text()) end,
}
t[#t + 1] = UI.Text{ font = "body", size = 16, x = HELP_X + 20, y = LIST_TOP + 276, color = C.muted, maxwidth = HELP_W - 40,
	text = "Run summaries name your own folders." }

-- prompt bar
t[#t + 1] = UI.PromptBar({
	{ keys = { "up", "down" }, label = "Choose" },
	{ keys = { "left", "right" }, label = "Change / Edit" },
	{ keys = { "START" }, label = "Check" },
	{ keys = { "BACK" }, label = "Done" },
})

return t
