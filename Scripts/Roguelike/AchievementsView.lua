-- -----------------------------------------------------------------------
-- Roguelike achievements screen: a grid of tiles (the 10 achievements and
-- the secrets), browsed with the arrows, and a panel with the highlighted
-- one's goal, progress and unlock. Reached from run setup.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local AchievementsView = {}

AchievementsView.Columns = 6

local max, min = math.max, math.min

local tile_count = function()
	return #Roguelike.Achievements.List
end

AchievementsView.New = function()
	return { index = 1 }
end

-- The tiles in order: { id, name, earned, new, secret }
AchievementsView.Tiles = function(progress)
	local A = Roguelike.Achievements
	progress = A.Normalize(progress)
	local tiles = {}
	for _, a in ipairs(A.List) do
		local earned = progress.earned[a.id] ~= nil
		tiles[#tiles + 1] = { id = a.id, name = (a.secret and not earned) and "???" or a.name, earned = earned,
			new = progress.new[a.id] == true, secret = a.secret and not earned }
	end
	return tiles
end

-- "6 of 10 earned · 2 secrets"
AchievementsView.Heading = function(progress)
	local A = Roguelike.Achievements
	return ("%d of %d earned \194\183 %d secrets"):format(A.EarnedCount(A.Normalize(progress)), A.Goals, A.Secrets)
end

-- The panel for the highlighted tile: { name, goal, earned, date,
-- progress = { n, total } or nil, unlocks }
AchievementsView.Detail = function(view, progress)
	local A = Roguelike.Achievements
	progress = A.Normalize(progress)
	local tile = AchievementsView.Tiles(progress)[view.index]
	local a = A.ById[tile.id]
	if tile.secret then
		return { name = "???", goal = "A secret. " .. a.hint, earned = false }
	end
	local d = { name = a.name, goal = a.goal, earned = tile.earned, unlocks = a.unlocks }
	local when = progress.earned[a.id]
	if type(when) == "string" then d.date = when end
	local n, total = A.Progress(progress, a.id)
	if n then d.progress = { n = min(n, total), total = total } end
	return d
end

-- button: "Up", "Down", "Left", "Right", "Start" or "Back". Returns
-- { go = "back" } or nil.
AchievementsView.Input = function(view, button)
	local n, cols = tile_count(), AchievementsView.Columns
	if button == "Left" then
		view.index = max(1, view.index - 1)
	elseif button == "Right" then
		view.index = min(n, view.index + 1)
	elseif button == "Up" then
		if view.index > cols then view.index = view.index - cols end
	elseif button == "Down" then
		if view.index + cols <= n then view.index = view.index + cols end
	elseif button == "Back" or button == "Start" then
		return { go = "back" }
	end
	return nil
end

-- Clear the "new" marks once the player has seen them.
AchievementsView.Seen = function(progress)
	progress = Roguelike.Achievements.Normalize(progress)
	progress.new = {}
	return progress
end

Roguelike.AchievementsView = AchievementsView
return AchievementsView
