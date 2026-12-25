-- -----------------------------------------------------------------------
-- Roguelike: first-run tips on the map and in the shop (the rules are in
-- Scripts/Roguelike/Hints.lua). A profile's seen tips are kept in its
-- settings.json; a guest's last while the game runs.
-- -----------------------------------------------------------------------

Roguelike.Game = Roguelike.Game or {}

local Hints = {}

local guest_seen = {}

-- The player's seen tips: { map = true, ... }.
Hints.Seen = function(player)
	local SaveFile = Roguelike.Game.SaveFile
	if SaveFile.Path(player) then return SaveFile.Hints(player) end
	guest_seen[player] = guest_seen[player] or {}
	return guest_seen[player]
end

-- Mark a tip seen. cache: the screen's (see Hints.Next), kept in step.
Hints.Mark = function(player, id, cache)
	local SaveFile = Roguelike.Game.SaveFile
	if cache and cache.seen then cache.seen[id] = true end
	if SaveFile.Path(player) then
		SaveFile.WriteHints(player, Roguelike.Hints.Mark(SaveFile.Hints(player), id))
	else
		Hints.Seen(player)[id] = true
	end
end

-- True if the profile has finished runs before (a guest never has).
Hints.Veteran = function(player)
	local SaveFile = Roguelike.Game.SaveFile
	return SaveFile.Path(player) ~= nil and #SaveFile.History(player) > 0
end

-- The tip to show now on a screen ("map" or "shop"), or nil. cache: a
-- table the screen keeps, so the profile's files are read once a visit.
Hints.Next = function(session, screen, cache)
	cache = cache or {}
	if not cache.seen then
		cache.seen = Hints.Seen(session.player)
		-- the history file is only read while a tip a veteran skips is unseen
		for _, id in ipairs(Roguelike.Hints.Order) do
			if not cache.seen[id] and not Roguelike.Hints.ForVeterans[id] then
				cache.veteran = Hints.Veteran(session.player)
				break
			end
		end
	end
	return Roguelike.Hints.Next(session.run, session.pn, screen, cache.seen, cache.veteran)
end

-- For a screen's input: while a tip is open, Start or Back closes it and
-- marks it seen. Returns true if a tip was open (the press is used up).
Hints.Input = function(session, view, button, cache)
	if not view.hint then return false end
	local id = Roguelike.Hints.Input(view, button)
	if id then
		Hints.Mark(session.player, id, cache)
		Roguelike.Game.Sound.Play("select")
	end
	return true
end

-- The TIP panel, centered over the screen, in the pixel style. get_view
-- returns the screen's view; the panel shows view.hint, and updates on
-- the message named by refresh (e.g. "RoguelikeMapRefresh").
local PX, PY, PW, PH = 300, 196, 680, 328
local LINES = 4
Hints.Panel = function(get_view, refresh)
	local UI = Roguelike.Game.UI
	local C = UI.C
	local frame = Def.ActorFrame{
		Name = "Hint",
		InitCommand = function(self) self:visible(false) end,
	}
	frame[refresh .. "MessageCommand"] = function(self)
		local hint = get_view().hint
		self:visible(hint ~= nil)
		if not hint then return end
		self:GetChild("Title"):settext(hint.title)
		-- the lines stack, each as tall as it wraps to, with a gap between
		local y = UI.Y(PY + 74)
		for i = 1, LINES do
			local line = self:GetChild("Line" .. i)
			line:settext(hint.lines[i] or ""):y(y)
			if (hint.lines[i] or "") ~= "" then y = y + line:GetHeight() * line:GetZoom() + UI.P(20) end
		end
		self:GetChild("Footer"):settext(Roguelike.Hints.Footer(hint))
	end
	-- dim the screen behind it
	frame[#frame + 1] = Def.Quad{ InitCommand = function(self)
		self:halign(0):valign(0):zoomto(_screen.w, _screen.h):diffuse(color("#000000E6"))
	end }
	frame[#frame + 1] = UI.Panel{ x = PX, y = PY, w = PW, h = PH, fill = C.panel, border = C.gold }
	frame[#frame + 1] = UI.Text{ font = "heading", size = 9, x = PX + 28, y = PY + 30, color = C.gold, text = "TIP" }
	frame[#frame + 1] = UI.Text{ Name = "Title", font = "heading", size = 16, x = PX + 80, y = PY + 30, color = C.text, maxwidth = PW - 108 }
	frame[#frame + 1] = UI.Quad{ x = PX + 24, y = PY + 56, w = PW - 48, h = 2, color = C.border }
	for i = 1, LINES do
		frame[#frame + 1] = UI.Text{ Name = "Line" .. i, font = "body", size = 18, x = PX + 28, y = PY + 74, color = C.text,
			InitCommand = function(self)
				local zoom = UI.Zoom("body", 18)
				self:valign(0):wrapwidthpixels(UI.P(PW - 56) / zoom):maxheight(UI.P(50) / zoom)
			end }
	end
	frame[#frame + 1] = UI.Text{ Name = "Footer", font = "body", size = 15, x = PX + 28, y = PY + PH - 28, color = C.muted }
	local key, kw = UI.Key("START", PX + PW - 140, PY + PH - 28)
	frame[#frame + 1] = key
	frame[#frame + 1] = UI.Text{ font = "body", size = 17, x = PX + PW - 140 + kw + 10, y = PY + PH - 28, color = C.text,
		text = Roguelike.Hints.Prompt }
	return frame
end

Roguelike.Game.Hints = Hints
