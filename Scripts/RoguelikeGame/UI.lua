-- -----------------------------------------------------------------------
-- Roguelike game layer: the pieces every roguelike screen is built from,
-- in the retro pixel style of docs/ui/ui-spec.md.
--
-- Sizes and positions are in mock-up pixels (the mock-ups are 1280x720)
-- and are scaled to the theme's screen here, keeping the mock-ups'
-- shape and centering it; bars still span the whole screen width.
--
--   UI.C              the spec's colors
--   UI.X, UI.Y, UI.P  mock-up pixels to screen units (position, size)
--   UI.Quad           a solid rectangle
--   UI.Panel          a panel with the spec's notched 4 px border;
--                     UI.ColorPanel recolors one
--   UI.Text           text in the heading or body font
--   UI.Icon           a pixel icon from the spec's grids
--   UI.Key            a keycap: an arrow or a word such as BACK
--   UI.TopBar, UI.PromptBar   the bars every screen has
--
-- Engine layer: builds actors, so it isn't loaded by the tests.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}
Roguelike.Game = Roguelike.Game or {}

local UI = {}

UI.C = {
	bg = color("#1A1C2C"),
	bar = color("#14152A"),
	panel = color("#262B44"),
	border = color("#566C86"),
	divider = color("#333C57"),
	text = color("#F4F4F4"),
	soft = color("#D0D8E0"),
	muted = color("#94B0C2"),
	gold = color("#FFCD75"),
	goldShadow = color("#EF7D57"),
	goldFill = color("#3A3420"),
	goldText = color("#FFE4B0"),
	cyan = color("#73EFF7"),
	cyanDeep = color("#41A6F6"),
	red = color("#EF4F6A"),
	redText = color("#FF7A8A"),
	redDeep = color("#B13E53"),
	green = color("#A7F070"),
	purple = color("#B5A0F0"),
	key = color("#333C57"),
	keyShadow = color("#0E0F1C"),
	well = color("#0E0F1C"),
}

-- -----------------------------------------------------------------------
-- scale

UI.W, UI.H = 1280, 720
UI.S = math.min(_screen.w / UI.W, _screen.h / UI.H)
UI.OX = (_screen.w - UI.W * UI.S) / 2
UI.OY = (_screen.h - UI.H * UI.S) / 2

UI.X = function(px) return UI.OX + px * UI.S end
UI.Y = function(px) return UI.OY + px * UI.S end
UI.P = function(px) return px * UI.S end

-- Add a caller's commands (any key ending in Command) to an actor. A
-- caller's InitCommand runs after the actor's own, rather than replacing it.
local add_commands = function(actor, t)
	for k, v in pairs(t) do
		if type(k) == "string" and k:match("Command$") then
			local own = actor[k]
			if own then
				actor[k] = function(self, ...) own(self, ...); v(self, ...) end
			else
				actor[k] = v
			end
		end
	end
end

-- -----------------------------------------------------------------------
-- rectangles and panels

-- t: { x, y, w, h (mock-up px, top-left corner), color, Name, screen = true
--      to take x and w as screen units instead }
UI.Quad = function(t)
	return Def.Quad{
		Name = t.Name,
		InitCommand = function(self)
			local x = t.screen and t.x or UI.X(t.x)
			local w = t.screen and t.w or UI.P(t.w)
			self:halign(0):valign(0):xy(x, UI.Y(t.y)):zoomto(w, UI.P(t.h))
				:diffuse(t.color or UI.C.panel)
		end,
	}
end

