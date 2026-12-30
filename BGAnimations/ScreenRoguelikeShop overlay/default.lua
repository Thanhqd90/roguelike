-- -----------------------------------------------------------------------
-- Roguelike: the shop, after every song. Buy power-ups, heal, lift curses,
-- reroll, and sell your own power-ups; leave to go back to the map.
-- The screen's logic is Scripts/Roguelike/ShopView.lua (buying itself is
-- Shop.lua); this file draws it, passes it button presses and the timer,
-- and acts on what it asks.
--
-- Layout follows docs/ui/mockups/Shop.dc.html: the top bar with hearts,
-- coins and the closing timer, the row of item cards, the details panel,
-- and below it the player's own power-ups to sell.
-- -----------------------------------------------------------------------

local ShopView = Roguelike.ShopView
local Game = Roguelike.Game
local UI = Game.UI
local C = UI.C

local session = Game.Current

-- No run, or no shop open (shouldn't happen): back to the map.
if not (session and session.run) then
	return Def.ActorFrame{
		OnCommand = function(self)
			SCREENMAN:GetTopScreen():StartTransitioningScreen("SM_GoToPrevScreen")
		end,
	}
end

local run, pn, player = session.run, session.pn, session.player
local view = ShopView.New(run, pn)
local leaving = false
-- Roguelike: the shop's first-run tip (Hints.lua); its time waits while open
local hint_cache = {}
Roguelike.Hints.Open(view, Game.Hints.Next(session, "shop", hint_cache))

local hex = function(h) return color(h) end

local RARITY = {
	common = { label = C.muted, icon = C.key, iconText = C.soft },
	uncommon = { label = C.cyan, icon = hex("#1E3A52"), iconText = C.cyan },
	rare = { label = C.gold, icon = hex("#4A3A1E"), iconText = C.gold },
}

local MAX_CARDS = 9
-- one panel per power-up slot: 5, or up to 7 on longer runs
-- (RunState.Slots), in the same 1196 px row
local MAX_HELD = Roguelike.RunState.Slots(Roguelike.RunState.GetPlayer(run, pn))
local HELD_STEP = MAX_HELD <= 5 and 244 or math.floor(1220 / MAX_HELD)
local HELD_W = HELD_STEP - 24
local MAX_HEARTS = 15
-- top-bar hearts: the gap from one to the next, and the room they share
local HEART_STEP, HEART_ROOM = 33, 300
-- the top bar's line stops before "Shop closes"
local LINE_END = 880
-- the CURSED chip, ending 14 px before "Shop closes"
local CHIP_X, CHIP_W = 768, 124
local TIMER_BLOCKS = 10

-- -----------------------------------------------------------------------
-- acting

local shown = {}
local refresh = function()
	shown.items = ShopView.Items(run, pn)
	shown.held = ShopView.Held(run, pn)
	shown.detail = ShopView.Detail(view, run, pn)
	shown.bar = ShopView.TopBar(run, pn)
	shown.wind = ShopView.SecondWind(view, run, pn)
	MESSAGEMAN:Broadcast("RoguelikeShopRefresh")
end

local save = function() Game.SaveFile.Write(player, run) end

local act = function(action)
	if not action then return end
	if action.go == "save" then
		save()
	elseif action.go == "leave" then
		save()
		leaving = true
		SCREENMAN:GetTopScreen():SetNextScreenName("ScreenRoguelikeMap"):StartTransitioningScreen("SM_GoToNextScreen")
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

local input = function(event)
	if leaving or event.type == "InputEventType_Release" then return false end
	if event.PlayerNumber ~= player then return false end
	local button = BUTTONS[event.GameButton]
	if not button then return false end
	if view.hint then
		if event.type == "InputEventType_FirstPress" and Game.Hints.Input(session, view, button, hint_cache) then refresh() end
		return false
	end
	if event.type == "InputEventType_Repeat" and button ~= "Left" and button ~= "Right" then return false end
	local before = view.message
	local action = ShopView.Input(view, run, pn, button)
	act(action)
	Game.Sound.Menu(view, button, action, before)
	if not leaving then refresh() end
	return false
end

local update = function(self, delta)
	if leaving or view.hint then return end
	local action = ShopView.Tick(view, run, pn, delta)
	if action then act(action); return end
	local s = math.max(0, math.ceil(view.timer))
	local top = self:GetChild("Top")
	top:GetChild("Time"):settext(("%d:%02d"):format(math.floor(s / 60), s % 60))
	local lit = math.ceil(view.timer / ShopView.Seconds * TIMER_BLOCKS)
	for i = 1, TIMER_BLOCKS do
		top:GetChild("Block" .. i):diffuse(i <= lit and C.cyan or C.divider)
	end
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
	end,
	OffCommand = function(self)
		for p in ivalues(PlayerNumber) do SCREENMAN:set_input_redirected(p, false) end
	end,
	Def.Quad{ InitCommand = function(self) self:FullScreen():diffuse(C.bg) end },
}

