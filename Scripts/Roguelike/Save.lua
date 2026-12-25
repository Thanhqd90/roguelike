-- -----------------------------------------------------------------------
-- Roguelike: saving and loading a run
--
-- A run is plain data, so saving it is turning it into JSON text and back.
-- The engine layer writes the text to the profile folder after every song,
-- purchase and choice, and reads it back on Continue.
--
-- Written here rather than using the engine's JSON functions, so it can be
-- tested outside ITGmania and always gives the same text for the same run:
--   * object keys are written in sorted order
--   * whole numbers are written in full (seeds go past 2^31, which
--     string.format("%d") gets wrong in Lua 5.1 on Windows)
--   * a table with keys 1..n is an array; an empty table is written as {}
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Save = {}

local floor, format, concat = math.floor, string.format, table.concat

-- -----------------------------------------------------------------------
-- encoding

local ESCAPES = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }

local encode_string = function(s)
	return '"' .. s:gsub('[%c"\\]', function(c)
		return ESCAPES[c] or format("\\u%04x", c:byte())
	end) .. '"'
end

local encode_number = function(n)
	assert(n == n and n ~= math.huge and n ~= -math.huge, "Save: can't save a number that isn't finite")
	if n == floor(n) and n > -2^53 and n < 2^53 then return format("%.0f", n) end
	return format("%.17g", n)
end

-- Is t an array (keys exactly 1..n, n >= 1)?
local array_length = function(t)
	local n = 0
	for k in pairs(t) do
		if type(k) ~= "number" or k < 1 or k ~= floor(k) then return nil end
		n = n + 1
	end
	for i = 1, n do
		if t[i] == nil then return nil end
	end
	return n > 0 and n or nil
end

local encode

