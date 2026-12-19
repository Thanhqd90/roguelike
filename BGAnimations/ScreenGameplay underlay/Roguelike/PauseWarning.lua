-- -----------------------------------------------------------------------
-- Roguelike: the quit warning during a run's song. Loaded from default.lua
-- when quitting now would end the run (RunState.InterruptWouldEnd: the
-- heart a restart costs is all the player has left, or 5% of the gauge
-- or less). While Back or Start is held, a red panel over the notefield
-- says so, next to the engine's own "keep holding to give up" text.
--
-- After a fail, quitting counts as the fail, not as an interrupt, so the
-- warning stays hidden then.
-- -----------------------------------------------------------------------

local session = ...
local UI = Roguelike.Game.UI
local C = UI.C

local W, H = 420, 64
local nx = GetNotefieldX(session.player) or _screen.cx
-- centred over the notefield, in mock-up px
local X = (nx - UI.OX) / UI.S - W / 2
local Y = 470

local RunState = Roguelike.RunState
local player = RunState.GetPlayer(session.run, session.pn)
local cost = RunState.HeartAmounts.interrupt
local why = session.run.lifebar == "battery"
	and ("A restart costs " .. cost .. (cost == 1 and " heart" or " hearts") .. ", and you have " .. RunState.Hearts(player) .. ".")
	or ("A restart costs " .. (cost * RunState.Lifebars.gauge.perHeart / 10) .. "% of your gauge.")

local held = {}

local failed = function()
	local pss = STATSMAN:GetCurStageStats():GetPlayerStageStats(session.player)
	return pss and pss:GetFailed()
end

local t = Def.ActorFrame{
	Name = "PauseWarning",
	InitCommand = function(self) self:visible(false) end,
	OnCommand = function(self)
		local frame = self
		SCREENMAN:GetTopScreen():AddInputCallback(function(event)
			if event.PlayerNumber ~= session.player then return false end
			local b = event.GameButton
			if b ~= "Back" and b ~= "Start" then return false end
			if event.type == "InputEventType_FirstPress" then
				held[b] = true
			elseif event.type == "InputEventType_Release" then
				held[b] = nil
			end
			frame:visible((held.Back or held.Start) and not failed() or false)
			return false
		end)
	end,
}

t[#t + 1] = UI.Panel{ x = X, y = Y, w = W, h = H, fill = C.bg, border = C.red }
t[#t + 1] = UI.Text{ font = "heading", size = 11, x = X + W / 2, y = Y + 22, align = 0.5, maxwidth = W - 24,
	color = C.redText, text = "QUITTING NOW ENDS YOUR RUN" }
t[#t + 1] = UI.Text{ font = "body", size = 16, x = X + W / 2, y = Y + 46, align = 0.5, maxwidth = W - 24,
	text = why }

return t
