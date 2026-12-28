-- -----------------------------------------------------------------------
-- Roguelike: the hearts meter during a Battery run song. It takes the
-- place of Simply Love's lifebar: LifeMeter/default.lua loads this file
-- instead of its own for this player (see Gameplay.ShowsHearts), in the
-- same spot at the top of the screen and after the header, so the
-- header's dark bar doesn't cover it.
--
-- One pixel heart per heart of max life, filled for the hearts left, in
-- rows of up to 8 (Roguelike.HeartsView), and the count beside them. A
-- heart that empties flashes and pops; at 1 heart (all a
-- restart costs) the hearts pulse. With Shield, the meter holds one spare
-- life: the hearts show the run's hearts, and a SHIELD tag shows until
-- the first life is lost. A thin bar under the frame fills toward the
-- next heart won back (Recovery.lua).
-- -----------------------------------------------------------------------

local session = ...
local UI = Roguelike.Game.UI
local C = UI.C
local HeartsView, RunState = Roguelike.HeartsView, Roguelike.RunState

local pn = session.player
local p = RunState.GetPlayer(session.run, session.pn)
local max = p.maxLife
local danger_at = RunState.HeartAmounts.interrupt
local layout = HeartsView.Layout(max)

local EMPTY = color("#3B2A3E")
local BRIGHT = color("#FF8A8A")

-- screen units: a heart is 9 icon px wide, 8 tall
local PX = 1.25
local STEP_X, STEP_Y = 12, 11
local hearts_w = (layout.cols - 1) * STEP_X + 9 * PX
local hearts_h = (layout.rows - 1) * STEP_Y + 8 * PX
local TEXT_W = 40
local PAD = 4
local W = PAD + hearts_w + 6 + TEXT_W + PAD
local H = math.max(22, hearts_h + 2 * PAD)

-- Simply Love's lifebar spot
local cx = _screen.cx + (pn == PLAYER_1 and -1 or 1) * SL_WideScale(238, 288)
local cy = 20

local shown = nil
local meter_start = session.playing.meterStart or p.life
local shield = session.playing.shield or 0

-- the shield's spare lives still on the meter (Shield+ has 2)
local left = shield
local last_raw = meter_start

local paint = function(frame, lives, animate)
	-- the shield's spare lives are the first to go
	if lives < last_raw then left = math.max(0, left - (last_raw - lives)) end
	last_raw = lives
	lives = math.min(max, lives - left)
	frame:GetChild("Shield"):visible(left > 0)
	local s = HeartsView.State(lives, max, danger_at)
	for i = 1, max do
		local h = frame:GetChild("Hearts"):GetChild("Heart" .. i)
		h:stoptweening():stopeffect():zoom(1)
		if i <= s.lives then
			h:diffuse(C.red)
			if s.danger then h:diffuseshift():effectcolor1(C.red):effectcolor2(BRIGHT):effectperiod(0.6) end
		else
			h:diffuse(EMPTY)
		end
	end
	if animate and shown then
		for i in ivalues(HeartsView.Lost(shown, s.lives)) do
			frame:GetChild("Hearts"):GetChild("Heart" .. i)
				:diffuse({ 1, 1, 1, 1 }):zoom(1.7)
				:linear(0.3):zoom(1):diffuse(EMPTY)
		end
	end
	local text = frame:GetChild("Count")
	text:settext(s.text):diffuse(s.out and C.muted or (s.danger and C.red or C.text))
	shown = s.lives
end

local hearts = Def.ActorFrame{ Name = "Hearts", InitCommand = function(self) self:x(-W / 2 + PAD) end }
for i, spot in ipairs(layout.spots) do
	hearts[#hearts + 1] = UI.Icon{
		Name = "Heart" .. i, name = "heart", raw = true, size = PX / UI.S, colors = { ["#"] = { 1, 1, 1, 1 } },
		x = (spot.col - 1) * STEP_X + 4.5 * PX,
		y = (spot.row - 1) * STEP_Y - hearts_h / 2 + 4 * PX,
	}
end

return Def.ActorFrame{
	Name = "RoguelikeHearts",
	InitCommand = function(self) self:xy(cx, cy) end,
	OnCommand = function(self) paint(self, session.playing.lives or meter_start, false) end,
	LifeChangedMessageCommand = function(self, params)
		if params.Player ~= pn or not (params.LifeMeter and params.LifeMeter.GetLivesLeft) then return end
		paint(self, params.LifeMeter:GetLivesLeft(), true)
	end,

	-- a frame like Simply Love's, in the roguelike's colors
	Def.Quad{ InitCommand = function(self) self:zoomto(W + 4, H + 4):diffuse(C.border) end },
	Def.Quad{ InitCommand = function(self) self:zoomto(W, H):diffuse(C.bg) end },
	hearts,
	UI.Text{ Name = "Count", font = "heading", size = 12, raw = true, align = 1, x = W / 2 - PAD, y = 0 },
	-- toward the next heart won back
	Def.Quad{ InitCommand = function(self) self:y(H / 2 + 5):zoomto(W, 3):diffuse(EMPTY) end },
	Def.Quad{
		Name = "Recovery",
		InitCommand = function(self) self:halign(0):xy(-W / 2, H / 2 + 5):zoomto(W, 3):diffuse(C.green):zoomx(0) end,
		RoguelikeRecoveryMessageCommand = function(self, params)
			self:stoptweening():linear(0.1):zoomx(W * params.fill)
			if params.healed then self:diffuse({ 1, 1, 1, 1 }):linear(0.4):diffuse(C.green) end
		end,
	},
	-- Shield: shown until the first life is lost
	UI.Text{ Name = "Shield", font = "heading", size = 10, raw = true, x = 0, y = H / 2 + 16, color = C.cyan,
		text = "SHIELD", align = 0.5 },
}
