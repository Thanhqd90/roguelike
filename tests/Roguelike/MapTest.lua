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

test("every path to a boss has a shop; every path to the big boss has a rest stop", function()
	for seed = 1, 80 do
		for _, mode in ipairs({ "quick", "standard" }) do
			for _, path in ipairs(all_paths(generate(seed, mode))) do
				local shop, rest = false, false
				for _, node in ipairs(path) do
					if node.kind == "shop" then shop = true end
					if node.kind == "rest" then rest = true end
					if Map.IsBoss(node) then
						ok(shop, mode .. " seed " .. seed .. ": a path to " .. node.id .. " has no shop")
						if node.kind == "boss" then
							ok(rest, mode .. " seed " .. seed .. ": a path to the boss has no rest stop")
						end
						shop, rest = false, false
					end
				end
			end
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

test("song meters stay in the band, which rises 1 after each boss", function()
	for seed = 1, 40 do
		local map = generate(seed)
		for _, node in pairs(map.nodes) do
			if node.meter then
				local rise = node.stretch - 1
				local lo, hi = 9 + rise, 11 + rise
				if node.kind == "elite" then hi = hi + 1 end
				ok(node.meter >= lo and node.meter <= hi,
					("seed %d: %s %s at meter %d"):format(seed, node.kind, node.id, node.meter))
				eq(node.song.meter, node.meter)
			end
		end
		eq(map.nodes[map.stretches[2].boss].meter, 12, "the boss is at the top of the risen band")
	end
end)

test("songs get harder through a stretch", function()
	local map = generate(8)
	for _, node in pairs(map.nodes) do
		if node.kind == "song" and node.stage == 1 then ok(node.meter <= 10) end
		if node.kind == "song" and node.stage == 2 then ok(node.meter == 11) end
	end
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
