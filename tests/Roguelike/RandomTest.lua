local T, sandbox = ...
local Random = sandbox().Random
local test, eq, ok = T.test, T.eq, T.ok

local draws = function(state, n)
	local s = Random.Wrap(state)
	local t = {}
	for i = 1, n do t[i] = s:Int(1, 1000000) end
	return t
end

test("same seed and name give the same numbers", function()
	T.same(draws(Random.NewState(12345, "map"), 50), draws(Random.NewState(12345, "map"), 50))
end)

test("different names give different numbers", function()
	local a = draws(Random.NewState(12345, "map"), 10)
	local b = draws(Random.NewState(12345, "shop"), 10)
	ok(table.concat(a, ",") ~= table.concat(b, ","))
end)

test("neighbouring seeds give different numbers", function()
	local a = draws(Random.NewState(12345, "map"), 10)
	local b = draws(Random.NewState(12346, "map"), 10)
	ok(table.concat(a, ",") ~= table.concat(b, ","))
end)

-- Pinned output. If this fails, the generator changed and every shared
-- seed now makes a different run. Only update it on purpose. These values
-- were checked against the same algorithm in exact integer math, so they
-- also prove Lua's doubles lose nothing, even at the largest seed.
test("pinned output for seed 12345 'map' and the largest seed", function()
	T.same(draws(Random.NewState(12345, "map"), 5), { 47018, 629841, 44684, 495715, 555267 })
	T.same(draws(Random.NewState(2^40 - 1, "rewards"), 5), { 283712, 705494, 907571, 444083, 645072 })
end)

test("state stays whole numbers in range after many draws", function()
	local state = Random.NewState(2^40 - 1, "events")
	local s = Random.Wrap(state)
	for _ = 1, 100000 do
		local x = s:Next()
		if not (x > 0 and x < 1) then error("Next() out of range: " .. x) end
	end
	ok(state[1] == math.floor(state[1]) and state[1] >= 1 and state[1] < 2147483563)
	ok(state[2] == math.floor(state[2]) and state[2] >= 1 and state[2] < 2147483399)
end)

test("a saved copy of the state continues the same sequence", function()
	local state = Random.NewState(777, "shop")
	local s = Random.Wrap(state)
	for _ = 1, 10 do s:Next() end
	local saved = Random.CopyState(state)
	T.same(draws(saved, 20), draws(state, 20))
end)

test("Int stays in range and hits both ends", function()
	local s = Random.Wrap(Random.NewState(1, "map"))
	local seen = {}
	for _ = 1, 2000 do
		local x = s:Int(3, 7)
		if x < 3 or x > 7 then error("out of range: " .. x) end
		seen[x] = true
	end
	for x = 3, 7 do ok(seen[x], "never drew " .. x) end
end)

test("Int is roughly uniform", function()
	local s = Random.Wrap(Random.NewState(42, "rewards"))
	local counts = { 0, 0, 0, 0, 0, 0 }
	local n = 60000
	for _ = 1, n do
		local x = s:Int(1, 6)
		counts[x] = counts[x] + 1
	end
	for i = 1, 6 do T.near(counts[i], n / 6, n / 6 * 0.05, "face " .. i) end
end)

test("Weighted never picks a zero weight and follows the weights", function()
	local s = Random.Wrap(Random.NewState(9, "shop"))
	local counts = { 0, 0, 0 }
	for _ = 1, 20000 do
		local i = s:Weighted({ 70, 0, 30 })
		counts[i] = counts[i] + 1
	end
	eq(counts[2], 0)
	T.near(counts[1] / 20000, 0.70, 0.02)
end)

test("Shuffle is a permutation and leaves the input alone", function()
	local s = Random.Wrap(Random.NewState(5, "map"))
	local list = { "a", "b", "c", "d", "e", "f" }
	local out = s:Shuffle(list)
	eq(#out, 6)
	eq(table.concat(list), "abcdef")
	local sorted = { unpack(out) }
	table.sort(sorted)
	eq(table.concat(sorted), "abcdef")
end)

test("Pick returns an element and its index", function()
	local s = Random.Wrap(Random.NewState(5, "map"))
	local v, i = s:Pick({ "x", "y", "z" })
	eq(({ "x", "y", "z" })[i], v)
end)

test("bad input is refused", function()
	T.raises(function() Random.NewState(-1, "map") end)
	T.raises(function() Random.NewState(1.5, "map") end)
	T.raises(function() Random.NewState(1, "") end)
	T.raises(function() Random.Wrap({}) end)
	T.raises(function() Random.Wrap(Random.NewState(1, "map")):Pick({}) end)
end)
