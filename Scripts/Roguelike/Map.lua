-- -----------------------------------------------------------------------
-- Roguelike: map generation
--
-- The whole map is made when the run starts, from the seed's map stream, so
-- everyone on a seed gets the same map and the same songs.
--
-- A run is a chain of stretches, each ending in a boss. Stages count songs
-- only, so every path through a stretch passes the same number of song
-- nodes. Song columns alternate with a shop, so every song is followed by
-- the shop, and the boss comes last. Standard's stretches are:
--
--   song  SHOP  song  SHOP  song  SHOP  MINI BOSS (stage 4)
--   song  SHOP  song  SHOP  MINI BOSS (stage 7)
--   song  SHOP  song  SHOP  BOSS (stage 10)
--
-- The longest stretch is 7 columns, what the map screen shows at once.
--
-- Song columns hold 2 or 3 nodes, placed on 5 rows (3 nodes use rows 1, 3,
-- 5; 2 nodes use rows 2, 4). A shop or a boss is one node on row 3. Each
-- node links to the nodes beside it in the next column, so every song
-- leads to the shop, and the shop to every song after it.
--
-- Some shop columns also hold a rest stop or an event (Map.SideChance):
-- the shop on row 2 and the other on row 4, so the player picks one. An
-- event (Events.lua) is a small scene with a few choices; each event node
-- gets one of the ten events from the "map/events" stream, so a run never
-- meets the same one twice. A rest stop
-- has no song: it heals or gives a level-up reward (Rewards.lua).
--
-- Random encounters (Map.Encounters, Standard only): a few song nodes
-- hide one of those events in node.encounter, drawn after the event
-- nodes' so no event comes twice. Which songs comes from its own
-- "map/encounters" stream, so the rest of a seed's map is unchanged.
--
-- Songs only has no shops, so songs link straight to songs. There every
-- song column holds 3 songs (Hard, Normal, Easy), or 4 (Hard, Normal,
-- Normal, Easy, on rows 6 to 9, spaced for four) when the pool has
-- plenty of songs (Map.FourSongs), and every song links to every song of
-- the next column: each choice offers all of them.
--
-- The band stays the same all run, and nothing goes above its top meter:
-- every boss and mini boss plays a chart at the top (or the nearest meter
-- below it the pool has), and no song is harder than the bosses.
--
-- Each stage has a level, rising through the band, and its songs are
-- labeled by difficulty around it, harder ones higher up:
--   3 songs: Hard (level + 1), Normal (level), Easy (level - 1)
--   2 songs: Normal and Easy, or Hard and Normal
-- Levels run from the band's floor to one below its top, so Hard reaches
-- the top and Easy can sit one below the floor. An elite takes the top
-- place, one meter above Hard but never above the band's top. Harder
-- labels pay a bigger bonus (Payout.TierBonusPercent). When the pool has
-- no chart at a meter and a nearby one is used, the label follows the
-- chart's real meter, so a label always tells the truth.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Map = {}

Map.EliteChance = 0.2
Map.CrossChance = 0.3   -- chance of an extra diagonal link
-- chance that a shop column also offers a rest stop or an event beside
-- the shop (never the shop before the boss, where Second Wind happens),
-- and the share of those that are events
Map.SideChance = 0.5
Map.EventShare = 0.5
-- random encounters: songs per run, by mode, that hide an event, opened
-- once the song is cleared (never the run's first song, an elite or the
-- song before a boss)
Map.Encounters = { standard = 2, long = 3, endless = 2 }  -- Endless: per cycle

local floor, max, min, abs = math.floor, math.max, math.min, math.abs

local ROWS = { [1] = { 3 }, [2] = { 2, 4 }, [3] = { 1, 3, 5 }, [4] = { 6, 7, 8, 9 } }

-- Difficulty labels, and how far each sits from the stage's level.
Map.TierOffsets = { easy = -1, normal = 0, hard = 1, elite = 2 }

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
-- Stage levels shift up through the run.
--
-- A stage's level is drawn from its stretch's band, weighted by how far
-- through the run it is (progress 0 on stage 1, 1 on the last stage).
-- The weights peak at the meter that far up the band and fall off on
-- either side, so the lowest meter is common early and rare late. For a
-- 3-meter band: about 65/22/13% on stage 1, 20/60/20% halfway, and
-- 13/22/65% on the last stage.

