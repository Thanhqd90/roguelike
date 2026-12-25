-- -----------------------------------------------------------------------
-- Roguelike test runner. Run from anywhere with a standalone Lua 5.1:
--
--   lua5.1 tests/run.lua            run every test
--   lua5.1 tests/run.lua Payout     run only test files whose name
--                                   contains "Payout"
--
-- The modules under Scripts/Roguelike/ are loaded in a sandbox that holds
-- only safe standard Lua (no os, io, math.random or engine globals), so a
-- module that reaches for the engine fails here first.
--
-- This folder is outside Scripts/, so ITGmania never loads it.
-- -----------------------------------------------------------------------

local here = (arg and arg[0] or ""):match("^(.-)[^/\\]*$")
local root = here .. "../"

local MODULES = {
	"Random", "Seed", "RunState", "Payout", "Powerups",
	"Curses", "Shop", "Rewards", "Map", "Run", "Save",
	"SongPool", "SongResult", "Setup", "MapView", "ShopView", "ResultsView", "SummaryView", "Achievements", "AchievementsView", "BossFight", "Loadouts", "Folders", "FoldersView", "Version", "HeartsView", "Levels", "Recovery", "StyleView", "Heat", "Daily", "Themes", "Events", "Collection", "CollectionView", "Lifetime", "Titles", "SongLists", "ListView", "Hints",
}
local TEST_FILES = {
	"RandomTest", "SeedTest", "RunStateTest", "PayoutTest", "PowerupsTest",
	"CursesTest", "ShopTest", "RewardsTest", "MapTest", "RunTest", "SaveTest",
	"SongPoolTest", "SongResultTest", "SetupTest", "MapViewTest", "ShopViewTest", "ResultsViewTest", "SummaryViewTest", "AchievementsTest", "AchievementsViewTest", "BossFightTest", "LoadoutsTest", "FoldersTest", "VersionTest", "HeartsViewTest", "LevelsTest", "SongsOnlyTest", "RecoveryTest", "StyleViewTest", "HeatTest", "DailyTest", "ThemesTest", "EventsTest", "CollectionTest", "LifetimeTest", "SongListsTest", "HintsTest", "EndlessTest",
}

-- -----------------------------------------------------------------------
-- sandbox

local copy = function(t, without)
	local c = {}
	for k, v in pairs(t) do
		if not (without and without[k]) then c[k] = v end
	end
	return c
end

local make_sandbox = function()
	local env = {
		assert = assert, error = error, ipairs = ipairs, next = next,
		pairs = pairs, pcall = pcall, select = select, tonumber = tonumber,
		tostring = tostring, type = type, unpack = unpack,
		setmetatable = setmetatable, getmetatable = getmetatable,
		rawget = rawget, rawset = rawset, rawequal = rawequal,
		string = copy(string), table = copy(table),
		math = copy(math, { random = true, randomseed = true }),
		Roguelike = {},
	}
	setmetatable(env, {
		__index = function(_, k)
			error("plain-Lua module used global '" .. tostring(k) .. "', which isn't available outside the engine", 2)
		end,
	})
	for _, name in ipairs(MODULES) do
		local path = root .. "Scripts/Roguelike/" .. name .. ".lua"
		local chunk, err = loadfile(path)
		if not chunk then error("couldn't load " .. path .. ": " .. err) end
		setfenv(chunk, env)
		chunk()
	end
	return env.Roguelike
end

-- -----------------------------------------------------------------------
-- tiny test framework, passed to each test file

local tests = {}
local T = {}

T.test = function(name, fn) tests[#tests + 1] = { name = name, fn = fn } end

local show = function(v)
	if type(v) == "string" then return string.format("%q", v) end
	return tostring(v)
end

T.eq = function(actual, expected, msg)
	if actual ~= expected then
		error((msg and msg .. ": " or "") .. "expected " .. show(expected) .. ", got " .. show(actual), 2)
	end
end

T.ok = function(value, msg)
	if not value then error(msg or "expected a true value", 2) end
end

T.near = function(actual, expected, tolerance, msg)
	if math.abs(actual - expected) > tolerance then
		error((msg and msg .. ": " or "") .. "expected " .. expected .. " +/- " .. tolerance .. ", got " .. actual, 2)
	end
end

-- A song pool for tests: 12 songs at each meter from 6 to 16.
T.songPool = function(per_meter)
	local pool = {}
	for meter = 6, 16 do
		for i = 1, per_meter or 12 do
			pool[#pool + 1] = {
				id = string.format("Test Pack/Song %02d-%02d/Hard", meter, i),
				title = string.format("Song %d-%d", meter, i),
				artist = "Tester", pack = "Test Pack",
				meter = meter, bpm = 150, stream = 20, length = 110,
			}
		end
	end
	return pool
end

-- Clear every waiting reward: skip power-up rewards (10 coins each),
-- take the first choice of a level up or rest stop, which can't be
-- skipped, and leave an event (its last choice: Leave where it has one).
T.passRewards = function(R, run, pn)
	local player = R.RunState.GetPlayer(run, pn)
	while R.Rewards.Current(player) do
		local r = R.Rewards.Current(player)
		if r.kind == "level" or r.kind == "rest" then R.Rewards.Take(run, pn, 1)
		elseif r.kind == "event" then
			local pick = 1
			for i, o in ipairs(r.options) do if o.id == "Leave" or o.id == "WalkAway" then pick = i end end
			R.Rewards.Take(run, pn, pick)
		else R.Rewards.Skip(run, pn) end
	end
end

T.raises = function(fn, msg)
	if pcall(fn) then error(msg or "expected an error", 2) end
end

T.same = function(actual, expected, msg)
	local function walk(a, b, path)
		if type(a) ~= type(b) then
			error((msg and msg .. ": " or "") .. path .. ": expected " .. show(b) .. ", got " .. show(a), 4)
		end
		if type(a) ~= "table" then
			if a ~= b then error((msg and msg .. ": " or "") .. path .. ": expected " .. show(b) .. ", got " .. show(a), 4) end
			return
		end
		for k, v in pairs(b) do walk(a[k], v, path .. "." .. tostring(k)) end
		for k, v in pairs(a) do
			if b[k] == nil then walk(v, nil, path .. "." .. tostring(k)) end
		end
	end
	walk(actual, expected, "value")
end

-- -----------------------------------------------------------------------
-- run

local filter = arg and arg[1]
local passed, failed = 0, 0

for _, file in ipairs(TEST_FILES) do
	if not filter or file:find(filter, 1, true) then
		tests = {}
		local chunk = assert(loadfile(here .. "Roguelike/" .. file .. ".lua"))
		chunk(T, make_sandbox)

		print(file)
		for _, t in ipairs(tests) do
			local ok, err = pcall(t.fn)
			if ok then
				passed = passed + 1
				print("  ok    " .. t.name)
			else
				failed = failed + 1
				print("  FAIL  " .. t.name)
				print("        " .. tostring(err))
			end
		end
	end
end

print(string.format("\n%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
