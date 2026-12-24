-- -----------------------------------------------------------------------
-- Roguelike: the curses held during a run's song ("Cursed: Hidden · 2
-- songs left", from Curses.SongLine), in purple, near the bottom of the
-- column beside the notefield, just above the worn title. Loaded from
-- default.lua only when the player holds a curse.
-- -----------------------------------------------------------------------

local session, line = ...
local UI = Roguelike.Game.UI
local C = UI.C

-- the same column as the boss card: right side unless the notefield is
-- on the right
local nx = GetNotefieldX(session.player) or _screen.cx
local X = (nx > _screen.cx + 1) and 36 or 900
local W = 340
local Y = 676

return Def.ActorFrame{
	Name = "CurseLine",
	UI.Text{ Name = "Line", font = "body", size = 17, x = X, y = Y, color = C.purple,
		OnCommand = function(self)
			UI.Fit(self, line, { font = "body", size = 17, min = 13, width = W / 1.1, cut = true })
		end },
}