Map.LevelWeights = function(width, progress)
	local k = width - 1
	local x = k * math.max(0, math.min(1, progress))
	local weights = {}
	for i = 0, k do weights[#weights + 1] = 1 / (1 + 2 * abs(i - x)) end
	return weights
end

Map.DrawLevel = function(stream, floor_, ceiling, progress)
	return floor_ + stream:Weighted(Map.LevelWeights(ceiling - floor_ + 1, progress)) - 1
end

-- -----------------------------------------------------------------------
-- layout of one stretch

-- offer: songs only, the songs per column (3 or 4); for a setlist, a
-- function of the stretch's song j giving its stage's choices; nil for a
-- full run
local make_columns = function(stream, stretch, elites, first_of_run, no_shops, offer)
	local cols = {}
	for j = 1, stretch.songs do
		local n = (type(offer) == "function" and offer(j)) or offer or stream:Int(2, 3)
		local col = { kind = "song", nodes = {} }
		local tiers
		if n == 4 then tiers = { "hard", "normal", "normal", "easy" }
		elseif n == 3 then tiers = { "hard", "normal", "easy" }
		elseif stream:Chance(0.5) then tiers = { "hard", "normal" }
		else tiers = { "normal", "easy" } end
		-- an elite takes the top place
		if elites and not (first_of_run and j == 1) and stream:Chance(Map.EliteChance * n) then
			tiers[1] = "elite"
		end
		for i = 1, n do
			col.nodes[i] = { kind = tiers[i] == "elite" and "elite" or "song", tier = tiers[i],
				row = ROWS[n][i], songIndex = j }
		end
		cols[#cols + 1] = col

		if not no_shops then
			if j < stretch.songs and stream:Chance(Map.SideChance) then
				local side = stream:Chance(Map.EventShare) and "event" or "rest"
				cols[#cols + 1] = { kind = "shop", nodes = { { kind = "shop", row = 2 }, { kind = side, row = 4 } } }
			else
				cols[#cols + 1] = { kind = "shop", nodes = { { kind = "shop", row = 3 } } }
			end
		end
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

-- Every node links to every node of the next column.
local link_all = function(a, b)
	local out = {}
	for i = 1, #a.nodes do
		out[i] = {}
		for k = 1, #b.nodes do out[i][k] = k end
	end
	return out
end

-- -----------------------------------------------------------------------
-- songs

-- Songs only offers 4 songs a stage when the pool holds at least this many
-- times the different songs a 4-song map uses (Map.SongsNeeded), so each
-- stage can still find songs near its level; otherwise 3.
Map.FourSongsMargin = 1.5

-- Different songs a songs-only map uses with offer songs a stage.
Map.SongsNeeded = function(mode, offer)
	local n = 0
	for _, st in ipairs(Map.Stretches(mode)) do n = n + st.songs * offer + 1 end
	return n
end

-- True if a songs-only run can offer 4 songs a stage: the pool's different
-- songs with a chart from one below the band to its top cover
-- Map.SongsNeeded with room to spare.
Map.FourSongs = function(pool, mode, floor_, top)
	local seen, n = {}, 0
	for _, song in ipairs(pool) do
		if song.meter >= floor_ - 1 and song.meter <= top then
			local key = Map.SongKey(song)
			if not seen[key] then seen[key] = true; n = n + 1 end
		end
	end
	return n >= Map.SongsNeeded(mode, 4) * Map.FourSongsMargin
end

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

-- The label a song's meter earns at a stage's level.
Map.TierOf = function(meter, level)
	if meter < level then return "easy" end
	if meter > level then return "hard" end
	return "normal"
end

-- The meters to try for a song, best first: the meter, then 1 below,
-- 1 above, 2 below, and so on to 3 away. Meters above ceiling (when
-- given) come last, so a song only goes above the band when nothing
-- nearby is left.
Map.NearOrder = function(meter, ceiling)
	local order, above = { meter }, {}
	for d = 1, 3 do
		order[#order + 1] = meter - d
		if ceiling and meter + d > ceiling then above[#above + 1] = meter + d
		else order[#order + 1] = meter + d end
	end
	for _, m in ipairs(above) do order[#order + 1] = m end
	return order
end

-- The meters to try for a boss or mini boss: the top of the band and
-- down through it, then below it, and above it only as a last resort. A
-- folder with a single chart at the top (an old DDR pack's one 10) gives
-- it to one boss, and the next boss gets the meter below, not a song from
-- above the band.
Map.BossOrder = function(floor_, ceiling)
	local order = {}
	for m = ceiling, floor_, -1 do order[#order + 1] = m end
	for d = 1, 3 do order[#order + 1] = floor_ - d end
	for d = 1, 3 do order[#order + 1] = ceiling + d end
	return order
end

-- A song not in used (keyed by Map.SongKey) at the first meter of order
-- that has one; order is the meters to try, best first (NearOrder when
-- nil). Returns a copy of the pool record, or nil.
Map.PickSong = function(stream, pool, meter, used, order)
	for _, m in ipairs(order or Map.NearOrder(meter)) do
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
	return nil
end

-- -----------------------------------------------------------------------
-- Make the map.
--   options.seed        the run's seed
--   options.mode        "quick", "standard", "long" or "endless"
--   options.band        { floor = , ceiling = } at the start of the run
--   options.songs       the song pool: list of { id, meter, title, ... }
--   options.elites      true once elites are unlocked
--   options.bosses      optional list of boss character ids
--   options.noShops     true for songs only: songs link straight to songs
--
-- Returns:
--   nodes[id]   { id, kind, column, row, stretch, stage, meter, song,
--                 tier, level (songs: the stage's level), boss,
--                 next = { ids } }
--   columns[c]  list of node ids, left to right across the whole run
--   start       ids of the first column
--   stretches   { band = { floor, ceiling }, firstColumn, bossColumn, boss, bossStage }
--   missing     number of song nodes the pool couldn't fill
-- Endless maps also have endless = true, cycles (how many are built) and
-- gen (what Map.AddCycle needs besides the seed, mode, band and songs);
-- their nodes have cycle, and bosses after the first cycle growth and
-- sometimes twist2 (see Map.AddCycle).

-- Endless: how bosses grow. A boss in cycle k has growth k - 1 (at most
-- Map.GrowthMax); from growth 1 a final boss gets a second twist, and from
-- growth 2 a mini boss does too (BossFight.Plan adds HP and attacks).
-- The bosses of Beta 0.1 that can be a mini boss or a final. They're
-- shuffled with the map's own stream, as before; bosses added since are
-- slotted into that order from their own stream, so a seed's map and
-- songs stay the same as more bosses arrive.
Map.ClassicBosses = { Ghost = true, Tornado = true, DJRewind = true, Perfectionist = true,
	MirrorTwins = true, CaptainSwell = true, Jester = true }

Map.GrowthMax = 4
Map.TwistFrom = { boss = 1, miniboss = 2 }

local add_cycle

-- A setlist (options.setlist, stages in order, each { id, ... }): every
-- stage offers the next stage's charts to choose from (up to 4), bosses
-- included (a boss plays its stage's first chart); past the list's end it
-- starts again from the top. Charts the pool doesn't have are skipped, and
-- so is a stage left with none. No elites; shops, rests, events and
-- encounters are as usual.
Map.Generate = function(options)
	local map = { nodes = {}, columns = {}, stretches = {}, missing = 0 }
	if options.setlist then map.setlist = true end
	if Roguelike.RunState.Modes[options.mode].endless then
		map.endless = true
		map.cycles = 0
		map.gen = { elites = options.elites or nil, bosses = options.bosses, noShops = options.noShops or nil,
			setlist = options.setlist }
	end
	add_cycle(map, options)
	return map
end

-- Endless: build the next cycle (a mini boss, a mini boss and a final
-- boss) onto the map, the last final boss leading into it. options: seed,
-- mode, band and songs (the pool); the rest comes from map.gen. A cycle
-- avoids the songs of the one before it, and repeats older ones only when
-- the pool runs short.
Map.AddCycle = function(map, options)
	assert(map.endless, "Map.AddCycle: only Endless maps grow")
	local o = { seed = options.seed, mode = options.mode, band = options.band, songs = options.songs or {} }
	for k, v in pairs(map.gen) do o[k] = v end
	add_cycle(map, o)
	return map
end

-- A second twist for an Endless boss: any but its own, never a second
-- turn or a second change of rate.
local extra_twist = function(stream, own)
	local Curses = Roguelike.Curses
	local ids = {}
	for id in pairs(Curses.Twists) do ids[#ids + 1] = id end
	table.sort(ids)
	local list = {}
	for _, id in ipairs(ids) do
		local t = Curses.Twists[id]
		if not (own and (id == own.id or (own.turn and t.turn) or (own.rate and t.rate))) then list[#list + 1] = id end
	end
	return #list > 0 and stream:Pick(list) or nil
end

-- A setlist as stages: { { id, ... }, ... }, a copy, at most
-- SongLists.MaxChoices charts a stage. A stage given as one id (a run
-- saved before stages had choices) is a stage of one.
Map.SetlistStages = function(setlist)
	local max_choices = Roguelike.SongLists and Roguelike.SongLists.MaxChoices or 4
	local out = {}
	for _, stage in ipairs(setlist or {}) do
		local copy = {}
		for _, id in ipairs(type(stage) == "table" and stage or { stage }) do
			if #copy < max_choices then copy[#copy + 1] = id end
		end
		if #copy > 0 then out[#out + 1] = copy end
	end
	return out
end

add_cycle = function(map, options)
	local Random = Roguelike.Random
	local cycle = (map.cycles or 0) + 1
	if map.endless then map.cycles = cycle end
	-- the first cycle uses the plain stream names, so Quick and Standard
	-- maps are what they always were
	local suffix = cycle == 1 and "" or (" " .. cycle)
	local stream = Random.Wrap(Random.NewState(options.seed, "map" .. suffix))
	local pool = sorted_pool(options.songs)
	local used = {}
	-- Endless: songs of the cycle before are avoided too, when it can be
	local cycle_used, avoid = {}, false
	if cycle > 1 then
		avoid = true
		for _, node in pairs(map.nodes) do
			if node.cycle == cycle - 1 and node.song then used[Map.SongKey(node.song)] = true end
		end
	end
	local first_new_column = #map.columns + 1
	local stage_offset = (cycle - 1) * Roguelike.RunState.Modes[options.mode].stages
	-- bosses: mini bosses and most finals come from a shuffle of the ones
	-- that can be either; a final may instead be one of the final-only
	-- bosses, drawn from its own stream so the rest of the map is the same
	local boss_order, final_pick
	if options.bosses and #options.bosses > 0 then
		local either, finals = {}, {}
		for _, id in ipairs(options.bosses) do
			local b = Roguelike.Curses.BossById[id]
			if b and b.final then finals[#finals + 1] = id else either[#either + 1] = id end
		end
		if #either == 0 then either, finals = finals, {} end
		local classic, added = {}, {}
		for _, id in ipairs(either) do
			if Map.ClassicBosses[id] then classic[#classic + 1] = id else added[#added + 1] = id end
		end
		boss_order = stream:Shuffle(classic)
		if #added > 0 then
			local astream = Random.Wrap(Random.NewState(options.seed, "map/added bosses" .. suffix))
			for _, id in ipairs(added) do table.insert(boss_order, astream:Int(1, #boss_order + 1), id) end
		end
		if #finals > 0 then
			local fstream = Random.Wrap(Random.NewState(options.seed, "map/final boss" .. suffix))
			local pick = fstream:Pick(options.bosses)
			if Roguelike.Curses.BossById[pick] and Roguelike.Curses.BossById[pick].final then final_pick = pick end
		end
		-- a final boss the player picked: it's the final, and the mini
		-- bosses come from the rest (the draws above still happen, so the
		-- songs and the rest of the map stay the same as without it)
		if cycle == 1 and options.finalBoss and Roguelike.Curses.BossById[options.finalBoss] then
			final_pick = options.finalBoss
			local rest = {}
			for _, id in ipairs(boss_order) do
				if id ~= options.finalBoss then rest[#rest + 1] = id end
			end
			if #rest > 0 then boss_order = rest end
		end
	end
	-- the band stays the same all run; stage levels stop one below its
	-- top, so Hard songs reach the top and nothing goes past it
	local bf, bc = options.band.floor, options.band.ceiling
	local top_level = max(bf, bc - 1)
	local total_stages = Roguelike.RunState.Modes[options.mode].stages
	-- ids of the previous column, to link from (Endless: the last final boss)
	local prev_last = cycle > 1 and map.columns[#map.columns] or nil
	local twist_stream = map.endless and cycle > 1 and Random.Wrap(Random.NewState(options.seed, "map/twists" .. suffix))
	local growth = min(cycle - 1, Map.GrowthMax)
	-- songs only: 3 songs a stage, or 4 with plenty of songs
	local offer = nil
	if options.noShops then
		offer = Map.FourSongs(pool, options.mode, bf, bc) and 4 or 3
	end
	map.offer = offer
	-- a setlist: each stage offers its stage's charts, never an elite
	local setlist = options.setlist and Map.SetlistStages(options.setlist)
	local stage_songs = nil
	if setlist then
		local by_id = {}
		for _, song in ipairs(pool) do by_id[song.id] = song end
		stage_songs = {}
		for _, stage in ipairs(setlist) do
			local found = {}
			for _, id in ipairs(stage) do
				if by_id[id] then found[#found + 1] = by_id[id] end
			end
			if #found > 0 then stage_songs[#stage_songs + 1] = found end
		end
	end
	-- the songs a setlist's stage offers, or nil if none are installed
	local stage_entry = function(stage)
		return stage_songs and #stage_songs > 0 and stage_songs[(stage - 1) % #stage_songs + 1] or nil
	end
	local elites = options.elites and not setlist

	for _, base in ipairs(Map.Stretches(options.mode)) do
		local s = #map.stretches + 1
		local stretch = { songs = base.songs, boss = base.boss,
			firstStage = base.firstStage + stage_offset, bossStage = base.bossStage + stage_offset }
		local col_offer = offer
		if setlist then
			col_offer = function(j)
				local entry = stage_entry(stretch.firstStage + j - 1)
				return entry and #entry or 1
			end
		end
		local cols = make_columns(stream, stretch, elites, s == 1, options.noShops, col_offer)
		local links = {}
		for c = 1, #cols - 1 do
			-- every node leads to every node of the next column, so every
			-- song (and a rest stop or event beside a shop) is always a
			-- choice. The usual links are still drawn first and thrown away,
			-- so a seed's random draws, and its songs, stay the same.
			if not col_offer then link(stream, cols[c], cols[c + 1]) end
			links[c] = link_all(cols[c], cols[c + 1])
		end

		local first_column = #map.columns + 1
		local ids_by_col = {}

		for c, col in ipairs(cols) do
			local column = first_column + c - 1
			ids_by_col[c] = {}
			-- every song of a stage shares its level
			local level = nil
			if col.kind == "song" then
				local stage = stretch.firstStage + col.nodes[1].songIndex - 1
				level = Map.DrawLevel(stream, bf, top_level, (stage - stage_offset - 1) / max(1, total_stages - 1))
			end
			for i, node in ipairs(col.nodes) do
				local id = s .. "-" .. c .. "-" .. node.row
				node.id = id
				node.column = column
				node.stretch = s
				node.next = {}
				if map.endless then node.cycle = cycle end
				if node.kind == "song" or node.kind == "elite" then
					node.stage = stretch.firstStage + node.songIndex - 1
					-- the label sets the meter around the stage's level
					node.level = level
					-- elites stay one below the top, which is the bosses'
					-- (unless the band is one meter wide)
					local top = node.tier == "elite" and max(bf, bc - 1) or bc
					node.meter = min(node.level + Map.TierOffsets[node.tier], top)
				elseif node.kind == "miniboss" or node.kind == "boss" then
					node.tier = node.kind
					node.stage = stretch.bossStage
					node.meter = bc
					if boss_order then
						node.boss = boss_order[((#map.stretches) % #boss_order) + 1]
						if node.kind == "boss" and final_pick then node.boss = final_pick end
					end
					-- Endless: later bosses grow, and some get a second twist
					if map.endless and growth > 0 then
						node.growth = growth
						if node.boss and twist_stream and growth >= Map.TwistFrom[node.kind] then
							node.twist2 = extra_twist(twist_stream, Roguelike.Curses.TwistFor(node.boss))
						end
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
			band = { bf, bc },
			firstColumn = first_column,
			bossColumn = first_column + #cols - 1,
			boss = ids_by_col[#cols][1],
			bossStage = stretch.bossStage,
		}
	end

	-- the columns this cycle added (all of them, but in Endless)
	local new_columns = {}
	for c = first_new_column, #map.columns do new_columns[#new_columns + 1] = map.columns[c] end

	-- events: the ten in a shuffled order, one per event node left to right
	local event_order = nil
	local event_key = "map/events" .. suffix
	for _, ids in ipairs(new_columns) do
		for _, id in ipairs(ids) do
			local node = map.nodes[id]
			if node.kind == "event" then
				event_order = event_order or Random.Wrap(Random.NewState(options.seed, event_key)):Shuffle(Roguelike.Events.Ids)
				node.event = table.remove(event_order, 1)
				if #event_order == 0 then event_order = nil end
			end
		end
	end

	-- random encounters: one song in each of a few song columns (not the
	-- run's first, nor the one before a boss) hides the next event
	local want = (not options.noShops and Map.Encounters[options.mode]) or 0
	if want > 0 then
		local enc = Random.Wrap(Random.NewState(options.seed, "map/encounters" .. suffix))
		local candidates = {}
		for _, ids in ipairs(new_columns) do
			local songs = {}
			for _, id in ipairs(ids) do
				local node = map.nodes[id]
				if node.kind == "song" and node.stage > 1 and node.stage ~= map.stretches[node.stretch].bossStage - 1 then
					songs[#songs + 1] = id
				end
			end
			if #songs > 0 then candidates[#candidates + 1] = songs end
		end
		candidates = enc:Shuffle(candidates)
		for i = 1, math.min(want, #candidates) do
			local node = map.nodes[enc:Pick(candidates[i])]
			event_order = event_order or Random.Wrap(Random.NewState(options.seed, event_key)):Shuffle(Roguelike.Events.Ids)
			node.encounter = table.remove(event_order, 1)
			if #event_order == 0 then event_order = nil end
		end
	end

	-- songs: bosses first, so a folder's few hardest charts go to them and
	-- not to the Hard songs before them; then column by column, so
	-- earlier columns get first pick
	local order_ids = {}
	for pass = 1, 2 do
		for _, ids in ipairs(new_columns) do
			for _, id in ipairs(ids) do
				local boss = Map.IsBoss(map.nodes[id])
				if (pass == 1) == boss then order_ids[#order_ids + 1] = id end
			end
		end
	end
	if setlist then
		-- each stage's charts, in the list's order down the column. A
		-- stage's charts are rated against each other: below its middle
		-- meter Easy, above it Hard, a stage of one Normal
		for _, ids in ipairs(new_columns) do
			local meters = {}
			for i, id in ipairs(ids) do
				local node = map.nodes[id]
				local entry = node.meter and stage_entry(node.stage)
				if node.meter then
					node.song = entry and (Map.IsBoss(node) and entry[1] or entry[i]) or nil
					if node.song then
						node.meter = node.song.meter
						if node.kind == "song" then meters[#meters + 1] = node.meter end
					else
						map.missing = map.missing + 1
					end
				end
			end
			if #meters > 0 then
				table.sort(meters)
				local middle = meters[math.ceil(#meters / 2)]
				for _, id in ipairs(ids) do
					local node = map.nodes[id]
					if node.kind == "song" and node.song then node.tier = Map.TierOf(node.meter, middle) end
				end
			end
		end
	end
	if not setlist then
		for _, id in ipairs(order_ids) do
			local node = map.nodes[id]
			if node.meter then
				local order = Map.IsBoss(node) and Map.BossOrder(bf, bc) or Map.NearOrder(node.meter, bc)
				if not avoid then
					node.song = Map.PickSong(stream, pool, node.meter, used, order)
				else
					-- Endless: the meter matters more than a new song. At each
					-- meter, best first: a song not played lately, else one
					-- from the cycle before, else any not in this cycle
					for _, m in ipairs(order or Map.NearOrder(node.meter, bc)) do
						for _, set in ipairs({ used, cycle_used }) do
							node.song = node.song or Map.PickSong(stream, pool, m, set, { m })
						end
						if node.song then break end
					end
				end
				if node.song then
					used[Map.SongKey(node.song)] = true
					cycle_used[Map.SongKey(node.song)] = true
					node.meter = node.song.meter
					if node.kind == "song" then node.tier = Map.TierOf(node.meter, node.level) end
				else
					map.missing = map.missing + 1
				end
			end
		end
	end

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
-- Endless runs have none: they go on until the hearts run out.
Map.IsFinalBoss = function(map, node)
	if map.endless then return false end
	return node.id == map.stretches[#map.stretches].boss
end

Roguelike.Map = Map
return Map
