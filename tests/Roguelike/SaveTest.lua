local T, sandbox = ...
local R = sandbox()
local Save = R.Save
local test, eq, ok = T.test, T.eq, T.ok

test("plain values encode as JSON", function()
	eq(Save.Encode(true), "true")
	eq(Save.Encode(12), "12")
	eq(Save.Encode(-3), "-3")
	eq(Save.Encode(0.9742), "0.97419999999999995")
	eq(Save.Encode("hi"), '"hi"')
	eq(Save.Encode({ 1, 2, 3 }), "[1,2,3]")
	eq(Save.Encode({}), "{}")
end)

test("object keys are written in sorted order", function()
	eq(Save.Encode({ b = 1, a = 2, c = { z = true, y = false } }), '{"a":2,"b":1,"c":{"y":false,"z":true}}')
end)

test("large whole numbers are written in full", function()
	eq(Save.Encode(2^40 - 1), "1099511627775")
	eq(Save.Encode(2147483562), "2147483562")
	eq(Save.Decode(Save.Encode(2^40 - 1)), 2^40 - 1)
end)

test("text with quotes, backslashes, control characters and UTF-8 round-trips", function()
	local s = 'He said "hi"\\ \n\ttab \1 caf\195\169 \227\131\135'
	eq(Save.Decode(Save.Encode(s)), s)
	eq(Save.Encode("a\1b"), '"a\\u0001b"')
end)

test("decoding reads escapes, whitespace and nesting", function()
	T.same(Save.Decode(' { "a" : [ 1 , 2.5 , -3e2 ] , "b" : "x\\u00e9\\n" , "c" : null } '),
		{ a = { 1, 2.5, -300 }, b = "x\195\169\n" })
end)

test("numbers round-trip exactly", function()
	for _, n in ipairs({ 0, 1, -1, 0.1, 1 / 3, 123456.789, 2^53 - 1, 1e-7 }) do
		eq(Save.Decode(Save.Encode(n)), n, tostring(n))
	end
end)

test("bad data gives an error message, not a crash", function()
	for _, text in ipairs({ "", "{", '{"a":}', "[1,]", '"open', "{} extra", "nope", '{"a" 1}' }) do
		local v, err = Save.Decode(text)
		eq(v, nil, text)
		eq(type(err), "string", text)
	end
end)

test("things that can't be saved are refused", function()
	local cyclic = {}
	cyclic.self = cyclic
	T.raises(function() Save.Encode(cyclic) end)
	T.raises(function() Save.Encode({ f = function() end }) end)
	T.raises(function() Save.Encode({ [true] = 1 }) end)
	T.raises(function() Save.Encode(0 / 0) end)
	T.raises(function() Save.Encode({ [1] = "a", [3] = "c" }) end, "sparse arrays")
end)

test("the same run always saves to the same text", function()
	local make = function()
		return R.Run.New({ seed = 77, mode = "standard", lifebar = "gauge", songListVersion = 2, songs = T.songPool() })
	end
	eq(Save.Write(make()), Save.Write(make()))
end)

test("Read refuses text that isn't a saved run, or is from a newer version", function()
	local run = R.Run.New({ seed = 1, mode = "quick", lifebar = "battery", songListVersion = 1, songs = T.songPool() })
	ok(Save.Read(Save.Write(run)))
	eq(Save.Read("[1,2]"), nil)
	eq(Save.Read(nil), nil)
	run.version = R.RunState.Version + 1
	local loaded, err = Save.Read(Save.Write(run))
	eq(loaded, nil)
	ok(err:find("newer", 1, true))
end)

test("a version 1 save loads with its rest stops turned into shops", function()
	local run = R.Run.New({ seed = 3, mode = "quick", lifebar = "battery", songListVersion = 1, songs = T.songPool() })
	local id = run.map.columns[2][1]
	run.map.nodes[id].kind = "rest"
	run.players.P1.restedAt = id
	run.version = 1
	local loaded = assert(Save.Read(Save.Write(run)))
	eq(loaded.version, R.RunState.Version)
	eq(loaded.map.nodes[id].kind, "shop")
	eq(loaded.players.P1.restedAt, nil)
end)

test("a Beta 0.1 save waiting on a level-up drops the Heal reward it offered", function()
	local run = R.Run.New({ seed = 5, mode = "standard", lifebar = "battery", songListVersion = 1, songs = T.songPool() })
	local p = run.players.P1
	p.rewards = {
		{ id = "level/2", kind = "level", choices = { "Heal", "Coins", "Lucky" } },
		{ id = "level/3", kind = "level", choices = { "Heal" } },
	}
	local loaded = assert(Save.Read(Save.Write(run)))
	local first, second = loaded.players.P1.rewards[1], loaded.players.P1.rewards[2]
	eq(#first.choices, 2)
	eq(first.choices[1], "Coins")
	eq(first.choices[2], "Lucky")
	-- nothing left: drawn again from the level's own stream
	eq(#second.choices, R.Levels.Choices)
	for _, id in ipairs(second.choices) do ok(R.Levels.ById[id], id) end
	eq(R.Rewards.Take(loaded, "P1", 1), true)
end)
