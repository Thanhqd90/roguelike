-- -----------------------------------------------------------------------
-- Roguelike: the player's name and worn title (Titles.lua) during a run's
-- song, at the bottom of the column beside the notefield, under the boss
-- card when there is one. Loaded from default.lua only when a title is
-- worn.
-- -----------------------------------------------------------------------

local session, title = ...
local UI = Roguelike.Game.UI
local C = UI.C

-- the same column as the boss card: right side unless the notefield is
-- on the right
local nx = GetNotefieldX(session.player) or _screen.cx
local X = (nx > _screen.cx + 1) and 36 or 900
local W = 340
local Y = 700

local name = PROFILEMAN:GetPlayerName(session.player) or ""

return Def.ActorFrame{
	Name = "TitlePlate",
	-- the title on the right edge, gold; the name just before it
	UI.Text{ Name = "Title", font = "heading", size = 10, x = X + W, y = Y, align = 1, color = C.gold,
		OnCommand = function(self)
			UI.Fit(self, title:upper(), { font = "heading", size = 10, min = 8, width = W * 0.6, cut = true })
			local left = self:GetZoomedWidth() / UI.S
			local n = self:GetParent():GetChild("Name")
			n:x(UI.X(X + W - left - 12))
			UI.Fit(n, name, { font = "body", size = 17, min = 13, width = W - left - 12, cut = true })
		end },
	UI.Text{ Name = "Name", font = "body", size = 17, x = X, y = Y, align = 1, color = C.soft },
}
