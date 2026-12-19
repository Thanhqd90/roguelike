local T, sandbox = ...
local R = sandbox()
local test, eq, ok = T.test, T.eq, T.ok

test("the build has a name and a MAJOR.MINOR.PATCH number", function()
	local v = R.Version
	ok(type(v.name) == "string" and v.name ~= "", "name")
	ok(v.number:match("^%d+%.%d+%.%d+$") ~= nil, "number " .. tostring(v.number))
	-- the name shows the same MAJOR.MINOR
	local major, minor = v.number:match("^(%d+)%.(%d+)")
	ok(v.name:find(major .. "." .. minor, 1, true) ~= nil, "name " .. v.name .. " vs " .. v.number)
end)
