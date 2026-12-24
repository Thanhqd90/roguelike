-- -----------------------------------------------------------------------
-- Roguelike: titles. Earned from achievements that name one (a.title in
-- Achievements.lua) and from every lifetime ladder tier (Lifetime.lua).
-- A profile wears one at a time, picked on the achievements screen, and
-- it shows on run setup, the map and the run summary.
--
-- Title ids: an achievement's id ("Untouchable"), or a ladder's id and
-- tier ("Fantastics:3"). The worn one is progress.title; nil wears none.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Titles = {}

-- Every title: { id, text, source } in the order the achievements screen
-- shows them. source is the achievement or ladder.
Titles.All = function()
	local out = {}
	for _, a in ipairs(Roguelike.Achievements.List) do
		if a.title then out[#out + 1] = { id = a.id, text = a.title, source = a } end
	end
	for _, l in ipairs(Roguelike.Lifetime.Ladders) do
		for i, t in ipairs(l.tiers) do
			out[#out + 1] = { id = l.id .. ":" .. i, text = t[2], source = l, tier = i }
		end
	end
	return out
end

-- The title with this id, or nil.
Titles.Get = function(id)
	if type(id) ~= "string" then return nil end
	for _, t in ipairs(Titles.All()) do
		if t.id == id then return t end
	end
	return nil
end

-- True if the profile has earned the title.
Titles.Earned = function(progress, id)
	local t = Titles.Get(id)
	if not t or not progress then return false end
	if t.tier then
		return Roguelike.Lifetime.Tier(progress, t.source.id) >= t.tier
	end
	return type(progress.earned) == "table" and progress.earned[id] ~= nil
end

-- The title an achievements-screen tile gives: an achievement's own, or
-- a ladder's highest tier reached. nil when there's none to wear yet.
Titles.ForTile = function(progress, id)
	local a = Roguelike.Achievements.ById[id]
	if a then return (a.title and Titles.Earned(progress, id)) and id or nil end
	if Roguelike.Lifetime.ById[id] then
		local tier = Roguelike.Lifetime.Tier(progress, id)
		return tier > 0 and (id .. ":" .. tier) or nil
	end
	return nil
end

-- The worn title's text, or nil (none worn, or no longer earned).
Titles.Worn = function(progress)
	if not progress then return nil end
	local id = progress.title
	if not Titles.Earned(progress, id) then return nil end
	return Titles.Get(id).text
end

-- Wear a title, or take it off if it's the one worn. Returns true and
-- "on" or "off", or false and "not earned".
Titles.Toggle = function(progress, id)
	if not Titles.Earned(progress, id) then return false, "not earned" end
	if progress.title == id then
		progress.title = nil
		return true, "off"
	end
	progress.title = id
	return true, "on"
end

-- "Player 1 · Tester" plus " · Title" when one is worn.
Titles.Append = function(text, progress)
	local worn = Titles.Worn(progress)
	return worn and (text .. " \194\183 " .. worn) or text
end

Roguelike.Titles = Titles
return Titles