-- A panel: a fill with a 4 px border on each side, corners left open.
-- t: { x, y, w, h, fill, border, Name, and any commands to add };
-- children: t[1], t[2], ... are added inside, positioned in mock-up px
-- from the screen's top-left too.
UI.Panel = function(t)
	local b = 4
	local frame = Def.ActorFrame{ Name = t.Name }
	frame[#frame + 1] = UI.Quad{ Name = "Fill", x = t.x, y = t.y, w = t.w, h = t.h, color = t.fill or UI.C.panel }
	if t.border ~= false then
		local c = t.border or UI.C.border
		frame[#frame + 1] = UI.Quad{ Name = "Top", x = t.x, y = t.y - b, w = t.w, h = b, color = c }
		frame[#frame + 1] = UI.Quad{ Name = "Bottom", x = t.x, y = t.y + t.h, w = t.w, h = b, color = c }
		frame[#frame + 1] = UI.Quad{ Name = "Left", x = t.x - b, y = t.y, w = b, h = t.h, color = c }
		frame[#frame + 1] = UI.Quad{ Name = "Right", x = t.x + t.w, y = t.y, w = b, h = t.h, color = c }
	end
	for _, child in ipairs(t) do frame[#frame + 1] = child end
	add_commands(frame, t)
	return frame
end

-- Recolor a panel made by UI.Panel. border may be nil to hide it.
UI.ColorPanel = function(frame, fill, border)
	frame:GetChild("Fill"):diffuse(fill)
	for _, side in ipairs({ "Top", "Bottom", "Left", "Right" }) do
		local q = frame:GetChild(side)
		if q then
			q:visible(border ~= nil)
			if border then q:diffuse(border) end
		end
	end
end

-- -----------------------------------------------------------------------
-- text

UI.Fonts = {
	heading = { path = "Roguelike/_roguelike heading", em = 8, pixel = true },
	body = { path = "Roguelike/_roguelike body", em = 24 },
	semibold = { path = "Roguelike/_roguelike semibold", em = 24 },
}

-- The zoom that draws a font at a mock-up's CSS font-size.
UI.Zoom = function(font, size)
	return size * UI.S / UI.Fonts[font].em
end

-- t: { font = "heading" | "body" | "semibold", size (CSS px), x, y (the
--      text's left, centre or right edge by align, and its vertical
--      middle), align = 0 | 0.5 | 1, color, text, maxwidth (mock-up px),
--      raw = true to take x and y as screen units inside a parent frame,
--      Name, and any commands to add }
UI.Text = function(t)
	local f = UI.Fonts[t.font or "body"]
	local zoom = UI.Zoom(t.font or "body", t.size or 17)
	local actor = Def.BitmapText{
		Font = f.path,
		Name = t.Name,
		Text = t.text or "",
		InitCommand = function(self)
			self:zoom(zoom):halign(t.align or 0):valign(0.5)
			if t.raw then self:xy(t.x or 0, t.y or 0) else self:xy(UI.X(t.x or 0), UI.Y(t.y or 0)) end
			self:diffuse(t.color or UI.C.text)
			if f.pixel then self:SetTextureFiltering(false) end
			if t.maxwidth then self:maxwidth(UI.P(t.maxwidth) / zoom) end
		end,
	}
	add_commands(actor, t)
	return actor
end

-- Sets a line of text and keeps it inside width (mock-up px) without
-- squeezing it out of shape: it steps the font size down from size to min,
-- then cuts the end off with "…" if cut is true, and squeezes only what's
-- left (at most a tenth). t: { font, size, min, width, cut }.
UI.Fit = function(actor, text, t)
	local font, width = t.font or "body", UI.P(t.width)
	local size, min = t.size or 17, t.min or t.size or 17
	local zoom
	actor:settext(text)
	for s = size, min, -1 do
		zoom = UI.Zoom(font, s)
		if actor:GetWidth() * zoom <= width * 1.1 or s == min then break end
	end
	actor:zoom(zoom):maxwidth(width / zoom)
	if t.cut and actor:GetWidth() * zoom > width * 1.1 then
		-- the longest start that fits, by halving
		local chars = {}
		for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = ch end
		local lo, hi = 1, #chars
		while lo < hi do
			local mid = math.ceil((lo + hi) / 2)
			actor:settext(table.concat(chars, "", 1, mid):gsub("%s+$", "") .. "\226\128\166")
			if actor:GetWidth() * zoom <= width * 1.1 then lo = mid else hi = mid - 1 end
		end
		actor:settext(table.concat(chars, "", 1, lo):gsub("%s+$", "") .. "\226\128\166")
	end
	return actor
end

-- -----------------------------------------------------------------------
-- pixel icons, from the grids in ui-spec.md; "#" is the main color and
-- "o" the second color

UI.Grids = {
	heart = {
		".##...##.",
		"####.####",
		"#########",
		"#########",
		".#######.",
		"..#####..",
		"...###...",
		"....#....",
	},
	coin = {
		"..####..",
		".######.",
		"###oo###",
		"###oo###",
		"###oo###",
		"###oo###",
		".######.",
		"..oooo..",
	},
	arrow = {
		"...#...",
		"..###..",
		".#####.",
		"#######",
		"..###..",
		"..###..",
		"..###..",
	},
	trophy = {
		"..#####..",
		"#########",
		"#.#####.#",
		"..#####..",
		"....#....",
		"....#....",
		"..#####..",
		"..#####..",
	},
	-- the boss skull, from the map mock-up; "o" shows the node behind it
	skull = {
		"............",
		"..########..",
		".##########.",
		".##########.",
		".##oo##oo##.",
		".##oo##oo##.",
		".##########.",
		"..########..",
		"..########..",
		"...##o#o#...",
		"...##o#o#...",
		"............",
	},
	-- boss portraits, 12x12: DJ Rewind from the boss mock-up; the others
	-- drawn to match
	DJRewind = {
		"...hhhhhh...",
		"..h......h..",
		"..hffffffh..",
		".rrffffffrr.",
		".rrkckkkkrr.",
		".rrkkkkkkrr.",
		".rrffffffrr.",
		"...ffffff...",
		"...ffkkff...",
		"...ffffff...",
		"..pppppppp..",
		"..pppppppp..",
	},
	Ghost = {
		"....####....",
		"..########..",
		".##########.",
		".##kk##kk##.",
		".##kk##kk##.",
		".##########.",
		".####kk####.",
		".##########.",
		".##########.",
		".##########.",
		".#.##..##.#.",
		"............",
	},
	Tornado = {
		"############",
		".##########.",
		".#oo####oo#.",
		"..########..",
		"..##kkkk##..",
		"...######...",
		"....#####...",
		".....####...",
		"....###.....",
		".....##.....",
		"......##....",
		".....#......",
	},
	Perfectionist = {
		"..wwwwwwww..",
		".wwwwwwwwww.",
		".ww......ww.",
		".wffffffffw.",
		"..fkkffmmf..",
		"..fffffmmf..",
		"..ffffffff..",
		"...fkkkkf...",
		"....ffff....",
		"...bb..bb...",
		"..pbbbbbbp..",
		"..pppppppp..",
	},
	MirrorTwins = {
		"............",
		".ccc....rrr.",
		"ccccc..rrrrr",
		"ckckc..rkrkr",
		"ccccc..rrrrr",
		"cckcc..rrkrr",
		".ccc....rrr.",
		"..c......r..",
		".ccc....rrr.",
		"ccccc..rrrrr",
		"ccccc..rrrrr",
		"............",
	},
	CaptainSwell = {
		"...hhhhhh...",
		"..hhhwwhhh..",
		"hhhhhhhhhhhh",
		"..gggggggg..",
		"..gkkgggpg..",
		"..gkkggggg..",
		"..gggggggg..",
		"..ggppppgg..",
		"...gggggg...",
		"..bbbbbbbb..",
		".bbwbbbbwbb.",
		"............",
	},
	Jester = {
		"o..........o",
		"rr........pp",
		".rrr....ppp.",
		"..rrrrpppp..",
		"..ffffffff..",
		"..fkkffkkf..",
		"..ffffffff..",
		"..fkffffkf..",
		"...fkkkkf...",
		"..oorrppoo..",
		".rrrrrppppp.",
		"............",
	},
	Static = {
		"..a.....a...",
		"...a...a....",
		"....a.a.....",
		"ffffffffffff",
		"fswdsdwsdswf",
		"fdsswdsdwsdf",
		"fswdsswdssdf",
		"fsdwsdsswdsf",
		"fdswdswdsdsf",
		"ffffffffffff",
		".ff......ff.",
		"............",
	},
	Vertigo = {
		".....hh.....",
		".....hh.....",
		"p...bbbb...p",
		"pppbbbbbbppp",
		"....bbbb....",
		".....bb.....",
		"....l..l....",
		"...l....l...",
		"rrrrrrrrrrrr",
		"............",
		"..c......c..",
		".ccc....ccc.",
	},
	Conductor = {
		"..hhhh......",
		".hffffh.....",
		".fkffkf....w",
		".ffffff...w.",
		"..ffff...w..",
		".ttwrwtt.f..",
		"tttwwwttff..",
		"tt.www.t....",
		"tt.www.t....",
		"...ttt......",
		"...t.t......",
		"..tt.tt.....",
	},
	Hydra = {
		"gg....gg..gg",
		"gkg..gkg.gkg",
		"ggg..ggg.ggg",
		".gg...gg..gg",
		"..g...g..g..",
		"..gg..g.gg..",
		"...gg.ggg...",
		"....ggggg...",
		"...ggggggg..",
		"..gggyyyggg.",
		"..ggyyyyygg.",
		"...gg...gg..",
	},
	-- a slug in a bow tie, mouth all suckers
	Leech = {
		"....pppp....",
		"..pppppppp..",
		".pppppppppp.",
		".pkwppppkwp.",
		".pkkppppkkp.",
		".pppppppppp.",
		".pppmmmmppp.",
		".ppmmkkmmpp.",
		"..ppmmmmpp..",
		"...pppppp...",
		"...rr..rr...",
		"...rrrrrr...",
	},
	-- a brick wall with a face
	Wall = {
		"bbbbbmbbbbbm",
		"mmmmmmmmmmmm",
		"bbmbbbbbmbbb",
		"mmmmmmmmmmmm",
		"bkkbbmbbkkbm",
		"bkkbbmbbkkbm",
		"mmmmmmmmmmmm",
		"bbmbbbbbmbbb",
		"mmmmmmmmmmmm",
		"bbkkkkkkkkbm",
		"mmmmmmmmmmmm",
		"bbmbbbbbmbbb",
	},
	lock = {
		"..###..",
		".#...#.",
		".#...#.",
		".#...#.",
		"#######",
		"#######",
		"#######",
		"#######",
	},
}

UI.IconColors = {
	heart = { ["#"] = UI.C.red },
	coin = { ["#"] = UI.C.gold, o = UI.C.goldShadow },
	skull = { ["#"] = UI.C.text, o = color("#4A1E2A") },
	DJRewind = { h = UI.C.muted, f = UI.C.purple, r = UI.C.red, k = UI.C.bg, c = UI.C.cyan, p = color("#5D275D") },
	Ghost = { ["#"] = color("#DDE6F0"), k = UI.C.divider },
	Tornado = { ["#"] = UI.C.muted, o = UI.C.gold, k = UI.C.bg },
	Perfectionist = { w = UI.C.text, f = color("#F2C9A0"), k = UI.C.bg, m = UI.C.gold, b = UI.C.red, p = UI.C.panel },
	MirrorTwins = { c = UI.C.cyan, r = UI.C.red, k = UI.C.bg },
	CaptainSwell = { h = color("#5A3A2A"), w = UI.C.text, g = UI.C.green, k = UI.C.bg, p = UI.C.bg, b = UI.C.cyanDeep },
	Jester = { o = UI.C.gold, r = UI.C.red, p = UI.C.purple, f = UI.C.text, k = UI.C.bg },
	Static = { a = UI.C.muted, f = UI.C.border, s = UI.C.soft, w = UI.C.text, d = UI.C.divider },
	Vertigo = { h = color("#F2C9A0"), b = UI.C.red, p = UI.C.gold, l = UI.C.purple, r = UI.C.muted, c = UI.C.soft },
	Conductor = { h = UI.C.muted, f = color("#F2C9A0"), k = UI.C.bg, w = UI.C.text, r = UI.C.red, t = color("#3A4466") },
	Hydra = { g = UI.C.green, k = UI.C.red, y = color("#D8E8A0") },
	Leech = { p = color("#5D275D"), k = UI.C.bg, w = UI.C.text, m = UI.C.redDeep, r = UI.C.gold },
	Wall = { b = UI.C.goldShadow, m = UI.C.border, k = UI.C.bg },
}

local white = { 1, 1, 1, 1 }

-- t: { name, x, y (the icon's centre, mock-up px), size (mock-up px per
--      icon pixel), rot (degrees, clockwise; arrows point up at 0),
--      colors = { ["#"] = c, o = c } (default: the icon's own colors, or
--      white so diffuse can tint it), raw = true to take x and y as
--      screen units inside a parent frame, Name, and any commands to add }
UI.Icon = function(t)
	local grid = UI.Grids[t.name]
	local colors = t.colors or UI.IconColors[t.name] or {}
	local px = UI.P(t.size or 2)
	local gw, gh = #grid[1], #grid
	local verts = {}
	for row = 1, gh do
		for col = 1, gw do
			local ch = grid[row]:sub(col, col)
			if ch ~= "." then
				local c = colors[ch] or white
				local x0 = (col - 1 - gw / 2) * px
				local y0 = (row - 1 - gh / 2) * px
				verts[#verts + 1] = { { x0, y0, 0 }, c }
				verts[#verts + 1] = { { x0 + px, y0, 0 }, c }
				verts[#verts + 1] = { { x0 + px, y0 + px, 0 }, c }
				verts[#verts + 1] = { { x0, y0 + px, 0 }, c }
			end
		end
	end
	local actor = Def.ActorMultiVertex{
		Name = t.Name,
		InitCommand = function(self)
			self:SetDrawState({ Mode = "DrawMode_Quads" })
				:SetVertices(verts)
				:rotationz(t.rot or 0)
			if t.raw then self:xy(t.x or 0, t.y or 0) else self:xy(UI.X(t.x or 0), UI.Y(t.y or 0)) end
		end,
	}
	add_commands(actor, t)
	return actor
end

-- -----------------------------------------------------------------------
-- keycaps and bars

UI.ArrowRot = { up = 0, right = 90, down = 180, left = 270 }

-- A keycap whose left edge is at x and middle at y. key is "up", "down",
-- "left", "right" or a word such as "BACK". Returns the actor and its
-- width in mock-up px.
UI.Key = function(key, x, y)
	local rot = UI.ArrowRot[key]
	local w = rot and 28 or (#key * 9 + 16)
	local frame = Def.ActorFrame{
		UI.Quad{ x = x, y = y - 14 + 3, w = w, h = 28, color = UI.C.keyShadow },
		UI.Quad{ x = x, y = y - 14, w = w, h = 28, color = UI.C.key },
	}
	if rot then
		frame[#frame + 1] = UI.Icon{ name = "arrow", x = x + w / 2, y = y, size = 2, rot = rot }
	else
		frame[#frame + 1] = UI.Text{ font = "heading", size = 9, x = x + w / 2, y = y, align = 0.5, text = key }
	end
	return frame, w
end

-- The top bar: a title in gold, an optional line after it, and an
-- optional tag on the right. Named children: Title, Subtitle, Tag.
-- A Gauge run's life in a top bar, in place of the hearts: a bar as wide
-- The purple CURSED chip in the map and shop top bars: a 46 px box like a
-- power-up slot, "CURSED" over the curse's name and time left.
-- t: { Name, x (left edge), y (top), w } in mock-up px. Fill it in with
-- UI.SetCurseChip.
UI.CurseChip = function(t)
	local w = t.w
	return Def.ActorFrame{
		Name = t.Name or "Curse",
		UI.Quad{ Name = "Border", x = t.x, y = t.y, w = w, h = 46, color = UI.C.purple },
		UI.Quad{ Name = "Fill", x = t.x + 3, y = t.y + 3, w = w - 6, h = 40, color = color("#2E2A4A") },
		UI.Text{ Name = "Label", font = "heading", size = 9, x = t.x + w / 2, y = t.y + 14, align = 0.5, color = UI.C.purple, text = "CURSED" },
		UI.Text{ Name = "Text", font = "body", size = 14, x = t.x + w / 2, y = t.y + 32, align = 0.5 },
		InitCommand = function(self) self:visible(false) end,
	}
end

-- chip: a top bar's curse ({ label, text }) or nil to hide it; w as given
-- to UI.CurseChip.
UI.SetCurseChip = function(frame, chip, w)
	frame:visible(chip ~= nil)
	if not chip then return end
	frame:GetChild("Label"):settext(chip.label)
	UI.Fit(frame:GetChild("Text"), chip.text, { font = "body", size = 14, min = 11, width = w - 12, cut = true })
end

-- as the player's max life (UI.GaugeWidth for the starting bar), filled
-- to their life, with the percentage after it. t: { Name, x (left edge),
-- y (middle) } in mock-up px. Fill it in with UI.SetGauge.
UI.GaugeWidth = 140
UI.GaugeBar = function(t)
	return Def.ActorFrame{
		Name = t.Name or "Gauge",
		InitCommand = function(self) self:xy(UI.X(t.x), UI.Y(t.y)) end,
		Def.Quad{ Name = "Back", InitCommand = function(self) self:halign(0):valign(0.5):diffuse(color("#3B2A3E")) end },
		Def.Quad{ Name = "Fill", InitCommand = function(self) self:halign(0):valign(0.5):diffuse(UI.C.red) end },
		UI.Text{ Name = "Text", raw = true, font = "heading", size = 14, x = 0, y = 1, color = UI.C.redText },
	}
end

-- gauge: { life = 73, max = 110 }, in percent of the starting bar.
-- Returns the width the bar and its text take, in mock-up px.
UI.SetGauge = function(frame, gauge)
	local w = UI.GaugeWidth * gauge.max / 100
	frame:GetChild("Back"):zoomto(UI.P(w), UI.P(16))
	frame:GetChild("Fill"):zoomto(UI.P(UI.GaugeWidth * math.max(0, math.min(gauge.life, gauge.max)) / 100), UI.P(16))
	local text = frame:GetChild("Text")
	text:settext(gauge.life .. "%"):x(UI.P(w + 10))
	return w + 10 + text:GetZoomedWidth() / UI.S
end

UI.TopBar = function(t)
	return Def.ActorFrame{
		Def.Quad{ InitCommand = function(self) self:halign(0):valign(0):zoomto(_screen.w, UI.Y(72)):diffuse(UI.C.bar) end },
		Def.Quad{ InitCommand = function(self) self:halign(0):valign(0):y(UI.Y(72)):zoomto(_screen.w, UI.P(4)):diffuse(UI.C.divider) end },
		UI.Text{ Name = "Title", font = "heading", size = 20, x = 32, y = 36, color = UI.C.gold, text = t.title },
		UI.Text{ Name = "Subtitle", font = "body", size = 18, x = t.subtitleX or 380, y = 37, color = UI.C.muted, text = t.subtitle or "" },
		UI.Text{ Name = "Tag", font = "body", size = 17, x = 1234, y = 37, align = 1, color = UI.C.soft, text = t.tag or "" },
	}
end

-- The bottom prompt bar. items: list of { keys = { "up", "down" },
-- label = "Choose" }, laid out from the left as in the mock-ups. Label
-- widths aren't known until the text exists, so items are placed in
-- their OnCommand.
UI.PromptBar = function(items)
	local y = 692
	local bar = Def.ActorFrame{
		Def.Quad{ InitCommand = function(self) self:halign(0):valign(0):y(UI.Y(664)):zoomto(_screen.w, _screen.h - UI.Y(664)):diffuse(UI.C.bar) end },
		Def.Quad{ InitCommand = function(self) self:halign(0):valign(0):y(UI.Y(664)):zoomto(_screen.w, UI.P(4)):diffuse(UI.C.divider) end },
	}
	local keys_width = {}
	local row = Def.ActorFrame{
		Name = "Items",
		OnCommand = function(self)
			local x = 0
			for i = 1, #items do
				local item = self:GetChild("Item" .. i)
				item:x(UI.P(x))
				local label = item:GetChild("Label")
				x = x + keys_width[i] + 8 + label:GetZoomedWidth() / UI.S + 26
			end
		end,
	}
	for i, it in ipairs(items) do
		local frame = Def.ActorFrame{ Name = "Item" .. i }
		local kx = 32
		for _, k in ipairs(it.keys) do
			local key, w = UI.Key(k, kx, y)
			frame[#frame + 1] = key
			kx = kx + w + 8
		end
		keys_width[i] = kx - 32 - 8
		frame[#frame + 1] = UI.Text{ Name = "Label", font = "body", size = 17, x = kx, y = y, color = UI.C.soft, text = it.label }
		row[#row + 1] = frame
	end
	bar[#bar + 1] = row
	return bar
end

Roguelike.Game.UI = UI
