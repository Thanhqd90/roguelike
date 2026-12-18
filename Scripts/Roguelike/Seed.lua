-- -----------------------------------------------------------------------
-- Roguelike: shareable seeds
--
-- A seed is 8 characters from a 32-character alphabet with no look-alikes
-- (no 0/O or 1/I), shown as two groups of four such as 7F3K-92QD.
-- 32^8 = 2^40, so a seed is also a whole number from 0 to 2^40-1, which
-- Random.NewState() takes.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Seed = {}

local ALPHABET = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"
local BASE = 32

Seed.Alphabet = ALPHABET
Seed.Length = 8
Seed.Count = BASE ^ 8  -- 2^40 possible seeds

local floor = math.floor

local value_of = {}
for i = 1, #ALPHABET do
	value_of[ALPHABET:sub(i, i)] = i - 1
end

-- -----------------------------------------------------------------------
-- Number (0 .. 2^40-1) to an 8-character code, e.g. "7F3K92QD".

Seed.Encode = function(n)
	assert(type(n) == "number" and n >= 0 and n < Seed.Count and n == floor(n),
		"Seed.Encode: expected a whole number from 0 to 2^40-1")
	local chars = {}
	for i = Seed.Length, 1, -1 do
		local d = n % BASE
		chars[i] = ALPHABET:sub(d + 1, d + 1)
		n = (n - d) / BASE
	end
	return table.concat(chars)
end

-- 8-character code to a number. Use Seed.Parse() first on player input.

Seed.Decode = function(code)
	assert(type(code) == "string" and #code == Seed.Length,
		"Seed.Decode: expected an 8-character code")
	local n = 0
	for i = 1, Seed.Length do
		local d = value_of[code:sub(i, i)]
		assert(d, "Seed.Decode: invalid character in code")
		n = n * BASE + d
	end
	return n
end

-- "7F3K92QD" -> "7F3K-92QD", for display.

Seed.Format = function(code)
	return code:sub(1, 4) .. "-" .. code:sub(5, 8)
end

-- -----------------------------------------------------------------------
-- Clean up a typed seed: ignores case, dashes and spaces.
-- Returns the 8-character code, or nil and a reason.

Seed.Parse = function(text)
	if type(text) ~= "string" then return nil, "not text" end
	local code = text:upper():gsub("[%s%-]", "")
	if #code ~= Seed.Length then
		return nil, "a seed has 8 characters"
	end
	for i = 1, #code do
		if not value_of[code:sub(i, i)] then
			return nil, "'" .. code:sub(i, i) .. "' can't appear in a seed"
		end
	end
	return code
end

-- -----------------------------------------------------------------------
-- Make a new seed number from whatever entropy the caller has, such as the
-- time and date. The engine layer supplies these, since this file can't
-- read the clock. The same inputs always give the same seed.

Seed.FromEntropy = function(...)
	local parts = {}
	for i = 1, select("#", ...) do
		parts[i] = tostring((select(i, ...)))
	end
	local text = table.concat(parts, "|")

	-- Two independent string hashes become a stream state; two draws from
	-- it make the 40 bits of the seed.
	local h1, h2 = 0, 0
	for i = 1, #text do
		local b = text:byte(i)
		h1 = (h1 * 31 + b) % 2147483563
		h2 = (h2 * 37 + b) % 2147483399
	end
	local stream = Roguelike.Random.Wrap(
		Roguelike.Random.NewState(h1 * 2 + (h2 % 2), "seed/" .. h2))
	return stream:Int(0, 1048575) * 1048576 + stream:Int(0, 1048575)
end

Roguelike.Seed = Seed
return Seed
