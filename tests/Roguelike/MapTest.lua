local T, sandbox = ...
local R = sandbox()
local Map = R.Map
local test, eq, ok = T.test, T.eq, T.ok

local POOL = T.songPool()

local generate = function(seed, mode, extra)
	local o = { seed = seed, mode = mode or "standard", band = { floor = 9, ceiling = 11 }, songs = POOL, elites = true }
	for k, v in pairs(extra or {}) do o[k] = v end
	return Map.Generate(o)
end

-- Every path from the start to the final boss, as lists of nodes.
local all_paths = function(map)
	local paths = {}
	local function walk(id, path)
		local node = map.nodes[id]
		local p = { unpack(path) }
		p[#p + 1] = node
		if #node.next == 0 then
			paths[#paths + 1] = p
		else
			for _, n in ipairs(node.next) do walk(n, p) end
		end
	end
	for _, id in ipairs(map.start) do walk(id, {}) end
	return paths
end

-- -----------------------------------------------------------------------

test("Standard: mini bosses on stages 4 and 7, the boss on stage 10", function()
	local map = generate(1)
	eq(#map.stretches, 3)
	eq(map.nodes[map.stretches[1].boss].kind, "miniboss")
	eq(map.nodes[map.stretches[1].boss].stage, 4)
	eq(map.nodes[map.stretches[2].boss].kind, "miniboss")
	eq(map.nodes[map.stretches[2].boss].stage, 7)
	eq(map.nodes[map.stretches[3].boss].kind, "boss")
	eq(map.nodes[map.stretches[3].boss].stage, 10)
	ok(Map.IsFinalBoss(map, map.nodes[map.stretches[3].boss]))
	ok(not Map.IsFinalBoss(map, map.nodes[map.stretches[2].boss]))
end)

test("Quick: a mini boss on stage 3, the boss on stage 5", function()
	local map = generate(1, "quick")
	eq(#map.stretches, 2)
	eq(map.nodes[map.stretches[1].boss].kind, "miniboss")
	eq(map.nodes[map.stretches[1].boss].stage, 3)
	eq(map.nodes[map.stretches[2].boss].kind, "boss")
	eq(map.nodes[map.stretches[2].boss].stage, 5)
end)

test("Long: mini bosses on stages 4, 7 and 10, the boss on stage 14", function()
	local map = generate(1, "long")
	eq(#map.stretches, 4)
	local want = { { "miniboss", 4 }, { "miniboss", 7 }, { "miniboss", 10 }, { "boss", 14 } }
	for i, w in ipairs(want) do
		local boss = map.nodes[map.stretches[i].boss]
		eq(boss.kind, w[1])
		eq(boss.stage, w[2])
	end
	ok(Map.IsFinalBoss(map, map.nodes[map.stretches[4].boss]))
	ok(not Map.IsFinalBoss(map, map.nodes[map.stretches[3].boss]))
	ok(not map.endless)
	-- every path plays a song or boss on each of the 14 stages
	for _, path in ipairs(all_paths(map)) do
		local stages = {}
		for _, n in ipairs(path) do if n.stage then stages[n.stage] = true end end
		for s = 1, 14 do ok(stages[s], "stage " .. s) end
	end
	-- four different boss characters from the whole roster
	local ids = {}
	for _, b in ipairs(R.Curses.Bosses) do ids[#ids + 1] = b.id end
	for seed = 1, 20 do
		local m, seen = generate(seed, "long", { bosses = ids }), {}
		for _, st in ipairs(m.stretches) do
			local b = m.nodes[st.boss].boss
			ok(b and not seen[b], "seed " .. seed)
			seen[b] = true
		end
	end
end)

test("no stretch is longer than the map screen's 7 slots", function()
	for seed = 1, 20 do
		for _, mode in ipairs({ "quick", "standard", "long" }) do
			for _, st in ipairs(generate(seed, mode).stretches) do
				ok(st.bossColumn - st.firstColumn + 1 <= 7, mode .. " seed " .. seed)
			end
		end
	end
end)

test("every path plays one song per stage, in order", function()
	for seed = 1, 60 do
		for _, mode in ipairs({ "quick", "standard" }) do
			local stages = mode == "quick" and 5 or 10
			for _, path in ipairs(all_paths(generate(seed, mode))) do
				local n = 0
				for _, node in ipairs(path) do
					if Map.IsSong(node) then
						n = n + 1
						eq(node.stage, n, mode .. " seed " .. seed)
					end
				end
				eq(n, stages, mode .. " seed " .. seed)
			end
		end
	end
end)

test("every node leads to every node of the next column, so every song is always a choice", function()
	local checked, sides = 0, 0
	for seed = 1, 80 do
		for _, mode in ipairs({ "quick", "standard" }) do
			local map = generate(seed, mode)
			for c = 1, #map.columns - 1 do
				local after = map.columns[c + 1]
				if #after == 2 and map.nodes[after[1]].kind == "shop" then sides = sides + 1 end
				for _, from in ipairs(map.columns[c]) do
					local next = {}
					for _, n in ipairs(map.nodes[from].next) do next[n] = true end
					for _, to in ipairs(after) do
						ok(next[to], mode .. " seed " .. seed .. ": " .. from .. " should reach " .. to)
					end
					eq(#map.nodes[from].next, #after, mode .. " seed " .. seed .. ": " .. from .. " links nothing twice")
					checked = checked + 1
				end
			end
		end
	end
	ok(checked > 500 and sides > 20, "enough nodes to check: " .. checked .. ", side nodes " .. sides)
end)

test("every song leads to the shop (or a rest stop or event beside it), and on to the next songs", function()
	local rests, events, sides, shop_cols = 0, 0, 0, 0
	for seed = 1, 80 do
		for _, mode in ipairs({ "quick", "standard" }) do
			local map = generate(seed, mode)
			local shops = 0
			for c, ids in ipairs(map.columns) do
				for _, id in ipairs(ids) do
					local node = map.nodes[id]
					local where = mode .. " seed " .. seed .. ": " .. id
					if node.kind == "song" or node.kind == "elite" then
						ok(#node.next >= 1, where .. " leads nowhere")
						for _, n in ipairs(node.next) do
							local k = map.nodes[n].kind
							ok(k == "shop" or k == "rest" or k == "event", where .. " should lead only to the shop column, not " .. k)
						end
					elseif node.kind == "shop" then
						shops = shops + 1
						-- columns that could hold a side node (not before a boss)
						if not Map.IsBoss(map.nodes[map.columns[c + 1][1]]) then shop_cols = shop_cols + 1 end
						if #ids == 1 then
							eq(#node.next, #map.columns[c + 1], where .. ": the shop skips a song")
						else
							-- a shop column with a rest stop or event: the shop on top, it below
							eq(#ids, 2, where)
							local side = map.nodes[ids[2]].kind
							ok(side == "rest" or side == "event", where .. " " .. side)
							sides = sides + 1
						end
					elseif node.kind == "rest" or node.kind == "event" then
						if node.kind == "rest" then rests = rests + 1 else events = events + 1 end
						eq(map.nodes[ids[1]].kind, "shop", where .. ": a " .. node.kind .. " sits beside a shop")
						ok(#node.next >= 1, where .. " leads nowhere")
						-- never the column before the boss, where Second Wind happens
						local after = map.nodes[map.columns[c + 1][1]]
						ok(not Map.IsBoss(after), where .. " is right before the boss")
					end
				end
			end
			-- one shop per song stage, so one fewer than the stages per boss
			eq(shops, R.RunState.Modes[mode].stages - #Map.Stretches(mode), mode .. " seed " .. seed)
		end
	end
	ok(rests > 0, "some maps should have rest stops")
	ok(events > 0, "some maps should have events")
	-- about half the shop columns that can have one hold a side node, half
	-- of those events
	local share = sides / shop_cols
	ok(share > 0.4 and share < 0.6, "side nodes " .. share)
	ok(events / sides > 0.4 and events / sides < 0.6, "events share " .. events / sides)
end)

test("each event node gets an event, never the same one twice in a run", function()
	local seen_kinds = {}
	for seed = 1, 120 do
		local map = generate(seed, "standard")
		local used = {}
		for _, node in pairs(map.nodes) do
			if node.kind == "event" then
				ok(R.Events.Info[node.event], seed .. ": " .. tostring(node.event))
				ok(not used[node.event], seed .. ": " .. node.event .. " twice")
				used[node.event] = true
				seen_kinds[node.event] = true
			else
				eq(node.event, nil)
			end
		end
		-- the same seed gives the same events
		local again = generate(seed, "standard")
		for id, node in pairs(map.nodes) do eq(again.nodes[id].event, node.event) end
	end
	for _, id in ipairs(R.Events.Ids) do ok(seen_kinds[id], id .. " never showed up") end
	-- songs only has no shops, so no events
	for seed = 1, 20 do
		for _, node in pairs(generate(seed, "standard", { noShops = true }).nodes) do ok(node.kind ~= "event") end
	end
end)

test("columns hold 1 to 3 nodes on the 5 display rows, and every node is reachable", function()
	for seed = 1, 30 do
		local map = generate(seed)
		local reached = {}
		for _, path in ipairs(all_paths(map)) do
			for _, node in ipairs(path) do reached[node.id] = true end
		end
		for c, ids in ipairs(map.columns) do
			ok(#ids >= 1 and #ids <= 3, "column " .. c)
			for _, id in ipairs(ids) do
				local node = map.nodes[id]
				eq(node.column, c)
				ok(node.row >= 1 and node.row <= 5)
				ok(reached[id], id .. " can't be reached")
			end
		end
	end
end)

test("links only go to the next column", function()
	local map = generate(3)
	for _, node in pairs(map.nodes) do
		for _, id in ipairs(node.next) do eq(map.nodes[id].column, node.column + 1) end
	end
end)

test("the same seed makes the same map", function()
	T.same(generate(42), generate(42))
	ok(R.Save.Encode(generate(42)) ~= R.Save.Encode(generate(43)))
end)

test("no song appears twice on a map", function()
	for seed = 1, 20 do
		local seen = {}
		for _, node in pairs(generate(seed).nodes) do
			if node.song then
				ok(not seen[node.song.id], "seed " .. seed .. ": " .. node.song.id .. " twice")
				seen[node.song.id] = true
			end
		end
	end
end)

test("two charts of one song never both appear on a map", function()
	-- 30 songs, each with charts at meters 9 to 13
	local pool = {}
	for i = 1, 30 do
		for meter = 9, 13 do
			pool[#pool + 1] = {
				id = ("Pack/Song %02d/%d"):format(i, meter), group = ("Pack/Song %02d"):format(i),
				meter = meter, title = "Song " .. i,
			}
		end
	end
	for seed = 1, 20 do
		local seen = {}
		for _, node in pairs(generate(seed, "standard", { songs = pool }).nodes) do
			if node.song then
				ok(not seen[node.song.group], "seed " .. seed .. ": " .. node.song.group .. " twice")
				seen[node.song.group] = true
			end
		end
	end
end)

test("the band stays put: every boss at its top, no song above it", function()
	-- the pool has charts up to 13, above the 9-11 band
	for seed = 1, 40 do
		for _, mode in ipairs({ "quick", "standard" }) do
			local map = generate(seed, mode)
			for _, node in pairs(map.nodes) do
				if node.level then
					ok(node.level >= 9 and node.level <= 10, ("seed %d: %s at level %d"):format(seed, node.id, node.level))
				end
				if node.song then
					eq(node.song.meter, node.meter)
					ok(node.meter <= 11, ("%s seed %d: %s at meter %d"):format(mode, seed, node.id, node.meter))
				end
			end
			for i, st in ipairs(map.stretches) do
				eq(map.nodes[st.boss].meter, 11, ("%s seed %d: boss %d at the band's top"):format(mode, seed, i))
				T.same(st.band, { 9, 11 })
			end
			eq(map.missing, 0)
		end
	end
end)

test("the lowest level gets rarer as the run goes on", function()
	-- weights for a 3-meter band at the start, halfway and the end
	local share = function(w, i) return w[i] / (w[1] + w[2] + w[3]) end
	local w0, w5, w1 = Map.LevelWeights(3, 0), Map.LevelWeights(3, 0.5), Map.LevelWeights(3, 1)
	ok(share(w0, 1) > 0.6 and share(w5, 1) < 0.25 and share(w1, 1) < 0.15)
	ok(share(w1, 3) > 0.6)
	-- over many maps: how often a stage sits at the band's floor (band
	-- 9-12, so levels 9 to 11)
	local at_floor, seen = {}, {}
	for seed = 1, 200 do
		local map = generate(seed, "standard", { elites = false, band = { floor = 9, ceiling = 12 } })
		local counted = {}
		for _, node in pairs(map.nodes) do
			if node.level and not counted[node.stage] then
				counted[node.stage] = true
				seen[node.stage] = (seen[node.stage] or 0) + 1
				if node.level == 9 then at_floor[node.stage] = (at_floor[node.stage] or 0) + 1 end
			end
		end
	end
	local rate = function(stage) return (at_floor[stage] or 0) / seen[stage] end
	ok(rate(1) > 0.5, "stage 1 at the floor " .. rate(1))
	ok(rate(9) < 0.2, "stage 9 at the floor " .. rate(9))
	ok(rate(1) > rate(5) and rate(5) > rate(9))
end)

test("each stage offers different difficulties, harder ones higher up, and Hard pays more", function()
	local order = { easy = 1, normal = 2, hard = 3, elite = 4 }
	for seed = 1, 40 do
		local map = generate(seed)
		for _, ids in ipairs(map.columns) do
			local first = map.nodes[ids[1]]
			if first.level then
				ok(#ids >= 2)
				for i = 2, #ids do
					local above, below = map.nodes[ids[i - 1]], map.nodes[ids[i]]
					ok(above.row < below.row)
					ok(order[above.tier] > order[below.tier],
						("seed %d: %s (%s) above %s (%s)"):format(seed, above.id, above.tier, below.id, below.tier))
				end
				for _, id in ipairs(ids) do
					local node = map.nodes[id]
					-- an elite one above Hard stops one below the band's top
					-- (the bosses'); the rest stop at the top
					local top = node.tier == "elite" and 10 or 11
					eq(node.meter, math.min(node.level + Map.TierOffsets[node.tier], top), node.id)
				end
			end
		end
	end
	ok(R.Payout.TierBonusPercent.hard > R.Payout.TierBonusPercent.normal)
	ok(R.Payout.TierBonusPercent.normal > R.Payout.TierBonusPercent.easy)
end)

test("when a meter is missing from the pool, the label follows the chart used", function()
	-- no charts at meter 10: songs aimed there use 9 or 11
	local pool = {}
	for _, meter in ipairs({ 8, 9, 11, 12, 13 }) do
		for i = 1, 12 do pool[#pool + 1] = { id = meter .. "-" .. i, meter = meter } end
	end
	local at_level_10 = 0
	for seed = 1, 20 do
		local map = generate(seed, "standard", { songs = pool })
		for _, node in pairs(map.nodes) do
			if node.kind == "song" then
				eq(node.tier, Map.TierOf(node.meter, node.level), node.id)
				ok(node.meter ~= 10)
				-- Normal at level 10 would need a meter 10 chart
				if node.level == 10 then
					at_level_10 = at_level_10 + 1
					ok(node.tier ~= "normal", "seed " .. seed .. ": " .. node.id .. " is labeled Normal without a meter 10 chart")
				end
			end
		end
	end
	ok(at_level_10 > 0, "stages at level 10 should appear")
end)

test("elites appear only when unlocked, never on stage 1", function()
	local saw = false
	for seed = 1, 40 do
		for _, node in pairs(generate(seed).nodes) do
			if node.kind == "elite" then
				saw = true
				ok(node.stage ~= 1)
			end
		end
		for _, node in pairs(generate(seed, "standard", { elites = false }).nodes) do
			ok(node.kind ~= "elite")
		end
	end
	ok(saw, "elites should appear when unlocked")
end)

test("boss characters are dealt out without repeats", function()
	for seed = 1, 20 do
		local map = generate(seed, "standard", { bosses = { "DJRewind", "Ghost", "TheWall" } })
		local a, b = map.nodes[map.stretches[1].boss].boss, map.nodes[map.stretches[2].boss].boss
		ok(a and b and a ~= b)
	end
end)

test("a pool short of songs falls back to nearby meters, then counts what's missing", function()
	local small = {
		{ id = "a", meter = 9 }, { id = "b", meter = 9 }, { id = "c", meter = 10 },
	}
	local map = generate(1, "standard", { songs = small })
	ok(map.missing > 0)
	local filled = 0
	for _, node in pairs(map.nodes) do
		if node.song then filled = filled + 1 end
	end
	eq(filled, 3)
end)

test("the pool's order doesn't change the map", function()
	local reversed = {}
	for i = #POOL, 1, -1 do reversed[#reversed + 1] = POOL[i] end
	T.same(generate(11, "standard", { songs = reversed }), generate(11))
end)

-- -----------------------------------------------------------------------
-- what the map shows

local details_by_column = function(map, position, scout)
	local t = {}
	for c, ids in ipairs(map.columns) do
		t[c] = Map.Visibility(map, position, ids[1], scout).details
	end
	return t
end

test("song details show 2 columns ahead, 4 with Scout", function()
	local map = generate(6)
	local plain = details_by_column(map, nil, false)
	local scout = details_by_column(map, nil, true)
	for c = 1, #map.columns do
		eq(plain[c], c <= 2, "column " .. c)
		eq(scout[c], c <= 4, "column " .. c .. " with Scout")
	end
end)

test("the range moves with the player, and passed nodes keep their details", function()
	local map = generate(6)
	local here = map.columns[3][1]
	local seen = details_by_column(map, here, false)
	for c = 1, #map.columns do eq(seen[c], c <= 5, "column " .. c) end
end)

test("elite modifiers show only with Scout, and only in range", function()
	for seed = 1, 200 do
		local map = generate(seed)
		for _, node in pairs(map.nodes) do
			if node.kind == "elite" and node.column <= 4 then
				eq(Map.Visibility(map, nil, node.id, false).eliteModifier, false)
				eq(Map.Visibility(map, nil, node.id, true).eliteModifier, true)
				return
			end
		end
	end
	error("no seed had an elite in the first 4 columns")
end)

test("Next starts at the first column and follows links", function()
	local map = generate(4)
	T.same(Map.Next(map, nil), map.columns[1])
	local first = map.nodes[map.columns[1][1]]
	T.same(Map.Next(map, first.id), first.next)
	-- the mini boss leads into the whole first column of stretch 2
	T.same(Map.Next(map, map.stretches[1].boss), map.columns[map.stretches[2].firstColumn])
end)

test("bosses draw from the top of their band, highest first, before other songs", function()
	-- an old DDR style folder: plenty at 8 and 9, a single 10
	local sparse = {}
	for _, m in ipairs({ 7, 8, 9 }) do
		for i = 1, 14 do sparse[#sparse + 1] = { id = ("p/%d-%d/Hard"):format(m, i), meter = m } end
	end
	sparse[#sparse + 1] = { id = "p/top/Hard", meter = 10 }
	for seed = 1, 20 do
		-- The one 10 goes to a boss, not to a Hard song before one,
		-- and every song and boss gets a chart.
		for _, mode in ipairs({ "quick", "standard" }) do
			local map = generate(seed, mode, { songs = sparse, band = { floor = 8, ceiling = 10 }, elites = false })
			local got = false
			for i, st in ipairs(map.stretches) do
				local b = map.nodes[st.boss]
				ok(b.song, ("%s seed %d boss %d has a song"):format(mode, seed, i))
				ok(b.meter >= 8 and b.meter <= 10, ("%s seed %d boss %d meter %d"):format(mode, seed, i, b.meter))
				if b.song.id == "p/top/Hard" then got = true end
			end
			ok(got, mode .. " seed " .. seed)
			eq(map.missing, 0, mode .. " seed " .. seed)
		end
	end
end)

test("with the top used up, a boss takes the next meter down inside its band", function()
	eq(table.concat(Map.BossOrder(8, 10), ","), "10,9,8,7,6,5,11,12,13")
	eq(table.concat(Map.NearOrder(9), ","), "9,8,10,7,11,6,12")
	-- with a ceiling, meters above it come last
	eq(table.concat(Map.NearOrder(10, 11), ","), "10,9,11,8,7,12,13")
	local pool = {
		{ id = "a", meter = 10 }, { id = "b", meter = 9 }, { id = "c", meter = 11 }, { id = "d", meter = 8 },
	}
	local used = {}
	local stream = R.Random.Wrap(R.Random.NewState(1, "map"))
	local order = Map.BossOrder(8, 10)
	eq(Map.PickSong(stream, pool, 10, used, order).id, "a")
	eq(Map.PickSong(stream, pool, 10, used, order).id, "b")
	-- 8 is in the band, so it comes before 11 above it
	eq(Map.PickSong(stream, pool, 10, used, order).id, "d")
	eq(Map.PickSong(stream, pool, 10, used, order).id, "c")
	-- below the band comes before above it too
	local used2 = {}
	local order2 = Map.BossOrder(9, 10)
	eq(Map.PickSong(stream, { { id = "x", meter = 11 }, { id = "y", meter = 8 } }, 10, used2, order2).id, "y")
end)

test("final-only bosses only ever end a run; the mini bosses come from the other seven", function()
	local finals_seen, n = 0, 0
	for seed = 1, 120 do
		for _, mode in ipairs({ "quick", "standard" }) do
			local map = generate(seed, mode, { bosses = R.Curses.BossIds })
			for _, node in pairs(map.nodes) do
				if node.boss then
					local b = R.Curses.BossById[node.boss]
					if node.kind == "miniboss" then ok(not b.final, seed .. ": mini boss " .. node.boss) end
					if node.kind == "boss" then
						n = n + 1
						if b.final then finals_seen = finals_seen + 1 end
					end
				end
			end
		end
	end
	-- 5 of the 13 can end a run
	ok(finals_seen > 0.2 * n and finals_seen < 0.55 * n, ("final-only %d of %d finals"):format(finals_seen, n))
end)

test("with only the seven, a seed's map and songs are the same as with every boss", function()
	local seven = { "Ghost", "Tornado", "DJRewind", "Perfectionist", "MirrorTwins", "CaptainSwell", "Jester" }
	for seed = 1, 30 do
		local a = generate(seed, "standard", { bosses = seven })
		local b = generate(seed, "standard", { bosses = R.Curses.BossIds })
		for id, node in pairs(a.nodes) do
			eq(b.nodes[id].kind, node.kind, "the same map")
			eq(b.nodes[id].song and b.nodes[id].song.title, node.song and node.song.title, "the same songs")
			if node.kind == "song" then ok(node.song and node.song.title, "songs have titles") end
		end
		-- the seven keep their order; added bosses slot in between
		local order_a, order_b = {}, {}
		for _, map in ipairs({ a, b }) do
			local out = map == a and order_a or order_b
			local ids = {}
			for id, node in pairs(map.nodes) do if node.kind == "miniboss" then ids[#ids + 1] = id end end
			table.sort(ids, function(x, y) return map.nodes[x].stage < map.nodes[y].stage end)
			for _, id in ipairs(ids) do
				if R.Map.ClassicBosses[map.nodes[id].boss] then out[#out + 1] = map.nodes[id].boss end
			end
		end
		for i = 1, #order_b do eq(order_b[i], order_a[i], "the seven keep their order") end
		eq(#order_a, 2)
	end
end)

test("a picked final boss is the final; mini bosses are others; the songs stay the same", function()
	local Curses = R.Curses
	for _, pick in ipairs(Curses.BossIds) do
		for seed = 1, 12 do
			for _, mode in ipairs({ "quick", "standard" }) do
				local plain = generate(seed, mode, { bosses = Curses.BossIds })
				local picked = R.Map.Generate({ seed = seed, mode = mode, band = { floor = 9, ceiling = 11 },
					songs = POOL, elites = true, bosses = Curses.BossIds, finalBoss = pick })
				local minis = {}
				for id, node in pairs(picked.nodes) do
					if node.kind == "boss" then eq(node.boss, pick, mode .. " seed " .. seed .. ": the final") end
					if node.kind == "miniboss" then
						ok(node.boss ~= pick, mode .. " seed " .. seed .. ": a mini boss isn't the pick")
						ok(not minis[node.boss], mode .. " seed " .. seed .. ": mini bosses differ")
						minis[node.boss] = true
					end
					local before = plain.nodes[id]
					eq(node.song and node.song.id, before.song and before.song.id, mode .. " seed " .. seed .. ": same song at " .. id)
				end
			end
		end
	end
end)

-- -----------------------------------------------------------------------
-- setlists

-- A setlist from the test pool: the given meters' first songs, in order.
local setlist_of = function(meters)
	local ids = {}
	for i, m in ipairs(meters) do ids[i] = string.format("Test Pack/Song %02d-%02d/Hard", m, i) end
	return ids
end

test("a setlist: one song a stage, the list's charts in order, bosses included", function()
	local ids = setlist_of({ 9, 12, 10, 11, 8, 13, 9, 14, 10, 15 })
	local map = generate(5, "standard", { setlist = ids })
	ok(map.setlist)
	eq(map.missing, 0)
	local by_stage = {}
	for _, node in pairs(map.nodes) do
		if Map.IsSong(node) then
			ok(by_stage[node.stage] == nil, "one song at stage " .. node.stage)
			by_stage[node.stage] = node
			ok(node.kind ~= "elite", "no elites")
		end
	end
	for stage = 1, 10 do
		local node = by_stage[stage]
		ok(node, "stage " .. stage)
		eq(node.song.id, ids[stage], "stage " .. stage)
		eq(node.meter, node.song.meter)
	end
	eq(by_stage[4].kind, "miniboss")
	eq(by_stage[10].kind, "boss")
	-- shops still follow every song
	local shops = 0
	for _, node in pairs(map.nodes) do if node.kind == "shop" then shops = shops + 1 end end
	ok(shops >= 7, "shops: " .. shops)
end)

test("a short setlist starts again from the top; charts not in the pool are skipped", function()
	local ids = setlist_of({ 9, 10, 11 })
	table.insert(ids, 2, "Gone Pack/Missing/Hard")
	local map = generate(5, "quick", { setlist = ids })
	eq(map.missing, 0)
	local want = { ids[1], ids[3], ids[4], ids[1], ids[3] }
	for _, node in pairs(map.nodes) do
		if Map.IsSong(node) then eq(node.song.id, want[node.stage], "stage " .. node.stage) end
	end
	local none = generate(5, "quick", { setlist = { "Gone Pack/Missing/Hard" } })
	eq(none.missing, 5, "nothing to play")
end)

test("an Endless setlist carries on down the list in the next cycle", function()
	local ids = {}
	for i = 1, 20 do ids[i] = string.format("Test Pack/Song %02d-%02d/Hard", 9 + math.floor((i - 1) / 12), (i - 1) % 12 + 1) end
	local map = generate(5, "endless", { setlist = ids })
	Map.AddCycle(map, { seed = 5, mode = "endless", band = { floor = 9, ceiling = 11 }, songs = POOL })
	local seen = 0
	for _, node in pairs(map.nodes) do
		if Map.IsSong(node) then
			seen = seen + 1
			eq(node.song.id, ids[(node.stage - 1) % 20 + 1], "stage " .. node.stage)
		end
	end
	eq(seen, 24)
end)

test("a setlist's stages with choices: one node per chart, in the list's order; a boss plays the first", function()
	local id = function(m, i) return string.format("Test Pack/Song %02d-%02d/Hard", m, i) end
	local stages = {
		{ id(9, 1) },
		{ id(10, 1), id(11, 1), id(9, 2), "Gone Pack/Missing/Hard" },
		{ id(12, 1), id(13, 1) },                     -- Quick's mini boss
		{ id(10, 3), id(11, 3), id(12, 2), id(9, 3) },
		{ id(10, 2), id(11, 2) },                     -- the final boss
	}
	local map = generate(5, "quick", { setlist = stages })
	eq(map.missing, 0)
	local by_stage = {}
	for c, ids in ipairs(map.columns) do
		for i, nid in ipairs(ids) do
			local node = map.nodes[nid]
			if Map.IsSong(node) then
				by_stage[node.stage] = by_stage[node.stage] or {}
				by_stage[node.stage][i] = node
			end
		end
	end
	eq(#by_stage[1], 1)
	eq(#by_stage[2], 3, "a chart that isn't installed is skipped")
	eq(by_stage[2][1].song.id, id(10, 1))
	eq(by_stage[2][2].song.id, id(11, 1))
	eq(by_stage[2][3].song.id, id(9, 2))
	T.same({ by_stage[2][1].tier, by_stage[2][2].tier, by_stage[2][3].tier }, { "normal", "hard", "easy" },
		"a stage's charts are rated against each other")
	eq(by_stage[1][1].tier, "normal", "a stage of one is Normal")
	eq(#by_stage[3], 1, "a boss stage has one node")
	eq(by_stage[3][1].kind, "miniboss")
	eq(by_stage[3][1].song.id, id(12, 1), "the boss plays the stage's first chart")
	eq(#by_stage[4], 4)
	eq(by_stage[4][4].song.id, id(9, 3))
	eq(by_stage[5][1].kind, "boss")
	eq(by_stage[5][1].song.id, id(10, 2))
	-- every node of a stage leads to every node of the next column
	for _, node in ipairs(by_stage[4]) do eq(#node.next, 1, "a shop after each stage") end
	-- the same seed makes the same map
	local again = generate(5, "quick", { setlist = stages })
	for nid, node in pairs(map.nodes) do
		eq(again.nodes[nid] and again.nodes[nid].song and again.nodes[nid].song.id, node.song and node.song.id, nid)
	end
end)

test("SetlistStages: copies, caps a stage at 4, reads plain ids as stages of one", function()
	local stages = Map.SetlistStages({ "a", { "b", "c" }, { "d", "e", "f", "g", "h" }, {} })
	eq(#stages, 3, "an empty stage is dropped")
	T.same(stages[1], { "a" })
	T.same(stages[2], { "b", "c" })
	eq(#stages[3], 4)
end)

test("a Song Path setlist: one song a stage too, no shops", function()
	local ids = setlist_of({ 9, 10, 11, 10, 11 })
	local map = generate(5, "quick", { setlist = ids, noShops = true, elites = false })
	eq(map.missing, 0)
	local songs = 0
	for _, node in pairs(map.nodes) do
		ok(node.kind ~= "shop", "no shops")
		if Map.IsSong(node) then
			songs = songs + 1
			eq(node.song.id, ids[node.stage])
		end
	end
	eq(songs, 5)
end)
