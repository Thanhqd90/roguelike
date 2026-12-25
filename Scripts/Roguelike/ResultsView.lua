-- -----------------------------------------------------------------------
-- Roguelike song results: what the results screen after a run's song
-- shows, worked out from the run and Run.SongFinished's report.
--
-- The screen (BGAnimations/ScreenRoguelikeResults overlay) shows the song
-- and score on the left, read from the engine, and the run panel on the
-- right from here: the payout steps in the order they're worked out (see
-- Payout.Calculate), coins earned, hearts lost and healed, and the
-- power-ups that fired. Start, or the timer running out, moves on to the
-- map.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local ResultsView = {}

-- seconds before the screen moves on by itself
ResultsView.Seconds = 15

ResultsView.PlateNames = {
	quad = "Full Fantastic Combo",
	fec = "Full Excellent Combo",
	fc = "Full Combo",
	fewbreaks = "1-2 combo breaks",
	clear = "Clear",
}

ResultsView.TierNames = {
	easy = "Easy", normal = "Normal", hard = "Hard", elite = "Elite",
	miniboss = "Mini boss", boss = "Boss",
}

-- power-ups whose chip is shown as a heal
ResultsView.Heals = { FullComboHeal = true, Vampire = true, Phoenix = true, SongHeal = true, BossHeart = true, Storm = true, Iron = true }

local floor = math.floor

local percent = function(h) -- hundredths of a percent to "96" or "97.99"
	if h % 100 == 0 then return tostring(h / 100) end
	return ("%d.%02d"):format(floor(h / 100), h % 100)
end

-- The NEW BEST tag, or nil. best (Gameplay.PersonalBest): { index (the
-- score's place in the profile's list for the chart, 0 for the top, or
-- -1), count (scores in the list, this one included), previous (the old
-- best, 0 to 1) }. Only for a cleared song that beat an older score: a
-- chart's first score isn't a "best". Returns { title, line }.
ResultsView.Best = function(best, report)
	if type(best) ~= "table" or best.index ~= 0 or (best.count or 0) < 2 or type(best.previous) ~= "number" then return nil end
	if report and not report.cleared then return nil end
	return { title = "NEW BEST", line = ("was %.2f%%"):format(math.floor(best.previous * 10000) / 100) }
end

-- The score band a base came from, e.g. "96-97.99%", "99% and up".
ResultsView.ScoreBand = function(score)
	local Payout = Roguelike.Payout
	local h = Payout.ScoreToHundredths(score)
	local tiers = Payout.ScoreTiers
	for i, tier in ipairs(tiers) do
		if h >= tier.min then
			if i == 1 then return percent(tier.min) .. "% and up" end
			local top = percent(tiers[i - 1].min - 1)
			if tier.min == 0 then return "below " .. percent(tiers[i - 1].min) .. "%" end
			return percent(tier.min) .. "-" .. top .. "%"
		end
	end
end

local times = function(m) return ("x%g"):format(floor(m * 100 + 0.5) / 100) end

