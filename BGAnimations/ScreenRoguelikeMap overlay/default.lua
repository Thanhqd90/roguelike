-- -----------------------------------------------------------------------
-- Roguelike: the run map. Choose the next node; songs go to gameplay, and
-- every song is followed by the shop (ScreenRoguelikeShop). A waiting
-- reward is picked here too. After a song is chosen, Start again within
-- a moment opens Simply Love's options screen, which comes back here and
-- goes straight on to the song (MapView.OptionsWindow).
-- The screen's logic is Scripts/Roguelike/MapView.lua; this file draws
-- it, passes it button presses and the timer, and acts on what it asks.
--
-- Layout follows docs/ui/mockups/Map.dc.html: the top bar with hearts,
-- coins and power-ups, the map on the left, the song, boss and curse
-- panels on the right, and the prompt bar with the timer.
-- -----------------------------------------------------------------------

local MapView, RunState = Roguelike.MapView, Roguelike.RunState
local Game = Roguelike.Game
local UI = Game.UI
local C = UI.C

local session = Game.Current

-- No run in memory (shouldn't happen): go back to run setup.
if not (session and session.run) then
	return Def.ActorFrame{
		OnCommand = function(self)
			SCREENMAN:GetTopScreen():StartTransitioningScreen("SM_GoToPrevScreen")
		end,
	}
end

-- Back from a song: finish it if it was failed, and the run is ours again.
Game.Gameplay.Settle(session)
session.inSong = nil

local run, pn, player = session.run, session.pn, session.player

-- back from the options screen, opened for the chosen song: put Simply
-- Love's settings back, save the mods, and play the song
local play_now = Game.PlayAfterOptions
Game.PlayAfterOptions = nil
if Game.Options.Close() then Game.Options.SaveToProfile(player) end
-- the profile's worn title, beside the run's name (Titles.lua)
local worn_title = Game.SaveFile.Path(player) and Roguelike.Titles.Worn(Game.SaveFile.Progress(player)) or nil
local run_pool = Game.Songs.Cached(Roguelike.Folders.RunSpec(run))
-- Endless: the next cycle is built once the player reaches the map's last stretch
if Roguelike.Run.Extend(run, run_pool) then
	Trace("[Roguelike] Endless: built cycle " .. tostring(run.map.cycles) .. " (" .. #run.map.stretches .. " stretches)")
	Game.SaveFile.Write(player, run)
end
local view = MapView.New(run, pn, run_pool)
local leaving = false
-- Roguelike: from the run summary's View Map, a finished run's map to look
-- back over (Left and Right turn the stretches, Start goes back)
if session.viewMap and RunState.GetPlayer(run, pn).outcome then MapView.StartViewing(view, run, pn) end

-- Dev shortcut: in a dev copy (one with Save/Roguelike-dev.txt), holding
-- Select or F9 for a second credits the highlighted song as cleared
-- without playing it (MapView.DevFinish). Players never have the file.
local DEV = FILEMAN:DoesFileExist("/Save/Roguelike-dev.txt")
local DEV_HOLD = 1
local dev_held = nil  -- seconds held, while held

-- -----------------------------------------------------------------------
-- styles

local hex = function(h) return color(h) end

local KIND_STYLE = {
	song = { fill = C.panel, border = C.border, text = C.text },
	elite = { fill = hex("#4A1E2A"), border = C.redDeep, text = C.redText },
	shop = { fill = hex("#4A3A1E"), border = C.gold, text = C.gold },
	rest = { fill = hex("#1E4A2E"), border = C.green, text = C.green },
	event = { fill = hex("#3B2A52"), border = C.purple, text = C.purple },
	miniboss = { fill = hex("#5D275D"), border = C.purple, text = C.text },
	boss = { fill = hex("#4A1E2A"), border = C.red, text = C.text },
}

local RARITY = {
	common = { fill = C.key, border = C.muted },
	uncommon = { fill = hex("#1E3A52"), border = C.cyanDeep },
	rare = { fill = hex("#4A3A1E"), border = C.gold },
	level = { fill = hex("#1E4A2E"), border = C.green },
	rest = { fill = hex("#1E4A2E"), border = C.green },
	event = { fill = hex("#3B2A52"), border = C.purple },
	leave = { fill = C.panel, border = C.border },
}
local RARITY_TEXT = { common = C.muted, uncommon = C.cyan, rare = C.gold, level = C.green, rest = C.green,
	event = C.purple, leave = C.muted }
local RARITY_LABEL = { level = "LEVEL UP", rest = "REST STOP", event = "EVENT", leave = "LEAVE" }

local PANEL_COLORS = { cyan = C.cyan, red = C.redText, gold = C.gold, green = C.green, purple = C.purple }

local MAX_NODES = 32
local MAX_HEARTS = 15
-- top-bar hearts: the gap from one to the next, and the room they share
local HEART_STEP, HEART_ROOM = 33, 360
-- Roguelike: the CURSED chip in the top bar, in mock-up px
local CHIP_W = 124
-- power-up slots: 5, up to 7 on longer runs once mini bosses open more
-- (RunState.Slots). The count can't change while this screen is up: a
-- slot opens when the boss song's result is settled, before the map.
local SLOTS = Roguelike.RunState.Slots(Roguelike.RunState.GetPlayer(run, pn))
-- the slot row is right-aligned: each slot past 5 moves it 52 px left
local SLOT_SHIFT = (SLOTS - 5) * 52

-- -----------------------------------------------------------------------
-- acting on the map

-- What every part of the screen draws from, worked out once per change.
local shown = {}
local hint_cache = {}
local refresh = function()
	MapView.Refresh(view, run, pn)
	shown.layout = MapView.Layout(run, pn, view.viewing and view.stretch or nil)
	shown.highlighted = MapView.Highlighted(view, run, pn)
	shown.reroll = MapView.RerollCard(view, run, pn)
	shown.mode = MapView.Mode(run, pn)
	-- the before-the-song panel is part of the map, drawn as its own mode
	if shown.mode == "map" and view.prep then shown.mode = "prep" end
	if shown.mode == "over" and view.viewing then shown.mode = "viewing" end
	shown.prepRows = view.prep and MapView.PrepRows(view, run, pn) or {}
	-- a level up's fanfare, once, when its panel opens
	local reward = shown.mode == "reward" and Roguelike.Rewards.Current(Roguelike.RunState.GetPlayer(run, pn)) or nil
	local level = reward and reward.kind == "level" and reward.id or nil
	if level and level ~= shown.level then Game.Sound.Play("levelup") end
	shown.level = level
	-- an event's chime, once, when it opens
	local event = reward and reward.kind == "event" and reward.id or nil
	if event and event ~= shown.event then Game.Sound.Play("event") end
	shown.event = event
	-- Roguelike: a first-run tip (Hints.lua), one at a time, while choosing
	-- a stop; the map's timer waits while it's open
	if not view.hint and not play_now and not leaving and shown.mode == "map" and not MapView.OptionsWindow(view) then
		Roguelike.Hints.Open(view, Game.Hints.Next(session, "map", hint_cache))
	end
	MESSAGEMAN:Broadcast("RoguelikeMapRefresh")
end


local save = function() Game.SaveFile.Write(player, run) end

local act
act = function(action)
	if not action then return end
	if action.go == "save" then
		save()
	elseif action.go == "play" then
		-- a moment to press Start again for the options first
		save()
		MapView.OpenOptionsWindow(view)
	elseif action.go == "options" then
		local record = Roguelike.Run.Song(run, pn)
		local ok, reason = false, "not on a song"
		if record then ok, reason = Game.Options.Open(player, { record }, record.meter - 1, "ScreenRoguelikeMap") end
		if not ok then
			-- no options screen: play the song anyway
			Trace("[Roguelike] options before the song: " .. tostring(reason))
			act({ go = "song" })
			return
		end
		Game.PlayAfterOptions = true
		leaving = true
		SCREENMAN:GetTopScreen():SetNextScreenName("ScreenPlayerOptions"):StartTransitioningScreen("SM_GoToNextScreen")
	elseif action.go == "song" then
		local ok, reason = Game.Gameplay.Prepare(session)
		if not ok then
			view.message, view.warn = "This song can't be played: " .. tostring(reason) .. ".", true
			save()
			return
		end
		leaving = true
		SCREENMAN:GetTopScreen():SetNextScreenName(Branch.GameplayScreen()):StartTransitioningScreen("SM_GoToNextScreen")
	elseif action.go == "shop" then
		save()
		leaving = true
		SCREENMAN:GetTopScreen():SetNextScreenName("ScreenRoguelikeShop"):StartTransitioningScreen("SM_GoToNextScreen")
	elseif action.go == "end" then
		session.viewMap = nil
		save()
		leaving = true
		SCREENMAN:GetTopScreen():SetNextScreenName("ScreenRoguelikeSummary"):StartTransitioningScreen("SM_GoToNextScreen")
	elseif action.go == "quit" then
		save()
		leaving = true
		SCREENMAN:GetTopScreen():StartTransitioningScreen("SM_GoToPrevScreen")
	end
end

local BUTTONS = {
	MenuUp = "Up", MenuDown = "Down", MenuLeft = "Left", MenuRight = "Right",
	Start = "Start", Back = "Back",
}

local is_dev_button = function(event)
	if not DEV then return false end
	local d = event.DeviceInput
	if d and d.device == "InputDevice_Key" and d.button == "DeviceButton_F9" then return true end
	return event.PlayerNumber == player and event.GameButton == "Select"
end

local input = function(event)
	if leaving then return false end
	if is_dev_button(event) then
		if event.type == "InputEventType_FirstPress" then
			dev_held = 0
			view.message, view.warn = "Dev: keep holding to clear the highlighted song...", false
			refresh()
		elseif event.type == "InputEventType_Release" and dev_held then
			dev_held = nil
			view.message = nil
			refresh()
		end
		return false
	end
	if event.type == "InputEventType_Release" then return false end
	if event.PlayerNumber ~= player then return false end
	local button = BUTTONS[event.GameButton]
	if not button then return false end
	-- a tip open: Start or Back closes it
	if view.hint then
		if event.type == "InputEventType_FirstPress" and Game.Hints.Input(session, view, button, hint_cache) and not view.hint then
			refresh()
		end
		return false
	end
	-- a song chosen: only Start (for the options) does anything
	if MapView.OptionsWindow(view) then
		if event.type ~= "InputEventType_FirstPress" then return false end
		local action = MapView.OptionsInput(view, button)
		if action then
			Game.Sound.Play("select")
			act(action)
		end
		return false
	end
	if event.type == "InputEventType_Repeat" and button ~= "Left" and button ~= "Right" then return false end
	local before = view.message
	local action = MapView.Input(view, run, pn, button)
	act(action)
	Game.Sound.Menu(view, button, action, before)
	if not leaving then refresh() end
	return false
end

local show_time = function(self)
	local timer = self:GetChild("Timer")
	if timer then
		local s = math.max(0, math.ceil(view.timer))
		timer:GetChild("Time"):settext(("%d:%02d"):format(math.floor(s / 60), s % 60))
	end
end

local update = function(self, delta)
	if leaving then return end
	if dev_held then
		dev_held = dev_held + delta
		if dev_held >= DEV_HOLD then
			dev_held = nil
			local before = view.message
			local action = MapView.DevFinish(view, run, pn)
			act(action)
			Game.Sound.Menu(view, nil, action, before)
			if not leaving then refresh() end
		end
	end
	-- a tip open: the map's time waits (and shows where it stopped)
	if view.hint then show_time(self); return end
	-- a song chosen: the moment for the options, then the song
	if MapView.OptionsWindow(view) then
		local action = MapView.OptionsTick(view, delta)
		local left = MapView.OptionsWindow(view)
		local bar = self:GetChild("OptionsWindow")
		if bar then bar:GetChild("Fill"):zoomtowidth(UI.P(472) * (left and (left / MapView.OptionsSeconds) or 0)) end
		if action then act(action) end
		return
	end
	local before = view.message
	local action = MapView.Tick(view, run, pn, delta)
	if action then
		act(action)
		Game.Sound.Menu(view, nil, action, before)
		if not leaving then refresh() end
	end
	show_time(self)
end

-- -----------------------------------------------------------------------
-- the root frame

local t = Def.ActorFrame{
	InitCommand = function(self) self:SetUpdateFunction(update) end,
	OnCommand = function(self)
		SCREENMAN:GetTopScreen():AddInputCallback(input)
		for p in ivalues(PlayerNumber) do SCREENMAN:set_input_redirected(p, true) end
		save()
		refresh()
		-- a shop left open (save and quit inside it) comes back first
		if shown.mode == "shop" then act({ go = "shop" })
		elseif shown.mode == "over" then act({ go = "end" })
		elseif play_now then act({ go = "song" }) end
	end,
	OffCommand = function(self)
		for p in ivalues(PlayerNumber) do SCREENMAN:set_input_redirected(p, false) end
	end,

	Def.Quad{ InitCommand = function(self) self:FullScreen():diffuse(C.bg) end },
}

-- the map area's grid: 40 px squares
local grid = Def.ActorFrame{}
for x = 40, 880, 40 do
	grid[#grid + 1] = UI.Quad{ x = x, y = 76, w = 2, h = 588, color = hex("#20233A") }
end
for y = 116, 660, 40 do
	grid[#grid + 1] = UI.Quad{ x = 0, y = y, w = 900, h = 2, color = hex("#20233A") }
end
t[#t + 1] = grid

t[#t + 1] = UI.Text{ font = "heading", size = 12, x = 32, y = 104, color = C.muted, text = "CHOOSE YOUR PATH",
	-- Roguelike: looking back over a finished run
	RoguelikeMapRefreshMessageCommand = function(self)
		self:settext(shown.mode == "viewing" and "YOUR RUN'S MAP" or "CHOOSE YOUR PATH")
	end }
-- the theme bonuses that are on (Themes.lua)
t[#t + 1] = UI.Text{ font = "heading", size = 10, x = 868, y = 105, align = 1, color = C.gold, maxwidth = 560,
	RoguelikeMapRefreshMessageCommand = function(self)
		local build = Roguelike.Themes.BarText(run.players[pn])
		self:visible(build ~= nil and shown.mode == "map"):settext(build or "")
	end }

-- -----------------------------------------------------------------------
-- links: dashed lines, 4 px wide, 8 on and 8 off, in one actor. Columns
-- where every node links to every node share a rail (MapView.Segments).

local LINK_COLORS = { path = C.divider, past = C.divider, ahead = C.border, choice = C.border }

local dash_verts = function(layout, highlighted)
	local verts = {}
	local square = function(x, y, c)
		for _, p in ipairs({ { x - 2, y - 2 }, { x + 2, y - 2 }, { x + 2, y + 2 }, { x - 2, y + 2 } }) do
			verts[#verts + 1] = { { UI.X(p[1]), UI.Y(p[2]), 0 }, c }
		end
	end
	for _, l in ipairs(MapView.Segments(layout)) do
		local c = LINK_COLORS[l.state] or C.border
		-- the route to the highlighted choice
		if highlighted and l.choices[highlighted] then c = C.cyan end
		local dx, dy = l.x2 - l.x1, l.y2 - l.y1
		local len = math.sqrt(dx * dx + dy * dy)
		local ux, uy = dx / len, dy / len
		local nx, ny = -uy * 2, ux * 2
		-- the ends, so a rail's corners meet whatever the dashes do
		square(l.x1, l.y1, c)
		square(l.x2, l.y2, c)
		local d = 0
		while d < len do
			local e = math.min(d + 8, len)
			local ax, ay = l.x1 + ux * d, l.y1 + uy * d
			local bx, by = l.x1 + ux * e, l.y1 + uy * e
			for _, p in ipairs({ { ax + nx, ay + ny }, { bx + nx, by + ny }, { bx - nx, by - ny }, { ax - nx, ay - ny } }) do
				verts[#verts + 1] = { { UI.X(p[1]), UI.Y(p[2]), 0 }, c }
			end
			d = d + 16
		end
	end
	return verts
end

t[#t + 1] = Def.ActorMultiVertex{
	InitCommand = function(self) self:SetDrawState({ Mode = "DrawMode_Quads" }) end,
	RoguelikeMapRefreshMessageCommand = function(self)
		local verts = dash_verts(shown.layout, shown.highlighted)
		self:SetVertices(verts):SetDrawState({ Mode = "DrawMode_Quads", First = 1, Num = #verts })
	end,
}

-- -----------------------------------------------------------------------
-- nodes

local square = function(name)
	return Def.Quad{ Name = name, InitCommand = function(self) self:zoomto(0, 0) end }
end

local style_node = function(frame, n, highlighted)
	local style = KIND_STYLE[n.kind] or KIND_STYLE.song
	local size = UI.P(n.size)
	local selected = n.id == highlighted and n.state == "choice"
	frame:xy(UI.X(n.x), UI.Y(n.y)):visible(true):diffusealpha(n.state == "passed" and 0.35 or 1)

	local ring, gap, border, fill = frame:GetChild("Ring"), frame:GetChild("Gap"), frame:GetChild("Border"), frame:GetChild("Fill")
	ring:visible(selected):zoomto(size + UI.P(16), size + UI.P(16)):diffuse(C.cyan)
	gap:visible(selected):zoomto(size + UI.P(8), size + UI.P(8)):diffuse(C.bg)
	local border_color = nil
	if n.state == "here" then border_color = C.text
	elseif n.state ~= "visited" and not selected then border_color = style.border end
	border:visible(border_color ~= nil):zoomto(size + UI.P(8), size + UI.P(8))
	if border_color then border:diffuse(border_color) end
	local fill_color = selected and C.cyan or (n.state == "visited" and C.panel or style.fill)
	fill:zoomto(size, size):diffuse(fill_color)

	local text = frame:GetChild("Text")
	text:visible(n.text ~= nil):settext(n.text or "")
	text:diffuse(selected and C.bg or (n.state == "visited" and C.muted or style.text))
	frame:GetChild("Coin"):visible(n.kind == "shop" and n.state ~= "visited")
	frame:GetChild("Skull"):visible(n.kind == "boss")

	local label = frame:GetChild("Label")
	label:settext(n.label or ""):y(size / 2 + UI.P(22))
	local label_color = C.muted
	if selected then label_color = C.cyan
	elseif n.state == "here" then label_color = C.text
	elseif n.kind == "boss" then label_color = C.redText end
	label:diffuse(label_color)
	-- a patch of background from the node's edge to under the label, so
	-- links pass under the label instead of through it
	local back = frame:GetChild("LabelBack")
	local w = (n.label or "") ~= "" and label:GetZoomedWidth() + UI.P(20) or 0
	-- (below the selection ring, which reaches 8 px past the node)
	local top, bottom = size / 2 + UI.P(8), label:GetY() + UI.P(12)
	back:y((top + bottom) / 2):zoomto(w, bottom - top):diffuse(C.bg)
end

for k = 1, MAX_NODES do
	t[#t + 1] = Def.ActorFrame{
		Name = "Node" .. k,
		InitCommand = function(self) self:visible(false) end,
		RoguelikeMapRefreshMessageCommand = function(self)
			local n = shown.layout.nodes[k]
			if not n then self:visible(false); return end
			style_node(self, n, shown.highlighted)
		end,
		square("Ring"), square("Gap"), square("Border"), square("Fill"),
		UI.Text{ Name = "Text", raw = true, font = "heading", size = 14, x = 0, y = 1, align = 0.5 },
		UI.Icon{ Name = "Coin", raw = true, name = "coin", x = 0, y = 0, size = 4 },
		UI.Icon{ Name = "Skull", raw = true, name = "skull", x = 0, y = 0, size = 4 },
		square("LabelBack"),
		UI.Text{ Name = "Label", raw = true, font = "body", size = 16, x = 0, y = 0, align = 0.5, color = C.muted },
	}
end

-- the line under the map for news and warnings
t[#t + 1] = UI.Text{ Name = "Message", font = "body", size = 17, x = 32, y = 632, color = C.soft, maxwidth = 840,
	RoguelikeMapRefreshMessageCommand = function(self)
		-- long lines (the start power-up's text) step down a size first
		UI.Fit(self, view.message or "", { font = "body", size = 17, min = 14, width = 840 }):diffuse(view.warn and C.redText or C.soft)
	end }

-- -----------------------------------------------------------------------
-- top bar

local top = Def.ActorFrame{
	Def.Quad{ InitCommand = function(self) self:halign(0):valign(0):zoomto(_screen.w, UI.Y(72)):diffuse(C.bar) end },
	Def.Quad{ InitCommand = function(self) self:halign(0):valign(0):y(UI.Y(72)):zoomto(_screen.w, UI.P(4)):diffuse(C.divider) end },
	UI.Text{ Name = "Title", font = "heading", size = 16, x = 32, y = 26, color = C.gold },
	UI.Text{ Name = "Worn", font = "body", size = 15, x = 32, y = 27, color = C.cyan },
	-- stops short of the hearts at x 384
	UI.Text{ Name = "Subtitle", font = "body", size = 16, x = 32, y = 52, color = C.muted, maxwidth = 336 },
	UI.Icon{ Name = "Coin", name = "coin", x = 0, y = 38, size = 3 },
	UI.Text{ Name = "Coins", font = "heading", size = 18, x = 0, y = 39 },
	UI.Text{ Name = "SlotsLabel", font = "body", size = 16, x = 986 - SLOT_SHIFT, y = 38, align = 1, color = C.muted },
	RoguelikeMapRefreshMessageCommand = function(self)
		local bar = MapView.TopBar(run, pn)
		self:GetChild("Title"):settext(bar.title)
		-- the worn title after the run's name, stopping short of the hearts
		local worn = self:GetChild("Worn")
		worn:visible(worn_title ~= nil)
		if worn_title then
			local x = 32 + self:GetChild("Title"):GetZoomedWidth() / UI.S + 12
			worn:x(UI.X(x))
			UI.Fit(worn, worn_title, { font = "body", size = 15, min = 11, width = 376 - x })
		end
		UI.Fit(self:GetChild("Subtitle"), bar.subtitle, { font = "body", size = 16, min = 13, width = 336 })
		-- the mock-up's 27 px hearts, 33 apart; closer and smaller if there
		-- are too many to fit before the coins
		local count = math.min(bar.maxHearts, MAX_HEARTS)
		local step = math.min(HEART_STEP, math.floor(HEART_ROOM / math.max(count, 1)))
		for i = 1, MAX_HEARTS do
			local h = self:GetChild("Heart" .. i)
			h:visible(not bar.gauge and i <= bar.maxHearts):diffuse(i <= bar.hearts and C.red or hex("#3B2A3E"))
			h:x(UI.X(384 + (i - 1) * step + step / 2 - 3)):zoom(step / HEART_STEP)
		end
		local coin_x = 384 + count * step + 14
		local gauge = self:GetChild("Gauge")
		gauge:visible(bar.gauge ~= nil)
		if bar.gauge then coin_x = 384 + UI.SetGauge(gauge, bar.gauge) + 20 end
		-- songs only: no coins or power-ups to show
		local full = not bar.songsOnly
		self:GetChild("Coin"):visible(full):x(UI.X(coin_x + 12))
		self:GetChild("Coins"):visible(full):x(UI.X(coin_x + 34)):settext(tostring(bar.coins))
		-- a curse takes the slots label's place
		self:GetChild("SlotsLabel"):visible(full and not bar.curse):settext(("POWER-UPS %d/%d"):format(#bar.powerups, bar.slots))
		UI.SetCurseChip(self:GetChild("Curse"), bar.curse, CHIP_W)
		for i = 1, SLOTS do
			local slot = self:GetChild("Slot" .. i)
			slot:visible(full)
			local p = bar.powerups[i]
			local style = p and RARITY[p.rarity] or { fill = C.bar, border = C.divider }
			slot:GetChild("Border"):diffuse(style.border)
			slot:GetChild("Fill"):diffuse(style.fill)
			slot:GetChild("Short"):settext(p and p.short or "")
		end
	end,
}
top[#top + 1] = UI.GaugeBar{ x = 384, y = 38 }
-- ends 12 px before the first power-up slot's border
top[#top + 1] = UI.CurseChip{ x = 983 - SLOT_SHIFT - CHIP_W, y = 15, w = CHIP_W }
for i = 1, MAX_HEARTS do
	-- white grid, tinted full or empty
	top[#top + 1] = UI.Icon{ Name = "Heart" .. i, name = "heart", x = 384 + (i - 1) * HEART_STEP + 13, y = 38, size = 3,
		colors = { ["#"] = { 1, 1, 1, 1 } } }
end
for i = 1, SLOTS do
	local x = 998 - SLOT_SHIFT + (i - 1) * 52
	top[#top + 1] = Def.ActorFrame{
		Name = "Slot" .. i,
		UI.Quad{ Name = "Border", x = x - 3, y = 15, w = 46, h = 46, color = C.divider },
		UI.Quad{ Name = "Fill", x = x, y = 18, w = 40, h = 40, color = C.bar },
		UI.Text{ Name = "Short", font = "heading", size = 9, x = x + 20, y = 39, align = 0.5 },
	}
end
t[#t + 1] = top

-- -----------------------------------------------------------------------
-- right column: the highlighted node, the boss, curses

local INFO_X, INFO_W = 904, 340

-- the STREAM tile's chart shape: a pixel bar per column, bottoms on one
-- line, cyan where it's stream (SongPool.Shape)
local SHAPE_W, SHAPE_H = 120, 20
local shape_bars = function(x, y)
	local bars = Def.ActorFrame{ Name = "Shape" }
	bars[#bars + 1] = UI.Quad{ Name = "Floor", x = x, y = y + SHAPE_H, w = SHAPE_W, h = 1, color = C.divider }
	for k = 1, Roguelike.SongPool.ShapeColumns do
		bars[#bars + 1] = UI.Quad{ Name = "B" .. k, x = x, y = y, w = 1, h = 1, color = C.border }
	end
	return bars
end
local draw_shape = function(frame, shape, x, y)
	local cols = Roguelike.SongPool.ShapeOf(shape)
	local step = math.floor(SHAPE_W / math.max(1, #cols))
	for k = 1, Roguelike.SongPool.ShapeColumns do
		local bar, col = frame:GetChild("B" .. k), cols[k]
		bar:visible(col ~= nil and col.notes > 0)
		if col then
			-- 24 notes a measure fills the tile; a quiet measure still shows a pixel
			local h = math.max(1, math.floor(math.min(col.notes, 24) / 24 * SHAPE_H + 0.5))
			bar:xy(UI.X(x + (k - 1) * step), UI.Y(y + SHAPE_H - h)):zoomto(UI.P(math.max(1, step - 1)), UI.P(h))
				:diffuse(col.stream and C.cyan or C.border)
		end
	end
end

local stat_box = function(i)
	local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
	local x, y = 924 + col * 155, 212 + row * 65
	local box = Def.ActorFrame{
		Name = "Stat" .. i,
		UI.Quad{ x = x, y = y, w = 145, h = 54, color = C.bg },
		UI.Text{ Name = "Label", font = "body", size = 14, x = x + 12, y = y + 15, color = C.muted },
		UI.Text{ Name = "Value", font = "heading", size = 16, x = x + 12, y = y + 37, maxwidth = 121 },
	}
	if i == 3 then box[#box + 1] = shape_bars(x + 12, y + 26) end
	return box
end

t[#t + 1] = UI.Panel{
	Name = "Info", x = INFO_X, y = 104, w = INFO_W, h = 300, fill = C.panel, border = C.border,
	UI.Text{ Name = "Heading", font = "heading", size = 10, x = 924, y = 128, color = C.cyan, maxwidth = 300 },
	UI.Text{ Name = "Title", font = "heading", size = 18, x = 924, y = 160, maxwidth = 300 },
	UI.Text{ Name = "Subtitle", font = "body", size = 17, x = 924, y = 188, color = C.muted, maxwidth = 300 },
	stat_box(1), stat_box(2), stat_box(3), stat_box(4),
	-- wraps under the stats, and squeezes rather than leave the panel
	UI.Text{ Name = "Foot", font = "body", size = 15, x = 924, y = 342, color = C.green,
		InitCommand = function(self)
			self:valign(0):wrapwidthpixels(UI.P(300) / UI.Zoom("body", 15))
		end },
	RoguelikeMapRefreshMessageCommand = function(self)
		local on_card = shown.reroll and shown.reroll.selected
		local id = shown.highlighted or run.players[pn].position
		-- looking back over the map: the boss of the stretch shown
		if shown.mode == "viewing" then
			local st = run.map.stretches[shown.layout.stretch]
			id = st and run.map.columns[st.bossColumn][1] or id
		end
		self:visible(id ~= nil or on_card)
		if not (id or on_card) then return end
		local info = on_card and MapView.RerollInfo(run, pn) or MapView.Info(run, pn, id)
		self:GetChild("Heading"):settext(info.heading):diffuse(PANEL_COLORS[info.color] or C.cyan)
		-- long song titles get a smaller size, then a cut, not a squeeze
		UI.Fit(self:GetChild("Title"), info.title or "", { font = "heading", size = 18, min = 12, width = 300, cut = true })
		UI.Fit(self:GetChild("Subtitle"), info.subtitle or "", { font = "body", size = 17, min = 14, width = 300, cut = true })
		for i = 1, 4 do
			local box = self:GetChild("Stat" .. i)
			local stat = info.stats and info.stats[i]
			box:visible(stat ~= nil)
			if stat then
				-- a shape takes the value's place; the count joins the label
				local shape = i == 3 and box:GetChild("Shape")
				if shape then shape:visible(stat.shape ~= nil) end
				local drawn = stat.shape and shape
				box:GetChild("Value"):visible(not drawn)
				box:GetChild("Label"):settext(drawn and (stat[1] .. "  " .. stat[2]) or stat[1])
				if stat.shape and shape then
					draw_shape(shape, stat.shape, 936, 212 + 65 + 26)
				else
					-- long values ("10 (DDR 9)") step down a size rather than squeeze
					UI.Fit(box:GetChild("Value"), stat[2], { font = "heading", size = 16, min = 11, width = 121 })
				end
			end
		end
		local foot = self:GetChild("Foot")
		foot:settext(info.foot or ""):diffuse(info.footWarn and C.redText or C.green)
		-- without stats the foot moves up under the subtitle
		foot:y(UI.Y(info.stats and 342 or 208))
		foot:maxheight(UI.P(info.stats and 54 or 188) / UI.Zoom("body", 15))
	end,
}

t[#t + 1] = UI.Panel{
	Name = "Boss", x = INFO_X, y = 428, w = INFO_W, h = 116, fill = hex("#3A1A26"), border = C.redDeep,
	UI.Text{ Name = "Heading", font = "heading", size = 10, x = 924, y = 449, color = C.redText, maxwidth = 300 },
	UI.Text{ Name = "Name", font = "heading", size = 14, x = 924, y = 471, maxwidth = 300 },
	UI.Text{ Name = "Line", font = "body", size = 15, x = 924, y = 484, color = hex("#E0C8D0"),
		InitCommand = function(self)
			self:valign(0):wrapwidthpixels(UI.P(300) / UI.Zoom("body", 15)):maxheight(UI.P(52) / UI.Zoom("body", 15))
		end },
	RoguelikeMapRefreshMessageCommand = function(self)
		local card = MapView.BossCard(run, shown.layout.stretch)
		self:visible(card ~= nil)
		if not card then return end
		self:GetChild("Heading"):settext(card.heading)
		self:GetChild("Name"):settext(card.name)
		self:GetChild("Line"):settext(card.line)
	end,
}

-- songs only: the reroll card, reached past the last song choice. Songs
-- only has no curses, so it takes the curse line's place.
t[#t + 1] = UI.Panel{
	Name = "Reroll", x = INFO_X, y = 568, w = INFO_W, h = 64, fill = C.panel, border = C.border,
	UI.Text{ Name = "Title", font = "heading", size = 11, x = 924, y = 590, maxwidth = 300 },
	UI.Text{ Name = "Line", font = "body", size = 16, x = 924, y = 614, maxwidth = 300 },
	RoguelikeMapRefreshMessageCommand = function(self)
		local card = shown.reroll
		self:visible(card ~= nil and shown.mode == "map")
		if not card then return end
		local sel = card.selected
		UI.ColorPanel(self, sel and C.goldFill or C.panel, sel and C.gold or C.border)
		self:GetChild("Title"):settext(card.title):diffuse(sel and C.gold or C.cyan)
		self:GetChild("Line"):settext(card.line):diffuse(card.confirm and C.gold or (sel and C.goldText or C.muted))
	end,
}

t[#t + 1] = UI.Panel{
	Name = "Curse", x = INFO_X, y = 568, w = INFO_W, h = 42, fill = C.panel, border = C.border,
	UI.Text{ Name = "Text", font = "body", size = 16, x = 924, y = 589, color = C.soft, maxwidth = 300 },
	RoguelikeMapRefreshMessageCommand = function(self)
		local line = MapView.CurseLine(run, pn)
		self:visible(line ~= nil)
		self:GetChild("Text"):settext(line or "")
	end,
}

-- -----------------------------------------------------------------------
-- reward picker, over the map

local reward = Def.ActorFrame{
	InitCommand = function(self) self:visible(false) end,
	RoguelikeMapRefreshMessageCommand = function(self)
		local panel = shown.mode == "reward" and MapView.Reward(view, run, pn)
		self:visible(panel and true or false)
		if not panel then return end
		self:GetChild("Heading"):settext(panel.heading)
		self:GetChild("Sub"):settext(panel.sub or "")
		for i = 1, 3 do
			local card = self:GetChild("Card" .. i)
			local c = panel.choices[i]
			-- two cards (a rest stop) or one (some events) sit centered
			local shift = (#panel.choices == 2 and 135) or (#panel.choices == 1 and 270) or 0
			card:visible(c ~= nil):x(UI.P(shift))
			if c then
				local selected = panel.index == i
				UI.ColorPanel(card:GetChild("Panel"), selected and C.goldFill or C.panel,
					selected and C.gold or RARITY[c.rarity].border)
				-- an event card's top line can be its price ("23 COINS")
				card:GetChild("Rarity"):settext(c.label or RARITY_LABEL[c.rarity] or c.rarity:upper())
					:diffuse(c.disabled and C.muted or RARITY_TEXT[c.rarity])
				card:GetChild("Name"):settext(c.name):diffuse(c.disabled and C.muted or C.text)
				card:GetChild("Text"):settext(c.text):diffuse(c.disabled and C.muted or C.text)
				-- a power-up's build theme, at the bottom
				card:GetChild("Theme"):visible(c.theme ~= nil)
				UI.Fit(card:GetChild("Theme"), c.theme or "", { font = "heading", size = 9, min = 7, width = 208, cut = true })
					:diffuse(C[c.themeColor] or C.soft)
			end
		end
		local skip = self:GetChild("Skip")
		skip:visible(not panel.noSkip)
		UI.ColorPanel(skip:GetChild("Panel"), panel.skip and C.goldFill or C.panel, panel.skip and C.gold or C.border)
		skip:GetChild("Label"):diffuse(panel.skip and C.goldText or C.soft)
			:settext(panel.skipLabel or ("SKIP  +" .. Roguelike.Payout.SkipReward .. " COINS"))
	end,
	UI.Quad{ x = 0, y = 76, w = 900, h = 588, color = { 0.102, 0.11, 0.173, 0.94 } },
	UI.Text{ Name = "Heading", font = "heading", size = 16, x = 450, y = 150, align = 0.5, color = C.gold, maxwidth = 860 },
	UI.Text{ Name = "Sub", font = "body", size = 17, x = 450, y = 182, align = 0.5, color = C.soft, maxwidth = 860 },
	Def.ActorFrame{
		Name = "Skip",
		UI.Panel{ Name = "Panel", x = 330, y = 500, w = 240, h = 44, fill = C.panel, border = C.border },
		UI.Text{ Name = "Label", font = "heading", size = 11, x = 450, y = 523, align = 0.5,
			text = "SKIP  +" .. Roguelike.Payout.SkipReward .. " COINS" },
	},
}
for i = 1, 3 do
	local x, y = 60 + (i - 1) * 270, 220
	reward[#reward + 1] = Def.ActorFrame{
		Name = "Card" .. i,
		UI.Panel{ Name = "Panel", x = x, y = y, w = 240, h = 250, fill = C.panel, border = C.border },
		UI.Text{ Name = "Rarity", font = "heading", size = 10, x = x + 16, y = y + 24, maxwidth = 208 },
		UI.Text{ Name = "Name", font = "heading", size = 13, x = x + 16, y = y + 52, maxwidth = 208 },
		UI.Text{ Name = "Text", font = "body", size = 17, x = x + 16, y = y + 76,
			InitCommand = function(self)
				self:valign(0):wrapwidthpixels(UI.P(208) / UI.Zoom("body", 17)):maxheight(UI.P(134) / UI.Zoom("body", 17))
			end },
		UI.Text{ Name = "Theme", font = "heading", size = 9, x = x + 16, y = y + 228, maxwidth = 208 },
	}
end
t[#t + 1] = reward

-- slots full: pick a power-up to sell for the reward
-- one card per slot: 160 px for 5, narrower for 6 or 7 so they still fit
-- the 900 px map side
local SWAP_GAP = 12
local SWAP_W = SLOTS <= 5 and 160 or math.floor((840 - (SLOTS - 1) * SWAP_GAP) / SLOTS)
local SWAP_TEXT = SWAP_W >= 140 and 15 or 13
local swap = Def.ActorFrame{
	InitCommand = function(self) self:visible(false) end,
	RoguelikeMapRefreshMessageCommand = function(self)
		local panel = shown.mode == "reward" and MapView.Swap(view, run, pn)
		self:visible(panel and true or false)
		if not panel then return end
		self:GetChild("Heading"):settext(panel.heading)
		self:GetChild("Sub"):settext(panel.sub)
		for i = 1, SLOTS do
			local card = self:GetChild("Card" .. i)
			local item = panel.items[i]
			card:visible(item ~= nil)
			if item then
				local selected = panel.index == i
				UI.ColorPanel(card:GetChild("Panel"), selected and C.goldFill or C.panel,
					selected and C.gold or RARITY[item.rarity].border)
				card:GetChild("Rarity"):settext(item.rarity:upper()):diffuse(RARITY_TEXT[item.rarity])
				UI.Fit(card:GetChild("Name"), item.name, { font = "heading", size = 11, min = 9, width = SWAP_W - 24, cut = true })
				card:GetChild("Text"):settext(item.text)
				card:GetChild("Price"):settext("SELL +" .. item.price):diffuse(selected and C.gold or C.soft)
			end
		end
	end,
	UI.Quad{ x = 0, y = 76, w = 900, h = 588, color = { 0.102, 0.11, 0.173, 0.94 } },
	UI.Text{ Name = "Heading", font = "heading", size = 16, x = 450, y = 150, align = 0.5, color = C.gold, maxwidth = 860 },
	UI.Text{ Name = "Sub", font = "body", size = 17, x = 450, y = 182, align = 0.5, color = C.soft, maxwidth = 860 },
}
for i = 1, SLOTS do
	local x, y = 30 + (i - 1) * (SWAP_W + SWAP_GAP), 220
	swap[#swap + 1] = Def.ActorFrame{
		Name = "Card" .. i,
		UI.Panel{ Name = "Panel", x = x, y = y, w = SWAP_W, h = 270, fill = C.panel, border = C.border },
		UI.Text{ Name = "Rarity", font = "heading", size = 9, x = x + 12, y = y + 22, maxwidth = SWAP_W - 24 },
		UI.Text{ Name = "Name", font = "heading", size = 11, x = x + 12, y = y + 46, maxwidth = SWAP_W - 24 },
		UI.Text{ Name = "Text", font = "body", size = SWAP_TEXT, x = x + 12, y = y + 66,
			InitCommand = function(self)
				self:valign(0):wrapwidthpixels(UI.P(SWAP_W - 24) / UI.Zoom("body", SWAP_TEXT))
					:maxheight(UI.P(160) / UI.Zoom("body", SWAP_TEXT))
			end },
		UI.Text{ Name = "Price", font = "heading", size = 10, x = x + 12, y = y + 248, color = C.soft, maxwidth = SWAP_W - 24 },
	}
end
t[#t + 1] = swap

-- before the song: arm power-ups, then play
local PREP_ROWS = 5
local prep = Def.ActorFrame{
	InitCommand = function(self) self:visible(false) end,
	RoguelikeMapRefreshMessageCommand = function(self)
		self:visible(shown.mode == "prep")
		if shown.mode ~= "prep" then return end
		local rows = shown.prepRows
		local top = 330 - (#rows * 56) / 2
		local song = Roguelike.Run.Song(run, pn, view.prep.node)
		self:GetChild("Song"):settext(song and song.title or "")
		-- Tinker 3: picking between two songs
		self:GetChild("Heading"):settext(view.prep.pick and "PICK A SONG" or "BEFORE THE SONG")
		for i = 1, PREP_ROWS do
			local row = self:GetChild("Row" .. i)
			local r = rows[i]
			row:visible(r ~= nil)
			if r then
				row:y(UI.P(top + (i - 1) * 56 - 230))
				local selected = view.prep.index == i
				local play = r.id == "play"
				UI.ColorPanel(row:GetChild("Panel"), selected and C.goldFill or (play and C.key or C.panel),
					selected and C.gold or C.border)
				row:GetChild("Name"):settext(play and "PLAY" or r.name)
					:diffuse(r.dim and C.muted or (selected and C.goldText or C.text))
				-- a long song title on the PLAY row steps down, then cuts
				UI.Fit(row:GetChild("State"), r.state or "", { font = "body", size = 17, min = 14, width = 210, cut = true })
					:diffuse(r.dim and C.muted or (r.on and C.gold or C.soft))
			end
		end
		local sel = rows[view.prep.index]
		-- the song's meter, artist and folder: long ones step down, then are cut
		UI.Fit(self:GetChild("Note"), sel and sel.note or "", { font = "body", size = 17, min = 14, width = 780, cut = true })
		self:GetChild("Note"):y(UI.Y(top + #rows * 56 + 6))
	end,
	UI.Quad{ x = 0, y = 76, w = 900, h = 588, color = { 0.102, 0.11, 0.173, 0.94 } },
	UI.Text{ Name = "Heading", font = "heading", size = 12, x = 450, y = 130, align = 0.5, color = C.gold, text = "BEFORE THE SONG" },
	UI.Text{ Name = "Song", font = "body", size = 19, x = 450, y = 160, align = 0.5, color = C.soft, maxwidth = 760 },
	UI.Text{ Name = "Note", font = "body", size = 17, x = 450, y = 500, align = 0.5, color = C.muted, maxwidth = 780 },
}
for i = 1, PREP_ROWS do
	-- rows are drawn at y = 230 and moved by the refresh to sit centred
	prep[#prep + 1] = Def.ActorFrame{
		Name = "Row" .. i,
		UI.Panel{ Name = "Panel", x = 210, y = 230, w = 480, h = 44, fill = C.panel, border = C.border },
		UI.Text{ Name = "Name", font = "heading", size = 11, x = 230, y = 252, maxwidth = 200 },
		UI.Text{ Name = "State", font = "body", size = 17, x = 670, y = 252, align = 1 },
	}
end
t[#t + 1] = prep

-- run over
t[#t + 1] = Def.ActorFrame{
	InitCommand = function(self) self:visible(false) end,
	RoguelikeMapRefreshMessageCommand = function(self)
		local outcome = RunState.GetPlayer(run, pn).outcome
		self:visible(outcome ~= nil and not view.viewing)
		if not outcome then return end
		local bar = MapView.TopBar(run, pn)
		self:GetChild("Title"):settext(outcome == "won" and "RUN WON" or "RUN OVER")
			:diffuse(outcome == "won" and C.gold or C.redText)
		self:GetChild("Line"):settext(bar.subtitle .. " \194\183 run code " .. RunState.RunCode(run))
	end,
	UI.Quad{ x = 0, y = 76, w = 900, h = 588, color = { 0.102, 0.11, 0.173, 0.94 } },
	UI.Text{ Name = "Title", font = "heading", size = 24, x = 450, y = 300, align = 0.5 },
	UI.Text{ Name = "Line", font = "body", size = 18, x = 450, y = 344, align = 0.5, color = C.soft, maxwidth = 820 },
	UI.Text{ font = "body", size = 17, x = 450, y = 380, align = 0.5, color = C.muted,
		text = "Press Start for the run summary." },
}

-- -----------------------------------------------------------------------
-- prompt bars and the timer

-- level: true for the level-up picker only, false for every other reward
-- selling: true for the sell list (slots full), false for the reward cards
local prompt = function(mode, items, level, selling)
	return Def.ActorFrame{
		RoguelikeMapRefreshMessageCommand = function(self)
			local show = shown.mode == mode
			if show and level ~= nil then
				local r = Roguelike.Rewards.Current(run.players[pn])
				show = ((r and (r.kind == "level" or r.kind == "rest" or r.kind == "event")) or false) == level
			end
			if show and mode == "reward" then
				show = (view.swap ~= nil) == (selling or false)
			end
			if MapView.OptionsWindow(view) then show = false end
			self:visible(show)
		end,
		UI.PromptBar(items),
	}
end
t[#t + 1] = prompt("map", {
	{ keys = { "up", "down" }, label = "Move" },
	{ keys = { "START" }, label = "Choose path" },
	{ keys = { "BACK" }, label = "Save & quit" },
})
t[#t + 1] = prompt("reward", {
	{ keys = { "left", "right" }, label = "Choose" },
	{ keys = { "down" }, label = "Skip" },
	{ keys = { "START" }, label = "Take" },
	{ keys = { "BACK" }, label = "Save & quit" },
}, false)
t[#t + 1] = prompt("reward", {
	{ keys = { "left", "right" }, label = "Choose" },
	{ keys = { "START" }, label = "Take" },
	{ keys = { "BACK" }, label = "Save & quit" },
}, true)
t[#t + 1] = prompt("reward", {
	{ keys = { "left", "right" }, label = "Choose" },
	{ keys = { "START" }, label = "Sell it and take" },
	{ keys = { "BACK" }, label = "Back to rewards" },
}, false, true)
t[#t + 1] = prompt("prep", {
	{ keys = { "up", "down" }, label = "Move" },
	{ keys = { "START" }, label = "Arm / Play" },
	{ keys = { "BACK" }, label = "Put away" },
})
t[#t + 1] = prompt("over", {
	{ keys = { "START" }, label = "Run summary" },
})
t[#t + 1] = prompt("viewing", {
	{ keys = { "left", "right" }, label = "Stretches" },
	{ keys = { "START" }, label = "Run summary" },
})

-- after a song is chosen: Start again for the options, with a bar that
-- runs out as the moment does
t[#t + 1] = Def.ActorFrame{
	Name = "OptionsWindow",
	InitCommand = function(self) self:visible(false) end,
	RoguelikeMapRefreshMessageCommand = function(self)
		local open = MapView.OptionsWindow(view) ~= nil
		self:visible(open)
		if open then
			local song = Roguelike.Run.Song(run, pn)
			self:GetChild("Song"):settext(song and song.title or "")
		end
	end,
	UI.Panel{ x = 240, y = 300, w = 520, h = 124, fill = C.panel, border = C.gold },
	UI.Text{ font = "heading", size = 16, x = 500, y = 336, align = 0.5, color = C.gold, text = "PRESS START FOR OPTIONS" },
	UI.Text{ Name = "Song", font = "body", size = 18, x = 500, y = 368, align = 0.5, color = C.text, maxwidth = 480 },
	UI.Quad{ x = 264, y = 396, w = 472, h = 8, color = C.key },
	UI.Quad{ Name = "Fill", x = 264, y = 396, w = 472, h = 8, color = C.gold },
}
t[#t + 1] = Def.ActorFrame{
	InitCommand = function(self) self:visible(false) end,
	RoguelikeMapRefreshMessageCommand = function(self) self:visible(MapView.OptionsWindow(view) ~= nil) end,
	UI.PromptBar({
		{ keys = { "START" }, label = "Options before the song" },
	}),
}

-- Roguelike: the first-run tip, over everything else
t[#t + 1] = Game.Hints.Panel(function() return view end, "RoguelikeMapRefresh")

if DEV then
	t[#t + 1] = UI.Text{ font = "body", size = 15, x = 1060, y = 692, align = 1, color = C.redText,
		text = "DEV: hold SELECT or F9 to clear a song" }
end

t[#t + 1] = Def.ActorFrame{
	Name = "Timer",
	RoguelikeMapRefreshMessageCommand = function(self) self:visible(shown.mode ~= "over" and shown.mode ~= "viewing" and MapView.OptionsWindow(view) == nil) end,
	UI.Text{ font = "body", size = 17, x = 1192, y = 692, align = 1, color = C.muted, text = "Choose within" },
	UI.Text{ Name = "Time", font = "heading", size = 12, x = 1248, y = 693, align = 1 },
}

return t
