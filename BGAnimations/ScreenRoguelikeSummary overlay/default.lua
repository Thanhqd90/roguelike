-- -----------------------------------------------------------------------
-- Roguelike: the run summary, shown once a run is won or lost. The
-- outcome, the seed, four totals, the final build, the bosses beaten and
-- a song-by-song table, from Scripts/Roguelike/SummaryView.lua. The run is
-- added to the profile's run history when the screen opens.
--
-- The arrows choose in a 2 by 2 grid: Retry Same Seed, New Run, View Map
-- (the finished run's map, stretch by stretch) and Main Menu. Start picks
-- one; Back goes to the main menu.
--
-- Layout follows docs/ui/mockups/Summary.dc.html, without the achievement
-- popup (achievements aren't built yet).
-- -----------------------------------------------------------------------

local SummaryView, RunState = Roguelike.SummaryView, Roguelike.RunState
local Game = Roguelike.Game
local UI = Game.UI
local C = UI.C

local session = Game.Current
-- Simply Love's own lifebar values, after a Gauge song
Game.Gameplay.RestoreGauge()
Game.Gameplay.RestoreWindow()

-- No finished run (shouldn't happen): back to the style screen.
if not (session and session.run and RunState.GetPlayer(session.run, session.pn).outcome) then
	return Def.ActorFrame{
		OnCommand = function(self)
			SCREENMAN:GetTopScreen():SetNextScreenName("ScreenRoguelikeStyle"):StartTransitioningScreen("SM_GoToNextScreen")
		end,
	}
end

local run, pn, player = session.run, session.pn, session.player
local worn_title = Game.SaveFile.Path(player) and Roguelike.Titles.Worn(Game.SaveFile.Progress(player)) or nil
local v = SummaryView.Build(run, pn)
local view = SummaryView.New()
local leaving = false
local message, warn

local hex = function(h) return color(h) end

-- the run history, once
local date = ("%04d-%02d-%02d %02d:%02d"):format(Year(), MonthOfYear() + 1, DayOfMonth(), Hour(), Minute())
local in_history = Game.SaveFile.AddToHistory(player, run, SummaryView.HistoryEntry(run, pn, date))
-- achievements this run earned (seeded runs, retries and guests earn none)
local earned = Game.SaveFile.RecordAchievements(player, run, pn, date)
-- the popups: each achievement, then a heat this win unlocked
local popups = {}
for _, id in ipairs(earned) do
	local a = Roguelike.Achievements.ById[id]
	-- power-up unlocks say what joined the pool; the rest say the goal
	popups[#popups + 1] = { kicker = a.secret and "SECRET FOUND" or "ACHIEVEMENT EARNED", name = a.name,
		line = a.powerups and ("New in shops: " .. a.unlocks) or (a.title and ("New title: " .. a.title)) or a.goal }
end
-- lifetime tiers this run reached, each with its title (Lifetime.lua)
for _, r in ipairs(run.tiersReached or {}) do
	local l = Roguelike.Lifetime.ById[r.ladder]
	local tier = l and l.tiers[r.tier]
	if tier then
		popups[#popups + 1] = { kicker = ("LIFETIME \194\183 %s %s"):format(l.name:upper(), Roguelike.Lifetime.Roman(r.tier)),
			name = tier[2], line = ("%s %s: a new title to wear"):format(Roguelike.Lifetime.Number(tier[1]), l.short) }
	end
end
if run.heatUnlocked then
	popups[#popups + 1] = { kicker = "HEAT UNLOCKED",
		name = ("%s \194\183 Heat %d"):format(Roguelike.Setup.ModeNames[run.mode] or run.mode, run.heatUnlocked),
		line = "Adds: " .. Roguelike.Heat.Text(run.heatUnlocked, run.lifebar) }
end

-- -----------------------------------------------------------------------
-- acting

-- Simply Love names to the run sounds
local SOUND_NAMES = { start = "select", invalid = "deny" }
local play = function(name) Game.Sound.Play(SOUND_NAMES[name] or name) end

local act = function(action)
	if not action then return end
	-- Back: the main menu, like every other Roguelike screen
	if action.go == "menu" then
		play("start")
		leaving = true
		SCREENMAN:GetTopScreen():SetNextScreenName("ScreenRoguelikeStyle"):StartTransitioningScreen("SM_GoToNextScreen")
		return
	end
	-- the finished run's map, to look back over; Start there comes back here
	if action.go == "map" then
		play("start")
		leaving = true
		session.viewMap = true
		SCREENMAN:GetTopScreen():SetNextScreenName("ScreenRoguelikeMap"):StartTransitioningScreen("SM_GoToNextScreen")
		return
	end
	local options = SummaryView.NextRun(run, action.go)
	local pool = Game.Songs.Cached(options.spec)
	local started, reason = Game.Session.New(options, pool)
	if not started then
		play("invalid")
		message, warn = reason, true
		MESSAGEMAN:Broadcast("RoguelikeSummaryRefresh")
		return
	end
	play("start")
	leaving = true
	SCREENMAN:GetTopScreen():SetNextScreenName("ScreenRoguelikeMap"):StartTransitioningScreen("SM_GoToNextScreen")
end

local BUTTONS = {
	MenuUp = "Up", MenuDown = "Down", MenuLeft = "Left", MenuRight = "Right",
	Start = "Start", Back = "Back",
}

local input = function(event)
	if leaving or event.type == "InputEventType_Release" then return false end
	if event.PlayerNumber ~= player then return false end
	local button = BUTTONS[event.GameButton]
	if not button then return false end
	local before = view.index
	local action = SummaryView.Input(view, button)
	if view.index ~= before then
		play("move")
		MESSAGEMAN:Broadcast("RoguelikeSummaryRefresh")
	end
	act(action)
	return false
end

-- -----------------------------------------------------------------------
-- actors

local t = Def.ActorFrame{
	OnCommand = function(self)
		SCREENMAN:GetTopScreen():AddInputCallback(input)
		for p in ivalues(PlayerNumber) do SCREENMAN:set_input_redirected(p, true) end
		MESSAGEMAN:Broadcast("RoguelikeSummaryRefresh")
		-- the run's jingle, then a sparkle if it earned achievements
		play(v.won and "won" or "over")
		if #popups > 0 then self:sleep(v.won and 1.2 or 1.0):queuecommand("Trophy") end
	end,
	TrophyCommand = function(self) play("trophy") end,
	OffCommand = function(self)
		for p in ivalues(PlayerNumber) do SCREENMAN:set_input_redirected(p, false) end
	end,
	Def.Quad{ InitCommand = function(self) self:FullScreen():diffuse(C.bg) end },
}

-- heading: 32 px is 4 px per font pixel, so the 4 px shadow is one whole pixel
local title_color = v.won and C.gold or C.redText
local shadow_color = v.won and C.goldShadow or C.redDeep
t[#t + 1] = UI.Text{ font = "heading", size = 9, x = 40, y = 38, color = v.won and C.green or C.redText, text = v.kicker }
t[#t + 1] = UI.Text{ font = "heading", size = 32, x = 44, y = 76, color = shadow_color, text = v.title }
t[#t + 1] = UI.Text{ font = "heading", size = 32, x = 40, y = 72, color = title_color, text = v.title }
t[#t + 1] = UI.Text{ font = "body", size = 18, x = 40, y = 108, color = C.soft, maxwidth = 820,
	text = v.subtitle .. (v.endedBy and (" \194\183 " .. v.endedBy) or "")
		-- the profile's worn title (Titles.lua)
		.. (worn_title and (" \194\183 Title: " .. worn_title) or "") }
t[#t + 1] = UI.Text{ font = "heading", size = 9, x = 1240, y = 54, align = 1, color = C.muted, text = "SEED" }
t[#t + 1] = UI.Text{ font = "heading", size = 16, x = 1240, y = 78, align = 1, text = v.seed }
t[#t + 1] = UI.Text{ font = "body", size = 15, x = 1240, y = 104, align = 1, color = C.muted, text = "Run code " .. v.runCode }
-- a long list of folders steps down a size, then is cut, rather than squeezed
t[#t + 1] = UI.Text{ font = "body", size = 15, x = 1240, y = 124, align = 1, color = C.muted,
	OnCommand = function(self) UI.Fit(self, "Songs: " .. v.folders, { font = "body", size = 15, min = 12, width = 420, cut = true }) end }

-- the four tiles
local TILE_COLORS = { gold = C.gold, red = C.redText, text = C.text }
for i, tile in ipairs(v.tiles) do
	local x = 44 + ((i - 1) % 2) * 189
	local y = 140 + math.floor((i - 1) / 2) * 80
	t[#t + 1] = UI.Panel{ x = x, y = y, w = 173, h = 60, fill = C.panel, border = C.border,
		UI.Text{ font = "heading", size = 9, x = x + 14, y = y + 18, color = C.muted, text = tile.label },
		UI.Text{ font = "heading", size = 18, x = x + 14, y = y + 42, color = TILE_COLORS[tile.color], text = tile.value },
	}
end

-- the final build
local RARITY = { common = { "Common", C.muted }, uncommon = { "Uncommon", C.cyan }, rare = { "Rare", C.gold },
	level = { "Level up", C.green } }
-- the left column runs from the build (y 304) to above the bottom bar
-- (650): a long build packs its lines tighter so the packs still fit
local COLUMN_TOP, COLUMN_BOTTOM = 304, 650
local boss_h = v.fights and 64 or 40
local PACKS_MIN = 56  -- the packs panel with one line
local build_line, boss_gap = 26, 24
do
	local n = math.max(1, #v.build)
	local room = COLUMN_BOTTOM - COLUMN_TOP - 40 - boss_h - 10 - (#v.packs > 0 and PACKS_MIN or 0)
	if n * build_line + boss_gap > room then
		boss_gap = 16
		build_line = math.max(18, math.floor((room - boss_gap) / n))
	end
end
local build_size = build_line >= 24 and 17 or 15
local build_h = 40 + math.max(1, #v.build) * build_line
local build = UI.Panel{ x = 44, y = 304, w = 362, h = build_h, fill = C.panel, border = C.border,
	UI.Text{ font = "heading", size = 9, x = 58, y = 322, color = C.muted, text = "FINAL BUILD" },
}
if #v.build == 0 then
	build[#build + 1] = UI.Text{ font = "body", size = 17, x = 58, y = 352, color = C.muted, text = v.songsOnly and "Song Path: no power-ups" or "No power-ups" }
end
for i, p in ipairs(v.build) do
	local y = 352 + (i - 1) * build_line
	local r = RARITY[p.rarity] or RARITY.common
	build[#build + 1] = UI.Text{ font = "body", size = build_size, x = 58, y = y, maxwidth = 220, text = p.name }
	build[#build + 1] = UI.Text{ font = "body", size = build_size, x = 392, y = y, align = 1, color = r[2], text = r[1] }
end
t[#t + 1] = build

-- the bosses beaten, and with boss HP a second line: knockouts and parries
local boss_y = COLUMN_TOP + build_h + boss_gap
local boss_panel = UI.Panel{ x = 44, y = boss_y, w = 362, h = boss_h, fill = hex("#3A1A26"), border = C.redDeep,
	UI.Text{ font = "body", size = 17, x = 58, y = boss_y + 20, color = hex("#F2D4DC"), maxwidth = 334, text = v.bosses },
}
if v.fights then
	boss_panel[#boss_panel + 1] = UI.Text{ font = "body", size = 17, x = 58, y = boss_y + 44, color = C.gold, maxwidth = 334, text = v.fights }
end
t[#t + 1] = boss_panel

-- the packs the songs came from, one a line where there's room under the
-- bosses (a big build leaves less), or all on one fitted line; left out
-- when even that won't fit (the run history still lists them)
if #v.packs > 0 and boss_y + boss_h + 10 + PACKS_MIN <= COLUMN_BOTTOM then
	local pack_text = function(p) return p.name .. " \194\183 " .. p.songs .. (p.songs == 1 and " song" or " songs") end
	local py = boss_y + boss_h + 10
	local LINE, BOTTOM = 22, COLUMN_BOTTOM
	local fit = math.floor((BOTTOM - py - 34) / LINE)
	local lines = {}
	if fit >= 2 or (fit >= 1 and #v.packs == 1) then
		for i, p in ipairs(v.packs) do
			if #lines == fit - 1 and #v.packs > fit then
				lines[#lines + 1] = "+" .. (#v.packs - #lines) .. " more"
				break
			end
			lines[i] = pack_text(p)
		end
	else
		local names = {}
		for i, p in ipairs(v.packs) do names[i] = p.name .. " (" .. p.songs .. ")" end
		lines[1] = table.concat(names, ", ")
	end
	local panel = UI.Panel{ x = 44, y = py, w = 362, h = 34 + #lines * LINE, fill = C.panel, border = C.border,
		UI.Text{ font = "heading", size = 9, x = 58, y = py + 16, color = C.muted, text = "PACKS" },
	}
	for i, line in ipairs(lines) do
		panel[#panel + 1] = UI.Text{ font = "body", size = 16, x = 58, y = py + 18 + i * LINE, color = C.soft,
			OnCommand = function(self) UI.Fit(self, line, { font = "body", size = 16, min = 12, width = 334, cut = true }) end }
	end
	t[#t + 1] = panel
end

-- the song table
local COLS = { n = 452, song = 498, score = 786, plate = 899, hearts = 1059, earned = 1227 }
local TABLE_X, TABLE_W = 438, 802
-- rows shrink with more songs, so the table ends above the choices
local row_h = (#v.rows > 10 and 30) or (#v.rows > 7 and 34) or 42
t[#t + 1] = UI.Text{ font = "heading", size = 8, x = COLS.n, y = 150, color = C.muted, text = "#" }
t[#t + 1] = UI.Text{ font = "heading", size = 8, x = COLS.song, y = 150, color = C.muted, text = "SONG" }
t[#t + 1] = UI.Text{ font = "heading", size = 8, x = COLS.score, y = 150, color = C.muted, text = "SCORE" }
t[#t + 1] = UI.Text{ font = "heading", size = 8, x = COLS.plate, y = 150, color = C.muted, text = "PLATE" }
t[#t + 1] = UI.Text{ font = "heading", size = 8, x = COLS.hearts, y = 150, color = C.muted, text = v.heartsLabel }
-- songs only: no coins, so no EARNED column
t[#t + 1] = UI.Text{ font = "heading", size = 8, x = COLS.earned, y = 150, align = 1, color = C.muted, text = v.songsOnly and "" or "EARNED" }
t[#t + 1] = UI.Quad{ x = TABLE_X, y = 164, w = TABLE_W, h = 4, color = C.divider }

local hearts_color = function(sign)
	if sign < 0 then return C.redText elseif sign > 0 then return C.green end
	return C.text
end

for i, r in ipairs(v.rows) do
	local y = 168 + (i - 1) * row_h + row_h / 2
	t[#t + 1] = UI.Text{ font = "body", size = 17, x = COLS.n, y = y, color = C.muted, text = r.n }

	if r.prefix then
		t[#t + 1] = UI.Text{ font = "body", size = 17, x = COLS.song, y = y, color = C.redText, text = r.prefix,
			OnCommand = function(self)
				self:GetParent():GetChild("Song" .. i):x(self:GetX() + self:GetZoomedWidth())
			end }
	end
	t[#t + 1] = UI.Text{ Name = "Song" .. i, font = "body", size = 17, x = COLS.song, y = y,
		OnCommand = function(self)
			-- up to the score column, after any boss prefix; UI.Fit allows
			-- 10% over its width, so ask for a little less
			local x = (self:GetX() - UI.OX) / UI.S
			UI.Fit(self, r.song, { font = "body", size = 17, min = 14, width = (COLS.score - 14 - x) / 1.1, cut = true })
		end }
	t[#t + 1] = UI.Text{ font = "body", size = 17, x = COLS.score, y = y, color = r.best and C.cyan or C.text, text = r.score }
	t[#t + 1] = UI.Text{ font = "body", size = 17, x = COLS.plate, y = y, maxwidth = 150,
		color = r.failed and C.redText or (r.quad and C.cyan or C.text), text = r.plate }
	t[#t + 1] = UI.Text{ font = "body", size = 17, x = COLS.hearts, y = y, maxwidth = 120, color = hearts_color(r.heartsSign), text = r.hearts }
	t[#t + 1] = UI.Text{ font = "body", size = 17, x = COLS.earned, y = y, align = 1, text = v.songsOnly and "" or r.earned }
	-- the mock-up's dashed line between rows, as dashes
	for d = 0, TABLE_W - 8, 12 do
		t[#t + 1] = UI.Quad{ x = TABLE_X + d, y = 168 + i * row_h - 2, w = 6, h = 2, color = C.divider }
	end
end

local total_y = 168 + #v.rows * row_h
t[#t + 1] = UI.Quad{ x = TABLE_X, y = total_y, w = TABLE_W, h = 40, color = C.divider }
t[#t + 1] = UI.Text{ font = "heading", size = 10, x = COLS.song, y = total_y + 20, text = "TOTAL" }
t[#t + 1] = UI.Text{ font = "body", size = 17, x = COLS.hearts, y = total_y + 20, color = hearts_color(v.total.heartsSign), text = v.total.hearts }
t[#t + 1] = UI.Text{ font = "heading", size = 12, x = COLS.earned, y = total_y + 21, align = 1, color = C.gold, text = v.songsOnly and "" or v.total.earned }

-- the four choices, 2 by 2
local choices = Def.ActorFrame{}
for i, id in ipairs(SummaryView.Choices) do
	local x = 820 + ((i - 1) % 2) * 216
	local y = 552 + math.floor((i - 1) / 2) * 46
	choices[#choices + 1] = UI.Panel{ Name = "Choice" .. i, x = x, y = y, w = 200, h = 38, fill = C.panel, border = C.border,
		UI.Text{ Name = "Label", font = "heading", size = 10, x = x + 100, y = y + 19, align = 0.5, text = SummaryView.ChoiceNames[id] },
		RoguelikeSummaryRefreshMessageCommand = function(self)
			local on = view.index == i
			UI.ColorPanel(self, on and C.goldFill or C.panel, on and C.gold or C.border)
			self:GetChild("Label"):diffuse(on and C.gold or C.soft)
		end,
	}
end
t[#t + 1] = choices
-- what the chosen one does, under the choices
t[#t + 1] = UI.Text{ font = "body", size = 16, x = 1236, y = 650, align = 1, color = C.muted, maxwidth = 416,
	text = SummaryView.ChoiceHelp.retry,
	RoguelikeSummaryRefreshMessageCommand = function(self)
		if message then
			self:settext(message):diffuse(warn and C.redText or C.muted)
		else
			self:settext(SummaryView.ChoiceHelp[SummaryView.Selected(view)]):diffuse(C.muted)
		end
	end }

-- achievements earned and heat unlocked: one popup at a time, every 3 seconds
if #popups > 0 then
	local shown_i, clock = 1, 0
	local show = function(self)
		local p = popups[shown_i]
		self:GetChild("Kicker"):settext(p.kicker .. (#popups > 1 and ("  " .. shown_i .. "/" .. #popups) or ""))
		self:GetChild("Name"):settext(p.name)
		UI.Fit(self:GetChild("Line"), p.line, { font = "body", size = 15, min = 12, width = 262 })
	end
	t[#t + 1] = Def.ActorFrame{
		InitCommand = function(self)
			if #popups > 1 then
				local frame = self
				self:SetUpdateFunction(function(_, delta)
					clock = clock + delta
					if clock >= 3 then
						clock = 0
						shown_i = shown_i % #popups + 1
						show(frame)
					end
				end)
			end
		end,
		OnCommand = function(self) show(self) end,
		UI.Panel{ x = 442, y = 562, w = 352, h = 72, fill = C.goldFill, border = C.gold },
		UI.Quad{ x = 454, y = 572, w = 52, h = 52, color = C.bar },
		UI.Icon{ name = "trophy", x = 480, y = 598, size = 4, colors = { ["#"] = C.gold } },
		UI.Text{ Name = "Kicker", font = "heading", size = 8, x = 520, y = 578, color = C.green, maxwidth = 262 },
		UI.Text{ Name = "Name", font = "heading", size = 13, x = 520, y = 598, color = C.gold, maxwidth = 262 },
		UI.Text{ Name = "Line", font = "body", size = 15, x = 520, y = 619, color = hex("#F2E4C8"), maxwidth = 262 },
	}
end

-- prompt bar
t[#t + 1] = UI.PromptBar({
	{ keys = { "left", "right", "up", "down" }, label = "Choose" },
	{ keys = { "START" }, label = "Pick" },
	{ keys = { "BACK" }, label = "Main menu" },
})
t[#t + 1] = UI.Text{ font = "body", size = 17, x = 1248, y = 692, align = 1, color = C.muted,
	text = in_history and "Saved to run history" or "Guest: not saved" }

return t
