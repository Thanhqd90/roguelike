-- -----------------------------------------------------------------------
-- Roguelike: the results screen after a run's song, in place of Simply
-- Love's evaluation screen. The song and score on the left, read from the
-- engine; the run panel on the right, from Scripts/Roguelike/ResultsView.lua:
-- the payout steps, coins earned, hearts lost and healed, and the
-- power-ups that fired. Start, or 15 seconds, moves on (through
-- ScreenProfileSave) to the map.
--
-- Layout follows docs/ui/mockups/Results.dc.html.
-- -----------------------------------------------------------------------

local ResultsView, Run = Roguelike.ResultsView, Roguelike.Run
local Game = Roguelike.Game
local UI = Game.UI
local C = UI.C

local session = Game.Current

-- No run (shouldn't happen): straight on.
if not (session and session.run) then
	return Def.ActorFrame{
		OnCommand = function(self) SCREENMAN:GetTopScreen():StartTransitioningScreen("SM_GoToNextScreen") end,
	}
end

-- the song's end normally reported it already; this covers the rest
if session.playing then Game.Gameplay.SongEnded(session) end
-- Simply Love's own lifebar values, after a Gauge song
Game.Gameplay.RestoreGauge()
Game.Gameplay.RestoreWindow()

-- Given up by holding Start: the song is left interrupted, so there are no
-- results; the style screen says so, and Continue restarts it for 2 hearts.
if session.gaveUp then
	return Def.ActorFrame{
		OnCommand = function(self)
			SCREENMAN:GetTopScreen():SetNextScreenName("ScreenRoguelikeStyle"):StartTransitioningScreen("SM_GoToNextScreen")
		end,
	}
end

local run, pn, player = session.run, session.pn, session.player
local report = session.lastReport
local view = ResultsView.New()
local leaving = false

local hex = function(h) return color(h) end

-- -----------------------------------------------------------------------
-- what the engine says about the song

local pss = STATSMAN:GetCurStageStats():GetPlayerStageStats(player)
local tns = function(name) return pss:GetTapNoteScores("TapNoteScore_" .. name) end
local radar = function(which, cat) return math.floor(pss["GetRadar" .. which](pss):GetValue("RadarCategory_" .. cat) + 0.5) end

local song = Run.Song(run, pn) or {}
local length = song.length or 0
local song_line = ("%s \194\183 Meter %s \194\183 %d:%02d"):format(song.artist or "", tostring(song.meter or "?"),
	math.floor(length / 60), length % 60)
local percent = ("%.2f%%"):format(math.floor(pss:GetPercentDancePoints() * 10000) / 100)
local extras = ("Holds %d/%d \194\183 Mines hit %d\nMax combo %d"):format(
	radar("Actual", "Holds"), radar("Possible", "Holds"), tns("HitMine"), pss:MaxCombo())

local JUDGMENTS = {
	{ "Fantastic", "W1", C.cyan },
	{ "Excellent", "W2", C.gold },
	{ "Great", "W3", C.green },
	{ "Decent", "W4", C.purple },
	{ "Miss", "Miss", C.redText },
}

-- the timing histogram, from Simply Love's per-song offsets
local BINS = 10
local windows = {}
for i = 1, 4 do windows[i] = GetTimingWindow(i, "ITG") end
local range = windows[2]
local stats = SL[ToEnumShortString(player)].Stages.Stats[SL.Global.Stages.PlayedThisGame + 1]
local histogram = ResultsView.Histogram(stats and stats.sequential_offsets, BINS, range)
local WINDOW_COLORS = { C.cyan, C.gold, C.green, C.purple }

-- -----------------------------------------------------------------------
-- the run panel

local rows = report and ResultsView.PayoutRows(run, pn, report) or {}
local summary = report and ResultsView.Summary(run, pn, report)
local MAX_ROWS = 6

-- -----------------------------------------------------------------------
-- acting

local act = function()
	if leaving then return end
	leaving = true
	SCREENMAN:GetTopScreen():StartTransitioningScreen("SM_GoToNextScreen")
end

local input = function(event)
	if leaving or event.type ~= "InputEventType_FirstPress" then return false end
	if event.PlayerNumber ~= player then return false end
	if event.GameButton == "Start" and ResultsView.Input(view, "Start") then Game.Sound.Play("select"); act() end
	return false
end

local update = function(self, delta)
	if leaving then return end
	if ResultsView.Tick(view, delta) then act(); return end
	self:GetChild("Countdown"):settext(("%ds"):format(math.ceil(view.timer)))
end

-- -----------------------------------------------------------------------
-- actors

local t = Def.ActorFrame{
	InitCommand = function(self) self:SetUpdateFunction(update) end,
	OnCommand = function(self)
		SCREENMAN:GetTopScreen():AddInputCallback(input)
		for p in ivalues(PlayerNumber) do SCREENMAN:set_input_redirected(p, true) end
		Game.Sound.Play(ResultsView.Sound(report))
	end,
	OffCommand = function(self)
		for p in ivalues(PlayerNumber) do SCREENMAN:set_input_redirected(p, false) end
	end,
	Def.Quad{ InitCommand = function(self) self:FullScreen():diffuse(C.bg) end },
}

-- the song and score
t[#t + 1] = UI.Text{ font = "heading", size = 10, x = 36, y = 36,
	color = (summary and summary.warn) and C.redText or C.green, text = summary and summary.heading or "" }
-- long titles and artists step down a size, then are cut, not squeezed
t[#t + 1] = UI.Text{ font = "heading", size = 24, x = 36, y = 62,
	OnCommand = function(self) UI.Fit(self, song.title or "", { font = "heading", size = 24, min = 16, width = 740, cut = true }) end }
t[#t + 1] = UI.Text{ font = "body", size = 16, x = 36, y = 95, color = C.muted,
	OnCommand = function(self) UI.Fit(self, song_line, { font = "body", size = 16, min = 13, width = 740, cut = true }) end }
-- 40 px is 5 px per font pixel, and the shadow sits one whole font pixel
-- away: a smaller offset leaves a thin sliver that looks blurry when scaled
t[#t + 1] = UI.Text{ font = "heading", size = 40, x = 41, y = 155, color = C.key, text = percent }
t[#t + 1] = UI.Text{ font = "heading", size = 40, x = 36, y = 150, text = percent }

-- the plate badge
local plate = report and report.plate
local badge_text, badge_color, badge_fill
if report and not report.cleared then
	badge_text, badge_color, badge_fill = "FAILED", C.redText, hex("#3A1A26")
elseif plate and plate ~= "clear" then
	badge_text, badge_color, badge_fill = ResultsView.PlateNames[plate]:upper(), C.cyan, hex("#1E3A52")
end
if badge_text then
	t[#t + 1] = UI.Panel{ x = 322, y = 124, w = 166, h = 54, fill = badge_fill, border = badge_color,
		UI.Text{ font = "heading", size = 10, x = 336, y = 151, color = badge_color, text = badge_text,
			InitCommand = function(self) self:wrapwidthpixels(UI.P(140) / UI.Zoom("heading", 10)):vertspacing(4) end },
	}
end

-- Roguelike: NEW BEST, beside the plate badge (or in its place), when the
-- song beat the profile's old best on this chart
local best = ResultsView.Best(Game.Gameplay.PersonalBest(player), report)
if best then
	local bx = badge_text and 504 or 322
	t[#t + 1] = UI.Panel{ Name = "Best", x = bx, y = 124, w = 166, h = 54, fill = hex("#4A3A1E"), border = C.gold,
		UI.Text{ font = "heading", size = 10, x = bx + 14, y = 142, color = C.gold, text = best.title },
		UI.Text{ font = "body", size = 15, x = bx + 14, y = 162, color = C.goldText, maxwidth = 140, text = best.line },
	}
end

-- judgments
for i, j in ipairs(JUDGMENTS) do
	local y = 214 + (i - 1) * 36
	local n = tns(j[2])
	t[#t + 1] = UI.Text{ font = "semibold", size = 19, x = 36, y = y, color = j[3], text = j[1] }
	t[#t + 1] = UI.Text{ font = "heading", size = 18, x = 284, y = y, align = 1, color = n > 0 and C.text or C.muted, text = tostring(n) }
	if i < #JUDGMENTS then
		t[#t + 1] = UI.Quad{ x = 36, y = y + 17, w = 250, h = 2, color = C.divider }
	end
end
t[#t + 1] = UI.Text{ font = "body", size = 15, x = 36, y = 404, color = C.muted, text = extras,
	InitCommand = function(self) self:wrapwidthpixels(UI.P(250) / UI.Zoom("body", 15)) end }

-- the timing histogram
t[#t + 1] = UI.Text{ font = "heading", size = 9, x = 315, y = 201, color = C.muted, text = "TIMING" }
t[#t + 1] = UI.Panel{ x = 316, y = 216, w = 456, h = 208, fill = C.well, border = C.divider }
local peak = 0
for _, c in ipairs(histogram.counts) do peak = math.max(peak, c) end
local bar_w, gap = 40, 4
local left = 316 + (456 - (BINS * bar_w + (BINS - 1) * gap)) / 2
for i, c in ipairs(histogram.counts) do
	local h = peak > 0 and math.floor(c / peak * 176 + 0.5) or 0
	if h > 0 then
		t[#t + 1] = UI.Quad{ x = left + (i - 1) * (bar_w + gap), y = 416 - h, w = bar_w, h = h,
			color = WINDOW_COLORS[ResultsView.BinWindow(i, BINS, range, windows)] }
	end
end
t[#t + 1] = UI.Text{ font = "body", size = 16, x = 315, y = 446, color = C.muted, text = "Early" }
t[#t + 1] = UI.Text{ font = "body", size = 16, x = 546, y = 446, align = 0.5, color = C.muted,
	text = histogram.mean and ("Mean %+.1f ms"):format(histogram.mean) or "No timing data" }
t[#t + 1] = UI.Text{ font = "body", size = 16, x = 773, y = 446, align = 1, color = C.muted, text = "Late" }

-- the run panel
local panel = UI.Panel{ x = 812, y = 36, w = 428, h = 604, fill = C.panel, border = C.border }
panel[#panel + 1] = UI.Text{ font = "heading", size = 9, x = 834, y = 62, color = C.gold, text = "RUN" }
local songs_only = summary and summary.songsOnly
local shown_rows = #rows > 0 and rows or { { report and not report.cleared and "No coins: the song wasn't cleared." or "", "" } }
-- songs only: no payout rows or coins
if songs_only then shown_rows = {} end
for i = 1, math.min(#shown_rows, MAX_ROWS) do
	local y = 100 + (i - 1) * 40
	panel[#panel + 1] = UI.Text{ font = "body", size = 18, x = 834, y = y, color = C.soft, maxwidth = 280, text = shown_rows[i][1] }
	panel[#panel + 1] = UI.Text{ font = "heading", size = 12, x = 1215, y = y + 1, align = 1, text = shown_rows[i][2] }
	if i < #shown_rows then
		panel[#panel + 1] = UI.Quad{ x = 834, y = y + 19, w = 382, h = 2, color = C.divider }
	end
end
t[#t + 1] = panel

if summary then
	local n = math.min(#shown_rows, MAX_ROWS)
	local earned_y = 93 + n * 40
	-- coins earned (songs only: none, and the life boxes move up)
	if songs_only then earned_y = 93 - 59 + 44 end
	if not songs_only then
	t[#t + 1] = UI.Quad{ x = 834, y = earned_y, w = 382, h = 44, color = C.goldFill }
	t[#t + 1] = UI.Text{ font = "heading", size = 11, x = 850, y = earned_y + 22, color = C.gold, text = "EARNED" }
	t[#t + 1] = UI.Text{ font = "body", size = 17, x = 1200, y = earned_y + 22, align = 1, color = C.soft,
		text = ("(%d total)"):format(summary.total) }
	t[#t + 1] = UI.Text{ Name = "Earned", font = "heading", size = 18, x = 1108, y = earned_y + 22, align = 1, color = C.gold,
		text = "+" .. summary.earned }
	t[#t + 1] = UI.Icon{ name = "coin", x = 1108 - 18 - #tostring("+" .. summary.earned) * 18, y = earned_y + 22, size = 2.5 }
	end

	-- hearts lost and healed
	local hy = earned_y + 59
	t[#t + 1] = UI.Quad{ x = 834, y = hy, w = 184, h = 53, color = C.bar }
	t[#t + 1] = UI.Quad{ x = 1031, y = hy, w = 185, h = 53, color = C.bar }
	t[#t + 1] = UI.Text{ font = "heading", size = 9, x = 848, y = hy + 14, color = C.muted, text = summary.lostLabel }
	t[#t + 1] = UI.Text{ font = "heading", size = 15, x = 848, y = hy + 34, color = summary.lost > 0 and C.redText or C.text,
		maxwidth = 160, text = summary.lostText }
	t[#t + 1] = UI.Text{ font = "heading", size = 9, x = 1045, y = hy + 14, color = C.muted, text = summary.lifeLabel }
	t[#t + 1] = UI.Icon{ name = "heart", x = 1054, y = hy + 34, size = 2 }
	t[#t + 1] = UI.Text{ font = "heading", size = 15, x = 1070, y = hy + 34, color = C.redText, maxwidth = 140, text = summary.lifeText }

	-- XP: what the song earned, and the bar to the next level
	local fy = hy + 71
	if summary.xp then
		local x = summary.xp
		local xy = hy + 66
		local BAR_X, BAR_W = 1000, 150
		t[#t + 1] = UI.Quad{ x = 834, y = xy, w = 382, h = 44, color = C.bar }
		t[#t + 1] = UI.Text{ font = "heading", size = 11, x = 850, y = xy + 22, color = C.green, text = x.text }
		t[#t + 1] = UI.Text{ font = "heading", size = 9, x = BAR_X - 12, y = xy + 22, align = 1,
			color = x.levels > 0 and C.gold or C.muted, text = x.levelText }
		t[#t + 1] = UI.Quad{ x = BAR_X, y = xy + 14, w = BAR_W, h = 16, color = C.bg }
		t[#t + 1] = UI.Quad{ x = BAR_X, y = xy + 14, w = math.max(0, math.floor(BAR_W * x.into / x.needed)), h = 16, color = C.green }
		t[#t + 1] = UI.Text{ font = "body", size = 15, x = 1200, y = xy + 22, align = 1, color = C.soft, text = x.barText }
		fy = fy + 56
	end

	-- power-ups that fired
	t[#t + 1] = UI.Text{ font = "heading", size = 9, x = 834, y = fy, color = C.muted,
		text = #summary.fired > 0 and summary.firedLabel or "" }
	local CHIP = {
		heal = { hex("#4A1E2A"), C.redText },
		pay = { hex("#1E3A52"), C.cyan },
		level = { C.goldFill, C.gold },
		other = { C.key, C.soft },
	}
	-- chips are laid out once their text is measured
	local chips = Def.ActorFrame{
		OnCommand = function(self)
			local x, y = 0, 0
			for i = 1, #summary.fired do
				local chip = self:GetChild("Chip" .. i)
				local w = chip:GetChild("Text"):GetZoomedWidth() + UI.P(20)
				if x > 0 and x + w > UI.P(382) then x, y = 0, y + UI.P(35) end
				chip:xy(x, y)
				chip:GetChild("Fill"):zoomto(w, UI.P(28))
				x = x + w + UI.P(8)
			end
		end,
	}
	for i, f in ipairs(summary.fired) do
		local c = CHIP[f.kind] or CHIP.other
		chips[#chips + 1] = Def.ActorFrame{
			Name = "Chip" .. i,
			Def.Quad{ Name = "Fill", InitCommand = function(self) self:halign(0):valign(0):diffuse(c[1]) end },
			UI.Text{ Name = "Text", raw = true, font = "body", size = 16, x = UI.P(10), y = UI.P(14), color = c[2], text = f.text },
		}
	end
	t[#t + 1] = Def.ActorFrame{
		InitCommand = function(self) self:xy(UI.X(834), UI.Y(fy + 15)) end,
		chips,
	}
end

-- a curse this song cast: a purple card under the timing, so it isn't
-- missed among the chips
if summary and summary.curse then
	t[#t + 1] = UI.Panel{ x = 36, y = 492, w = 736, h = 104, fill = hex("#2E2A4A"), border = C.purple,
		UI.Text{ font = "heading", size = 11, x = 58, y = 520, color = C.purple, text = "CURSED" },
		UI.Text{ font = "heading", size = 16, x = 170, y = 521, maxwidth = 580, text = summary.curse.name:upper() },
		UI.Text{ font = "body", size = 18, x = 58, y = 562, color = C.soft,
			OnCommand = function(self)
				UI.Fit(self, summary.curse.text .. " A shop can lift it.", { font = "body", size = 18, min = 14, width = 692, cut = true })
			end },
	}
end

-- prompt bar
t[#t + 1] = UI.PromptBar({
	{ keys = { "START" }, label = summary and summary.next or "Continue to map" },
})
t[#t + 1] = UI.Text{ font = "body", size = 17, x = 1200, y = 692, align = 1, color = C.muted, text = "Moves on in" }
t[#t + 1] = UI.Text{ Name = "Countdown", font = "heading", size = 12, x = 1248, y = 693, align = 1,
	text = ResultsView.Seconds .. "s" }

return t
