-- -----------------------------------------------------------------------
-- Roguelike: the boss card during a boss song (docs/ui/mockups/Boss.png).
-- Loaded from default.lua for boss songs, and for Hard songs and elites,
-- which throw a few attacks: those get a short card with no portrait,
-- taunt or twist. A column on the side away from the player's
-- notefield: the attack warning, the boss card
-- (portrait, taunt, twist, attacks left, effects on, attack chips) and
-- the counter meter. Simply Love's own score, lifebar and song progress
-- stay where they are.
--
-- Events come from Gameplay.Update as RoguelikeBoss messages; the numbers
-- are read from the fight every frame.
--
-- Bosses with HP (docs/boss-hp.md) add an HP bar under the name, an
-- ENRAGED tag at half HP, the damage of each hit floating up, and a K.O.
-- stamp over the portrait.
-- -----------------------------------------------------------------------

local session = ...
local playing = session.playing
local node = playing.attackNode
local UI = Roguelike.Game.UI
local C = UI.C
local BossFight, Curses = Roguelike.BossFight, Roguelike.Curses
local boss = node.boss and Curses.BossById[node.boss]
local twist = Curses.NodeTwist(node)

-- the column's left edge, in mock-up px: right side unless the notefield
-- is on the right
local nx = GetNotefieldX(session.player) or _screen.cx
local X = (nx > _screen.cx + 1) and 36 or 900
local W = 340

local CARD_FILL = color("#3A1A26")
local TAUNT_TEXT = color("#F2D4DC")
local LINE_TEXT = color("#E4EAF0")

-- regular songs by their label: Easy, Normal and Hard songs all throw attacks
local TIER_LABELS = { easy = "EASY SONG", normal = "NORMAL SONG", hard = "HARD SONG" }
local kind_label = node.kind == "miniboss" and "MINI BOSS"
	or node.kind == "elite" and "ELITE"
	or not boss and (TIER_LABELS[node.tier] or "SONG")
	or (Roguelike.Map.IsFinalBoss(session.run.map, node) and "FINAL BOSS" or "BOSS")

local aura = playing.mods and playing.mods.aura

local base_twist_text
local twist_text = function()
	local text = base_twist_text()
	-- an aura (final bosses, elites): by name after the twist
	if aura then return twist and (text .. " + " .. aura.name) or (aura.name .. ", " .. aura.short) end
	return text
end
base_twist_text = function()
	if not twist then return "None" end
	-- Endless: two twists at once, by name
	if twist.combined then return twist.name end
	if twist.rate then return ("%s %sx"):format(twist.name, tostring(twist.rate)) end
	if twist.hiddenFinalSeconds then return ("%s, final %d s"):format(twist.name, twist.hiddenFinalSeconds) end
	if twist.halfHeal then return twist.name .. ", half healing" end
	if twist.brittle then return twist.name .. (session.run.lifebar == "gauge" and ", Greats drain" or ", Greats cost") end
	if twist.turn then
		local turn = playing.mods and playing.mods.turn
		return twist.name .. ", " .. (turn and turn:lower() or "turned")
	end
	if twist.tipsy then return twist.name .. ", sway" end
	if twist.dark then return twist.name .. ", dim receptors" end
	if twist.sway then return twist.name .. ", wobble" end
	if twist.regrow then return twist.name .. ", attacks grow" end
	if twist.counterScale then return twist.name .. ", hits deal half" end
	if twist.attackLength then return twist.name .. ", few long attacks" end
	return twist.name
end

