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

-- -----------------------------------------------------------------------
-- Run codes: what players share. The seed plus a settings suffix:
--
--   7F3K-92QD-SB1  =  seed 7F3K92QD, Standard, Battery, song list 1
--
-- The suffix is a mode letter, a lifebar letter and the version of the
-- starter song list the seed was made from. Entering a full run code
-- fills in the settings; entering just the 8-character seed keeps the
-- settings already chosen. This format is fixed: don't change it once
-- people share codes.

Seed.ModeLetters = {
	quick = "Q", standard = "S", long = "L", endless = "E", path = "P",
}
Seed.LifebarLetters = { battery = "B", gauge = "G" }

-- Highest song list version a run code can carry (3 digits). Version 0
-- means the player's own folders, named on the run summary.
Seed.MaxSongListVersion = 999

local mode_of_letter, lifebar_of_letter = {}, {}
for name, letter in pairs(Seed.ModeLetters) do mode_of_letter[letter] = name end
for name, letter in pairs(Seed.LifebarLetters) do lifebar_of_letter[letter] = name end

-- Build a run code from an 8-character seed code and the settings. With a
-- band ({ floor, ceiling }, meters 1 to 99), it ends with 4 digits for it:
-- 7F3K-92QD-SB2-0913 is meters 9 to 13.

Seed.FormatRunCode = function(code, mode, lifebar, songListVersion, band, rules)
	local m, l = Seed.ModeLetters[mode], Seed.LifebarLetters[lifebar]
	assert(Seed.Parse(code) == code, "Seed.FormatRunCode: not an 8-character seed code")
	assert(m, "Seed.FormatRunCode: unknown mode '" .. tostring(mode) .. "'")
	assert(l, "Seed.FormatRunCode: unknown lifebar '" .. tostring(lifebar) .. "'")
	assert(type(songListVersion) == "number" and songListVersion == floor(songListVersion)
		and songListVersion >= 0 and songListVersion <= Seed.MaxSongListVersion,
		"Seed.FormatRunCode: song list version must be a whole number from 0 to 999")
	-- songs-only runs add an O after the lifebar letter
	local text = Seed.Format(code) .. "-" .. m .. l .. (rules == "songs" and "O" or "") .. songListVersion
	if band then
		local f, c = band.floor, band.ceiling
		assert(f == floor(f) and c == floor(c) and f >= 1 and f <= c and c <= 99,
			"Seed.FormatRunCode: the band must be whole meters from 1 to 99, floor first")
		text = text .. "-" .. ("%02d%02d"):format(f, c)
	end
	return text
end

-- Read a typed run code or bare seed. Ignores case, dashes and spaces.
-- Returns a table, or nil and a reason:
--   { code = "7F3K92QD", mode = "standard", lifebar = "battery", songListVersion = 1,
--     band = { floor = 9, ceiling = 13 }, rules = "songs" or nil }
-- For a bare seed, mode, lifebar and songListVersion are nil; band is nil
-- for codes made before it was added. The song list number is 1 to 3
-- digits and the band always 4, so they can't be confused.

Seed.ParseRunCode = function(text)
	if type(text) ~= "string" then return nil, "not text" end
	local clean = text:upper():gsub("[%s%-]", "")

	local code, reason = Seed.Parse(clean:sub(1, Seed.Length))
	if not code then return nil, reason end

	local suffix = clean:sub(Seed.Length + 1)
	if suffix == "" then return { code = code } end

	local m, l, o, digits = suffix:match("^(%a)(%a)(%a?)(%d+)$")
	if not m then
		return nil, "after the seed comes a mode letter, a lifebar letter and a number, like SB1"
	end
	if o ~= "" and o ~= "O" then return nil, "'" .. o .. "' isn't a rules letter (O for songs only)" end
	if not mode_of_letter[m] then return nil, "'" .. m .. "' isn't a mode (Q, S, L, E or P)" end
	if not lifebar_of_letter[l] then return nil, "'" .. l .. "' isn't a lifebar (B or G)" end

	local band
	if #digits >= 5 then
		local f, c = tonumber(digits:sub(-4, -3)), tonumber(digits:sub(-2))
		digits = digits:sub(1, -5)
		if f < 1 or c < f then
			return nil, "the band's 4 digits are its lowest and highest meter, like 0913"
		end
		band = { floor = f, ceiling = c }
	end
	local version = tonumber(digits)
	if #digits > 3 then
		return nil, "the song list number must be from 0 to 999"
	end

	return {
		code = code,
		mode = mode_of_letter[m],
		lifebar = lifebar_of_letter[l],
		songListVersion = version,
		band = band,
		rules = o == "O" and "songs" or nil,
	}
end

Roguelike.Seed = Seed
return Seed
