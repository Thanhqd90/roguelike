-- -----------------------------------------------------------------------
-- Roguelike: seeded random streams
--
-- Every random choice in a run (map, shop stock, reward offers, events)
-- comes from a named stream derived from the run's seed, so two players on
-- one seed see the same run, and drawing from one stream (rerolling a shop,
-- say) never changes what another stream produces.
--
-- The generator is L'Ecuyer's combined multiplicative generator (1988).
-- Its two parts multiply 31-bit numbers by 16-bit constants, so every
-- intermediate value stays below 2^53 and is exact in Lua 5.1's doubles:
-- the same seed gives the same numbers on every machine.
--
-- Never use math.random for run content: the engine seeds and shares it.
--
-- A stream's state is a plain table { a, b } that lives inside the run
-- state, so it saves and loads with the run. Draws update it in place.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Random = {}

local M1, A1 = 2147483563, 40014
local M2, A2 = 2147483399, 40692

-- Draws thrown away after seeding, so nearby seeds start far apart.
local WARMUP = 8

local floor = math.floor

-- Hash a stream name such as "map" or "shop/2-3" to 0 .. 2^31-2.
local hash_name = function(name)
	local h = 0
	for i = 1, #name do
		h = (h * 31 + name:byte(i)) % 2147483647
	end
	return h
end

-- Advance a state table and return a whole number in 1 .. M1-1.
local step = function(state)
	state[1] = (A1 * state[1]) % M1
	state[2] = (A2 * state[2]) % M2
	local z = state[1] - state[2]
	if z < 1 then z = z + (M1 - 1) end
	return z
end

-- -----------------------------------------------------------------------
-- Make a fresh stream state for a seed and a stream name.
--   seed: a whole number from 0 to 2^40-1 (see Seed.lua)
--   name: the stream's name, e.g. "map", or "shop/2-3" for one shop
-- Adding new stream names later never changes the existing streams.

Random.NewState = function(seed, name)
	assert(type(seed) == "number" and seed >= 0 and seed == floor(seed),
		"Random.NewState: seed must be a whole number >= 0")
	assert(type(name) == "string" and name ~= "",
		"Random.NewState: name must be a non-empty string")

	local h = hash_name(name)
	local lo = seed % 1048576
	local hi = floor(seed / 1048576)

	local state = {
		(seed + h) % (M1 - 1) + 1,
		(hi * 1021 + lo + h) % (M2 - 1) + 1,
	}
	for _ = 1, WARMUP do step(state) end
	return state
end

-- Copy a state, e.g. to preview draws without using them up.
Random.CopyState = function(state)
	return { state[1], state[2] }
end

-- -----------------------------------------------------------------------
-- A stream object wraps a state table. It holds no data of its own, so the
-- state table can be saved as-is and wrapped again after loading.

local Stream = {}
Stream.__index = Stream

Random.Wrap = function(state)
	assert(type(state) == "table" and type(state[1]) == "number" and type(state[2]) == "number",
		"Random.Wrap: not a stream state")
	return setmetatable({ state = state }, Stream)
end

-- A number in the open range (0, 1).
function Stream:Next()
	return step(self.state) / M1
end

-- A whole number from lo to hi, both included.
function Stream:Int(lo, hi)
	assert(lo <= hi, "Stream:Int: lo is greater than hi")
	return lo + floor(self:Next() * (hi - lo + 1))
end

-- True with probability p (0 to 1).
function Stream:Chance(p)
	return self:Next() < p
end

-- A random element of a list, and its index.
function Stream:Pick(list)
	assert(#list > 0, "Stream:Pick: empty list")
	local i = self:Int(1, #list)
	return list[i], i
end

-- The index of a weighted choice. weights is a list of numbers >= 0.
function Stream:Weighted(weights)
	local total = 0
	for _, w in ipairs(weights) do
		assert(w >= 0, "Stream:Weighted: negative weight")
		total = total + w
	end
	assert(total > 0, "Stream:Weighted: weights add up to 0")

	local r = self:Next() * total
	for i, w in ipairs(weights) do
		if r < w then return i end
		r = r - w
	end
	-- Rounding can leave r just past the end; fall back to the last
	-- non-zero weight.
	for i = #weights, 1, -1 do
		if weights[i] > 0 then return i end
	end
end

-- A shuffled copy of a list (Fisher-Yates). The input is not changed.
function Stream:Shuffle(list)
	local t = {}
	for i, v in ipairs(list) do t[i] = v end
	for i = #t, 2, -1 do
		local j = self:Int(1, i)
		t[i], t[j] = t[j], t[i]
	end
	return t
end

Roguelike.Random = Random
return Random