-- chip colors: { fill, text }
local CHIP = {
	FASTER = { color("#4A3A1E"), C.gold },
	SLOWER = { color("#4A3A1E"), C.gold },
	REVERSE = { color("#4A1E2A"), C.redText },
	HALLWAY = { color("#2E2A4A"), C.purple },
	DISTANT = { color("#2E2A4A"), C.purple },
	INCOMING = { color("#2E2A4A"), C.purple },
	HIDDEN = { color("#1E3A52"), C.cyan },
	SUDDEN = { color("#1E3A52"), C.cyan },
	DRUNK = { color("#23361E"), C.green },
	TORNADO = { color("#23361E"), C.green },
	MINI = { color("#3A3420"), C.gold },
	BLINK = { color("#1E3A52"), C.cyan },
	FADE = { color("#1E3A52"), C.cyan },
	VANISH = { color("#1E3A52"), C.cyan },
	SCATTER = { color("#4A3A1E"), C.gold },
	BOOMERANG = { color("#4A3A1E"), C.gold },
	ZIGZAG = { color("#23361E"), C.green },
	PULSE = { color("#3A3420"), C.gold },
	CROSS = { color("#4A1E2A"), C.redText },
	GLITCH = { color("#1E3A52"), C.cyan },
	SNOW = { color("#1E3A52"), C.cyan },
	["NO SIGNAL"] = { color("#1E3A52"), C.cyan },
	SPIRAL = { color("#23361E"), C.green },
	FREEFALL = { color("#2E2A4A"), C.purple },
	WHIRL = { color("#2E2A4A"), C.purple },
	CRESCENDO = { color("#4A3A1E"), C.gold },
	RUBATO = { color("#4A3A1E"), C.gold },
	FERMATA = { color("#4A3A1E"), C.gold },
	INVERT = { color("#4A1E2A"), C.redText },
	WAVE = { color("#23361E"), C.green },
	BUMPY = { color("#23361E"), C.green },
	BEAT = { color("#3A3420"), C.gold },
	DIZZY = { color("#2E2A4A"), C.purple },
	CONFUSION = { color("#2E2A4A"), C.purple },
	BOOST = { color("#4A3A1E"), C.gold },
	BRAKE = { color("#4A3A1E"), C.gold },
	TIPSY = { color("#23361E"), C.green },
	DARK = { color("#1E3A52"), C.cyan },
	EXPAND = { color("#23361E"), C.green },
	SPLIT = { color("#4A1E2A"), C.redText },
	ALTERNATE = { color("#4A1E2A"), C.redText },
	TWIRL = { color("#2E2A4A"), C.purple },
	SPOTLIGHT = { color("#1E3A52"), C.cyan },
	SEASICK = { color("#23361E"), C.green },
	WHIPLASH = { color("#4A1E2A"), C.redText },
	FUNHOUSE = { color("#3A3420"), C.gold },
	-- fight attacks: on the meter and HP, not the arrows
	JAM = { color("#5D275D"), C.goldText },
	SIPHON = { color("#5D275D"), C.goldText },
	GUARD = { color("#5D275D"), C.goldText },
}

-- banner looks: { fill, border, kicker color }
local BANNER = {
	warn = { C.goldFill, C.gold, C.gold },
	wait = { C.goldFill, C.gold, C.gold },
	start = { color("#4A1E2A"), C.red, C.redText },
	block = { color("#1E3A26"), C.green, C.green },
	ko = { C.goldFill, C.gold, C.gold },
	enrage = { color("#4A1E2A"), C.red, C.redText },
}
local has_hp = boss and playing.fight and playing.fight.hp
-- the HP bar, in mock-up px
local BX, BY, BW, BH = X + 138, 254, W - 158, 12

local t = Def.ActorFrame{ Name = "RoguelikeBossCard" }