-- The run panel's payout rows, top to bottom: { label, value }. Empty for
-- a song that wasn't cleared (it pays nothing).
ResultsView.PayoutRows = function(run, pn, report)
	local rows = {}
	local p = report.payout
	if not p then return rows end
	local RunState, Map, Powerups = Roguelike.RunState, Roguelike.Map, Roguelike.Powerups
	local player = RunState.GetPlayer(run, pn)
	local node = Map.Node(run.map, report.node)

	rows[#rows + 1] = { "Base: " .. ResultsView.ScoreBand(player.history[#player.history].score), tostring(p.base) }
	rows[#rows + 1] = { "Plate: " .. ResultsView.PlateNames[report.plate],
		times(p.plateMultiplier) .. " = " .. p.afterPlate }

	local tier = node and (node.tier or node.kind)
	local parts = { ResultsView.TierNames[tier] or "Song" }
	if player.lifebar == "battery" then parts[#parts + 1] = "Battery" end
	for _, name in ipairs(report.bonusNames or {}) do parts[#parts + 1] = name end
	rows[#rows + 1] = { "Bonuses: " .. table.concat(parts, ", "),
		times(1 + p.bonusPercent / 100) .. " = " .. p.afterBonuses }

	if report.multiplied and #report.multiplied > 0 then
		local names = {}
		for _, id in ipairs(report.multiplied) do names[#names + 1] = Powerups.Get(id).name end
		local after = floor(p.uncapped)
		rows[#rows + 1] = { "Power-ups: " .. table.concat(names, ", "),
			times(p.powerupMultiplier) .. (p.powerupCapped and " (cap)" or "") .. " = " .. after }
	end
	if p.capped then
		rows[#rows + 1] = { "Cap: 4x base", "= " .. p.coins }
	end
	if (report.interest or 0) > 0 then
		rows[#rows + 1] = { "Interest (paid after)", "+" .. report.interest }
	end
	if (report.extraCoins or 0) > 0 then
		rows[#rows + 1] = { "Bonus coins (paid after)", "+" .. report.extraCoins }
	end
	return rows
end

-- The life box: "+2 = 9/12", or on Gauge "+10% = 73%/110%".
ResultsView.LifeText = function(player, report)
	local RunState = Roguelike.RunState
	if player.lifebar == "gauge" then
		local life, max_life = RunState.GaugePercent(player)
		local healed = floor((report.healed or 0) / 10 + 0.5)
		return (healed > 0 and ("+%d%% = "):format(healed) or "") .. ("%d%%/%d%%"):format(life, max_life)
	end
	local per = RunState.Lifebars[player.lifebar].perHeart
	local healed = floor((report.healed or 0) / per + 0.5)
	return (healed > 0 and ("+%d = "):format(healed) or "")
		.. ("%d/%d"):format(RunState.Hearts(player), RunState.MaxHearts(player))
end

-- The sound the screen opens with: a curse cast on you, the coins of a
-- cleared song, or a buzz for a song you didn't clear. nil when the run
-- just ended: the run summary plays its own jingle next.
ResultsView.Sound = function(report)
	if not report or report.outcome then return nil end
	if report.cursed then return "curse" end
	return report.cleared and "buy" or "deny"
end

-- Everything else the run panel and the screen's heading show.
ResultsView.Summary = function(run, pn, report)
	local RunState, Map = Roguelike.RunState, Roguelike.Map
	local player = RunState.GetPlayer(run, pn)
	local node = Map.Node(run.map, report.node)
	local per = RunState.Lifebars[player.lifebar].perHeart
	local hearts = function(units) return floor(units / per + 0.5) end

	local status, statusWarn
	if report.replay then status, statusWarn = "FAILED \194\183 PHOENIX", true
	elseif not report.cleared then status, statusWarn = "FAILED", true
	else status, statusWarn = "CLEARED", false end

	local stage = node and node.stage or player.stage
	local heading = ("STAGE %d \194\183 %s"):format(stage, status)
	if node and Map.IsBoss(node) and report.cleared then
		heading = (node.kind == "boss" and "BOSS" or "MINI BOSS") .. " \194\183 " .. (report.knockout and "KNOCKED OUT" or "BEATEN")
	end

	local earned = (report.payout and report.payout.coins or 0) + (report.interest or 0) + (report.extraCoins or 0)
	-- the power-ups that fired, as chips: { text, kind } where kind is
	-- "heal", "pay" (a payout multiplier), "level" or "other"
	local pays = {}
	for _, id in ipairs(report.multiplied or {}) do pays[id] = true end
	local fired = {}
	for _, f in ipairs(report.fired or {}) do
		-- a new curse gets its own card instead (curse below)
		if f.id ~= "Curse" then
			local kind = ResultsView.Heals[f.id] and "heal" or (pays[f.id] and "pay" or "other")
			fired[#fired + 1] = { text = f.text, kind = kind }
		end
	end
	local gauge = player.lifebar == "gauge"
	local xp = report.xp
	if xp and xp.levels > 0 then
		fired[#fired + 1] = { text = (xp.levels > 1 and (xp.levels .. " level ups") or "Level up")
			.. ": pick a reward on the map", kind = "level" }
	end
	if gauge and report.cleared and node and Map.IsBoss(node) and report.outcome ~= "won" then
		-- the boss just beaten raised the pressure
		local pr = RunState.GaugePressure(player)
		fired[#fired + 1] = { text = ("Pressure %s: losses x%s, refill %d%%"):format(
			RunState.PressureName(pr.level), tostring(pr.drain), pr.refill), kind = "other" }
	end

	local next_line
	if report.outcome == "won" then next_line = "Run won!"
	elseif report.outcome == "lost" then next_line = "Run over."
	elseif report.replay then next_line = "Phoenix: the song plays again."
	else next_line = "Continue to map" end

	return {
		heading = heading,
		warn = statusWarn,
		earned = earned,
		total = player.coins,
		lost = hearts(report.lost or 0),
		healed = hearts(report.healed or 0),
		hearts = RunState.Hearts(player),
		maxHearts = RunState.MaxHearts(player),
		-- the two life boxes, ready to show: "HEARTS LOST" "2", "HEARTS"
		-- "+2 = 9/12"; on Gauge "GAUGE LOST" "-12%", "GAUGE" "+10% = 73%/110%"
		lostLabel = gauge and "GAUGE LOST" or "HEARTS LOST",
		lostText = gauge and (("-%d%%"):format(floor((report.lost or 0) / 10 + 0.5))) or tostring(hearts(report.lost or 0)),
		lifeLabel = gauge and "GAUGE" or "HEARTS",
		lifeText = ResultsView.LifeText(player, report),
		fired = fired,
		-- the XP row, or nil when the song earned none: { gained, level,
		-- into, needed, levels, text = "+23 XP", levelText = "LEVEL 2",
		-- barText = "13/50" }
		xp = xp and {
			gained = xp.gained, level = xp.level, into = xp.into, needed = xp.needed, levels = xp.levels,
			text = "+" .. xp.gained .. " XP", levelText = "LEVEL " .. xp.level,
			barText = xp.into .. "/" .. xp.needed,
		} or nil,
		outcome = report.outcome,
		next = next_line,
		-- songs only: no payout or coins to show
		songsOnly = RunState.SongsOnly(run) or nil,
		-- the curse this song cast, for the purple card: { name, text }
		curse = report.cursed and {
			name = Roguelike.Curses.Get(report.cursed).name,
			text = Roguelike.Curses.HeldText(report.cursed, report.wave and { untilFinal = true }, player.lifebar),
		} or nil,
		firedLabel = RunState.SongsOnly(run) and "THIS SONG" or "POWER-UPS FIRED",
	}
end

-- -----------------------------------------------------------------------
-- the timing histogram

-- offsets: Simply Love's sequential offsets, { { seconds, offset, autohit } }
-- where offset is in seconds or "Miss". bins: number of bars; range: the
-- largest offset shown either side, in seconds (later bins take anything
-- beyond). Returns { counts = { ... }, mean = ms or nil, misses = n }.
ResultsView.Histogram = function(offsets, bins, range)
	local counts = {}
	for i = 1, bins do counts[i] = 0 end
	local sum, n, misses = 0, 0, 0
	for _, o in ipairs(offsets or {}) do
		local off = o[2]
		if off == "Miss" then
			misses = misses + 1
		elseif type(off) == "number" and not o[3] then
			local i = floor((off + range) / (2 * range) * bins) + 1
			if i < 1 then i = 1 elseif i > bins then i = bins end
			counts[i] = counts[i] + 1
			sum, n = sum + off, n + 1
		end
	end
	return { counts = counts, mean = n > 0 and (sum / n * 1000) or nil, misses = misses }
end

-- Which judgment a bar's centre falls in: 1 (Fantastic) to 4 (Decent),
-- from the timing windows in seconds ({ W1, W2, W3, W4 }).
ResultsView.BinWindow = function(i, bins, range, windows)
	local centre = math.abs((i - 0.5) / bins * 2 * range - range)
	for w, limit in ipairs(windows) do
		if centre <= limit then return w end
	end
	return #windows
end

-- -----------------------------------------------------------------------
-- the screen

ResultsView.New = function()
	return { timer = ResultsView.Seconds }
end

-- button: "Start" moves on; anything else does nothing.
ResultsView.Input = function(view, button)
	if button == "Start" then return { go = "next" } end
	return nil
end

ResultsView.Tick = function(view, seconds)
	view.timer = view.timer - seconds
	if view.timer <= 0 then
		view.timer = 0
		return { go = "next" }
	end
	return nil
end

Roguelike.ResultsView = ResultsView
return ResultsView