encode = function(v, seen, out)
	local t = type(v)
	if t == "string" then
		out[#out + 1] = encode_string(v)
	elseif t == "number" then
		out[#out + 1] = encode_number(v)
	elseif t == "boolean" then
		out[#out + 1] = tostring(v)
	elseif t == "table" then
		assert(not seen[v], "Save: the run contains a table twice or a cycle")
		seen[v] = true
		local n = array_length(v)
		if n then
			out[#out + 1] = "["
			for i = 1, n do
				if i > 1 then out[#out + 1] = "," end
				encode(v[i], seen, out)
			end
			out[#out + 1] = "]"
		else
			local keys = {}
			for k in pairs(v) do
				assert(type(k) == "string", "Save: tables must use string keys, or be arrays")
				keys[#keys + 1] = k
			end
			table.sort(keys)
			out[#out + 1] = "{"
			for i, k in ipairs(keys) do
				if i > 1 then out[#out + 1] = "," end
				out[#out + 1] = encode_string(k)
				out[#out + 1] = ":"
				encode(v[k], seen, out)
			end
			out[#out + 1] = "}"
		end
		seen[v] = nil
	else
		error("Save: can't save a " .. t)
	end
end

Save.Encode = function(value)
	local out = {}
	encode(value, {}, out)
	return concat(out)
end

-- -----------------------------------------------------------------------
-- decoding

local decode_error = function(text, i, what)
	error(format("Save: bad save data at character %d: %s", i, what), 0)
end

local skip = function(text, i)
	return text:find("[^ \t\r\n]", i) or #text + 1
end

local utf8_char = function(cp)
	if cp < 0x80 then return string.char(cp) end
	if cp < 0x800 then
		return string.char(0xC0 + floor(cp / 0x40), 0x80 + cp % 0x40)
	end
	return string.char(0xE0 + floor(cp / 0x1000), 0x80 + floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
end

local decode_value

local decode_string = function(text, i)
	-- i is at the opening quote
	local parts, j = {}, i + 1
	while true do
		local c = text:sub(j, j)
		if c == "" then decode_error(text, j, "unfinished text") end
		if c == '"' then return concat(parts), j + 1 end
		if c == "\\" then
			local e = text:sub(j + 1, j + 1)
			local simple = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }
			if simple[e] then
				parts[#parts + 1] = simple[e]
				j = j + 2
			elseif e == "u" then
				local hex = text:sub(j + 2, j + 5)
				if not hex:match("^%x%x%x%x$") then decode_error(text, j, "bad \\u escape") end
				parts[#parts + 1] = utf8_char(tonumber(hex, 16))
				j = j + 6
			else
				decode_error(text, j, "bad escape")
			end
		else
			parts[#parts + 1] = c
			j = j + 1
		end
	end
end

decode_value = function(text, i)
	i = skip(text, i)
	local c = text:sub(i, i)
	if c == "{" then
		local obj = {}
		i = skip(text, i + 1)
		if text:sub(i, i) == "}" then return obj, i + 1 end
		while true do
			if text:sub(i, i) ~= '"' then decode_error(text, i, "expected a key") end
			local key
			key, i = decode_string(text, i)
			i = skip(text, i)
			if text:sub(i, i) ~= ":" then decode_error(text, i, "expected ':'") end
			obj[key], i = decode_value(text, i + 1)
			i = skip(text, i)
			local d = text:sub(i, i)
			if d == "}" then return obj, i + 1 end
			if d ~= "," then decode_error(text, i, "expected ',' or '}'") end
			i = skip(text, i + 1)
		end
	elseif c == "[" then
		local arr = {}
		i = skip(text, i + 1)
		if text:sub(i, i) == "]" then return arr, i + 1 end
		while true do
			arr[#arr + 1], i = decode_value(text, i)
			i = skip(text, i)
			local d = text:sub(i, i)
			if d == "]" then return arr, i + 1 end
			if d ~= "," then decode_error(text, i, "expected ',' or ']'") end
			i = i + 1
		end
	elseif c == '"' then
		return decode_string(text, i)
	elseif text:sub(i, i + 3) == "true" then
		return true, i + 4
	elseif text:sub(i, i + 4) == "false" then
		return false, i + 5
	elseif text:sub(i, i + 3) == "null" then
		return nil, i + 4
	else
		local num = text:match("^-?%d+%.?%d*[eE]?[-+]?%d*", i)
		if not num or num == "" or not tonumber(num) then decode_error(text, i, "unexpected character") end
		return tonumber(num), i + #num
	end
end

Save.Decode = function(text)
	local ok, value, i = pcall(decode_value, text, 1)
	if not ok then return nil, value end
	if skip(text, i) <= #text then return nil, "Save: extra data after the run" end
	return value
end

-- -----------------------------------------------------------------------
-- runs

-- Text to write to the save file.
Save.Write = function(run)
	return Save.Encode(run)
end

-- A run from save file text. Returns the run, or nil and a reason.
-- Saves from a newer version of the mod are refused; older ones are
-- upgraded here as the format changes.
Save.Read = function(text)
	local run, err = Save.Decode(text or "")
	if not run then return nil, err end
	if type(run) ~= "table" or type(run.version) ~= "number" or type(run.players) ~= "table" then
		return nil, "Save: this isn't a saved run"
	end
	if run.version > Roguelike.RunState.Version then
		return nil, "Save: this run was saved by a newer version of the mod"
	end
	if run.version < 2 then
		-- rest stops were removed: they become shops, so the run carries on
		-- and songs gained difficulty labels: older ones pay as Normal
		for _, node in pairs(type(run.map) == "table" and run.map.nodes or {}) do
			if node.kind == "rest" then node.kind = "shop" end
			if not node.tier then
				if node.kind == "song" then node.tier = "normal"
				elseif node.kind == "elite" or node.kind == "boss" or node.kind == "miniboss" then node.tier = node.kind end
			end
		end
		for _, player in pairs(run.players) do player.restedAt = nil end
		run.version = 2
	end
	-- a level-up waiting from an older version may offer a reward that's
	-- gone (Beta 0.2 removed Heal): drop it, and draw again if none is left
	local Levels = Roguelike.Levels
	if Levels then
		for pn, player in pairs(run.players) do
			for _, reward in ipairs(type(player) == "table" and player.rewards or {}) do
				if reward.kind == "level" and type(reward.choices) == "table" then
					local kept = {}
					for _, id in ipairs(reward.choices) do
						if Levels.ById[id] then kept[#kept + 1] = id end
					end
					if #kept == 0 then kept = Levels.Draw(run, pn, (tostring(reward.id):match("^level/(.*)$") or "save")) end
					reward.choices = kept
				end
			end
		end
	end
	return run
end

Roguelike.Save = Save
return Save
