-- -----------------------------------------------------------------------
-- Roguelike collection screen: four pages (power-ups, bosses, events,
-- curses), each a grid of tiles browsed with the arrows, and a panel
-- for the highlighted one. Start turns the page; Back goes back to run
-- setup. Reached from run setup's Collection row. See Collection.lua for
-- what fills it in.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local CollectionView = {}

CollectionView.Columns = 6
CollectionView.Pages = {
	{ kind = "powerups", name = "POWER-UPS" },
	{ kind = "bosses",   name = "BOSSES" },
	{ kind = "events",   name = "EVENTS" },
	{ kind = "curses",   name = "CURSES" },
}

local DOT = "\194\183"
local max, min = math.max, math.min

local plural = function(n, one, many) return n .. " " .. (n == 1 and one or (many or one .. "s")) end

CollectionView.New = function()
	return { page = 1, index = 1 }
end

local kind_of = function(view) return CollectionView.Pages[view.page].kind end

-- The achievement that unlocks a power-up for normal runs, or nil when
-- it's in every profile's pool.
local unlocked_by = function(id)
	for _, a in ipairs(Roguelike.Achievements.List) do
		for _, p in ipairs(a.powerups or {}) do
			if p == id then return a end
		end
	end
	return nil
end

-- True if the profile's normal runs can't offer this power-up yet.
local locked = function(progress, id)
	for _, p in ipairs(Roguelike.Achievements.PowerupPool(progress)) do
		if p == id then return false end
	end
	return true
end