-- the attack warning, atop the column. The mock-up centers it over the
-- notefield, but Simply Love's score and difficulty box sit there. It's
-- drawn over the header's dark bar (the hook loads last) and flashes when
-- it changes.
local banner_clock
t[#t + 1] = UI.Panel{
	Name = "Banner", x = X, y = 92, w = W, h = 36, fill = C.goldFill, border = C.gold,
	InitCommand = function(self) self:visible(false) end,
	RoguelikeBossMessageCommand = function(self, params)
		local look = BANNER[params.event]
		if not look then
			-- the attack ended or was dropped
			if params.event == "end" or params.event == "drop" then self:visible(false) end
			return
		end
		if params.event == "ko" or params.event == "enrage" then
			local kicker, line = "K.O.", "Knocked out! No more attacks"
			if params.event == "ko" then Roguelike.Game.Sound.Play("ko") end
			if params.event == "enrage" then
				kicker = "ENRAGED"
				line = node.kind == "miniboss" and "Attacks come faster" or "Attacks come in pairs"
			end
			UI.ColorPanel(self, look[1], look[2])
			self:GetChild("Kicker"):settext(kicker):diffuse(look[3])
			UI.Fit(self:GetChild("Line"), line, { font = "body", size = 18, min = 14, width = W - 124 })
			self:visible(true):finishtweening():diffusealpha(0.25)
				:linear(0.1):diffusealpha(1):linear(0.1):diffusealpha(0.25):linear(0.1):diffusealpha(1)
			banner_clock = 3
			return
		end
		local name = BossFight.Attacks[params.kind].name
		local kicker, line = "INCOMING", name .. " \194\183 next measure"
		if params.event == "warn" and params.ready then line = name .. " \194\183 meter full" end
		if params.event == "wait" then kicker, line = "WAITING", name .. " \194\183 3 effects on" end
		if params.event == "start" then
			kicker, line = "ATTACK", name
			-- a fight attack says what it does
			local does = BossFight.Attacks[params.kind].line
			if does then line = name .. ": " .. does
			elseif (params.cut or 0) > 0 then line = name .. " \194\183 " .. params.cut .. "% shorter" end
		end
		-- a soft two-beep when an attack is first announced, so it can be heard
		-- coming without looking away from the arrows
		if params.event == "warn" then Roguelike.Game.Sound.Play("attack") end
		UI.ColorPanel(self, look[1], look[2])
		self:GetChild("Kicker"):settext(kicker):diffuse(look[3])
		UI.Fit(self:GetChild("Line"), line, { font = "body", size = 18, min = 14, width = W - 124 })
		-- flash twice so it catches the eye from the arrows
		self:visible(true):finishtweening():diffusealpha(0.25)
			:linear(0.1):diffusealpha(1):linear(0.1):diffusealpha(0.25):linear(0.1):diffusealpha(1)
		banner_clock = nil
	end,
	UI.Text{ Name = "Kicker", font = "heading", size = 10, x = X + 16, y = 110, color = C.gold, maxwidth = 88 },
	UI.Text{ Name = "Line", font = "body", size = 18, x = X + 112, y = 110, color = C.goldText, maxwidth = W - 124 },
}

-- the card: a boss's in full; a Hard song's or elite's short, with just
-- its label, attacks left and chips. dy moves everything below the
-- boss-only part up.
local dy = boss and 0 or -240