-- -----------------------------------------------------------------------
-- top bar

local top = Def.ActorFrame{
	Name = "Top",
	Def.Quad{ InitCommand = function(self) self:halign(0):valign(0):zoomto(_screen.w, UI.Y(72)):diffuse(C.bar) end },
	Def.Quad{ InitCommand = function(self) self:halign(0):valign(0):y(UI.Y(72)):zoomto(_screen.w, UI.P(4)):diffuse(C.divider) end },
	UI.Text{ font = "heading", size = 22, x = 32, y = 38, color = C.gold, text = "SHOP" },
	UI.Icon{ Name = "Coin", name = "coin", x = 0, y = 38, size = 3 },
	UI.Text{ Name = "Coins", font = "heading", size = 18, x = 0, y = 39 },
	UI.Text{ Name = "Line", font = "body", size = 17, x = 0, y = 38, color = C.muted },
	UI.Text{ font = "body", size = 17, x = 1001, y = 38, align = 1, color = C.muted, text = "Shop closes" },
	UI.Text{ Name = "Time", font = "heading", size = 14, x = 1248, y = 39, align = 1, text = "0:45" },
	RoguelikeShopRefreshMessageCommand = function(self)
		local bar = shown.bar
		-- the mock-up's 27 px hearts, 33 apart; closer and smaller if many
		local count = math.min(bar.maxHearts, MAX_HEARTS)
		local step = math.min(HEART_STEP, math.floor(HEART_ROOM / math.max(count, 1)))
		for i = 1, MAX_HEARTS do
			self:GetChild("Heart" .. i):visible(not bar.gauge and i <= bar.maxHearts):diffuse(i <= bar.hearts and C.red or hex("#3B2A3E"))
				:x(UI.X(150 + (i - 1) * step + step / 2 - 3)):zoom(step / HEART_STEP)
		end
		local x = 150 + count * step + 10
		local gauge = self:GetChild("Gauge")
		gauge:visible(bar.gauge ~= nil)
		if bar.gauge then x = 150 + UI.SetGauge(gauge, bar.gauge) + 16 end
		self:GetChild("Coin"):x(UI.X(x + 12))
		local coins = self:GetChild("Coins")
		coins:x(UI.X(x + 32)):settext(tostring(bar.coins))
		local line_x = x + 32 + coins:GetZoomedWidth() / UI.S + 18
		-- a curse's chip sits before "Shop closes"; the line stops short of it
		UI.SetCurseChip(self:GetChild("Curse"), bar.curse, CHIP_W)
		local line_end = bar.curse and (CHIP_X - 16) or LINE_END
		UI.Fit(self:GetChild("Line"):x(UI.X(line_x)), bar.line, { font = "body", size = 17, min = 14, width = line_end - line_x, cut = true })
	end,
}
top[#top + 1] = UI.GaugeBar{ x = 150, y = 38 }
top[#top + 1] = UI.CurseChip{ x = CHIP_X, y = 15, w = CHIP_W }
for i = 1, MAX_HEARTS do
	top[#top + 1] = UI.Icon{ Name = "Heart" .. i, name = "heart", x = 150 + (i - 1) * HEART_STEP + 13, y = 38, size = 3,
		colors = { ["#"] = { 1, 1, 1, 1 } } }
end
for i = 1, TIMER_BLOCKS do
	top[#top + 1] = UI.Quad{ Name = "Block" .. i, x = 1013 + (i - 1) * 17, y = 28, w = 14, h = 20, color = C.cyan }
end
t[#t + 1] = top

-- -----------------------------------------------------------------------
-- the row of cards

-- a quad placed inside a card, in mock-up px from the card's top-left
local rquad = function(name)
	return Def.Quad{ Name = name, InitCommand = function(self) self:halign(0):valign(0) end }
end
local place = function(q, x, y, w, h, c)
	q:xy(UI.P(x), UI.P(y)):zoomto(UI.P(w), UI.P(h))
	if c then q:diffuse(c) end
	return q
end

-- Power-ups are 150 px wide, the rest 126; when there are too many cards
-- for the screen (curses and a deal), the others narrow to fit, down to
-- 96 px.
local small_w = 126
local card_width = function(it) return it.kind == "powerup" and 150 or small_w end

-- x of each card (mock-up px), with a divider between groups
local layout_row = function(items)
	local fixed, n, gaps = 36 + 36, 0, 0
	for i, it in ipairs(items) do
		if it.kind == "powerup" then fixed = fixed + 150 else n = n + 1 end
		if i > 1 then gaps = gaps + (items[i - 1].group ~= it.group and 44 or 20) end
	end
	small_w = n > 0 and math.max(96, math.min(126, math.floor((1280 - fixed - gaps) / n))) or 126
	local xs, dividers, x = {}, {}, 36
	for i, it in ipairs(items) do
		if i > 1 then
			if items[i - 1].group ~= it.group then
				dividers[#dividers + 1] = x + 20  -- centred in the 44 px gap
				x = x + 44
			else
				x = x + 20
			end
		end
		xs[i] = x
		x = x + card_width(it)
	end
	return xs, dividers
end

local style_card = function(card, it, selected)
	local w = card_width(it)
	local h = selected and 212 or 200
	local top_y = 332 - h
	card:visible(true):xy(UI.X(0), UI.Y(top_y))
	local dim = it.sold or it.empty
	card:diffusealpha(dim and 0.45 or 1)

	local fill = (it.kind == "reroll" or it.kind == "leave") and C.bar or C.panel
	local border = C.border
	if selected then fill, border = C.goldFill, C.gold end
	place(card:GetChild("Fill"), 0, 0, w, h, fill)
	place(card:GetChild("Top"), 0, -4, w, 4, border)
	place(card:GetChild("Bottom"), 0, h, w, 4, border)
	place(card:GetChild("Left"), -4, 0, 4, h, border)
	place(card:GetChild("Right"), w, 0, 4, h, border)

	local label, label_color, icon_bg, icon_text, icon_color = "", C.muted, nil, "", C.text
	if it.kind == "powerup" and not it.empty then
		local r = RARITY[it.rarity]
		label, label_color, icon_bg, icon_text, icon_color = it.rarity:upper(), r.label, r.icon, it.short, r.iconText
	elseif it.kind == "heal" then
		label, label_color, icon_bg = "SERVICE", C.redText, hex("#4A1E2A")
	elseif it.kind == "upgrade" then
		label, label_color, icon_bg, icon_text, icon_color = "SERVICE", C.cyan, hex("#1E3A52"), "UP", C.cyan
	elseif it.kind == "curse" or it.kind == "curses" then
		label, label_color, icon_bg, icon_text, icon_color = "CURSED", C.purple, hex("#2E2A4A"), "CRS", C.purple
	elseif it.kind == "deal" then
		label, label_color, icon_bg = "DEAL", C.purple, hex("#2E2A4A")
	elseif it.kind == "reroll" then
		label, label_color, icon_bg, icon_text, icon_color = "REROLL", C.gold, C.key, "RR", C.gold
	end

	local cx = w / 2
	-- every line stays inside the card
	local fit = function(actor, font, size, px) actor:maxwidth(UI.P(px) / UI.Zoom(font, size)) end
	fit(card:GetChild("Label"), "heading", 8, w - 12)
	card:GetChild("Label"):settext(label):diffuse(label_color):xy(UI.P(cx), UI.P(22))
	fit(card:GetChild("IconText"), "heading", 10, 48)
	card:GetChild("IconBox"):visible(icon_bg ~= nil)
	if icon_bg then place(card:GetChild("IconBox"), cx - 26, 36, 52, 52, icon_bg) end
	card:GetChild("IconText"):settext(icon_text):diffuse(icon_color):xy(UI.P(cx), UI.P(63))
	card:GetChild("Heart"):visible(it.kind == "heal"):xy(UI.P(cx), UI.P(62))
	card:GetChild("Skull"):visible(it.kind == "deal"):xy(UI.P(cx), UI.P(62))

	local name = card:GetChild("Name")
	name:wrapwidthpixels(UI.P(w - 8) / UI.Zoom("body", 17)):maxheight(UI.P(44) / UI.Zoom("body", 17))
	name:settext(it.name):xy(UI.P(cx), UI.P(it.kind == "leave" and h / 2 - 12 or 116))
	name:diffuse(it.kind == "leave" and C.muted or C.text)
	local extra = card:GetChild("Extra")
	local extra_text = ""
	if it.kind == "reroll" then extra_text = "next: " .. it.next
	elseif it.kind == "leave" then extra_text = "Press Start"
	elseif it.kind == "deal" then extra_text = it.sold and "Taken" or it.reward
	elseif it.kind == "upgrade" then extra_text = it.sold and "Done" or "Once per shop"
	elseif it.kind == "curses" then extra_text = it.count .. " curses"
	elseif it.sold then extra_text = "Bought"
	-- Roguelike: Hoard 3's sale (Themes.lua)
	elseif it.sale then extra_text = "Sale: half price" end
	fit(extra, "body", 14, w - 12)
	extra:settext(extra_text):xy(UI.P(cx), UI.P(it.kind == "leave" and h / 2 + 16 or 156))
	extra:diffuse(((it.kind == "deal" or it.sale) and not it.sold) and C.gold or C.muted)

	local has_price = it.price ~= nil and not it.sold
	local price = card:GetChild("Price")
	price:visible(has_price):settext(has_price and tostring(it.price) or "")
	-- red when it costs more than the player has
	price:diffuse((has_price and it.price > run.players[pn].coins) and C.redText or C.text)
	local coin = card:GetChild("Coin")
	coin:visible(has_price)
	if has_price then
		local pw = price:GetZoomedWidth()
		local total = UI.P(16) + UI.P(6) + pw
		local left = UI.P(cx) - total / 2
		coin:xy(left + UI.P(8), UI.P(h - 22))
		price:xy(left + UI.P(22), UI.P(h - 21))
	end
end

for k = 1, MAX_CARDS do
	t[#t + 1] = Def.ActorFrame{
		Name = "Card" .. k,
		InitCommand = function(self) self:visible(false) end,
		RoguelikeShopRefreshMessageCommand = function(self)
			local it = shown.items[k]
			if not it then self:visible(false); return end
			local xs = layout_row(shown.items)
			style_card(self, it, view.row == "shop" and view.index == k)
			self:x(UI.X(xs[k]))
		end,
		rquad("Fill"), rquad("Top"), rquad("Bottom"), rquad("Left"), rquad("Right"),
		UI.Text{ Name = "Label", raw = true, font = "heading", size = 8, align = 0.5 },
		rquad("IconBox"),
		UI.Text{ Name = "IconText", raw = true, font = "heading", size = 10, align = 0.5 },
		UI.Icon{ Name = "Heart", raw = true, name = "heart", size = 3 },
		UI.Icon{ Name = "Skull", raw = true, name = "skull", size = 3 },
		UI.Text{ Name = "Name", raw = true, font = "body", size = 17, align = 0.5,
			InitCommand = function(self) self:wrapwidthpixels(UI.P(118) / UI.Zoom("body", 17)):vertspacing(-2) end },
		UI.Text{ Name = "Extra", raw = true, font = "body", size = 14, align = 0.5, color = C.muted },
		UI.Icon{ Name = "Coin", raw = true, name = "coin", size = 2 },
		UI.Text{ Name = "Price", raw = true, font = "heading", size = 13 },
	}
end

-- dividers between groups (at most 2)
for k = 1, 2 do
	t[#t + 1] = Def.Quad{
		InitCommand = function(self) self:halign(0):valign(0):visible(false) end,
		RoguelikeShopRefreshMessageCommand = function(self)
			local _, dividers = layout_row(shown.items)
			local x = dividers[k]
			self:visible(x ~= nil)
			if x then self:xy(UI.X(x), UI.Y(142)):zoomto(UI.P(4), UI.P(180)):diffuse(C.divider) end
		end,
	}
end

-- the arrow over the highlighted card
t[#t + 1] = UI.Icon{ name = "arrow", x = 0, y = 92, size = 3, rot = 180, colors = { ["#"] = C.gold },
	RoguelikeShopRefreshMessageCommand = function(self)
		local it = shown.items[view.index]
		self:visible(view.row == "shop" and it ~= nil)
		if it then
			local xs = layout_row(shown.items)
			self:x(UI.X(xs[view.index] + card_width(it) / 2))
		end
	end }

-- -----------------------------------------------------------------------
-- details panel

t[#t + 1] = UI.Panel{
	Name = "Detail", x = 40, y = 368, w = 1200, h = 156, fill = C.panel, border = C.text,
	UI.Text{ Name = "Title", font = "heading", size = 20, x = 68, y = 401, maxwidth = 560 },
	UI.Text{ Name = "Tag", font = "heading", size = 9, x = 0, y = 403, color = C.cyan, maxwidth = 270 },
	UI.Text{ Name = "Text", font = "body", size = 21, x = 68, y = 437, color = hex("#E4EAF0"), maxwidth = 830 },
	UI.Quad{ Name = "NoteBox", x = 68, y = 462, w = 10, h = 36, color = hex("#1E3A2A") },
	UI.Text{ Name = "Note", font = "body", size = 18, x = 82, y = 480, color = hex("#D6F5C0"), maxwidth = 820 },
	-- the power-up's build theme, where the note goes when there's none
	UI.Text{ Name = "Theme", font = "heading", size = 10, x = 68, y = 482, maxwidth = 830 },
	UI.Quad{ x = 930, y = 392, w = 4, h = 108, color = C.divider },
	UI.Icon{ Name = "Coin", name = "coin", x = 0, y = 404, size = 3 },
	UI.Text{ Name = "Price", font = "heading", size = 28, x = 0, y = 406 },
	UI.Text{ Name = "After", font = "body", size = 17, x = 1086, y = 441, align = 0.5, color = C.muted, maxwidth = 290 },
	UI.Quad{ Name = "ButtonShadow", x = 1003, y = 468, w = 168, h = 36, color = C.goldShadow },
	UI.Quad{ Name = "Button", x = 1003, y = 464, w = 168, h = 36, color = C.gold },
	UI.Text{ Name = "ButtonText", font = "heading", size = 10, x = 1087, y = 482, align = 0.5, color = C.bg, maxwidth = 260 },
	RoguelikeShopRefreshMessageCommand = function(self)
		local d = shown.detail
		self:visible(d ~= nil)
		if not d then return end
		local title = self:GetChild("Title"):settext(d.title or "")
		self:GetChild("Tag"):settext(d.tag or ""):x(title:GetX() + title:GetZoomedWidth() + UI.P(16))
		UI.Fit(self:GetChild("Text"), d.text or "", { font = "body", size = 21, min = 16, width = 830 })

		-- the note: what just happened, in green, or a warning in red
		local note, box = self:GetChild("Note"), self:GetChild("NoteBox")
		local msg = view.message
		note:visible(msg ~= nil):settext(msg or ""):diffuse(view.warn and C.redText or hex("#D6F5C0"))
		box:visible(msg ~= nil):diffuse(view.warn and hex("#3A1A26") or hex("#1E3A2A"))
		if msg then box:zoomto(note:GetZoomedWidth() + UI.P(28), UI.P(36)) end
		local theme = d.theme
		local theme_line = self:GetChild("Theme"):visible(msg == nil and theme ~= nil)
		if theme then
			UI.Fit(theme_line, theme.text, { font = "heading", size = 10, min = 8, width = 830 })
				:diffuse(theme.warn and C.redText or (C[theme.color] or C.soft))
		end

		local price = self:GetChild("Price")
		local coin = self:GetChild("Coin")
		price:visible(d.price ~= nil):settext(d.price and tostring(d.price) or "")
		coin:visible(d.price ~= nil)
		if d.price then
			local total = UI.P(24) + UI.P(10) + price:GetZoomedWidth()
			local left = UI.X(1086) - total / 2
			coin:x(left + UI.P(12))
			price:x(left + UI.P(34))
		end
		UI.Fit(self:GetChild("After"), d.after or "", { font = "body", size = 17, min = 13, width = 290 }):diffuse(d.afterWarn and C.redText or C.muted)
		local off = d.buttonOff
		self:GetChild("Button"):diffuse(off and C.key or C.gold)
		self:GetChild("ButtonShadow"):diffuse(off and C.keyShadow or C.goldShadow)
		local text = d.button or "BUY"
		local label = self:GetChild("ButtonText"):settext(text):diffuse(off and C.muted or C.bg)
		-- the button fits its text, 14 px of padding each side, centred
		local bw = label:GetZoomedWidth() + UI.P(28)
		self:GetChild("Button"):x(UI.X(1087) - bw / 2):zoomto(bw, UI.P(36))
		self:GetChild("ButtonShadow"):x(UI.X(1087) - bw / 2):zoomto(bw, UI.P(36))
	end,
}

-- -----------------------------------------------------------------------
-- your power-ups, to sell

t[#t + 1] = UI.Text{ font = "body", size = 16, x = 36, y = 556, color = C.muted,
	text = "YOUR POWER-UPS \194\183 Down, then Start twice to sell",
	-- picking a common for Upgrade says so instead
	RoguelikeShopRefreshMessageCommand = function(self)
		self:settext(view.upgrade and "YOUR POWER-UPS \194\183 Start twice on a power-up to upgrade it"
			or "YOUR POWER-UPS \194\183 Down, then Start twice to sell")
	end }
-- the theme bonuses that are on (Themes.lua)
t[#t + 1] = UI.Text{ font = "heading", size = 10, x = 1244, y = 557, align = 1, color = C.gold, maxwidth = 560,
	RoguelikeShopRefreshMessageCommand = function(self)
		self:settext(Roguelike.Themes.BarText(run.players[pn]) or "")
	end }

for k = 1, MAX_HELD do
	local x, y = 36 + (k - 1) * HELD_STEP, 576
	t[#t + 1] = UI.Panel{
		Name = "Held" .. k, x = x, y = y, w = HELD_W, h = 72, fill = C.panel, border = C.divider,
		UI.Quad{ Name = "TagBox", x = x + 14, y = y + 16, w = 40, h = 40, color = C.key },
		UI.Text{ Name = "Tag", font = "heading", size = 9, x = x + 34, y = y + 37, align = 0.5, maxwidth = 36 },
		UI.Text{ Name = "Name", font = "body", size = 17, x = x + 66, y = y + 25, maxwidth = HELD_W - 76 },
		UI.Icon{ Name = "Coin", name = "coin", x = x + 74, y = y + 50, size = 2 },
		UI.Text{ Name = "Sell", font = "heading", size = 10, x = x + 88, y = y + 51, color = C.soft, maxwidth = HELD_W - 98 },
		RoguelikeShopRefreshMessageCommand = function(self)
			local h = shown.held[k]
			local selected = view.row == "held" and view.heldIndex == k
			UI.ColorPanel(self, selected and C.goldFill or (h and C.panel or C.bar), selected and C.gold or C.divider)
			self:GetChild("TagBox"):visible(h ~= nil)
			self:GetChild("Coin"):visible(h ~= nil)
			if h then
				local r = RARITY[h.rarity]
				self:GetChild("TagBox"):diffuse(r.icon)
				self:GetChild("Tag"):settext(h.short):diffuse(r.iconText)
				UI.Fit(self:GetChild("Name"), h.name, { font = "body", size = 17, min = 13, width = HELD_W - 76, cut = true })
				self:GetChild("Name"):diffuse(C.text)
				self:GetChild("Sell"):settext("Sell " .. h.sell)
			else
				self:GetChild("Tag"):settext("")
				self:GetChild("Name"):settext("Empty"):diffuse(C.divider)
				self:GetChild("Sell"):settext("")
			end
		end,
	}
end

-- -----------------------------------------------------------------------
-- prompt bar

t[#t + 1] = UI.PromptBar({
	{ keys = { "left", "right" }, label = "Move" },
	{ keys = { "up", "down" }, label = "Shop / your power-ups" },
	{ keys = { "START" }, label = "Buy or sell" },
	{ keys = { "BACK" }, label = "Save & quit" },
})

-- -----------------------------------------------------------------------
-- Second Wind: a panel over the shop, before the boss, when the player is
-- low. The shop's timer waits for it.

local WIND_X, WIND_Y, WIND_W, WIND_H = 300, 200, 680, 290
local wind = Def.ActorFrame{
	Name = "SecondWind",
	RoguelikeShopRefreshMessageCommand = function(self)
		local w = shown.wind
		self:visible(w ~= nil)
		if not w then return end
		self:GetChild("Text"):settext(w.text)
		for i = 1, 2 do
			local c, box = w.choices[i], self:GetChild("Choice" .. i)
			UI.ColorPanel(box:GetChild("Panel"), c.selected and C.goldFill or C.bar, c.selected and C.gold or C.border)
			box:GetChild("Label"):settext(c.label):diffuse(c.selected and C.gold or C.text)
			box:GetChild("Detail"):settext(c.detail):diffuse(c.selected and C.goldText or C.muted)
		end
	end,
	Def.Quad{ InitCommand = function(self) self:FullScreen():diffuse(C.bg):diffusealpha(0.85) end },
	UI.Panel{ x = WIND_X, y = WIND_Y, w = WIND_W, h = WIND_H, fill = C.panel, border = C.gold },
	UI.Text{ font = "heading", size = 20, x = WIND_X + WIND_W / 2, y = WIND_Y + 40, align = 0.5, color = C.gold, text = "SECOND WIND" },
	Def.BitmapText{
		Name = "Text",
		Font = UI.Fonts.body.path,
		InitCommand = function(self)
			local zoom = UI.Zoom("body", 18)
			self:zoom(zoom):halign(0.5):valign(0):xy(UI.X(WIND_X + WIND_W / 2), UI.Y(WIND_Y + 70))
				:wrapwidthpixels(UI.P(WIND_W - 80) / zoom):maxheight(UI.P(62) / zoom):diffuse(C.soft)
		end,
	},
	UI.Text{ font = "body", size = 16, x = WIND_X + WIND_W / 2, y = WIND_Y + WIND_H - 22, align = 0.5, color = C.muted,
		text = "Left and Right choose \194\183 Start takes it \194\183 The shop waits" },
}
for i = 1, 2 do
	local x = WIND_X + 40 + (i - 1) * 310
	local y = WIND_Y + 140
	wind[#wind + 1] = Def.ActorFrame{
		Name = "Choice" .. i,
		UI.Panel{ Name = "Panel", x = x, y = y, w = 290, h = 90, fill = C.bar, border = C.border },
		UI.Text{ Name = "Label", font = "heading", size = 13, x = x + 145, y = y + 34, align = 0.5, maxwidth = 270 },
		UI.Text{ Name = "Detail", font = "body", size = 16, x = x + 145, y = y + 64, align = 0.5, maxwidth = 270 },
	}
end
t[#t + 1] = wind

-- Roguelike: the first-run tip, over everything else
t[#t + 1] = Game.Hints.Panel(function() return view end, "RoguelikeShopRefresh")

return t
