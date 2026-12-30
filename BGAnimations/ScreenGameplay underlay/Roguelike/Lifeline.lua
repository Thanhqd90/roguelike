-- -----------------------------------------------------------------------
-- Roguelike: Lifeline's heal during a run's song. When Gameplay.Lifeline
-- heals (once a song, falling low), a green "LIFELINE +2 hearts" rises
-- over the notefield and fades. Loaded from default.lua only when the
-- player holds Lifeline.
-- -----------------------------------------------------------------------

local session = ...
local UI = Roguelike.Game.UI
local C = UI.C

local nx = GetNotefieldX(session.player) or _screen.cx
-- screen units to mock-up px (UI.X adds the origin back)
local X = (nx - UI.OX) / UI.S
local Y = 300
local p = Roguelike.RunState.GetPlayer(session.run, session.pn)

return Def.ActorFrame{
	Name = "Lifeline",
	InitCommand = function(self) self:diffusealpha(0) end,
	RoguelikeLifelineMessageCommand = function(self, params)
		if params.player ~= session.player then return end
		self:GetChild("Line"):settext("LIFELINE +" .. Roguelike.Run.HeartsText(p, params.amount or 0))
		self:finishtweening():y(0):diffusealpha(1):sleep(1.2):linear(0.6):addy(-30 * UI.P(1)):diffusealpha(0)
	end,
	UI.Text{ Name = "Line", font = "heading", size = 28, x = X, y = Y, align = 0.5, color = C.green, text = "LIFELINE" },
}
