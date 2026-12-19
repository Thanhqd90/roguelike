local T, sandbox = ...
local Seed = sandbox().Seed
local test, eq, ok = T.test, T.eq, T.ok

test("alphabet has 32 characters and no look-alikes", function()
	eq(#Seed.Alphabet, 32)
	for _, c in ipairs({ "0", "O", "1", "I" }) do
		ok(not Seed.Alphabet:find(c, 1, true), c .. " is in the alphabet")
	end
end)

test("encode and decode round-trip, including both ends", function()
	for _, n in ipairs({ 0, 1, 31, 32, 12345, 987654321, 2^40 - 1 }) do
		local code = Seed.Encode(n)
		eq(#code, 8)
		eq(Seed.Decode(code), n)
	end
	eq(Seed.Encode(0), "22222222")
	eq(Seed.Encode(2^40 - 1), "ZZZZZZZZ")
end)

test("Format splits into two groups of four", function()
	eq(Seed.Format("7F3K92QD"), "7F3K-92QD")
end)

test("Parse ignores case, dashes and spaces", function()
	eq(Seed.Parse("7f3k-92qd"), "7F3K92QD")
	eq(Seed.Parse(" 7F3K 92QD "), "7F3K92QD")
end)

test("Parse refuses look-alikes and wrong lengths", function()
	local code, reason = Seed.Parse("7F3K-92Q0")
	eq(code, nil)
	ok(reason:find("0", 1, true), "reason should name the bad character")
	eq(Seed.Parse("7F3K-92QO"), nil)
	eq(Seed.Parse("7F3K-92QI"), nil)
	eq(Seed.Parse("7F3K-921D"), nil)
	eq(Seed.Parse("7F3K92Q"), nil)
	eq(Seed.Parse("7F3K92QDD"), nil)
	eq(Seed.Parse(nil), nil)
end)

test("Encode and Decode refuse bad input", function()
	T.raises(function() Seed.Encode(-1) end)
	T.raises(function() Seed.Encode(2^40) end)
	T.raises(function() Seed.Encode(1.5) end)
	T.raises(function() Seed.Decode("7F3K92Q0") end)
	T.raises(function() Seed.Decode("SHORT") end)
end)

-- -----------------------------------------------------------------------
-- run codes

test("FormatRunCode builds seed, mode, lifebar and song list", function()
	eq(Seed.FormatRunCode("7F3K92QD", "standard", "battery", 1), "7F3K-92QD-SB1")
	eq(Seed.FormatRunCode("7F3K92QD", "quick", "gauge", 12), "7F3K-92QD-QG12")
	eq(Seed.FormatRunCode("7F3K92QD", "long", "battery", 999), "7F3K-92QD-LB999")
	eq(Seed.FormatRunCode("7F3K92QD", "endless", "gauge", 2), "7F3K-92QD-EG2")
	eq(Seed.FormatRunCode("7F3K92QD", "path", "battery", 1), "7F3K-92QD-PB1")
end)

test("FormatRunCode refuses bad settings", function()
	T.raises(function() Seed.FormatRunCode("7F3K-92QD", "standard", "battery", 1) end)
	T.raises(function() Seed.FormatRunCode("7F3K92QD", "daily", "battery", 1) end)
	T.raises(function() Seed.FormatRunCode("7F3K92QD", "standard", "hearts", 1) end)
	T.raises(function() Seed.FormatRunCode("7F3K92QD", "standard", "battery", -1) end)
	T.raises(function() Seed.FormatRunCode("7F3K92QD", "standard", "battery", 1000) end)
end)

test("ParseRunCode reads a full run code", function()
	T.same(Seed.ParseRunCode("7F3K-92QD-SB1"),
		{ code = "7F3K92QD", mode = "standard", lifebar = "battery", songListVersion = 1 })
	T.same(Seed.ParseRunCode("7f3k 92qd qg12"),
		{ code = "7F3K92QD", mode = "quick", lifebar = "gauge", songListVersion = 12 })
	T.same(Seed.ParseRunCode("7F3K92QDPB3"),
		{ code = "7F3K92QD", mode = "path", lifebar = "battery", songListVersion = 3 })
end)

test("run codes carry the band in 4 digits after the song list number", function()
	eq(Seed.FormatRunCode("7F3K92QD", "standard", "battery", 2, { floor = 9, ceiling = 13 }), "7F3K-92QD-SB2-0913")
	eq(Seed.FormatRunCode("7F3K92QD", "quick", "battery", 123, { floor = 12, ceiling = 14 }), "7F3K-92QD-QB123-1214")
	T.same(Seed.ParseRunCode("7F3K-92QD-SB2-0913"),
		{ code = "7F3K92QD", mode = "standard", lifebar = "battery", songListVersion = 2, band = { floor = 9, ceiling = 13 } })
	-- typed without dashes, and with a 3-digit song list number
	T.same(Seed.ParseRunCode("7f3k92qdqb1231214"),
		{ code = "7F3K92QD", mode = "quick", lifebar = "battery", songListVersion = 123, band = { floor = 12, ceiling = 14 } })
	-- a band upside down, or a meter 0
	eq(Seed.ParseRunCode("7F3K-92QD-SB2-1309"), nil)
	eq(Seed.ParseRunCode("7F3K-92QD-SB2-0009"), nil)
	T.raises(function() Seed.FormatRunCode("7F3K92QD", "standard", "battery", 2, { floor = 9, ceiling = 100 }) end)
	T.raises(function() Seed.FormatRunCode("7F3K92QD", "standard", "battery", 2, { floor = 11, ceiling = 9 }) end)
end)

test("song list 0 is the player's own folders", function()
	eq(Seed.FormatRunCode("7F3K92QD", "standard", "battery", 0, { floor = 9, ceiling = 11 }), "7F3K-92QD-SB0-0911")
	T.same(Seed.ParseRunCode("7F3K-92QD-SB0-0911"),
		{ code = "7F3K92QD", mode = "standard", lifebar = "battery", songListVersion = 0, band = { floor = 9, ceiling = 11 } })
	eq(Seed.ParseRunCode("7F3K-92QD-SB0").songListVersion, 0)
end)

test("ParseRunCode reads a bare seed with no settings", function()
	T.same(Seed.ParseRunCode("7F3K-92QD"), { code = "7F3K92QD" })
end)

test("every mode and lifebar round-trips", function()
	for mode in pairs(Seed.ModeLetters) do
		for lifebar in pairs(Seed.LifebarLetters) do
			local r = Seed.ParseRunCode(Seed.FormatRunCode("ZZZZ2222", mode, lifebar, 7))
			eq(r.mode, mode)
			eq(r.lifebar, lifebar)
			eq(r.songListVersion, 7)
		end
	end
end)

test("ParseRunCode refuses bad run codes, with a reason", function()
	local bad = {
		"7F3K-92QD-XB1",    -- no mode X
		"7F3K-92QD-SX1",    -- no lifebar X
		"7F3K-92QD-SB",     -- no song list number
		"7F3K-92QD-SB1000", -- more than 3 digits
		"7F3K-92QD-S",
		"7F3K-92QD-SB1X",
		"7F3K-92Q0-SB1",    -- bad seed character
		"7F3K",
	}
	for _, text in ipairs(bad) do
		local r, reason = Seed.ParseRunCode(text)
		eq(r, nil, text)
		eq(type(reason), "string", text)
	end
	eq(Seed.ParseRunCode(nil), nil)
end)

test("FromEntropy is deterministic, in range, and spreads out", function()
	eq(Seed.FromEntropy(1734500000, 42), Seed.FromEntropy(1734500000, 42))
	local seen, n = {}, 0
	for t = 1734500000, 1734500200 do
		local s = Seed.FromEntropy(t)
		ok(s >= 0 and s < 2^40 and s == math.floor(s), "out of range: " .. s)
		if not seen[s] then n = n + 1 end
		seen[s] = true
	end
	eq(n, 201, "consecutive times should give different seeds")
	-- neighbouring inputs shouldn't share a first character
	ok(Seed.Encode(Seed.FromEntropy(1)):sub(1, 4) ~= Seed.Encode(Seed.FromEntropy(2)):sub(1, 4))
end)
