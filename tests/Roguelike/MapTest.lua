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

test("Standard: a mini boss on stage 3 and the boss on stage 6", function()
	local map = generate(1)
	eq(#map.stretches, 2)
	eq(map.nodes[map.stretches[1].boss].kind, "miniboss")
	eq(map.nodes[map.stretches[1].boss].stage, 3)
	eq(map.nodes[map.stretches[2].boss].kind, "boss")
	eq(map.nodes[map.stretches[2].boss].stage, 6)
	ok(Map.IsFinalBoss(map, map.nodes[map.stretches[2].boss]))
end)

test("Quick: one boss, on stage 4", function()
	local map = generate(1, "quick")
	eq(#map.stretches, 1)
	eq(map.nodes[map.stretches[1].boss].stage, 4)
end)

test("every path plays one song per stage, in order", function()
	for seed = 1, 60 do
		for _, mode in ipairs({ "quick", "standard" }) do
			local stages = mode == "quick" and 4 or 6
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

test("every song leads to the shop, and the shop to every song after it", function()
	for seed = 1, 80 do
		for _, mode in ipairs({ "quick", "standard" }) do
			local map = generate(seed, mode)
			local shops = 0
			for c, ids in ipairs(map.columns) do
				for _, id in ipairs(ids) do
					local node = map.nodes[id]
					if node.kind == "song" or node.kind == "elite" then
						eq(#node.next, 1, mode .. " seed " .. seed .. ": " .. id .. " should lead only to the shop")
						eq(map.nodes[node.next[1]].kind, "shop", mode .. " seed " .. seed .. ": " .. id)
					elseif node.kind == "shop" then
						shops = shops + 1
						eq(#ids, 1, mode .. " seed " .. seed .. ": the shop shares its column")
						eq(#node.next, #map.columns[c + 1], mode .. " seed " .. seed .. ": the shop skips a song")
					end
					ok(node.kind ~= "rest", "rest stops are gone")
				end
			end
			-- one shop per song stage, so one fewer than the stages per boss
			eq(shops, R.RunState.Modes[mode].stages - #Map.Stretches(mode), mode .. " seed " .. seed)
		end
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

test("each stage's level stays in the band, which rises 1 after each boss", function()
	for seed = 1, 40 do
		local map = generate(seed)
		for _, node in pairs(map.nodes) do
			if node.level then
				local rise = node.stretch - 1
				ok(node.level >= 9 + rise and node.level <= 11 + rise,
					("seed %d: %s at level %d"):format(seed, node.id, node.level))
			end
			if node.song then eq(node.song.meter, node.meter) end
		end
		eq(map.nodes[map.stretches[2].boss].meter, 12, "the boss is at the top of the risen band")
	end
end)

test("songs get harder through a stretch", function()
	local map = generate(8)
	for _, node in pairs(map.nodes) do
		if node.level and node.stage == 1 then eq(node.level, 9) end
		if node.level and node.stage == 2 then eq(node.level, 11) end
	end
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
					eq(node.meter, node.level + Map.TierOffsets[node.tier], node.id)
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
		-- Quick: one boss, band 8-10. The one 10 goes to it, not to the
		-- Hard song on stage 3 before it.
		local map = generate(seed, "quick", { songs = sparse, band = { floor = 8, ceiling = 10 }, elites = false })
		local boss = map.nodes[map.stretches[1].boss]
		eq(boss.song.id, "p/top/Hard")

		-- Standard: the mini boss (band 8-10) and the boss (band 9-11, one
		-- higher after the mini boss) both stay in their bands, and the 10
		-- goes to one of them
		map = generate(seed, "standard", { songs = sparse, band = { floor = 8, ceiling = 10 }, elites = false })
		local mini = map.nodes[map.stretches[1].boss]
		local final = map.nodes[map.stretches[2].boss]
		ok(mini.meter >= 8 and mini.meter <= 10, "mini boss meter " .. mini.meter)
		ok(final.meter >= 9 and final.meter <= 11, "boss meter " .. final.meter)
		ok(mini.song.id == "p/top/Hard" or final.song.id == "p/top/Hard", "seed " .. seed)
	end
end)

test("with the top used up, a boss takes the next meter down inside its band", function()
	eq(table.concat(Map.BossOrder(8, 10), ","), "10,9,8,11,12,13")
	eq(table.concat(Map.BandOrder(9, 8, 11), ","), "9,8,10,11,7,12,6,13,5,14")
	eq(table.concat(Map.NearOrder(9), ","), "9,8,10,7,11,6,12")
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
end)
