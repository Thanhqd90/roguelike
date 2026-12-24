-- -----------------------------------------------------------------------
-- Roguelike achievements screen: three pages (Roguelike, Song Path and
-- Lifetime), each a grid of tiles browsed with the arrows, and a panel
-- with the highlighted one's goal, progress and title. Up from the top
-- row moves onto the page tabs, where Left and Right turn the page. Start
-- on a tile with an earned title wears it (Titles.lua), or takes it off.
-- Reached from run setup.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local AchievementsView = {}

AchievementsView.Columns = 6
AchievementsView.Pages = {
	{ key = "roguelike", name = "ROGUELIKE" },
	{ key = "songpath",  name = "SONG PATH" },
	{ key = "lifetime",  name = "LIFETIME" },
}

local DOT = "\194\183"
local max, min = math.max, math.min

AchievementsView.New = function()
	return { page = 1, index = 1, onTabs = false }
end

local page_key = function(page) return AchievementsView.Pages[page or 1].key end

-- The page's tiles in order. Achievements: { id, name, earned, new,
-- secret }. Ladders: the same plus ladder = true, tier, tiers.
AchievementsView.Tiles = function(progress, page)
	local A, L = Roguelike.Achievements, Roguelike.Lifetime
	progress = A.Normalize(progress)
	local key = page_key(page)
	local tiles = {}
	if key == "lifetime" then
		for _, l in ipairs(L.Ladders) do
			local tier = L.Tier(progress, l.id)
			local hidden = l.secret and tier == 0
			tiles[#tiles + 1] = { id = l.id, name = hidden and "???" or l.name, earned = tier > 0, new = false,
				secret = hidden, ladder = true, tier = tier, tiers = #l.tiers }
		end
		return tiles
	end
	for _, a in ipairs(A.List) do
		if A.Group(a) == key then
			local earned = progress.earned[a.id] ~= nil
			tiles[#tiles + 1] = { id = a.id, name = (a.secret and not earned) and "???" or a.name, earned = earned,
				new = progress.new[a.id] == true, secret = a.secret and not earned }
		end
	end
	return tiles
end

-- The page tabs: { name, got, total, current }. Achievement pages count
-- goals earned (secrets aside); Lifetime counts tiers.
AchievementsView.Tabs = function(view, progress)
	local A = Roguelike.Achievements
	progress = A.Normalize(progress)
	local out = {}
	for i, p in ipairs(AchievementsView.Pages) do
		local got, total
		if p.key == "lifetime" then got, total = Roguelike.Lifetime.Count(progress)
		else got, total = A.EarnedCount(progress, p.key), A.GroupGoals[p.key] end
		out[i] = { name = p.name, got = got, total = total, current = i == view.page }
	end
	return out
end

-- "6 of 16 earned · 3 secrets · 4 of 22 tiers"
AchievementsView.Heading = function(progress)
	local A = Roguelike.Achievements
	progress = A.Normalize(progress)
	local tiers, all = Roguelike.Lifetime.Count(progress)
	return ("%d of %d earned %s %d secrets %s %d of %d tiers"):format(A.EarnedCount(progress), A.Goals, DOT,
		A.Secrets, DOT, tiers, all)
end

-- The title line for a tile with an earned title: { text, wearing, title
-- (its text) }, or nil (the Unlocks line already names one not earned).
local title_line = function(progress, tile)
	local T = Roguelike.Titles
	local id = T.ForTile(progress, tile.id)
	if not id then return nil end
	local text = T.Get(id).text
	if progress.title == id then
		return { title = text, wearing = true, text = "Wearing " .. text .. " " .. DOT .. " Start takes it off" }
	end
	return { title = text, wearing = false, text = "Start: wear " .. text }
end

-- The panel for the highlighted tile: { name, goal, earned, date,
-- progress = { n, total, text } or nil, unlocks, title = title line or nil }
AchievementsView.Detail = function(view, progress)
	local A, L = Roguelike.Achievements, Roguelike.Lifetime
	progress = A.Normalize(progress)
	local tile = AchievementsView.Tiles(progress, view.page)[view.index]

	if tile.ladder then
		local l = L.ById[tile.id]
		if tile.secret then return { name = "???", goal = "A secret. " .. l.hint, earned = false } end
		local tier, value, goal = L.Tier(progress, l.id)
		local line = ("%s %s."):format(L.Number(value), l.what)
		if goal then line = line .. " Next tier at " .. L.Number(goal) .. "." else line = line .. " Every tier reached." end
		local next_tier = l.tiers[tier + 1]
		local d = {
			name = l.name, goal = line, earned = tier > 0,
			progress = { n = tier, total = #l.tiers, text = tier > 0 and ("Tier " .. L.Roman(tier)) or "No tier yet" },
			unlocks = next_tier and ("Tier " .. L.Roman(tier + 1) .. ": " .. next_tier[2]) or nil,
		}
		d.title = title_line(progress, tile)
		return d
	end

	local a = A.ById[tile.id]
	if tile.secret then
		return { name = "???", goal = "A secret. " .. a.hint, earned = false }
	end
	local d = { name = a.name, goal = a.goal, earned = tile.earned, unlocks = a.unlocks }
	local when = progress.earned[a.id]
	if type(when) == "string" then d.date = when end
	local n, total = A.Progress(progress, a.id)
	if n then d.progress = { n = min(n, total), total = total } end
	d.title = title_line(progress, tile)
	return d
end

-- button: "Up", "Down", "Left", "Right", "Start" or "Back". Returns
-- { go = "back" }, { wear = title id } (Start on a tile with an earned
-- title), { deny = true } (Start with none), or nil.
AchievementsView.Input = function(view, button, progress)
	local pages = #AchievementsView.Pages
	if button == "Back" then return { go = "back" } end
	if view.onTabs then
		if button == "Left" then view.page = max(1, view.page - 1)
		elseif button == "Right" then view.page = min(pages, view.page + 1)
		elseif button == "Down" or button == "Start" then view.onTabs = false end
		view.index = min(view.index, #AchievementsView.Tiles(progress, view.page))
		return nil
	end
	local n, cols = #AchievementsView.Tiles(progress, view.page), AchievementsView.Columns
	if button == "Left" then
		view.index = max(1, view.index - 1)
	elseif button == "Right" then
		view.index = min(n, view.index + 1)
	elseif button == "Up" then
		if view.index > cols then view.index = view.index - cols else view.onTabs = true end
	elseif button == "Down" then
		if view.index + cols <= n then view.index = view.index + cols
		elseif view.index <= n - (n - 1) % cols - 1 then view.index = n end
	elseif button == "Start" then
		local id = Roguelike.Titles.ForTile(Roguelike.Achievements.Normalize(progress), AchievementsView.Tiles(progress, view.page)[view.index].id)
		if id then return { wear = id } end
		return { deny = true }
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
