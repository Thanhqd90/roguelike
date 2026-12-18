-- -----------------------------------------------------------------------
-- Roguelike: map generation
--
-- The whole map is made when the run starts, from the seed's map stream, so
-- everyone on a seed gets the same map and the same songs.
--
-- A run is a chain of stretches, each ending in a boss. Stages count songs
-- only, so every path through a stretch passes the same number of song
-- nodes: song columns alternate with service columns (shops and rest
-- stops), and the boss comes last. Standard's stretches are:
--
--   song  service  song  service  MINI BOSS (stage 3)
--   song  service  song  service  BOSS (stage 6)
--
-- Columns hold 2 or 3 nodes, placed on 5 rows (3 nodes use rows 1, 3, 5;
-- 2 nodes use rows 2, 4; a boss uses row 3), and each node links to the
-- nodes beside it in the next column. Every path to a boss has a shop, and
-- every path to a big boss has a rest stop too.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Map = {}

Map.EliteChance = 0.2
Map.CrossChance = 0.3   -- chance of an extra diagonal link
Map.Tries = 30          -- layouts tried per stretch before the safe one

local floor, max, min, abs = math.floor, math.max, math.min, math.abs

local ROWS = { [1] = { 3 }, [2] = { 2, 4 }, [3] = { 1, 3, 5 } }

-- -----------------------------------------------------------------------
-- Stretches from the mode: { songs = n, firstStage = s, boss = "mini" or "boss" }

