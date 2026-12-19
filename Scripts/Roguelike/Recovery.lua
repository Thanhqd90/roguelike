-- -----------------------------------------------------------------------
-- Roguelike: winning hearts back during a Battery song
--
-- Battery never refills by itself, so clean play earns hearts back:
--   Fantastic +3, Excellent +2, Great +1, a held freeze or roll +1.
-- Anything that costs a heart (a Miss, a Decent, a hit mine, a dropped
-- hold, and Greats under Brittle: the song's life rules) halves the count.
-- Every Recovery.Goal points is one heart back, up to max hearts. (It first
-- needed 900 and reset to 0; playtesting found that too strict.)
-- The count starts at 0 every song; nothing carries over.
--
-- Gauge has its own refill, so this is Battery only.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Recovery = {}

Recovery.Points = { W1 = 3, W2 = 2, W3 = 1, Held = 1 }
Recovery.Goal = 600
-- what's left of the count after a judgment that costs a heart
Recovery.KeepOnLoss = 0.5

-- A fresh count for one song.
Recovery.New = function()
	return { points = 0, earned = 0, best = 0 }
end

-- One judgment. kind: "W1" to "W5", "Miss", "HitMine", "Held" or "LetGo".
-- rules: lives lost per judgment (RunState.LifeRules). room: true if the
-- player is below max hearts.
-- Returns 1 if this judgment earned a heart back, else 0, and whether it
-- knocked the count down.
Recovery.Judge = function(state, kind, rules, room)
	rules = rules or Roguelike.RunState.SongLifeRules.battery
	local cost_key = (kind == "W5") and "Miss" or kind
	if (rules[cost_key] or 0) > 0 then
		local had = state.points > 0
		state.points = math.floor(state.points * Recovery.KeepOnLoss)
		return 0, had
	end
	local add = Recovery.Points[kind]
	if not add then return 0, false end
	state.points = state.points + add
	state.best = math.max(state.best or 0, math.min(state.points, Recovery.Goal))
	if state.points >= Recovery.Goal then
		if room then
			state.points = state.points - Recovery.Goal
			state.earned = state.earned + 1
			return 1, false
		end
		-- at max hearts the count waits, full, until there's room
		state.points = Recovery.Goal
	end
	return 0, false
end

-- 0 to 1: how full the count is, for the meter.
Recovery.Fill = function(state)
	return math.min(1, state.points / Recovery.Goal)
end

Roguelike.Recovery = Recovery
return Recovery
