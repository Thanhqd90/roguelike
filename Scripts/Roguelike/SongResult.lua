-- -----------------------------------------------------------------------
-- Roguelike: a finished song's result
--
-- Turns what the engine reports after a song into the result that
-- Run.SongFinished takes. The engine layer (Game/Gameplay.lua) reads the
-- numbers; deciding what they mean happens here, so it can be tested.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local SongResult = {}

local max, min, floor = math.max, math.min, math.floor

SongResult.Judgments = { "W1", "W2", "W3", "W4", "W5", "Miss", "HitMine" }

-- Lives a Battery song should end on: the lives it started with, minus
-- what each judgment costs (RunState.SongLifeRules.battery), never below
-- 0. counts is { W1=, ..., Miss=, HitMine= }, letGo the dropped holds and
-- rolls. A Way Off (W5) costs what a Miss does: Way Offs are off in a run,
-- so one showing up means a Miss the engine judged differently.
SongResult.ExpectedLives = function(startLives, counts, letGo)
	local rules = Roguelike.RunState.SongLifeRules.battery
	local c = function(k) return counts[k] or 0 end
	local lost = (c("Miss") + c("W5")) * rules.Miss
		+ c("W4") * rules.W4
		+ c("HitMine") * rules.HitMine
		+ (letGo or 0) * rules.LetGo
	return max(0, startLives - lost)
end

-- stats, read from the engine after a song:
--   percent     the score, 0 to 1 (PlayerStageStats:GetPercentDancePoints)
--   counts      tap note counts by judgment, { W1=, ..., Miss=, HitMine= }
--   letGo       dropped holds and rolls
--   maxCombo, endCombo
--   failed      true if the engine failed the player
--   lives       Battery lives the life meter showed at the end, or nil if
--               it couldn't be read
--   startLives  Battery lives the song started with
--   gauge       Gauge runs only: { level = the bar at the end (0 to 1, as
--               the engine reads it), maxLife = the player's max life in
--               units }. The bar's 1 is the player's max life.
--   meter       the meter of the chart played
-- Returns the result for Run.SongFinished, plus a note when the engine's
-- lives and the judgments disagree (the result trusts the engine).
SongResult.FromStats = function(stats)
	local counts = {}
	for _, k in ipairs(SongResult.Judgments) do
		counts[k] = max(0, floor(tonumber(stats.counts and stats.counts[k]) or 0))
	end

	local lives, note
	if stats.gauge then
		local level = tonumber(stats.gauge.level)
		if not level then
			note = "the gauge couldn't be read at the end; keeping the life the song started with"
			lives = stats.startLives or 0
		else
			lives = floor(min(1, max(0, level)) * stats.gauge.maxLife + 0.5)
		end
	else
		local expected = SongResult.ExpectedLives(stats.startLives or 0, counts, stats.letGo)
		lives = stats.lives
		if type(lives) ~= "number" then
			lives = expected
		elseif lives ~= expected and not stats.failed then
			note = ("the life meter ended at %d lives, the judgments say %d"):format(lives, expected)
		end
	end
	if stats.failed then lives = 0 end

	local result = {
		score = min(1, max(0, tonumber(stats.percent) or 0)),
		counts = counts,
		maxCombo = stats.maxCombo or 0,
		endCombo = stats.endCombo or 0,
		life = max(0, lives),
		failed = stats.failed and true or false,
		meter = stats.meter,
	}
	return result, note
end

Roguelike.SongResult = SongResult
