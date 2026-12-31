-- -----------------------------------------------------------------------
-- Roguelike: the song list builder, reached from the song folders screen
-- (Right on a song list, or New song list). Folders, then a folder's
-- songs, each with a chip for every chart; Start puts charts on the list
-- or takes them off. Back saves the list and goes back to the folders
-- screen. Renaming uses the engine's text entry screen.
--
-- The screen's logic is Scripts/Roguelike/ListView.lua. There's no
-- mock-up for it; it follows the song folders screen in the pixel style.
-- -----------------------------------------------------------------------

local View, SongLists = Roguelike.ListView, Roguelike.SongLists
local Game = Roguelike.Game
local UI = Game.UI
local C = UI.C

local player = Game.Session.Player()
local name = Game.ListToEdit or "List 1"
local choice = Game.Session.Folders()
local names, ids, joins = {}, {}, {}
for _, list in ipairs(Game.SaveFile.Lists(player)) do
	names[#names + 1] = list.name
	if list.name == name then ids, joins = list.ids, list.joins end
end
if not SongLists.Taken(names, name) then names[#names + 1] = name end
local band = Game.SaveFile.Band(player)
local view = View.New(name, ids, Game.Songs.Catalog(), names,
	{ band = band and { band.floor, band.ceiling } or nil, scales = choice.scales, joins = joins })
local leaving = false

local LIST_X, LIST_W, LIST_TOP = 40, 860, 112
local ROW_H, ROW_GAP = 40, 6
local row_y = function(i) return LIST_TOP + (i - 1) * (ROW_H + ROW_GAP) end
local CHIPS, CHIP_X, CHIP_W, CHIP_GAP = 6, 424, 70, 6

-- -----------------------------------------------------------------------
-- acting

local go_back = function()
	SCREENMAN:GetTopScreen():SetNextScreenName("ScreenRoguelikeFolders"):StartTransitioningScreen("SM_GoToNextScreen")
end

local leave = function(action)
	if leaving then return end
	leaving = true
	Game.SaveFile.WriteList(player, action.name, action.ids, action.joins)
	Game.ListToEdit = nil
	Game.Sound.Play("back")
	go_back()
end

local delete = function()
	if leaving then return end
	leaving = true
	Game.SaveFile.DeleteList(player, view.name)
	local now = Game.Session.Folders()
	if now.mode == "list" and now.list == view.name then
		Roguelike.Folders.SetMode(now, "starter")
		Game.Session.SetFolders(now)
	end
	Game.ListToEdit = nil
	Game.Sound.Play("back")
	go_back()
end

local redirect = function(on)
	for p in ivalues(PlayerNumber) do SCREENMAN:set_input_redirected(p, on) end
end

-- the engine's text entry, as Simply Love's song search opens it: input
-- goes back to the engine while it's up
local rename = function()
	redirect(false)
	SCREENMAN:AddNewScreenToTop("ScreenTextEntry")
	SCREENMAN:GetTopScreen():Load({
		Question = "Name this song list (letters, numbers and spaces)",
		InitialAnswer = view.name,
		MaxInputLength = SongLists.MaxName,
		OnOK = function(answer)
			redirect(true)
			local old = view.name
			if View.Rename(view, answer) and view.name ~= old then
				Game.SaveFile.WriteList(player, view.name, View.Ids(view), View.Joins(view))
				Game.SaveFile.DeleteList(player, old)
				local now = Game.Session.Folders()
				if now.mode == "list" and now.list == old then
					now.list = view.name
					Game.Session.SetFolders(now)
				end
				Game.ListToEdit = view.name
			end
			MESSAGEMAN:Broadcast("RoguelikeListRefresh")
		end,
		OnCancel = function()
			redirect(true)
			MESSAGEMAN:Broadcast("RoguelikeListRefresh")
		end,
	})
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
	if action and action.go == "back" then leave(action) return false end
	if action and action.go == "delete" then delete() return false end
	if action and action.go == "rename" then
		Game.Sound.Play("select")
		rename()
		return false
	end
	Game.Sound.Play((button == "Up" or button == "Down") and "move" or (button == "Back" and "back" or "select"))
	MESSAGEMAN:Broadcast("RoguelikeListRefresh")
	return false
end

-- -----------------------------------------------------------------------
-- actors

local t = Def.ActorFrame{
	OnCommand = function(self)
		SCREENMAN:GetTopScreen():AddInputCallback(input)
		redirect(true)
		MESSAGEMAN:Broadcast("RoguelikeListRefresh")
	end,
	OffCommand = function(self) redirect(false) end,
	Def.Quad{ InitCommand = function(self) self:FullScreen():diffuse(C.bg) end },
}

-- top bar: the list's name, and the folder when in one
t[#t + 1] = UI.Quad{ x = 0, y = 0, w = 1280, h = 72, color = C.bar }
t[#t + 1] = UI.Quad{ x = 0, y = 72, w = 1280, h = 4, color = C.divider }
t[#t + 1] = UI.Text{ font = "heading", size = 20, x = 32, y = 37, color = C.gold, text = "SONG LIST" }
t[#t + 1] = UI.Text{ Name = "Where", font = "body", size = 18, x = 270, y = 37, maxwidth = 960,
	RoguelikeListRefreshMessageCommand = function(self)
		local where = view.level == "stages" and "Setlist order" or (view.folder or "Folders")
		self:settext(view.name .. " \194\183 " .. where):diffuse(C.soft)
	end }

-- the rows
for i = 1, View.Visible do
	local y = row_y(i)
	local cy = y + ROW_H / 2
	local row = Def.ActorFrame{
		Name = "Row" .. i,
		RoguelikeListRefreshMessageCommand = function(self)
			local r = View.Row(view, view.top + i - 1)
			self:visible(r ~= nil)
			if not r then return end
			local sel = r.selected
			UI.ColorPanel(self:GetChild("Panel"), sel and C.goldFill or C.panel, sel and C.gold or nil)
			local box = self:GetChild("Box")
			local boxed = r.kind == "pack" or r.kind == "folder" or r.kind == "song"
			box:visible(boxed)
			if boxed then UI.ColorPanel(box, r.on and (sel and C.gold or C.cyan) or C.bg, sel and C.gold or C.border) end
			local labelColor = r.kind == "delete" and C.redText or (sel and C.gold or (r.on == false and C.muted or C.text))
			-- long song titles step down a size, then are cut, not squeezed;
			-- a song's title stops short of its chart chips
			UI.Fit(self:GetChild("Label"), r.label or "", { font = "semibold", size = 19, min = 15, width = r.chips and 316 or 420, cut = true })
			self:GetChild("Label"):diffuse(labelColor):x(UI.X(boxed and 96 or (r.indent and 92 or 60)))
			self:GetChild("Value"):settext(r.value or ""):diffuse(sel and C.gold or C.text)
			self:GetChild("Desc"):visible(r.chips == nil)
			UI.Fit(self:GetChild("Desc"), r.desc or "", { font = "body", size = 16, min = 13, width = 300, cut = true })
			self:GetChild("Desc"):diffuse(r.warn and C.redText or (sel and C.goldText or C.muted))
			for k = 1, CHIPS do
				local chip = r.chips and r.chips[k]
				local panel, text = self:GetChild("Chip" .. k), self:GetChild("ChipText" .. k)
				panel:visible(chip ~= nil)
				text:visible(chip ~= nil)
				if chip then
					UI.ColorPanel(panel, chip.on and (chip.selected and C.gold or C.cyan) or (chip.selected and C.goldFill or C.bg),
						chip.selected and C.gold or (chip.on and C.cyan or C.border))
					text:settext(chip.label):diffuse(chip.on and C.bg or (chip.selected and C.gold or C.soft))
				end
			end
		end,

		UI.Panel{ Name = "Panel", x = LIST_X, y = y, w = LIST_W, h = ROW_H, fill = C.panel, border = C.gold },
		UI.Panel{ Name = "Box", x = 62, y = cy - 9, w = 18, h = 18, fill = C.bg, border = C.border },
		UI.Text{ Name = "Label", font = "semibold", size = 19, x = 96, y = cy, maxwidth = 420 },
		UI.Text{ Name = "Value", font = "semibold", size = 19, x = 200, y = cy, maxwidth = 440 },
		UI.Text{ Name = "Desc", font = "body", size = 16, x = LIST_X + LIST_W - 20, y = cy, align = 1, maxwidth = 300 },
	}
	for k = 1, CHIPS do
		local x = CHIP_X + (k - 1) * (CHIP_W + CHIP_GAP)
		row[#row + 1] = UI.Panel{ Name = "Chip" .. k, x = x, y = cy - 13, w = CHIP_W, h = 26, fill = C.bg, border = C.border }
		row[#row + 1] = UI.Text{ Name = "ChipText" .. k, font = "semibold", size = 15, x = x + CHIP_W / 2, y = cy,
			align = 0.5, maxwidth = CHIP_W - 8 }
	end
	t[#t + 1] = row
end

-- more above / below the visible rows
t[#t + 1] = UI.Icon{ name = "arrow", x = LIST_X + LIST_W / 2, y = LIST_TOP - 14, size = 2,
	RoguelikeListRefreshMessageCommand = function(self) self:visible(view.top > 1):diffuse(C.muted) end }
t[#t + 1] = UI.Icon{ name = "arrow", x = LIST_X + LIST_W / 2, y = row_y(View.Visible + 1) + 2, size = 2, rot = 180,
	RoguelikeListRefreshMessageCommand = function(self)
		self:visible(view.top + View.Visible - 1 < #View.Rows(view)):diffuse(C.muted)
	end }

-- the status line: the list's size and whether runs can use it, or why a
-- rename didn't take
t[#t + 1] = UI.Text{ Name = "Status", font = "body", size = 18, x = LIST_X, y = row_y(View.Visible + 1) + 28, maxwidth = LIST_W,
	RoguelikeListRefreshMessageCommand = function(self)
		if view.message then self:settext(view.message):diffuse(C.redText) return end
		local text, warn = View.Status(view)
		self:settext(text):diffuse(warn and C.redText or C.soft)
	end }

-- the help panel
local HELP_X, HELP_W, HELP_H = 924, 316, 460
local help = {
	name = { "NAME", "Start to rename the list. It's saved as a file with this name in your profile's Roguelike/lists folder." },
	delete = { "DELETE", "Press Start twice to delete this list. Runs already started with it keep their songs." },
	pack = { "FOLDER", "Start opens this folder to pick its songs and charts. The count is how many of its charts are on the list." },
	folder = { "WHOLE FOLDER", "Start puts every chart in this folder on the list, or takes them all off when they're all on." },
	song = { "SONG", "Left and Right pick a chart, Start puts it on the list or takes it off. ALL does every chart of the song." },
	order = { "SETLIST ORDER", "Start shows the list's charts in order, as a setlist plays them: one stage after another. There you can give a stage more than one chart to choose from." },
	chart = { "STAGE", "Start makes this chart another choice for the stage above (+), or its own stage again. Left and Right move it earlier or later. A stage offers up to 4 charts; a boss plays its stage's first one." },
}
t[#t + 1] = UI.Panel{ x = HELP_X, y = LIST_TOP, w = HELP_W, h = HELP_H, fill = C.panel, border = C.border }
t[#t + 1] = UI.Text{ Name = "HelpTitle", font = "heading", size = 11, x = HELP_X + 20, y = LIST_TOP + 30, color = C.cyan,
	maxwidth = HELP_W - 40,
	RoguelikeListRefreshMessageCommand = function(self) self:settext(help[View.Row(view, view.index).kind][1]) end }
t[#t + 1] = Def.BitmapText{
	Name = "HelpText",
	Font = UI.Fonts.body.path,
	InitCommand = function(self)
		local zoom = UI.Zoom("body", 17)
		self:zoom(zoom):halign(0):valign(0):xy(UI.X(HELP_X + 20), UI.Y(LIST_TOP + 52))
			:wrapwidthpixels(UI.P(HELP_W - 40) / zoom):maxheight(UI.P(200) / zoom):diffuse(C.soft)
	end,
	RoguelikeListRefreshMessageCommand = function(self) self:settext(help[View.Row(view, view.index).kind][2]) end,
}
t[#t + 1] = UI.Text{ font = "heading", size = 10, x = HELP_X + 20, y = LIST_TOP + 290, color = C.cyan, text = "CHARTS BY METER" }
t[#t + 1] = Def.BitmapText{
	Name = "Meters",
	Font = UI.Fonts.body.path,
	InitCommand = function(self)
		local zoom = UI.Zoom("body", 17)
		self:zoom(zoom):halign(0):valign(0):xy(UI.X(HELP_X + 20), UI.Y(LIST_TOP + 308))
			:wrapwidthpixels(UI.P(HELP_W - 40) / zoom):maxheight(UI.P(130) / zoom):diffuse(C.text)
	end,
	RoguelikeListRefreshMessageCommand = function(self) self:settext(View.MeterLine(view)) end,
}

-- prompt bar
t[#t + 1] = UI.PromptBar({
	{ keys = { "up", "down" }, label = "Choose" },
	{ keys = { "left", "right" }, label = "Chart" },
	{ keys = { "START" }, label = "Open / Add" },
	{ keys = { "BACK" }, label = "Save & back" },
})

return t
