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