-- The page's tiles: { id, name, tag (a short top line), color (a UI.C
-- name), seen, locked }
CollectionView.Tiles = function(view, progress)
	local Collection = Roguelike.Collection
	local c = Collection.Of(progress)
	local kind = kind_of(view)
	local tiles = {}
	for _, id in ipairs(Collection.Entries(kind)) do
		local seen = c.seen[kind][id] == true
		local tile = { id = id, seen = seen, name = "???", tag = "?", color = "muted" }
		if kind == "powerups" then
			local p = Roguelike.Powerups.Get(id)
			local theme = Roguelike.Themes.Get(p.theme)
			tile.locked = locked(progress, id)
			if seen then
				tile.name, tile.tag, tile.color = p.name, theme.name, theme.color
			elseif tile.locked then
				tile.name, tile.tag = "Locked", "?"
			end
		elseif kind == "bosses" then
			local b = Roguelike.Curses.BossById[id]
			if seen then tile.name, tile.color = b.name, b.final and "purple" or "red" end
			tile.tag = b.final and "FINAL" or "BOSS"
		elseif kind == "events" then
			if seen then tile.name, tile.tag, tile.color = Roguelike.Events.Get(id).name, "EVENT", "purple" end
		elseif kind == "curses" then
			local cu = Roguelike.Curses.Get(id)
			if seen then
				tile.name, tile.color = cu.name, "red"
				tile.tag = cu.duration == "boss" and "TO BOSS" or (cu.duration .. " SONGS")
			end
		end
		tiles[#tiles + 1] = tile
	end
	return tiles
end

-- The page tabs: { name, seen, total, current }
CollectionView.Tabs = function(view, progress)
	local out = {}
	for i, p in ipairs(CollectionView.Pages) do
		local seen, total = Roguelike.Collection.Count(progress, p.kind)
		out[i] = { name = p.name, seen = seen, total = total, current = i == view.page }
	end
	return out
end

-- "31 of 58 seen"
CollectionView.Heading = function(progress)
	local seen, total = Roguelike.Collection.Count(progress)
	return ("%d of %d seen"):format(seen, total)
end

local attack_name = function(kind)
	if kind == "Speed" then return "Speed change" end
	if kind == "Perspective" then return "Tilted view" end
	local a = Roguelike.BossFight.Attacks[kind]
	return a and a.name or kind
end

-- The panel for the highlighted tile: { label, name, text, stats, hint,
-- color, seen }. lifebar words hearts for Gauge or Battery.
CollectionView.Detail = function(view, progress, lifebar)
	lifebar = lifebar or "gauge"
	local c = Roguelike.Collection.Of(progress)
	local kind = kind_of(view)
	local tile = CollectionView.Tiles(view, progress)[view.index]
	local id = tile.id
	local d = { seen = tile.seen, name = tile.name, color = tile.color }

	if kind == "powerups" then
		local p = Roguelike.Powerups.Get(id)
		local by = unlocked_by(id)
		if not tile.seen then
			d.label = tile.locked and "LOCKED" or "NOT SEEN YET"
			d.text = tile.locked and by and ("Earn the " .. by.name .. " achievement to add it to your shops and rewards.")
				or "Shops, rewards and events offer power-ups. It'll show here once one does."
			return d
		end
		d.label = p.rarity:upper() .. " " .. DOT .. " " .. Roguelike.Themes.Get(p.theme).name
		d.text = Roguelike.Powerups.Text(id, lifebar)
		local taken, wins = c.taken[id] or 0, c.wins[id] or 0
		d.stats = taken > 0 and ("Taken in " .. plural(taken, "run") .. (wins > 0 and (" " .. DOT .. " won " .. plural(wins, "time")) or ""))
			or "Seen, not taken yet."
		if tile.locked and by then d.hint = "Locked in normal runs until you earn " .. by.name .. "." end
		return d
	end

	if kind == "bosses" then
		local b = Roguelike.Curses.BossById[id]
		if not tile.seen then
			d.label = "NOT MET YET"
			d.text = b.final and "Only ever the final boss of a run." or "Bosses wait at the end of each stretch of the map."
			return d
		end
		local twist = Roguelike.Curses.TwistFor(id)
		d.label = b.final and "FINAL BOSS" or "BOSS"
		d.text = b.personality .. ". Twist: " .. twist.name .. ", " .. Roguelike.Curses.Text(twist, lifebar):gsub("^%u", string.lower)
		local names = {}
		for _, a in ipairs(b.attacks) do names[#names + 1] = attack_name(a) end
		d.hint = "Attacks: " .. table.concat(names, ", ") .. "."
		local met, beaten, kos = c.met[id] or 0, c.beaten[id] or 0, c.knockouts and c.knockouts[id] or 0
		d.stats = met > 0 and ("Met " .. plural(met, "time") .. " " .. DOT .. " beaten " .. plural(beaten, "time")
			.. (kos > 0 and (" " .. DOT .. " " .. kos .. " K.O.") or ""))
			or "Met in the run you're playing."
		return d
	end

	if kind == "events" then
		local e = Roguelike.Events.Get(id)
		if not tile.seen then
			d.label = "NOT FOUND YET"
			d.text = "Step on a ? beside a shop to find events."
			return d
		end
		d.label = "EVENT"
		d.text = e.about
		d.hint = e.flavor
		local n = c.visited[id] or 0
		d.stats = n > 0 and ("Found in " .. plural(n, "run")) or "Found in the run you're playing."
		return d
	end

	local cu = Roguelike.Curses.Get(id)
	if not tile.seen then
		d.label = "NOT SUFFERED YET"
		d.text = "Hard songs, elites, shop deals and the Cursed Shrine can curse you."
		return d
	end
	d.label = "CURSE " .. DOT .. " " .. (cu.duration == "boss" and "UNTIL THE BOSS" or (cu.duration .. " SONGS"))
	d.text = Roguelike.Curses.Text(cu, lifebar)
	local n = c.cursed[id] or 0
	d.stats = n > 0 and ("Cursed in " .. plural(n, "run")) or "Cursed in the run you're playing."
	return d
end

-- button: "Up", "Down", "Left", "Right", "Start" or "Back". Start turns
-- to the next page (back to the first after the last). Returns
-- { go = "back" } or nil.
CollectionView.Input = function(view, button)
	local n = #Roguelike.Collection.Entries(kind_of(view))
	local cols = CollectionView.Columns
	if button == "Left" then
		view.index = max(1, view.index - 1)
	elseif button == "Right" then
		view.index = min(n, view.index + 1)
	elseif button == "Up" then
		if view.index > cols then view.index = view.index - cols end
	elseif button == "Down" then
		if view.index + cols <= n then view.index = view.index + cols
		elseif view.index <= n - (n - 1) % cols - 1 then view.index = n end
	elseif button == "Start" then
		view.page = view.page % #CollectionView.Pages + 1
		view.index = min(view.index, #Roguelike.Collection.Entries(kind_of(view)))
	elseif button == "Back" then
		return { go = "back" }
	end
	return nil
end

Roguelike.CollectionView = CollectionView
return CollectionView