-- one chip per attack kind in the plan, left to right, wrapping to a
-- second row (bosses with 5 or 6 kinds don't fit on one); a second row
-- makes the card taller and moves the meter below it down by "extra"
local chips, chip_at = BossFight.Status(playing.fight, 0).chips, {}
do
	local cx, cy = X + 20, 468
	for i, chip in ipairs(chips) do
		local w = 16 + 8 * #chip
		if cx + w > X + W - 20 then
			if cy > 468 then break end
			cx, cy = X + 20, cy + 28
		end
		chip_at[i] = { x = cx, y = cy, w = w }
		cx = cx + w + 8
	end
end
local extra = (chip_at[#chip_at] and chip_at[#chip_at].y > 468) and 28 or 0

local card = UI.Panel{ Name = "Card", x = X, y = 156, w = W, h = 352 + dy + extra, fill = boss and CARD_FILL or C.panel, border = boss and C.redDeep or C.divider }
if boss then
	card[#card + 1] = UI.Panel{ x = X + 20, y = 176, w = 100, h = 100, fill = C.bg, border = color("#5D275D") }
	card[#card + 1] = UI.Icon{ name = UI.Grids[boss.id] and boss.id or "skull", x = X + 70, y = 226, size = 7 }
	card[#card + 1] = UI.Text{ font = "heading", size = 9, x = X + 138, y = 212, color = C.redText, text = kind_label }
	card[#card + 1] = UI.Text{ font = "heading", size = 15, x = X + 138, y = has_hp and 234 or 238, maxwidth = W - 150, text = boss.name }
	if has_hp then
		-- the HP bar: red, emptying from the right
		card[#card + 1] = UI.Quad{ x = BX, y = BY, w = BW, h = BH, color = C.bg }
		card[#card + 1] = Def.Quad{ Name = "HPFill",
			InitCommand = function(self)
				self:halign(0):valign(0):xy(UI.X(BX), UI.Y(BY)):zoomto(UI.P(BW), UI.P(BH)):diffuse(C.red)
			end }
		card[#card + 1] = UI.Text{ Name = "HPText", font = "heading", size = 8, x = BX, y = 280, color = C.redText, text = "HP 100%" }
		card[#card + 1] = UI.Text{ Name = "Enraged", font = "heading", size = 8, x = X + W - 20, y = 280, align = 1, color = C.red, text = "ENRAGED",
			InitCommand = function(self) self:visible(false) end }
		-- over the portrait once knocked out
		card[#card + 1] = Def.Quad{ Name = "Dim",
			InitCommand = function(self)
				self:halign(0):valign(0):xy(UI.X(X + 24), UI.Y(180)):zoomto(UI.P(92), UI.P(92)):diffuse(C.bg):diffusealpha(0.7):visible(false)
			end }
		card[#card + 1] = UI.Text{ Name = "KO", font = "heading", size = 20, x = X + 70, y = 226, align = 0.5, color = C.gold, text = "K.O.",
			InitCommand = function(self) self:visible(false) end }
		-- each hit's damage floats up from the bar
		card[#card + 1] = UI.Text{ Name = "Pop", font = "heading", size = 10, x = X + W - 20, y = 244, align = 1, color = C.text,
			InitCommand = function(self) self:visible(false) end,
			RoguelikeBossMessageCommand = function(self, params)
				if params.event == "heal" then
					-- Siphon: the boss drinks back what a Miss gave it
					self:settext("+" .. params.amount):diffuse(C.redText):visible(true)
						:finishtweening():y(UI.Y(244)):diffusealpha(1)
						:linear(0.9):y(UI.Y(222)):diffusealpha(0)
					return
				end
				if params.event ~= "hit" then return end
				Roguelike.Game.Sound.Play(params.parry and "parry" or "hit")
				local text = params.parry and ("PARRY -" .. params.amount) or ("-" .. params.amount)
				self:settext(text):diffuse(params.parry and C.cyan or C.text):visible(true)
					:finishtweening():y(UI.Y(244)):diffusealpha(1)
					:linear(0.9):y(UI.Y(222)):diffusealpha(0)
			end }
	end
	card[#card + 1] = UI.Quad{ x = X + 20, y = 296, w = W - 40, h = 96, color = C.bg }
	card[#card + 1] = UI.Text{ font = "body", size = 18, x = X + 34, y = 306, color = TAUNT_TEXT,
		text = "\226\128\156" .. (boss.taunt or "") .. "\226\128\157",
		InitCommand = function(self)
			self:valign(0):wrapwidthpixels(UI.P(W - 68) / UI.Zoom("body", 18)):maxheight(UI.P(80) / UI.Zoom("body", 18))
		end }
	card[#card + 1] = UI.Text{ font = "body", size = 18, x = X + 20, y = 420, color = LINE_TEXT, text = "Twist:" }
	card[#card + 1] = UI.Text{ Name = "Twist", font = "body", size = 18, x = X + 76, y = 420, color = C.redText,
		OnCommand = function(self) UI.Fit(self, twist_text(), { font = "body", size = 18, min = 14, width = W - 96, cut = true }) end }
else
	card[#card + 1] = UI.Text{ font = "heading", size = 9, x = X + 20, y = 180, color = node.kind == "elite" and C.purple or C.redText, text = kind_label }
	-- an elite's aura, on the label's line
	if aura then
		card[#card + 1] = UI.Text{ Name = "Aura", font = "body", size = 15, x = X + W - 20, y = 180, align = 1, color = C.purple,
			OnCommand = function(self) UI.Fit(self, "Aura: " .. aura.name .. ", " .. aura.short, { font = "body", size = 15, min = 12, width = W - 120, cut = true }) end }
	end
end
card[#card + 1] = UI.Text{ Name = "Attacks", font = "body", size = 18, x = X + 20, y = 448 + dy, color = LINE_TEXT, maxwidth = W - 40 }

for i, at in ipairs(chip_at) do
	local look = CHIP[chips[i]] or { C.panel, C.text }
	card[#card + 1] = UI.Quad{ x = at.x, y = at.y + dy, w = at.w, h = 22, color = look[1] }
	card[#card + 1] = UI.Text{ font = "heading", size = 8, x = at.x + 8, y = at.y + 11 + dy, color = look[2], text = chips[i] }
end
t[#t + 1] = card

-- the counter meter, below the card
dy = dy + extra
local SEG, GAP = 10, 3
local seg_w = (W - GAP * (SEG - 1)) / SEG
local IDLE_NOTE = has_hp and "Each attack spends it on the boss" or "Good steps fill it; it shortens the next attack"
local meter = Def.ActorFrame{ Name = "Meter" }
meter[#meter + 1] = UI.Text{ font = "heading", size = 9, x = X, y = 540 + dy, color = C.muted, text = "COUNTER" }
meter[#meter + 1] = UI.Text{ Name = "Percent", font = "heading", size = 9, x = X + W, y = 540 + dy, align = 1, color = C.soft, text = "0%" }
for i = 1, SEG do
	meter[#meter + 1] = UI.Quad{ Name = "Seg" .. i, x = X + (i - 1) * (seg_w + GAP), y = 554 + dy, w = seg_w, h = 16, color = C.divider }
end
meter[#meter + 1] = UI.Text{ Name = "Note", font = "body", size = 17, x = X, y = 588 + dy, color = C.muted, maxwidth = W,
	text = IDLE_NOTE }
t[#t + 1] = meter

-- what's changing the attacks: power-ups and level-up picks that help (green),
-- attack curses that hurt (red); a line each, only when there are some
local names = BossFight.TweakNames(Roguelike.RunState.GetPlayer(session.run, session.pn))
local tweak_line = function(list, y, c, name)
	if #list == 0 then return end
	t[#t + 1] = UI.Text{ Name = name, font = "body", size = 17, x = X, y = y, color = c,
		OnCommand = function(self)
			UI.Fit(self, table.concat(list, " \194\183 "), { font = "body", size = 17, min = 14, width = W / 1.1, cut = true })
		end }
end
tweak_line(names.helps, 616 + dy, C.green, "Helps")
tweak_line(names.hurts, (#names.helps > 0 and 640 or 616) + dy, C.redText, "Hurts")

-- numbers, every frame
local shown = {}
t.InitCommand = function(self)
	self:SetUpdateFunction(function(frame, dt)
		local fight = playing.fight
		if not fight then return end
		local s = BossFight.Status(fight, playing.others or 0)
		local attacks = s.ko and "Knocked out! No more attacks"
			or ("Attacks left: %d of %d \194\183 Effects %d/%d"):format(s.left, s.total, s.effects, BossFight.MaxEffects)
		if attacks ~= shown.attacks then
			shown.attacks = attacks
			frame:GetChild("Card"):GetChild("Attacks"):settext(attacks)
		end
		if has_hp and (s.hp ~= shown.hp or s.ko ~= shown.ko or s.enraged ~= shown.enraged) then
			local c = frame:GetChild("Card")
			local fill = c:GetChild("HPFill")
			fill:zoomto(UI.P(BW * s.hp / 100), UI.P(BH))
			-- a white flash on each hit
			if shown.hp and s.hp < shown.hp then fill:finishtweening():diffuse(C.text):linear(0.25):diffuse(C.red) end
			c:GetChild("HPText"):settext("HP " .. s.hp .. "%")
			c:GetChild("Enraged"):visible(s.enraged and not s.ko or false)
			c:GetChild("Dim"):visible(s.ko or false)
			c:GetChild("KO"):visible(s.ko or false)
			shown.hp, shown.ko, shown.enraged = s.hp, s.ko, s.enraged
		end
		local fight_on = s.jammed and "Jam" or s.guarded and "Guard" or s.siphon and "Siphon" or nil
		if s.meter ~= shown.meter or fight_on ~= shown.fightOn then
			shown.meter, shown.fightOn = s.meter, fight_on
			local m = frame:GetChild("Meter")
			m:GetChild("Percent"):settext(s.meter .. "%")
			for i = 1, SEG do
				m:GetChild("Seg" .. i):diffuse(s.meter >= i * (100 / SEG) and C.green or C.divider)
			end
			local cut = BossFight.CutFor(s.meter)
			local note = s.meter >= 100 and ("Full: cuts the next attack " .. BossFight.MaxCut .. "%")
				or cut > 0 and ("Cuts the next attack " .. cut .. "% shorter")
				or IDLE_NOTE
			local note_color = s.meter >= 100 and C.green or C.muted
			-- a fight attack that's on says so instead
			if fight_on then
				note = BossFight.Attacks[fight_on].name .. ": " .. BossFight.Attacks[fight_on].line
				note_color = C.redText
			end
			m:GetChild("Note"):settext(note):diffuse(note_color)
		end
		if banner_clock then
			banner_clock = banner_clock - dt
			if banner_clock <= 0 then
				banner_clock = nil
				-- the ENRAGED (or K.O.) banner is done: back to the attack that's
				-- still on, if any, else hide it
				local on = playing.fight and playing.fight.active[#playing.fight.active]
				if on then
					frame:GetChild("Banner"):playcommand("RoguelikeBossMessage", { event = "start", kind = on.kind, cut = on.cut })
				else
					frame:GetChild("Banner"):visible(false)
				end
			end
		end
	end)
end

return t