Map.Stretches = function(mode)
	local m = Roguelike.RunState.Modes[mode]
	assert(m, "Map: unknown mode '" .. tostring(mode) .. "'")
	local out, first = {}, 1
	for stage = 1, m.stages do
		if m.bosses[stage] then
			out[#out + 1] = { songs = stage - first, firstStage = first, bossStage = stage, boss = m.bosses[stage] }
			first = stage + 1
		end
	end
	return out
end

-- -----------------------------------------------------------------------
-- layout of one stretch

local make_columns = function(stream, stretch, elites, first_of_run)
	local cols = {}
	for j = 1, stretch.songs do
		local n = stream:Int(2, 3)
		local col = { kind = "song", nodes = {} }
		local elite_at = nil
		if elites and not (first_of_run and j == 1) and stream:Chance(Map.EliteChance * n) then
			elite_at = stream:Int(1, n)
		end
		for i = 1, n do
			col.nodes[i] = { kind = (i == elite_at) and "elite" or "song", row = ROWS[n][i], songIndex = j }
		end
		cols[#cols + 1] = col

		n = stream:Int(2, 3)
		col = { kind = "service", nodes = {} }
		for i = 1, n do
			col.nodes[i] = { kind = stream:Chance(0.5) and "shop" or "rest", row = ROWS[n][i] }
		end
		cols[#cols + 1] = col
	end
	cols[#cols + 1] = { kind = "boss", nodes = { { kind = stretch.boss == "mini" and "miniboss" or "boss", row = 3 } } }
	return cols
end

-- Links from column a to column b, as lists of indexes into b.
local link = function(stream, a, b)
	local out, has_in = {}, {}
	for i, from in ipairs(a.nodes) do
		out[i] = {}
		for k, to in ipairs(b.nodes) do
			local d = abs(from.row - to.row)
			if d <= 1 or (d == 2 and stream:Chance(Map.CrossChance)) then
				out[i][#out[i] + 1] = k
				has_in[k] = true
			end
		end
	end
	-- every node needs a way out and a way in: link the nearest
	local nearest = function(row, nodes)
		local best, best_d
		for k, node in ipairs(nodes) do
			local d = abs(node.row - row)
			if not best or d < best_d then best, best_d = k, d end
		end
		return best
	end
	for i, from in ipairs(a.nodes) do
		if #out[i] == 0 then
			local k = nearest(from.row, b.nodes)
			out[i][1] = k
			has_in[k] = true
		end
	end
	for k, to in ipairs(b.nodes) do
		if not has_in[k] then
			local i = nearest(to.row, a.nodes)
			out[i][#out[i] + 1] = k
			table.sort(out[i])
		end
	end
	return out
end

-- Does every path through these columns pass a shop (and a rest stop)?
local paths_ok = function(cols, links, need_rest)
	-- walk forward, tracking for each node whether every path to it has
	-- seen a shop / a rest stop
	local shop, rest = {}, {}
	for i, node in ipairs(cols[1].nodes) do
		shop[i] = node.kind == "shop"
		rest[i] = node.kind == "rest"
	end
	for c = 2, #cols do
		local s, r = {}, {}
		for k in ipairs(cols[c].nodes) do s[k], r[k] = true, true end
		for i in ipairs(cols[c - 1].nodes) do
			for _, k in ipairs(links[c - 1][i]) do
				s[k] = s[k] and shop[i]
				r[k] = r[k] and rest[i]
			end
		end
		for k, node in ipairs(cols[c].nodes) do
			s[k] = s[k] or node.kind == "shop"
			r[k] = r[k] or node.kind == "rest"
		end
		shop, rest = s, r
	end
	-- the last column is the boss
	return shop[1] and (rest[1] or not need_rest)
end

-- The safe layout, if random ones keep failing: the first service column is
-- all shops and, before a big boss, the last is all rest stops.
local make_safe = function(cols, need_rest)
	local services = {}
	for _, col in ipairs(cols) do
		if col.kind == "service" then services[#services + 1] = col end
	end
	for _, node in ipairs(services[1].nodes) do node.kind = "shop" end
	if need_rest then
		assert(#services >= 2, "Map: a stretch before a big boss needs 2 service columns")
		for _, node in ipairs(services[#services].nodes) do node.kind = "rest" end
	end
end

-- -----------------------------------------------------------------------
-- songs

-- Sort the pool so the draw doesn't depend on the order it was found in.
local sorted_pool = function(pool)
	local t = {}
	for i, song in ipairs(pool) do
		assert(song.id ~= nil and song.meter, "Map: every song needs an id and a meter")
		t[i] = song
	end
	table.sort(t, function(a, b) return tostring(a.id) < tostring(b.id) end)
	return t
end

-- Pool records are charts. Charts of one song share song.group, so a song
-- is never offered twice in a run, whatever its charts' meters.
Map.SongKey = function(song)
	return song.group or song.id
end

-- A song at this meter not in used (keyed by Map.SongKey), or the nearest
-- meter that has one (lower first). Returns a copy of the pool record, or
-- nil.
Map.PickSong = function(stream, pool, meter, used)
	for d = 0, 3 do
		for _, m in ipairs(d == 0 and { meter } or { meter - d, meter + d }) do
			local list = {}
			for _, song in ipairs(pool) do
				if song.meter == m and not used[Map.SongKey(song)] then list[#list + 1] = song end
			end
			if #list > 0 then
				local song = stream:Pick(list)
				used[Map.SongKey(song)] = true
				local copy = {}
				for k, v in pairs(song) do copy[k] = v end
				return copy
			end
		end
	end
	return nil
end

-- -----------------------------------------------------------------------
-- Make the map.
--   options.seed        the run's seed
--   options.mode        "quick" or "standard"
--   options.band        { floor = , ceiling = } at the start of the run
--   options.songs       the song pool: list of { id, meter, title, ... }
--   options.elites      true once elites are unlocked
--   options.bosses      optional list of boss character ids
--
-- Returns:
--   nodes[id]   { id, kind, column, row, stretch, stage, meter, song,
--                 boss, next = { ids } }
--   columns[c]  list of node ids, left to right across the whole run
--   start       ids of the first column
--   stretches   { firstColumn, bossColumn, boss, bossStage }
--   missing     number of song nodes the pool couldn't fill

Map.Generate = function(options)
	local Random = Roguelike.Random
	local stream = Random.Wrap(Random.NewState(options.seed, "map"))
	local pool = sorted_pool(options.songs)
	local used = {}

	local map = { nodes = {}, columns = {}, stretches = {}, missing = 0 }
	local boss_order = options.bosses and #options.bosses > 0 and stream:Shuffle(options.bosses) or nil
	local prev_last = nil  -- ids of the previous column, to link from

	for s, stretch in ipairs(Map.Stretches(options.mode)) do
		local need_rest = stretch.boss == "boss"
		local cols, links
		for try = 1, Map.Tries + 1 do
			cols = make_columns(stream, stretch, options.elites, s == 1)
			if try > Map.Tries then make_safe(cols, need_rest) end
			links = {}
			for c = 1, #cols - 1 do links[c] = link(stream, cols[c], cols[c + 1]) end
			if paths_ok(cols, links, need_rest) then break end
		end

		-- band for this stretch: up 1 per boss before it
		local bf, bc = options.band.floor + (s - 1), options.band.ceiling + (s - 1)
		local first_column = #map.columns + 1
		local ids_by_col = {}

		for c, col in ipairs(cols) do
			local column = first_column + c - 1
			ids_by_col[c] = {}
			for i, node in ipairs(col.nodes) do
				local id = s .. "-" .. c .. "-" .. node.row
				node.id = id
				node.column = column
				node.stretch = s
				node.next = {}
				if node.kind == "song" or node.kind == "elite" then
					node.stage = stretch.firstStage + node.songIndex - 1
					-- songs get harder through the stretch, with a little variety
					local span = max(1, stretch.songs - 1)
					local target = bf + floor((bc - bf) * (node.songIndex - 1) / span + 0.5)
					target = min(bc, target + stream:Int(0, 1))
					node.meter = node.kind == "elite" and target + 1 or target
				elseif node.kind == "miniboss" or node.kind == "boss" then
					node.stage = stretch.bossStage
					node.meter = node.kind == "boss" and bc or stream:Int(bf, bc)
					if boss_order then
						node.boss = boss_order[((#map.stretches) % #boss_order) + 1]
					end
				end
				node.songIndex = nil
				map.nodes[id] = node
				ids_by_col[c][i] = id
			end
			map.columns[column] = ids_by_col[c]
		end

		for c = 1, #cols - 1 do
			for i, targets in ipairs(links[c]) do
				local node = map.nodes[ids_by_col[c][i]]
				for _, k in ipairs(targets) do node.next[#node.next + 1] = ids_by_col[c + 1][k] end
			end
		end

		-- the previous boss leads to every node of this stretch's first column
		if prev_last then
			for _, id in ipairs(prev_last) do
				for _, to in ipairs(ids_by_col[1]) do
					local n = map.nodes[id].next
					n[#n + 1] = to
				end
			end
		else
			map.start = ids_by_col[1]
		end
		prev_last = ids_by_col[#cols]

		map.stretches[s] = {
			firstColumn = first_column,
			bossColumn = first_column + #cols - 1,
			boss = ids_by_col[#cols][1],
			bossStage = stretch.bossStage,
		}
	end

	-- songs, column by column, so earlier columns get first pick
	for _, ids in ipairs(map.columns) do
		for _, id in ipairs(ids) do
			local node = map.nodes[id]
			if node.meter then
				node.song = Map.PickSong(stream, pool, node.meter, used)
				if node.song then
					node.meter = node.song.meter
				else
					map.missing = map.missing + 1
				end
			end
		end
	end

	return map
end

-- -----------------------------------------------------------------------
-- reading the map

Map.Node = function(map, id)
	local node = map.nodes[id]
	assert(node, "Map: no node '" .. tostring(id) .. "'")
	return node
end

-- Where the player can go next from a node (or from the start, if nil).
Map.Next = function(map, id)
	if id == nil then return map.start end
	return Map.Node(map, id).next
end

Map.IsSong = function(node)
	return node.kind == "song" or node.kind == "elite" or node.kind == "miniboss" or node.kind == "boss"
end

Map.IsBoss = function(node)
	return node.kind == "miniboss" or node.kind == "boss"
end

-- -----------------------------------------------------------------------
-- What the map shows. Paths, node types, meters, bosses and their twists
-- are always shown, so players can plan a route, as in Slay the Spire.
-- Song details (title, BPM, stream, length) show only a little way ahead,
-- and Scout extends that and reveals elite modifiers.

Map.DetailColumns = 2       -- columns ahead with song details
Map.ScoutExtraColumns = 2   -- more with Scout

-- For node id, seen from the player's position (nil before the first
-- choice). Returns:
--   details        true: show title, BPM, stream and length
--   eliteModifier  true: show the elite's modifier (Scout only)
-- Nodes already passed always show their details.
Map.Visibility = function(map, position, id, scout)
	local node = Map.Node(map, id)
	local here = position and Map.Node(map, position).column or 0
	local range = Map.DetailColumns + (scout and Map.ScoutExtraColumns or 0)
	local details = node.column <= here + range
	return {
		details = details,
		eliteModifier = (details and scout and node.kind == "elite") or false,
	}
end

-- True for the run's last boss: beating it wins the run.
Map.IsFinalBoss = function(map, node)
	return node.id == map.stretches[#map.stretches].boss
end

Roguelike.Map = Map
return Map
