-- -----------------------------------------------------------------------
-- Roguelike: the Gauge pressure tag during a run's song ("PRESSURE II ·
-- losses x1.25, refill 15%", from RunState.PressureTag), in red, just under
-- Simply Love's Standard lifebar. Loaded from PerPlayer/LifeMeter/
-- default.lua (through Gameplay.PressureTag) so it draws above the header,
-- and only from Pressure II on: every Gauge run starts at Pressure I.
-- -----------------------------------------------------------------------

local session, line = ...
local UI = Roguelike.Game.UI
local C = UI.C

-- Simply Love's lifebar: 136 x 18 screen units (a 2-unit frame), centered
-- at y 20; its score and difficulty box sit at y 56, so the tag goes in
-- the gap between
local lx = _screen.cx + (session.player == PLAYER_1 and -1 or 1) * SL_WideScale(238, 288)
-- screen units to mock-up px (UI.X and UI.Y add the origin back, which
-- isn't 0 on 4:3)
local X = (lx - UI.OX) / UI.S
local Y = (38 - UI.OY) / UI.S
local W = 180 / UI.P(1)

return Def.ActorFrame{
	Name = "PressureTag",
	UI.Text{ Name = "Line", font = "body", size = 15, x = X, y = Y, align = 0.5, color = C.redText,
		OnCommand = function(self)
			UI.Fit(self, line, { font = "body", size = 15, min = 11, width = W, cut = true })
		end },
}
