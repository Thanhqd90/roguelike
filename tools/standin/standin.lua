-- -----------------------------------------------------------------------
-- A stand-in engine: runs the roguelike's screens (style, setup, folders,
-- map, shop, a song's hooks, results, summary, achievements) against stub
-- actors, to catch Lua errors and layout problems before testing in
-- ITGmania. It plays a whole run, then opens each screen and presses
-- through it.
--
--   lua5.1 tools/standin/standin.lua [theme dir] [4:3]
--
-- Ends with "SMOKE OK" when nothing broke. The layout audit (audit.lua)
-- prints text that sticks out of its box, goes off screen or overlaps
-- other text, and should say "LAYOUT AUDIT: 0 issue(s)". It skips drop
-- shadows and text hidden under a nearly opaque quad drawn after it.
-- "4:3" runs at 640x480 instead of 854x480.
--
-- Not a test of the engine itself: anything engine-specific still needs
-- a check in the game.
-- -----------------------------------------------------------------------
local here = arg[0]:match("^(.*[/\\])") or ""
local root = (arg[1] and arg[1] ~= "4:3" and arg[1] or (here .. "../..")) .. "/"
local narrow = arg[1] == "4:3" or arg[2] == "4:3"
AUDIT_ROOT = root
dofile(here .. "audit.lua")

-- ---------------------------------------------------------------- stubs
local log = {}
local function chain() local o; o = setmetatable({}, { __index = function() return function() return o end end }); return o end

_screen = narrow and { w = 640, h = 480, cx = 320, cy = 240 } or { w = 854, h = 480, cx = 427, cy = 240 }
function color(hex)
	local h = hex:gsub("^#", "")
	local v = function(i) return tonumber(h:sub(i, i + 1), 16) / 255 end
	return { v(1), v(3), v(5), #h >= 8 and v(7) or 1 }
end
function ivalues(t) local i = 0; return function() i = i + 1; return t[i] end end
function ToEnumShortString(e) return (tostring(e):gsub("^.-_", "")) end
function Warn(s) print("WARN " .. s) end
PLAYER_1, PLAYER_2 = "PlayerNumber_P1", "PlayerNumber_P2"
PlayerNumber = { PLAYER_1, PLAYER_2 }
function Year() return 2026 end
-- every part of the clock reads 2026, so the stand-in's random seeds (and
-- the runs they make) stay the same; the daily's key is "2026-2027-2026"
MonthOfYear, DayOfMonth, Hour, Minute, Second = Year, Year, Year, Year, Year
function GetTimeSinceStart() return 12.5 end

local files = {}
local profile_dir = "/Save/LocalProfiles/00000000/"
local po = { life = "LifeType_Bar", lives = 4 }
function po:LifeSetting(v) if v then self.life = v; return self end return self.life end
function po:BatteryLives(v) if v then self.lives = v; return self end return self.lives end
function po:DisableTimingWindow() return self end
po.opts = { NoMines = true, Little = false, NoHolds = false, NoRolls = false, NoJumps = false, NoHands = false, NoQuads = false, NoStretch = false, NoLifts = false, Hidden = 0, Sudden = 0, Drunk = 0, Shuffle = false, Tornado = 0, Boost = 0, Reverse = 1, Tilt = 0, Skew = 0,
	Tipsy = 0, Mirror = false, Left = false, Right = false, Mini = 0, Blink = 0, Flip = 0, Invert = 0, Wave = 0, Bumpy = 0, Beat = 0, Dizzy = 0, Confusion = 0, Brake = 0, Dark = 0, Expand = 0, Split = 0, Alternate = 0, Twirl = 0,
	Stealth = 0, RandomVanish = 0, RandomSpeed = 0, Boomerang = 0, Zigzag = 0, PulseOuter = 0, Cross = 0 }
for _, name in ipairs({ "NoMines", "Little", "NoHolds", "NoRolls", "NoJumps", "NoHands", "NoQuads", "NoStretch", "NoLifts", "Hidden", "Sudden", "Drunk", "Shuffle", "Tornado", "Boost", "Reverse", "Tilt", "Skew",
	"Tipsy", "Mirror", "Left", "Right", "Mini", "Blink", "Flip", "Invert", "Wave", "Bumpy", "Beat", "Dizzy", "Confusion", "Brake", "Dark", "Expand", "Split", "Alternate", "Twirl",
	"Stealth", "RandomVanish", "RandomSpeed", "Boomerang", "Zigzag", "PulseOuter", "Cross" }) do
	po[name] = function(self, v) if v ~= nil then self.opts[name] = v; return self end return self.opts[name] end
end
SONG_BEAT = 0
function GetNotefieldX() return 213 end
po.speed = { MMod = 650 }
EASES = {}
for _, name in ipairs({ "CMod", "MMod", "XMod" }) do
	po[name] = function(self, v, sp)
		if v ~= nil then self.speed = { [name] = v }; EASES[#EASES + 1] = name .. " " .. v .. " @" .. tostring(sp); return self end
		return self.speed[name]
	end
end
function Trace(s) print("TRACE " .. s) end
SONG_SECONDS = 50
GAMESTATE = {
	SetCurrentSong = function(_, so) CURRENT_SONG = so end,
	SetCurrentSteps = function() end,
	GetPlayerState = function() return { GetPlayerOptions = function() return po end, GetPlayerOptionsString = function() return OPTSTRING end, ApplyPreferredOptionsToOtherLevels = function() APPLIED_PREF = (APPLIED_PREF or 0) + 1 end } end,
	GetMasterPlayerNumber = function() return PLAYER_1 end,
	GetSongPosition = function() return { GetMusicSeconds = function() return SONG_SECONDS end, GetSongBeat = function() return SONG_BEAT end, GetCurBPS = function() return 2.5 end } end,
	GetCurrentSong = function() return CURRENT_SONG end,
	GetCurrentSteps = function() return {} end,
	GetNumSidesJoined = function() return 1 end,
	GetCurrentStyle = function() return { GetStepsType = function() return "StepsType_Dance_Single" end } end,
}
PROFILEMAN = {
	IsPersistentProfile = function() return true end,
	GetProfileDir = function() return profile_dir end,
	GetPlayerName = function() return "Tester" end,
	-- the chart's saved scores, best first: this song's 93.12% beat 91.05%
	GetProfile = function() return { GetHighScoreList = function() return { GetHighScores = function()
		return { { GetPercentDP = function() return 0.9312 end }, { GetPercentDP = function() return 0.9105 end } }
	end } end } end,
}
FILEMAN = {
	DoesFileExist = function(_, p) return files[p] ~= nil end,
	-- "dir/*.txt": the file names in dir with that extension, without the dir
	GetDirListing = function(_, pattern)
		local dir, ext = pattern:match("^(.*/)%*(%.%w+)$")
		local out = {}
		for path in pairs(files) do
			local name = path:sub(#dir + 1)
			if path:sub(1, #dir) == dir and not name:find("/", 1, true) and name:sub(-#ext):lower() == ext:lower() then
				out[#out + 1] = name
			end
		end
		table.sort(out)
		return out
	end,
}
RageFileUtil = { CreateRageFile = function()
	local f = {}
	function f:Open(p, mode) self.p, self.mode = p, mode; return mode == 2 or files[p] ~= nil end
	function f:Read() return files[self.p] end
	function f:Write(s) files[self.p] = s end
	function f:Close() end
	function f:destroy() end
	return f
end }
SOUND = { PlayOnce = function(_, p) log[#log + 1] = "sound " .. p end }
THEME = { GetPathS = function(_, a, b) return a .. " " .. b end, GetString = function(_, a, b) return b end }

-- a fake song list: Club Fantastic-like meters. STANDIN_LONG=1 gives the
-- songs long real-world-style titles, artists and a long folder name, to
-- find text that gets squeezed or cut on real song lists.
local LONG_NAMES = os.getenv("STANDIN_LONG") ~= nil
local LONG_PACK = LONG_NAMES and "DDRMAX2 -Dance Dance Revolution 7thMIX- (AC) (Japan)" or "Long Pack"
local LONG_TITLES = { "MAXX UNLIMITED (Extended Club Version)", "Brilliant 2U (K.O.G G3 Mix) ~Orchestra Groove~",
	"日本語の曲名 ~Remastered for EXTREME~", "Love Is The Power -Re:born- (Long Version)",
	"V ~for EXTREME~", "PARANOiA Rebirth (Hyper Survivor Mix)" }
local LONG_ARTISTS = { "DJ TAKA feat. Someone With A Very Long Stage Name", "NAOKI underground vs. good-cool ft. Pal Joey",
	"Various Artists (Konami Original Soundtrack Team)" }
local meters = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 9, 10, 10, 11, 11, 12, 13 }
local songs = {}
for i = 1, 40 do
	local steps = {}
	for d, diff in ipairs({ "Easy", "Medium", "Hard", "Challenge" }) do
		local m = meters[(i + d * 3) % #meters + 1]
		steps[#steps + 1] = { GetDifficulty = function() return "Difficulty_" .. diff end, GetMeter = function() return m end,
			-- notes per measure: an intro, streams and breaks that differ by song and meter
			GetNotesPerMeasure = function()
				local npm = {}
				for k = 1, 48 do
					local phase = (k + i * 3) % 12
					npm[k] = (k <= 4 or k > 46) and 2 or (phase < m - 3 and (m >= 11 and 20 or 16) or 4 + (k % 4) * 2)
				end
				return npm
			end,
			-- a tap count for boss HP: 60 a meter, as a chart might have
			GetRadarValues = function() return { GetValue = function(_, cat) return cat == "RadarCategory_TapsAndHolds" and m * 60 or 0 end } end }
	end
	songs[i] = {
		GetSongDir = function() return "/Songs/Club Fantastic Season 1/Song " .. i .. "/" end,
		GetDisplayMainTitle = function()
			if LONG_NAMES then return LONG_TITLES[(i - 1) % #LONG_TITLES + 1] .. " " .. i end
			return "Song " .. i .. (i % 2 == 0 and " (Extended Remix of a Really Long Title)" or "")
		end,
		-- the Japanese long title has a romanized one, as DDR simfiles do
		GetTranslitMainTitle = function() return LONG_NAMES and ("Nihongo no Kyokumei ~Remastered for EXTREME~ " .. i) or nil end,
		GetDisplayArtist = function()
			if LONG_NAMES then return LONG_ARTISTS[(i - 1) % #LONG_ARTISTS + 1] end
			return i % 2 == 0 and "DJ Somebody feat. Another Long Artist Name" or "Artist"
		end,
		GetDisplayBpms = function() return { 140, 160 } end,
		MusicLengthSeconds = function() return 120 end,
		GetLastSecond = function() return 118 end,
		GetLastBeat = function() return 300 end,
		GetTimingData = function() return { GetElapsedTimeFromBeat = function(_, b) return b * 60 / 180 end, GetBeatFromElapsedTime = function(_, t) return t * 180 / 60 end } end,
		GetStepsByStepsType = function() return steps end,
		GetOneSteps = function(_, _, d) for _, st in ipairs(steps) do if st:GetDifficulty() == d then return st end end end,
	}
end
local long_songs = {}
for i = 1, 40 do
	local base = songs[i]
	long_songs[i] = setmetatable({
		GetSongDir = function() return "/Songs/" .. LONG_PACK .. "/Long " .. i .. "/" end,
		GetDisplayMainTitle = function() return LONG_NAMES and (LONG_TITLES[(i + 2) % #LONG_TITLES + 1] .. " " .. i) or ("Long " .. i) end,
		MusicLengthSeconds = function() return 150 + (i % 8) * 5 end,
	}, { __index = base })
end
GROUPS = { ["Club Fantastic Season 1"] = songs, [LONG_PACK] = long_songs }
SONGMAN = {
	FindSong = function(_, p)
		for _, list in pairs(GROUPS) do
			for _, so in ipairs(list) do if so:GetSongDir():find(p, 1, true) then return so end end
		end
	end,
	GetSongGroupNames = function() return { LONG_PACK, "Club Fantastic Season 1" } end,
	GetSongsInGroup = function(_, g) return GROUPS[g] or {} end,
}

local redirected = {}
local callbacks = {}
local transitions = {}
local meter = { lives = 0 }
function meter:GetLivesLeft() return self.lives end
function meter:ChangeLives(d) self.lives = self.lives + d end
local screen = {
	SetNextScreenName = function(self, n) NEXT_SCREEN = n; return self end,
	GetLifeMeter = function() return GAUGE_ON and GAUGE_METER or meter end,
	GetChild = function(_, name) if name == "PlayerP1" then return PLAYER_ACTOR end end,
	AddInputCallback = function(_, f) callbacks[#callbacks + 1] = function(...) local r = f(...); if AUDIT and ROOT then AUDIT(ALL(), CUR_SCREEN or "?") end; return r end end,
	StartTransitioningScreen = function(_, sm) transitions[#transitions + 1] = sm end,
	-- ScreenTextEntry's settings, when one is opened on top
	Load = function(_, settings) TEXT_ENTRY = settings end,
}
SCREENMAN = {
	AddNewScreenToTop = function(_, name) TOP_SCREEN_ADDED = name end,
	GetTopScreen = function() return screen end,
	set_input_redirected = function(_, p, v) redirected[p] = v end,
}

-- actors: Def.X returns its table; the tree is built from those tables
local all = {}
function ALL() return all end
DATA_KEYS = { dyn = 1, parent = 1, name = 1, px = 1, py = 1, zx = 1, zy = 1, alpha = 1, w = 1, h = 1, ha = 1, va = 1, maxw = 1, maxh = 1, wrap = 1, vspace = 1, tint = 1, update = 1, rot = 1, verts = 1 }
local function make_actor(def, parent)
	local a = { def = def, children = {}, name = def.Name, parent = parent, text = def.Text or "", shown = true }
	local methods = {
		GetChild = function(self, n)
			for _, c in ipairs(self.children) do if c.name == n then return c end end
			error("no child " .. tostring(n) .. " under " .. tostring(self.name), 2)
		end,
		GetParent = function(self) return self.parent end,
		settext = function(self, s) assert(type(s) == "string", "settext needs a string, got " .. type(s)); self.text = s; self.dyn = true; return self end,
		visible = function(self, v) self.shown = v; return self end,
		GetZoomedWidth = function(self)
			if self.def.Class == "BitmapText" and Measure then return (Measure(self)) * (self.zx or 1) end
			return (self.w or 1) * (self.zx or 1)
		end,
		GetWidth = function(self) if Measure and self.def.Class == "BitmapText" then return select(4, Measure(self)) end return self.w or 1 end,
		-- the command on the actor and its children, as the engine does
		playcommand = function(self, name, params) RUN_COMMAND(self, name .. "Command", params); return self end,
		GetHeight = function(self) if Measure and self.def.Class == "BitmapText" then return select(2, Measure(self)) end return self.h or 1 end,
		x = function(self, v) assert(type(v) == "number", "x needs a number"); self.px = v; return self end,
		y = function(self, v) assert(type(v) == "number", "y needs a number"); self.py = v; return self end,
		addx = function(self, v) self.px = (self.px or 0) + v; return self end,
		addy = function(self, v) self.py = (self.py or 0) + v; return self end,
		xy = function(self, a, b) assert(type(a) == "number" and type(b) == "number", "xy needs numbers"); self.px = a; self.py = b; return self end,
		GetY = function(self) return self.py or 0 end,
		zoom = function(self, z) self.zx, self.zy = z, z; return self end,
		zoomx = function(self, z) self.zx = z; return self end,
		zoomy = function(self, z) self.zy = z; return self end,
		GetZoom = function(self) return self.zx or 1 end,
		halign = function(self, v) self.ha = v; return self end,
		valign = function(self, v) self.va = v; return self end,
		horizalign = function(self, v) self.ha = (v == left or v == "left") and 0 or (v == right or v == "right") and 1 or 0.5; return self end,
		zoomto = function(self, w, h) self.w, self.h, self.zx, self.zy = w, h, 1, 1; return self end,
		zoomtowidth = function(self, w) self.w = w; self.zx = 1; return self end,
		zoomtoheight = function(self, h) self.h = h; self.zy = 1; return self end,
		setsize = function(self, w, h) self.w, self.h = w, h; return self end,
		maxwidth = function(self, v) self.maxw = v; return self end,
		maxheight = function(self, v) self.maxh = v; return self end,
		wrapwidthpixels = function(self, v) self.wrap = v; return self end,
		vertspacing = function(self, v) self.vspace = v; return self end,
		diffusealpha = function(self, v) self.alpha = v; return self end,
		GetX = function(self) return self.px or 0 end,
		SetUpdateFunction = function(self, f) UPDATE = f; self.update = f; return self end,
		SetVertices = function(self, v) assert(type(v) == "table" and #v % 4 == 0); self.verts = v; return self end,
		rotationz = function(self, r) self.rot = r; return self end,
		FullScreen = function(self) self.px, self.py, self.w, self.h, self.zx, self.zy = _screen.cx, _screen.cy, _screen.w, _screen.h, 1, 1; return self end,
		diffuse = function(self, c) assert(type(c) == "table", "diffuse needs a color"); self.tint = c; self.alpha = c[4] or 1; return self end,
	}
	setmetatable(a, { __index = function(t, k)
		if DATA_KEYS[k] then return nil end
		return methods[k] or function(self) return self end
	end })
	for _, child in ipairs(def) do
		if type(child) == "table" then a.children[#a.children + 1] = make_actor(child, a) end
	end
	all[#all + 1] = a
	return a
end
local function run(a, cmd, params)
	local f = a.def[cmd]
	if f then f(a, params) end
	for _, c in ipairs(a.children) do run(c, cmd, params) end
end
RUN_COMMAND = run
MESSAGEMAN = { Broadcast = function(_, msg, params) if ROOT then run(ROOT, msg .. "MessageCommand", params); if AUDIT then AUDIT(ALL(), CUR_SCREEN or "?") end end end }

Def = setmetatable({}, { __index = function(_, class) return function(t)
	t.Class = class
	if class == "BitmapText" then
		for lvl = 2, 8 do
			local info = debug.getinfo(lvl, "Sl")
			if not info then break end
			if not info.short_src:find("UI.lua", 1, true) then
				t.Site = info.short_src:gsub("^.*BGAnimations/", ""):gsub("^.*Scripts/", "") .. ":" .. info.currentline
				break
			end
		end
	end
	return t
end end })
function LoadActor(p) return Def.Actor{} end

-- ------------------------------------------------------------ load theme
local function load(path)
	local f = assert(loadfile(root .. path))
	return f()
end
-- as Scripts/SL-Helpers.lua: the 4:3 value at 640 wide, the 16:9 one at 854
SL_WideScale = SL_WideScale or function(a, b)
	local t = math.max(0, math.min(1, (_screen.w - 640) / (854 - 640)))
	return a + (b - a) * t
end
for _, m in ipairs({ "Random", "Seed", "RunState", "Payout", "Powerups", "Curses", "Shop", "Rewards", "Map", "Run", "Save", "SongPool", "SongResult", "Setup", "Folders", "FoldersView", "Version", "HeartsView", "Levels", "Recovery", "BossFight", "StyleView", "Heat", "Daily", "Themes", "Events", "Collection", "CollectionView", "Lifetime", "Titles", "SongLists", "ListView", "Hints" }) do
	load("Scripts/Roguelike/" .. m .. ".lua")
end
RATES = {}
GAMESTATE.GetSongOptionsObject = function(_, level) return { MusicRate = function(_, r) RATES[level] = r end } end
SAVES = 0
PROFILEMAN.SaveProfile = function() SAVES = SAVES + 1; return true end
OPTSTRING = "M650, Reverse, Mirror, Overhead"
SL = { P1 = { ActiveModifiers = { SpeedModType = "M", SpeedMod = 650, Mini = "10%", JudgmentGraphic = "Love 2x6 (doubleres).png", BackgroundFilter = "Darker", VisualDelay = "0ms", NoteSkin = "cel" } }, Global = { ActiveModifiers = { MusicRate = 1.5 }, MusicWheelLocked = false,
	ScreenAfter = { PlayerOptions = "ScreenGameplay", PlayerOptions2 = "ScreenGameplay", PlayerOptions3 = "ScreenGameplay" } } }
-- Gauge fakes: Simply Love's ITG life values, reloads, the bar
SL.Global.GameMode = "ITG"
SL.Metrics = { ITG = { LifePercentChangeW1 = 0.008, LifePercentChangeW2 = 0.008, LifePercentChangeW3 = 0.004, LifePercentChangeW4 = 0,
	LifePercentChangeW5 = -0.05, LifePercentChangeMiss = -0.1, LifePercentChangeHitMine = -0.05, LifePercentChangeHeld = 0.008, LifePercentChangeLetGo = -0.08 } }
RELOADS = 0
THEME.ReloadMetrics = function() RELOADS = RELOADS + 1 end
THEME.GetMetric = function(_, cls, name)
	if cls == "LifeMeterBattery" then return RoguelikeBatteryRule(name, "default") end
	return SL.Metrics.ITG[name]
end
THEME.GetCurrentThemeDirectory = function() return "Themes/Simply Love Roguelike/" end  -- like the engine: no leading slash
function po:DrainSetting(v) if v then self.drain = v; return self end return self.drain or "DrainType_Normal" end
GAUGE_METER = { life = 0.5 }
function GAUGE_METER:GetLife() return self.life end
PLAYER_ACTOR = { SetLife = function(_, v) GAUGE_METER.life = v end }
Branch = { GameplayScreen = function() return "ScreenGameplay" end, BackOutOfPlayerOptions = function() return "ScreenSelectMusic" end }
-- the operator allows profile select, so the main menu offers Switch profile
ThemePrefs = ThemePrefs or { Get = function(name) return name == "AllowScreenSelectProfile" end }
for _, m in ipairs({ "Gameplay", "Options", "SaveFile", "Session", "Songs", "UI", "Sound", "Hints" }) do
	load("Scripts/RoguelikeGame/" .. m .. ".lua")
end

local function start_screen()
	all, log, transitions, callbacks = {}, {}, {}, {}
	ROOT = nil
	local def = load("BGAnimations/ScreenRoguelikeSetup overlay/default.lua")
	ROOT = make_actor(def)
	run(ROOT, "InitCommand")
	run(ROOT, "OnCommand")
end

-- After a song is chosen on the map, the screen waits a moment for a
-- second Start (the options). press waits it out, so the song starts,
-- unless OPTIONS_WINDOW_KEPT is set to check the moment itself.
OPTIONS_WINDOW_KEPT = false
local function press(...)
	for i = 1, select("#", ...) do
		local b = select(i, ...)
		for _, cb in ipairs(callbacks) do
			cb({ PlayerNumber = PLAYER_1, GameButton = b, type = "InputEventType_FirstPress", DeviceInput = { button = "DeviceButton_" .. b } })
		end
		if not OPTIONS_WINDOW_KEPT then
			for _, a in ipairs(all) do
				if a.name == "OptionsWindow" and a.shown then UPDATE(ROOT, Roguelike.MapView.OptionsSeconds + 0.1) break end
			end
		end
	end
end

local function type_keys(...)
	for i = 1, select("#", ...) do
		local k = select(i, ...)
		for _, cb in ipairs(callbacks) do
			cb({ type = "InputEventType_FirstPress", DeviceInput = { device = "InputDevice_Key", button = "DeviceButton_" .. k } })
		end
	end
end

local function find(name)
	for _, a in ipairs(all) do if a.name == name then return a end end
end

local function row_index(label)
	for i = 1, 12 do
		local r = find("Row" .. i)
		if r and r.shown and r:GetChild("Label").text:upper() == label:upper() then return i end
	end
end

-- on the main menu, from where the cursor starts (Continue, else the
-- style picked last) down to the row labeled label
local function menu_to(label)
	local start = find("Row1"):GetChild("Label").text:upper() == "CONTINUE" and 1
		or row_index(Roguelike.Game.Session.Style() == "songs" and "Song Path" or "Roguelike")
	for _ = 1, row_index(label) - start do press("MenuDown") end
end

local function row_texts()
	local out = {}
	for i = 1, 6 do
		local row = find("Row" .. i)
		if row.shown then
			out[#out + 1] = row:GetChild("Label").text .. " | " .. row:GetChild("Value").text .. " | " .. row:GetChild("Desc").text
		end
	end
	return out
end


STEPS_TYPE = "StepsType_Dance_Single"
FAILED = false
GAVEUP = false
STATSMAN = { GetCurStageStats = function() return { GaveUp = function() return GAVEUP end, GetPlayerStageStats = function()
	local n = { W1 = 300, W2 = 100, W3 = 10, W4 = 2, W5 = 0, Miss = 1, HitMine = 0 }
	return {
		GetTapNoteScores = function(_, k) return n[(k:gsub("TapNoteScore_", ""))] end,
		GetHoldNoteScores = function() return 0 end,
		GetPercentDancePoints = function() return 0.9312 end,
		GetPersonalHighScoreIndex = function() return 0 end,
		MaxCombo = function() return 250 end, GetCurrentCombo = function() return 40 end,
		GetFailed = function() return FAILED end,
		GetCurrentLife = function() return GAUGE_ON and GAUGE_METER.life or 0.5 end,
		GetRadarActual = function() return { GetValue = function() return 10 end } end,
		GetRadarPossible = function() return { GetValue = function() return 12 end } end,
	}
end } end }
load("Scripts/RoguelikeGame/Branches.lua")
load("Scripts/Roguelike/MapView.lua")
load("Scripts/Roguelike/ShopView.lua")
load("Scripts/Roguelike/ResultsView.lua")
load("Scripts/Roguelike/SummaryView.lua")
load("Scripts/Roguelike/Achievements.lua")
load("Scripts/Roguelike/AchievementsView.lua")
load("Scripts/Roguelike/BossFight.lua")
load("Scripts/Roguelike/Loadouts.lua")
Branch.TitleMenu = function() return "ScreenTitleMenu" end
function GetTimingWindow(n) return ({ 0.023, 0.0445, 0.1035, 0.1365 })[n] end
SL.Global.Stages = { PlayedThisGame = 0 }
SL.P1.Stages = { Stats = { { sequential_offsets = { { 1, 0.001 }, { 2, -0.012 }, { 3, 0.02 }, { 4, "Miss" }, { 5, 0.003 } } } } }

local function open(path)
	all, log, transitions, callbacks = {}, {}, {}, {}
	ROOT = nil
	local def = load(path)
	ROOT = make_actor(def)
	CUR_SCREEN = path:match("Screen(%w+)") or path
	OPENING = true
	run(ROOT, "InitCommand")
	run(ROOT, "OnCommand")
	OPENING = false
	if AUDIT then AUDIT(ALL(), CUR_SCREEN) end
	if CLOSE_TIP then CLOSE_TIP() end
end
local function tick(seconds) UPDATE(ROOT, seconds); if AUDIT then AUDIT(ALL(), CUR_SCREEN or "?") end end

local function map_state()
	local out = {}
	for k = 1, 32 do
		local n = find("Node" .. k)
		if n and n.shown then out[#out + 1] = n:GetChild("Label").text end
	end
	return table.concat(out, " | ")
end
local function info()
	local i = find("Info")
	return i:GetChild("Heading").text .. " / " .. i:GetChild("Title").text .. " / " .. i:GetChild("Foot").text
end
local function top()
	local t = {}
	for _, a in ipairs(all) do if a.name == "Subtitle" and a.text ~= "" then t[#t + 1] = a.text end end
	return table.concat(t, " ; ") .. " ; coins " .. find("Coins").text
end

-- setup: the band's two ends
open("BGAnimations/ScreenRoguelikeSetup overlay/default.lua")
do
	local show = function()
		local low
		for _, a in ipairs(all) do if a.name == "Low" and a.text ~= "" then low = a end end
		local row = low.parent.parent
		local kid = function(f, n) for _, c in ipairs(f.children) do if c.name == n then return c end end end
		local band = low.parent
		local high, al, ar = kid(band, "High"), kid(row, "ArrowL"), kid(row, "ArrowR")
		return low.text .. "-" .. high.text .. " arrows " .. tostring(al.px) .. "/" .. tostring(ar.px)
	end
	-- down to the Difficulty row
	press("MenuDown", "MenuDown", "MenuDown", "MenuDown")
	local a = show()
	press("MenuRight")
	local b = show()
	press("Start", "MenuRight", "MenuRight")
	local c = show()
	print("band row: " .. a .. " ; low Right: " .. b .. " ; high Right x2: " .. c .. " ; panel: " .. table.concat(row_texts(), " ; "):sub(1, 200))
	press("Start", "MenuLeft", "Start", "MenuLeft", "MenuLeft")
end
Roguelike.Game.SetupKept = nil
-- setup: a seed typed in (the Seed row is last, so Up from the top)
open("BGAnimations/ScreenRoguelikeSetup overlay/default.lua")
press("MenuUp", "Start")
type_keys("7", "F", "3", "K", "9", "2", "Q", "D")
press("Start")
print("setup rows: " .. table.concat(row_texts(), " ; "))
-- the main menu's Mods row goes to Simply Love's options and comes back
open("BGAnimations/ScreenRoguelikeStyle overlay/default.lua")
menu_to("Mods")
NEXT_SCREEN = nil
press("Start")
print("options: next " .. tostring(NEXT_SCREEN) .. ", after " .. SL.Global.ScreenAfter.PlayerOptions .. ", wheel locked " .. tostring(SL.Global.MusicWheelLocked)
	.. ", back goes to " .. Branch.BackOutOfPlayerOptions() .. ", first choice " .. tostring(Roguelike.Game.Options.FirstChoice())
	.. ", song " .. tostring(CURRENT_SONG and CURRENT_SONG:GetDisplayMainTitle()))
assert(NEXT_SCREEN == "ScreenPlayerOptions")
assert(Branch.BackOutOfPlayerOptions() == "ScreenRoguelikeStyle")
open("BGAnimations/ScreenRoguelikeStyle overlay/default.lua")
print("back on the main menu: after " .. SL.Global.ScreenAfter.PlayerOptions .. ", wheel locked " .. tostring(SL.Global.MusicWheelLocked)
	.. ", back goes to " .. Branch.BackOutOfPlayerOptions() .. ", first choice " .. tostring(Roguelike.Game.Options.FirstChoice()))
print("main menu rows: " .. table.concat(row_texts(), " ; "))
if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeMainMenu") end
-- the mods as saved, on setup's YOUR MODS panel
open("BGAnimations/ScreenRoguelikeSetup overlay/default.lua")
local mods = {}
for i = 1, 9 do mods[#mods + 1] = find("ModLabel" .. i).text .. " " .. find("ModValue" .. i).text end
print("your mods: " .. table.concat(mods, " | ") .. " ; profile saves " .. SAVES)
open("BGAnimations/ScreenRoguelikeStyle overlay/default.lua")
NEXT_SCREEN = nil
press("Start")
print("Start right after coming back: next " .. tostring(NEXT_SCREEN))
assert(NEXT_SCREEN == "ScreenRoguelikeSetup")
Roguelike.Game.Options.Close()
-- the main run plays Battery, to check the hearts; Gauge has its own run below
Roguelike.Game.SetupKept = { lifebar = "battery", index = 1 }
-- setup: new Quick run, goes to the map
open("BGAnimations/ScreenRoguelikeSetup overlay/default.lua")

press("Start")
print("setup transitions: " .. table.concat(transitions, ", "))
assert(transitions[1] == "SM_GoToNextScreen", "setup didn't go to the map")

-- first-run tips (Hints.lua): a new profile's first map opens with the
-- map tip; the map's time waits under it, Left does nothing, Start closes
-- it and saves it as seen
local TIPS_SEEN = {}
CLOSE_TIP = function()
	for _, a in ipairs(ALL()) do
		if a.name == "Hint" and a.shown then
			local title = a:GetChild("Title").text
			TIPS_SEEN[#TIPS_SEEN + 1] = title
			print(("tip on %s: %s / %s / %s"):format(CUR_SCREEN, title, a:GetChild("Line1").text, a:GetChild("Footer").text))
			if SNAPSHOT then SNAPSHOT(ROOT, CUR_SCREEN .. "Tip" .. #TIPS_SEEN) end
			if #TIPS_SEEN == 1 then
				tick(3)
				press("MenuRight")
				assert(a.shown, "Right closed the tip")
			end
			press("Start")
			assert(not a.shown, "Start didn't close the tip")
			return
		end
	end
end
open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
assert(TIPS_SEEN[1] == "HOW A RUN WORKS", "no map tip on a new profile's first map")
assert(Roguelike.Game.Hints.Seen(PLAYER_1).map, "the map tip wasn't saved as seen")
print("map nodes: " .. map_state())
print("top: " .. top())
print("info: " .. info())
print("boss: " .. find("Boss"):GetChild("Name").text .. " / " .. find("Boss"):GetChild("Line").text)
print("timer: " .. find("Timer"):GetChild("Time").text)
press("MenuDown")
print("after Down, info: " .. info())
tick(1.2)
print("timer after 1.2 s: " .. find("Timer"):GetChild("Time").text)

-- choose a song: a moment to press Start again for the options
OPTIONS_WINDOW_KEPT = true
NEXT_SCREEN = nil
press("Start")
assert(find("OptionsWindow").shown, "no options moment after choosing a song")
print("options moment: " .. tostring(find("OptionsWindow"):GetChild("Song").text) .. ", timer shown " .. tostring(find("Timer").shown) .. ", next " .. tostring(NEXT_SCREEN))
if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeMapOptionsMoment") end
tick(0.5)
press("Start")
print("options before the song: next " .. tostring(NEXT_SCREEN) .. ", first choice " .. tostring(Roguelike.Game.Options.FirstChoice())
	.. ", back goes to " .. Branch.BackOutOfPlayerOptions() .. ", song " .. tostring(CURRENT_SONG and CURRENT_SONG:GetDisplayMainTitle()))
assert(NEXT_SCREEN == "ScreenPlayerOptions")
assert(Branch.BackOutOfPlayerOptions() == "ScreenRoguelikeMap")
OPTIONS_WINDOW_KEPT = false
-- back on the map: the song plays straight away
NEXT_SCREEN = nil
open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
print("back from the options: next " .. tostring(NEXT_SCREEN) .. ", options still open " .. tostring(Roguelike.Game.Options.IsOpen()))
assert(NEXT_SCREEN == "ScreenGameplay")
print("rate while the song plays: preferred " .. tostring(RATES.ModsLevel_Preferred) .. ", current " .. tostring(RATES.ModsLevel_Current) .. ", SL " .. SL.Global.ActiveModifiers.MusicRate)
print("after choosing: next " .. tostring(NEXT_SCREEN) .. ", transitions " .. table.concat(transitions, ", ") .. ", life type " .. po.life .. " x" .. po.lives)
local session = Roguelike.Game.Current
assert(session.inSong, "inSong not set")
assert(RoguelikeBranch("map", "other") == "map")

-- play the song
meter.lives = po.lives
Roguelike.Game.Gameplay.SongStarted(session)
print("meter lives after start: " .. meter.lives .. ", preferred back to " .. po.life)
meter.lives = meter.lives - 3
Roguelike.Game.Gameplay.LifeChanged(session, { Player = PLAYER_1, LifeMeter = meter })
local report = Roguelike.Game.Gameplay.SongEnded(session)
print("song report: cleared " .. tostring(report and report.cleared))

-- the results screen
open("BGAnimations/ScreenRoguelikeResults overlay/default.lua")
local texts = {}
for _, a in ipairs(all) do if a.def.Class == "BitmapText" and a.text ~= "" then texts[#texts + 1] = a.text end end
print("results: " .. table.concat(texts, " | "))
tick(3.2)
print("countdown: " .. find("Countdown").text)
transitions = {}
press("MenuUp")
print("Up does nothing: " .. #transitions)
press("Start")
print("Start: " .. table.concat(transitions, ", "))
assert(RoguelikeBranch("map", "other") == "map", "results cleared inSong too early")

-- back to the map
open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
assert(not session.inSong, "inSong still set")
print("rate back on the map: preferred " .. tostring(RATES.ModsLevel_Preferred) .. ", SL " .. SL.Global.ActiveModifiers.MusicRate)
print("map after song: " .. map_state())
print("top: " .. top())
local mode = Roguelike.MapView.Mode(session.run, session.pn)
print("mode: " .. mode)
if mode == "reward" then
	print("reward heading: " .. find("Card1"):GetParent():GetChild("Heading").text)
	press("MenuDown")
	print("skip selected, then Start")
	press("Start")
	print("after Start: " .. tostring(find("Message").text))
end
print("info: " .. info())

-- the shop: Start on the map opens it
local function cards()
	local out = {}
	for k = 1, 9 do
		local c = find("Card" .. k)
		if c and c.shown then out[#out + 1] = c:GetChild("Name").text .. (c:GetChild("Price").shown and (" " .. c:GetChild("Price").text) or "") end
	end
	return table.concat(out, " | ")
end
local function detail()
	local d = find("Detail")
	return d:GetChild("Title").text .. " / " .. d:GetChild("Text").text .. " / note: " .. d:GetChild("Note").text .. " / " .. d:GetChild("ButtonText").text
end
local function held()
	local out = {}
	for k = 1, 5 do out[#out + 1] = find("Held" .. k):GetChild("Name").text end
	return table.concat(out, ", ")
end
NEXT_SCREEN = nil
press("Start")
print("map Start on the shop: next " .. tostring(NEXT_SCREEN))
assert(NEXT_SCREEN == "ScreenRoguelikeShop", "map didn't go to the shop")
open("BGAnimations/ScreenRoguelikeShop overlay/default.lua")
print("shop cards: " .. cards())
print("shop top: hearts " .. Roguelike.ShopView.TopBar(session.run, session.pn).hearts .. ", coins " .. find("Coins").text .. ", " .. find("Line").text)
print("detail: " .. detail())
print("held: " .. held())
tick(2.5)
print("shop time: " .. find("Time").text)
press("Start")
print("after Start on card 1: " .. detail() .. " ; coins " .. find("Coins").text)
print("held: " .. held())
for i = 1, 8 do press("MenuRight") end
print("rightmost: " .. detail())
press("MenuLeft")
print("one left: " .. detail())
press("MenuDown")
print("down: " .. detail())
press("Start")
print("sell once: " .. detail())
press("Start")
print("sell twice: " .. detail() .. " ; held " .. held())
press("MenuUp")
press("Back")
print("one Back: " .. detail())
local stock = cards()
transitions = {}
press("Back")
print("two Backs: " .. table.concat(transitions, ", "))
-- continue: the map sends you straight back to the shop
NEXT_SCREEN = nil
open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
print("map reopened with the shop open: next " .. tostring(NEXT_SCREEN))
assert(NEXT_SCREEN == "ScreenRoguelikeShop")
open("BGAnimations/ScreenRoguelikeShop overlay/default.lua")
print("same stock after Continue: " .. tostring(cards() == stock) .. " (" .. cards() .. ")")
assert(cards() == stock)
for i = 1, 9 do press("MenuRight") end
NEXT_SCREEN = nil
press("Start")
print("leave: next " .. tostring(NEXT_SCREEN) .. ", shop closed " .. tostring(session.run.players.P1.shop == nil))
open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
print("map after the shop: " .. map_state() .. " ; mode " .. Roguelike.MapView.Mode(session.run, session.pn))

-- full slots: a reward opens the sell list
do
	local rp = Roguelike.RunState.GetPlayer(session.run, session.pn)
	local saved_powerups, saved_rewards, saved_coins = rp.powerups, rp.rewards, rp.coins
	rp.powerups = {}
	for i = 1, 5 do rp.powerups[i] = { id = Roguelike.Powerups.List[i].id, paid = 20 * i } end
	rp.rewards = {}
	Roguelike.Rewards.Offer(session.run, session.pn, "miniboss", "smoke")
	local held = {}
	for _, e in ipairs(rp.powerups) do held[e.id] = true end
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
	local choices = Roguelike.Rewards.Current(rp).choices
	for i, id in ipairs(choices) do if not held[id] then break end; press("MenuRight") end
	press("Start")
	local texts = {}
	for _, a in ipairs(all) do
		if a.text and (a.text:find("SLOTS ARE FULL") or a.text:find("Sell one") or a.text:find("^SELL %+")) then texts[#texts + 1] = a.text end
	end
	print("sell list: " .. table.concat(texts, " | "))
	press("MenuRight")
	press("Start")
	print("after selling: rewards " .. #rp.rewards .. ", power-ups " .. #rp.powerups .. ", message " .. tostring(find("Message") and find("Message").text))
	-- two mini bosses beaten on a longer run: 7 slots, all full
	rp.extraSlots = 2
	rp.powerups = {}
	for i = 1, 7 do rp.powerups[i] = { id = Roguelike.Powerups.List[i].id, paid = 20 } end
	rp.rewards = {}
	Roguelike.Rewards.Offer(session.run, session.pn, "miniboss", "smoke7")
	held = {}
	for _, e in ipairs(rp.powerups) do held[e.id] = true end
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
	print("seven slots: " .. find("SlotsLabel").text .. ", slot 7 " .. find("Slot7"):GetChild("Short").text)
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeMapSevenSlots") end
	choices = Roguelike.Rewards.Current(rp).choices
	for i, id in ipairs(choices) do if not held[id] then break end; press("MenuRight") end
	press("Start")
	print("seven slots sell list: card 7 " .. find("Card7"):GetChild("Name").text)
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeMapSwapSeven") end
	rp.extraSlots = nil
	rp.powerups, rp.rewards, rp.coins = saved_powerups, saved_rewards, saved_coins
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
end

-- walk the run with the timer, playing every song, until it ends
for step = 1, 30 do
	mode = Roguelike.MapView.Mode(session.run, session.pn)
	if mode == "over" then break end
	NEXT_SCREEN = nil
	tick(62)
	if NEXT_SCREEN == "ScreenRoguelikeShop" then
		open("BGAnimations/ScreenRoguelikeShop overlay/default.lua")
		NEXT_SCREEN = nil
		tick(62)
		print("  step " .. step .. ": shop timed out, next " .. tostring(NEXT_SCREEN))
		open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
	elseif NEXT_SCREEN and session.playing and session.playing.bossNode then
		-- the boss song: load the underlay with its boss card and play it out
		local real = LoadActor
		LoadActor = function(path, a, b)
			if path == "BossCard.lua" then return assert(loadfile(root .. "BGAnimations/ScreenGameplay underlay/Roguelike/BossCard.lua"))(a) end
			if path == "PauseWarning.lua" then return assert(loadfile(root .. "BGAnimations/ScreenGameplay underlay/Roguelike/PauseWarning.lua"))(a) end
			if path == "TitlePlate.lua" then return assert(loadfile(root .. "BGAnimations/ScreenGameplay underlay/Roguelike/TitlePlate.lua"))(a, b) end
			if path == "CurseLine.lua" then return assert(loadfile(root .. "BGAnimations/ScreenGameplay underlay/Roguelike/CurseLine.lua"))(a, b) end
			-- like the engine from a tail call: a relative path out of the folder fails
			if path:sub(1, 3) == "../" then error("LoadActor: can't resolve " .. path) end
			local full = path:match("^/Themes/Simply Love Roguelike/(.*)$")
			if full then return assert(loadfile(root .. full))(a) end
			return Def.Actor{}
		end
		local rp = Roguelike.RunState.GetPlayer(session.run, session.pn)
		local saved_life = rp.life
		rp.life = 2
		-- a worn title, for the name plate under the boss card
		local pkey = profile_dir .. "Roguelike/progress.json"
		local saved_progress = files[pkey]
		local wpr = Roguelike.Achievements.Normalize(saved_progress and Roguelike.Save.Decode(saved_progress) or nil)
		wpr.earned.Untouchable, wpr.title = "2026-12-24", "Untouchable"
		files[pkey] = Roguelike.Save.Encode(wpr)
		-- an attack curse, for the purple line above the name plate
		local saved_curses = rp.curses
		rp.curses = { { id = "Restless", songsLeft = 2 } }
		local def = assert(loadfile(root .. "BGAnimations/ScreenGameplay underlay/Roguelike/default.lua"))()
		rp.curses = saved_curses
		files[pkey] = saved_progress
		-- the hearts come from Simply Love's lifebar file, as in the game
		local lm = assert(loadfile(root .. "BGAnimations/ScreenGameplay underlay/PerPlayer/LifeMeter/default.lua"))(PLAYER_1)
		print("lifebar file gives the hearts: " .. tostring(lm ~= nil and lm.Name == "RoguelikeHearts"))
		if lm then def[#def + 1] = lm end
		rp.life = saved_life
		LoadActor = real
		ROOT = make_actor(def)
		meter.lives = po.lives
		run(ROOT, "InitCommand")
		run(ROOT, "OnCommand")
		if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeGameplay") end
		local cl = find("CurseLine")
		print("curse line in the song: " .. tostring(cl and cl:GetChild("Line").text))
		local plate = find("TitlePlate")
		print("name plate in the song: " .. tostring(plate and (plate:GetChild("Name").text .. " / " .. plate:GetChild("Title").text)))
		local warn = find("PauseWarning")
		if warn then
			local cb = callbacks[#callbacks]
			local seen = { tostring(warn.shown) }
			cb({ PlayerNumber = PLAYER_1, GameButton = "Back", type = "InputEventType_FirstPress" }); seen[#seen + 1] = tostring(warn.shown)
			cb({ PlayerNumber = PLAYER_1, GameButton = "Back", type = "InputEventType_Release" }); seen[#seen + 1] = tostring(warn.shown)
			FAILED = true
			cb({ PlayerNumber = PLAYER_1, GameButton = "Start", type = "InputEventType_FirstPress" }); seen[#seen + 1] = tostring(warn.shown)
			cb({ PlayerNumber = PLAYER_1, GameButton = "Start", type = "InputEventType_Release" })
			FAILED = false
			local texts = {}
			for _, c in ipairs(warn.children) do if c.text then texts[#texts + 1] = c.text end end
			print("pause warning at 2 hearts: shown before/held/released/held-after-fail = " .. table.concat(seen, "/") .. " ; " .. table.concat(texts, " | "))
		else
			print("pause warning: not loaded")
		end
		local card = find("RoguelikeBossCard")
		print("boss card: " .. tostring(card ~= nil) .. ", column x " .. tostring(card and card.children[1] and "set"))
		po.opts.Reverse = 1
		for i = 1, 60 do run(ROOT, "JudgmentMessageCommand", { Player = PLAYER_1, TapNoteScore = "TapNoteScore_W1" }) end
		local before_lives = meter.lives
		for i = 1, 300 do run(ROOT, "JudgmentMessageCommand", { Player = PLAYER_1, TapNoteScore = "TapNoteScore_W1" }) end
		local rec = Roguelike.Game.Current.playing and Roguelike.Game.Current.playing.recovery
		print("recovery: meter " .. before_lives .. " -> " .. meter.lives .. ", won back " .. tostring(rec and rec.earned) .. ", points " .. tostring(rec and rec.points))
		run(ROOT, "JudgmentMessageCommand", { Player = PLAYER_1, TapNoteScore = "TapNoteScore_Miss" })
		print("recovery after a Miss: points " .. tostring(rec and rec.points))
		local banners = {}
		for b = 0, 300 do
			SONG_BEAT = b
			ROOT.update(ROOT, 0.5)
			card.update(card, 0.5)
			local banner = find("Banner")
			if banner.shown then
				local line = banner:GetChild("Kicker").text .. " " .. banner:GetChild("Line").text
				if banners[#banners] ~= line then banners[#banners + 1] = line end
			end
			if b == 150 then
				print("mid-song mods: Hidden " .. po.opts.Hidden .. " Sudden " .. po.opts.Sudden .. " Boost " .. po.opts.Boost
					.. " Reverse " .. po.opts.Reverse .. " Tilt " .. po.opts.Tilt .. " Skew " .. po.opts.Skew .. " Drunk " .. po.opts.Drunk .. " Tornado " .. po.opts.Tornado)
			end
		end
		print("banners: " .. table.concat(banners, " | "))
		-- the ENRAGED banner goes back to the attack that's still on after
		-- 3 seconds, or hides with none on
		do
			local f = session.playing.fight
			local b = find("Banner")
			f.active[#f.active + 1] = { kind = "Drunk", start = SONG_BEAT, stop = SONG_BEAT + 64, cut = 0 }
			MESSAGEMAN:Broadcast("RoguelikeBoss", { event = "enrage" })
			local first = b:GetChild("Kicker").text
			card.update(card, 2); card.update(card, 1.5)
			local after = b.shown and (b:GetChild("Kicker").text .. " " .. b:GetChild("Line").text) or "hidden"
			table.remove(f.active)
			MESSAGEMAN:Broadcast("RoguelikeBoss", { event = "enrage" })
			card.update(card, 2); card.update(card, 1.5)
			print(("ENRAGED banner: %s, then with an attack on %s; with none on %s"):format(first, after, b.shown and "shown" or "hidden"))
			assert(first == "ENRAGED" and after:find("^ATTACK") and not b.shown, "the ENRAGED banner didn't hand back to the attack")
		end
		-- boss HP: the card enraged, then knocked out
		local hpf = session.playing.fight
		if hpf and hpf.hp then
			print(("boss HP: %d of %d dealt, %d parried, enraged %s, HP line %s"):format(hpf.damage, hpf.hp, hpf.parried,
				tostring(hpf.enraged ~= nil), find("HPText").text))
			if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeBossHP") end
			hpf.damage, hpf.ko = hpf.hp, SONG_BEAT
			MESSAGEMAN:Broadcast("RoguelikeBoss", { event = "ko" })
			card.update(card, 0.5)
			print("boss knocked out: " .. find("Attacks").text .. " ; " .. find("HPText").text .. " ; K.O. shown " .. tostring(find("KO").shown ~= false)
				.. " ; banner " .. find("Banner"):GetChild("Kicker").text .. " " .. find("Banner"):GetChild("Line").text)
			if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeBossKO") end
		end
		print("card line: " .. find("Attacks").text .. " ; meter " .. find("Percent").text .. " ; note " .. find("Note").text)
		print("after the song, mods back: Hidden " .. po.opts.Hidden .. " Sudden " .. po.opts.Sudden .. " Boost " .. po.opts.Boost
			.. " Reverse " .. po.opts.Reverse .. " Tilt " .. po.opts.Tilt .. " Skew " .. po.opts.Skew .. " Drunk " .. po.opts.Drunk .. " Tornado " .. po.opts.Tornado)
		-- The Leech and The Wall (docs/bosses-proposal.md): their cards, with
		-- fight attacks on the meter and HP
		do
			local saved_root, saved_node, saved_fight = ROOT, session.playing.attackNode, session.playing.fight
			for _, case in ipairs({
				{ boss = "Leech", kind = "miniboss", attacks = { "Jam", "Siphon", "Guard", "Dark", "Fade" }, snap = "RoguelikeBossLeech" },
				{ boss = "Wall", kind = "boss", attacks = { "Guard", "Spotlight", "Seasick", "Whiplash", "Funhouse" }, snap = "RoguelikeBossWall" },
			}) do
				local bn = { id = "9-1", kind = case.kind, boss = case.boss }
				local tw = Roguelike.Curses.NodeTwist(bn)
				local plan = { limit = 400, seconds = 200, warnBeats = 4, hpShare = 0.7, bossKind = case.kind, seed = 3, nodeId = "9-1",
					list = case.attacks, counterScale = tw.counterScale, attacks = {} }
				for i, k in ipairs(case.attacks) do
					plan.attacks[i] = { kind = k, start = i * 40, stop = i * 40 + 16, seconds = 8, at = i * 20 }
				end
				session.playing.attackNode = bn
				local f = Roguelike.BossFight.New(plan, 1200)
				session.playing.fight = f
				local c = make_actor(assert(loadfile(root .. "BGAnimations/ScreenGameplay underlay/Roguelike/BossCard.lua"))(session))
				ROOT = c
				run(c, "InitCommand")
				run(c, "OnCommand")
				-- some damage dealt, then step into the first attack (a fight attack)
				f.damage = math.floor(f.hp * 0.3)
				f.meter = 64
				for b = 0, 42 do
					for _, e in ipairs(Roguelike.BossFight.Update(f, b, 0)) do
						MESSAGEMAN:Broadcast("RoguelikeBoss", { event = e.type, kind = e.attack and e.attack.kind, ready = e.ready,
							cut = e.attack and e.attack.cut, amount = e.amount, parry = e.parry, parried = e.parried })
					end
				end
				-- a Miss during a Siphon heals the boss
				if case.boss == "Leech" then
					f.active[#f.active + 1] = { kind = "Siphon", start = 42, stop = 60 }
					local _, healed = Roguelike.BossFight.Judge(f, "Miss")
					MESSAGEMAN:Broadcast("RoguelikeBoss", { event = "heal", amount = healed })
					table.remove(f.active)
					print("Leech Siphon: a Miss healed " .. healed .. " HP")
					assert(healed == 10, "Siphon didn't heal")
				end
				c.update(c, 0.5)
				local texts = {}
				for _, ch in ipairs(c:GetChild("Card").children) do if ch.text and ch.text ~= "" then texts[#texts + 1] = ch.text end end
				print(("%s card: %s | banner %s %s | note %s"):format(case.boss, table.concat(texts, " | "),
					c:GetChild("Banner"):GetChild("Kicker").text, c:GetChild("Banner"):GetChild("Line").text,
					c:GetChild("Meter"):GetChild("Note").text))
				if SNAPSHOT then SNAPSHOT(c, case.snap) end
			end
			ROOT, session.playing.attackNode, session.playing.fight = saved_root, saved_node, saved_fight
		end
		-- DJ Rewind's kinds of attack, by hand, on an M650 player
		session.playing.fight = Roguelike.BossFight.New({ attacks = {
			{ kind = "SpeedUp", start = 400, stop = 408 }, { kind = "Reverse", start = 420, stop = 428 },
			{ kind = "Hallway", start = 440, stop = 448 } }, limit = 600 })
		for b = 390, 460 do
			SONG_BEAT = b
			ROOT.update(ROOT, 0.5)
			if b == 402 or b == 422 or b == 442 or b == 460 then
				local sp = po.speed
				print(("beat %d: speed %s, Reverse %s, Tilt %s, Skew %s"):format(b,
					(sp.MMod and ("M" .. sp.MMod)) or (sp.CMod and ("C" .. sp.CMod)) or ("x" .. tostring(sp.XMod)),
					tostring(po.opts.Reverse), tostring(po.opts.Tilt), tostring(po.opts.Skew)))
			end
		end
		print("speed eases: " .. table.concat(EASES, ", "))
		local hm = find("RoguelikeHearts")
		local function hearts_line()
			local full, empty = 0, 0
			local n = Roguelike.RunState.GetPlayer(session.run, session.pn).maxLife
			for i = 1, n do
				local h = hm:GetChild("Hearts"):GetChild("Heart" .. i)
				if h.tint and h.tint[1] < 0.5 then empty = empty + 1 else full = full + 1 end
			end
			local i = n + 1
			return ("count %s, %d hearts drawn, %d full, %d empty"):format(hm:GetChild("Count").text, i - 1, full, empty)
		end
		print("hearts meter: " .. tostring(hm ~= nil) .. ", " .. (hm and hearts_line() or "") .. ", lifebar shows hearts " .. tostring(Roguelike.Game.Gameplay.ShowsHearts(PLAYER_1)))
		meter.lives = meter.lives - 2
		Roguelike.Game.Gameplay.LifeChanged(session, { Player = PLAYER_1, LifeMeter = meter })
		run(ROOT, "LifeChangedMessageCommand", { Player = PLAYER_1, LifeMeter = meter })
		print("hearts meter after losing 2: " .. hearts_line())
		Roguelike.Game.Gameplay.SongEnded(session)
		open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
		print("  step " .. step .. ": boss played, now " .. top())
	elseif NEXT_SCREEN then
		if session.playing and session.playing.attackNode and not SONG_CARD_SEEN then
			SONG_CARD_SEEN = true
			local n = session.playing.attackNode
			local c = make_actor(assert(loadfile(root .. "BGAnimations/ScreenGameplay underlay/Roguelike/BossCard.lua"))(session))
			run(c, "InitCommand")
			local labels = {}
			for _, a in ipairs(all) do if a.text and a.text ~= "" then labels[#labels + 1] = a.text end end
			print("song card (" .. tostring(n.kind) .. "/" .. tostring(n.tier) .. "): loaded, " .. #session.playing.fight.plan.attacks .. " attacks")
		end
		meter.lives = po.lives
		Roguelike.Game.Gameplay.SongStarted(session)
		meter.lives = meter.lives - 0
		Roguelike.Game.Gameplay.LifeChanged(session, { Player = PLAYER_1, LifeMeter = meter })
		local r = Roguelike.Game.Gameplay.SongEnded(session)
		open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
		print("  step " .. step .. ": played, now " .. top())
	else
		print("  step " .. step .. ": " .. tostring(find("Message").text))
	end
end
print("final mode: " .. Roguelike.MapView.Mode(session.run, session.pn) .. ", map sends to " .. tostring(NEXT_SCREEN))
FINISHED = Roguelike.Game.Current
local function summary_texts()
	local out = {}
	for _, a in ipairs(all) do if a.text and a.text ~= "" then out[#out + 1] = a.text end end
	return table.concat(out, " | ")
end
-- boss HP on the summary: the boss songs above end on hand-made fights
-- with no HP, so give them some parries and a knocked-out mini boss
for _, h in ipairs(Roguelike.RunState.GetPlayer(FINISHED.run, FINISHED.pn).history) do
	if h.kind == "miniboss" or h.kind == "boss" then
		h.parried = 5
		h.knockout = (h.kind == "miniboss" and h.cleared) or nil
	end
end
open("BGAnimations/ScreenRoguelikeSummary overlay/default.lua")
print("summary: " .. summary_texts())
local hist_path = profile_dir .. "Roguelike/history.json"
local hist = Roguelike.Save.Decode(files[hist_path])
print("history entries: " .. #hist .. ", outcome " .. tostring(hist[1].outcome) .. ", date " .. tostring(hist[1].date))
open("BGAnimations/ScreenRoguelikeSummary overlay/default.lua")
print("history after showing it again: " .. #Roguelike.Save.Decode(files[hist_path]))
-- View Map: the finished run's map, stretch by stretch, then back
NEXT_SCREEN = nil
press("MenuDown")
press("Start")
print("summary View Map goes to " .. tostring(NEXT_SCREEN) .. ", viewing " .. tostring(Roguelike.Game.Current.viewMap))
NEXT_SCREEN = nil
open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
local function message_line()
	for _, a in ipairs(all) do
		if a.text and a.text:match("^Stretch %d") then return a.text end
	end
	return "none"
end
print("viewing the map: " .. message_line() .. ", sent on to " .. tostring(NEXT_SCREEN))
press("MenuLeft")
print("after Left: " .. message_line())
if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeMapViewing") end
press("Start")
print("Start goes back to " .. tostring(NEXT_SCREEN) .. ", viewing " .. tostring(Roguelike.Game.Current.viewMap))
open("BGAnimations/ScreenRoguelikeSummary overlay/default.lua")
if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeSummaryChoices") end
print("history after coming back from the map: " .. #Roguelike.Save.Decode(files[hist_path]))
NEXT_SCREEN = nil
press("Back")
print("summary Back goes to " .. tostring(NEXT_SCREEN))
open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
NEXT_SCREEN = nil
local over_title
for _, a in ipairs(all) do if a.name == "Title" and (a.text == "RUN WON" or a.text == "RUN OVER") then over_title = a.text end end
print("over screen: " .. tostring(over_title))
press("Start")
print("transitions: " .. table.concat(transitions, ", "))

-- a fresh run, then Back twice to quit
open("BGAnimations/ScreenRoguelikeSetup overlay/default.lua")
press("Start")
print("new run after a finished one: " .. table.concat(transitions, ", "))
open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
press("Back")
print("one Back: " .. find("Message").text)
press("Back")
print("transitions: " .. table.concat(transitions, ", "))

-- the style screen: Continue on top with the saved run's style
local function style_rows()
	local out = {}
	for i = 1, 8 do
		local c = find("Row" .. i)
		if c and c.shown ~= false then
			out[#out + 1] = c:GetChild("Label").text .. " | " .. c:GetChild("Value").text .. " | " .. c:GetChild("Desc").text
		end
	end
	return table.concat(out, " ; ")
end
open("BGAnimations/ScreenRoguelikeStyle overlay/default.lua")
print("style screen: " .. style_rows() .. " || " .. find("Message").text)
NEXT_SCREEN = nil
press("Start")
print("style Continue: next " .. tostring(NEXT_SCREEN))
-- giving up a song by holding Start: left interrupted, results go to the style screen
open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
press("Start")
local s2 = Roguelike.Game.Current
local p2 = Roguelike.RunState.GetPlayer(s2.run, s2.pn)
local coins_before, history_before = p2.coins, #p2.history
meter.lives = po.lives
Roguelike.Game.Gameplay.SongStarted(s2)
GAVEUP = true
print("gave up: report " .. tostring(Roguelike.Game.Gameplay.SongEnded(s2)) .. ", flag " .. tostring(s2.gaveUp)
	.. ", still in progress " .. tostring(p2.songInProgress) .. ", coins same " .. tostring(p2.coins == coins_before)
	.. ", history same " .. tostring(#p2.history == history_before))
NEXT_SCREEN = nil
open("BGAnimations/ScreenRoguelikeResults overlay/default.lua")
print("results after giving up: next " .. tostring(NEXT_SCREEN))
open("BGAnimations/ScreenRoguelikeStyle overlay/default.lua")
print("style says: " .. find("Message").text .. " ; rows " .. style_rows())
GAVEUP = false
-- picking Song Path opens setup titled for it, without the Rules row
press("MenuDown", "MenuDown")
NEXT_SCREEN = nil
press("Start")
print("Song Path: next " .. tostring(NEXT_SCREEN) .. ", style " .. tostring(Roguelike.Game.SetupStyle))
open("BGAnimations/ScreenRoguelikeSetup overlay/default.lua")
local title
for _, a in ipairs(all) do if a.name == "Title" and a.text ~= "" then title = title or a.text end end
print("Song Path setup: title " .. tostring(title) .. " ; rows " .. table.concat(row_texts(), " ; "))
transitions = {}
press("Back")
print("setup Back: " .. table.concat(transitions, ", "))
Roguelike.Game.SetupStyle = "full"

-- dev shortcut: off without the marker file, on with it
open("BGAnimations/ScreenRoguelikeStyle overlay/default.lua")
press("Start")
open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
local function hold(button, seconds, key)
	for _, cb in ipairs(callbacks) do
		cb({ PlayerNumber = (not key) and PLAYER_1 or nil, GameButton = (not key) and button or nil, type = "InputEventType_FirstPress",
			DeviceInput = { device = key and "InputDevice_Key" or "InputDevice_Joy1", button = key and ("DeviceButton_" .. button) or "x" } })
	end
	tick(seconds)
end
hold("F9", 1.5, true)
print("dev off, after holding F9: " .. tostring(find("Message").text) .. ", history " .. #Roguelike.Game.Current.run.players.P1.history)
files["/Save/Roguelike-dev.txt"] = ""
open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
hold("F9", 0.5, true)
print("dev on, held 0.5 s: " .. find("Message").text)
tick(0.6)
print("dev on, held 1.1 s: " .. find("Message").text .. ", history " .. #Roguelike.Game.Current.run.players.P1.history)
print("map: " .. map_state())
hold("Select", 1.2)
print("Select on the shop: " .. find("Message").text)
local real_new = Roguelike.Game.Session.New
Roguelike.Game.Session.New = function(o, p) print("Session.New seed option: " .. tostring(o.seed)); return real_new(o, p) end
-- achievements: a finished run that counts, then the achievements screen
Roguelike.Game.Current = FINISHED
FINISHED.run.seeded, FINISHED.run.achievements = nil, nil
files[profile_dir .. "Roguelike/progress.json"] = nil
-- a second achievement to earn, so the popup cycles
FINISHED.run.players.P1.coins = 300
-- lifetime totals waiting to be added (progress.json was just cleared), so
-- the summary shows tier popups and the Lifetime page has tiers to wear
FINISHED.run.players.P1.lifetimeNew = { fantastics = 12000, notes = 14000, cleared = 12, bosses = 6, bestCombo = 520, misses = 30 }
UPDATE = nil
print("finished run was seeded by the typed seed: " .. tostring(FINISHED.run.seeded))
open("BGAnimations/ScreenRoguelikeSummary overlay/default.lua")
local pop
pop = find("Name") and find("Name").text
print("summary popup: " .. tostring(find("Kicker") and find("Kicker").text) .. " / " .. tostring(pop))
local prog = Roguelike.Save.Decode(files[profile_dir .. "Roguelike/progress.json"])
local got = {}
for id in pairs(prog.earned) do got[#got + 1] = id end
table.sort(got)
print("progress: runs " .. prog.runs .. ", earned " .. table.concat(got, ","))
if UPDATE then tick(3.1) end
print("popup after 3 s: " .. find("Kicker").text .. " / " .. find("Name").text)
open("BGAnimations/ScreenRoguelikeStyle overlay/default.lua")
print("main menu rows: " .. style_rows())
menu_to("Achievements")
NEXT_SCREEN = nil
press("Start")
print("main menu Achievements: next " .. tostring(NEXT_SCREEN))
assert(NEXT_SCREEN == "ScreenRoguelikeAchievements")
open("BGAnimations/ScreenRoguelikeAchievements overlay/default.lua")
local function ach_texts()
	local out = {}
	for _, a in ipairs(all) do if a.text and a.text ~= "" then out[#out + 1] = a.text end end
	return table.concat(out, " | ")
end
print("achievements: " .. ach_texts())
press("MenuDown", "MenuRight", "MenuRight", "MenuRight")
print("on Boss Hunter: count " .. find("Count").text .. ", unlocks " .. find("What").text)
-- the other pages: Up onto the tabs, Right to Song Path, then Lifetime
press("MenuUp", "MenuUp", "MenuRight", "MenuDown")
print("song path page: " .. find("DetailName").text:gsub("\n", " ") .. " | " .. find("TitleLine").text)
if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeAchievementsSongPath") end
press("MenuUp", "MenuRight", "MenuDown")
print("lifetime page: " .. find("DetailName").text:gsub("\n", " ") .. " | " .. find("DetailGoal").text .. " | " .. find("Count").text)
-- wear the Fantastics title if a tier is reached, else Start says no
press("Start")
if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeAchievementsLifetime") end
NEXT_SCREEN = nil
press("Back")
local prog2 = Roguelike.Save.Decode(files[profile_dir .. "Roguelike/progress.json"])
print("back to " .. tostring(NEXT_SCREEN) .. ", new marks left " .. tostring(next(prog2.new))
	.. ", lifetime fantastics " .. tostring(prog2.lifetime and prog2.lifetime.fantastics) .. ", title " .. tostring(prog2.title))

-- the collection: filled in by the runs above
open("BGAnimations/ScreenRoguelikeCollection overlay/default.lua")
print("collection: " .. find("Heading").text .. " | " .. find("DetailLabel").text .. " / " .. find("DetailName").text)
if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeCollection") end
press("Start")
print("collection page 2: " .. find("DetailLabel").text .. " / " .. find("DetailName").text)
if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeCollectionBosses") end
press("Start", "Start", "MenuDown", "MenuRight")
print("collection page 4: " .. find("DetailLabel").text .. " / " .. find("DetailName").text)
NEXT_SCREEN = nil
press("Back")
print("collection back to " .. tostring(NEXT_SCREEN))

-- before the song: arm power-ups, then play with the run's mods
local s3 = Roguelike.Game.Session.New({ mode = "quick", lifebar = "battery", bandFloor = 9, bandCeiling = 11 },
	(Roguelike.Game.Songs.Pool(Roguelike.Game.Session.Spec())))
local p3 = Roguelike.RunState.GetPlayer(s3.run, s3.pn)
p3.powerups = {}
for _, id in ipairs({ "MineSweeper", "Shield", "DifficultyDial", "Reroll" }) do Roguelike.Powerups.Gain(p3, id, 0) end
open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
NEXT_SCREEN = nil
press("Start")
local function prep_texts()
	local out = {}
	for i = 1, 5 do
		local row = find("Row" .. i)
		if row and row.shown then out[#out + 1] = row:GetChild("Name").text .. "=" .. row:GetChild("State").text end
	end
	return table.concat(out, " ; ")
end
print("prep open: next " .. tostring(NEXT_SCREEN) .. ", rows " .. prep_texts())
press("MenuUp", "MenuUp", "MenuUp", "MenuUp", "Start", "MenuDown", "Start", "MenuDown", "Start")
print("prep armed: " .. prep_texts() .. " ; message " .. tostring(find("Message").text))
press("MenuDown", "MenuDown", "Start")
print("prep play: next " .. tostring(NEXT_SCREEN) .. ", NoMines " .. tostring(po.opts.NoMines) .. ", Hidden " .. tostring(po.opts.Hidden)
	.. ", Sudden " .. tostring(po.opts.Sudden) .. ", rate " .. tostring(RATES.ModsLevel_Song))
meter.lives = po.lives
Roguelike.Game.Gameplay.SongStarted(s3)
print("after song start, preferred back: NoMines " .. tostring(po.opts.NoMines) .. ", Hidden " .. tostring(po.opts.Hidden) .. ", life " .. po.life)
-- Blackout, by hand: Hidden in the last 12 s of a 118 s song
s3.playing.hiddenFinalSeconds, s3.playing.rate = 12, 1.1
s3.playing.blackoutAt = 118 - 12 * 1.1
SONG_SECONDS = 100
po.opts.Hidden = 0
Roguelike.Game.Gameplay.Update(s3)
print("blackout at 100 s: Hidden " .. tostring(po.opts.Hidden))
SONG_SECONDS = 105
Roguelike.Game.Gameplay.Update(s3)
print("blackout at 105 s: Hidden " .. tostring(po.opts.Hidden))
po.opts.Hidden = 0

-- retry the finished run's seed from its summary
Roguelike.Game.Current = FINISHED
open("BGAnimations/ScreenRoguelikeSummary overlay/default.lua")
press("MenuDown")
press("MenuUp")
NEXT_SCREEN = nil
press("Start")
print("retry: next " .. tostring(NEXT_SCREEN) .. ", same seed " .. tostring(Roguelike.Game.Current.run.seed == FINISHED.run.seed)
	.. ", fresh run " .. tostring(Roguelike.Game.Current ~= FINISHED and #Roguelike.Game.Current.run.players.P1.history == 0))
Roguelike.Game.Current = FINISHED
open("BGAnimations/ScreenRoguelikeSummary overlay/default.lua")
press("MenuDown")
NEXT_SCREEN = nil
press("Start")
print("new run seeds " .. tostring(Roguelike.Game.Current.run.seed) .. " vs " .. tostring(FINISHED.run.seed) .. ", index " .. tostring(Roguelike.Game.Current ~= FINISHED)); print("new run: next " .. tostring(NEXT_SCREEN) .. ", different seed " .. tostring(Roguelike.Game.Current.run.seed ~= FINISHED.run.seed))
print("NewSeed twice: " .. Roguelike.Game.Session.NewSeed() .. " " .. Roguelike.Game.Session.NewSeed() .. " random " .. math.random(0, 1048575) .. " " .. math.random(0, 1048575))
-- the playtest's summary: a 7-line final build, a knockout line, many
-- packs and a long folder list. The songs line is cut rather than
-- squeezed, and nothing runs past the bottom bar.
do
	local copy = Roguelike.Save.Read(Roguelike.Save.Write(FINISHED.run))
	local p1 = copy.players.P1
	p1.powerups = {}
	for id in ivalues({ "SteadyEyes", "SoftStep", "Phoenix", "Vampire", "ExtraLife", "Mender", "Grip" }) do p1.powerups[#p1.powerups + 1] = { id = id } end
	p1.thickSkin, p1.focus, p1.extraSlots = 1, 1, 2
	copy.songListVersion = 0
	copy.folders = { "Dance Dance Revolution EXTREME (AC) (Japan)", "DDRMAX2 -Dance Dance Revolution 7thMIX- (AC) (Japan)",
		"DDRMAX -Dance Dance Revolution 6thMIX- (AC) (Japan)", "Dance Dance Revolution 5th Mix (AC) (Japan)" }
	for i, h in ipairs(p1.history) do h.pack = copy.folders[(i - 1) % 4 + 1] end
	local session = {}
	for k, val in pairs(FINISHED) do session[k] = val end
	session.run = copy
	Roguelike.Game.Current = session
	open("BGAnimations/ScreenRoguelikeSummary overlay/default.lua")
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeSummaryBigBuild") end
	Roguelike.Game.Current = FINISHED
end
-- Tank, once Boss Hunter has unlocked it
local progress = Roguelike.Achievements.NewProgress()
progress.earned.BossHunter = "d"
files[profile_dir .. "Roguelike/progress.json"] = Roguelike.Save.Encode(progress)
Roguelike.Game.Current = nil
open("BGAnimations/ScreenRoguelikeSetup overlay/default.lua")
for _ = 1, row_index("Loadout") - 1 do press("MenuDown") end
press("MenuRight")
local lr = find("Row" .. row_index("Loadout"))
print("loadout row: " .. lr:GetChild("Value").text .. " | " .. lr:GetChild("Desc").text .. " ; help " .. tostring(find("InfoTitle") and find("InfoTitle").text))
for _ = 1, row_index("Loadout") - row_index("New Quick run") do press("MenuUp") end
NEXT_SCREEN = nil
press("Start")
if NEXT_SCREEN == nil then press("Start") end
local tp = Roguelike.Game.Current.run.players.P1
print("tank run: next " .. tostring(NEXT_SCREEN) .. ", loadout " .. tostring(Roguelike.Game.Current.run.loadout)
	.. ", hearts " .. Roguelike.RunState.Hearts(tp) .. "/" .. Roguelike.RunState.MaxHearts(tp) .. ", heal price " .. Roguelike.Shop.Price(tp, 20) .. ", power-ups " .. (tp.powerups[1] and tp.powerups[1].id or "none"))
-- heat: Quick unlocked to 3 and Standard to 1; the Heat row, then a Quick run
-- at the highest and its map
progress.heat = { quick = 3, standard = 1 }
-- and one boss met, for the Final boss row
Roguelike.Collection.Of(progress).seen.bosses.Tornado = true
files[profile_dir .. "Roguelike/progress.json"] = Roguelike.Save.Encode(progress)
Roguelike.Game.Current, Roguelike.Game.SetupKept = nil, nil
open("BGAnimations/ScreenRoguelikeSetup overlay/default.lua")
for _ = 1, row_index("Heat") - 1 do press("MenuDown") end
press("MenuLeft")
local hr = find("Row" .. row_index("Heat"))
print("heat row after Left from the highest: " .. hr:GetChild("Value").text .. " | " .. hr:GetChild("Desc").text .. " ; help " .. find("InfoTitle").text
	.. " / " .. find("InfoBody").text .. " / " .. find("InfoTip").text)
print("standard row with heat: " .. find("Row2"):GetChild("Desc").text)
if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeSetupHeat") end
-- the Final boss row: Right through a met boss and one not met yet
do
	press("MenuDown")
	local function boss_line()
		local br = find("Row" .. row_index("Final boss"))
		return br:GetChild("Value").text .. " | " .. br:GetChild("Desc").text .. " ; help " .. find("InfoTitle").text
			.. " / " .. find("InfoBody").text .. " / " .. find("InfoTip").text
	end
	print("final boss row: " .. boss_line())
	local met = Roguelike.Collection.Of(Roguelike.Game.SaveFile.Progress(PLAYER_1)).seen.bosses
	local first_met, first_unmet
	for i, id in ipairs(Roguelike.Curses.BossIds) do
		if met[id] and not first_met then first_met = i end
		if not met[id] and not first_unmet then first_unmet = i end
	end
	for _ = 1, first_met do press("MenuRight") end
	print("final boss met: " .. boss_line())
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeSetupBoss") end
	for _ = 1, first_met do press("MenuLeft") end
	for _ = 1, first_unmet do press("MenuRight") end
	print("final boss not met: " .. boss_line())
	for _ = 1, first_unmet do press("MenuLeft") end
	press("MenuUp")
end
for _ = 1, row_index("Heat") - 1 do press("MenuUp") end
NEXT_SCREEN = nil
press("Start")
if NEXT_SCREEN == nil then press("Start") end
print("heat run: heat " .. tostring(Roguelike.Game.Current.run.heat) .. ", heal price " .. Roguelike.Shop.Price(Roguelike.Game.Current.run.players.P1, 20))
open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeMapHeat") end
print("map header with heat: " .. tostring(find("Subtitle") and find("Subtitle").text))
-- the daily: the first try counts, a second is practice
for _, try in ipairs({ "first", "second" }) do
	Roguelike.Game.Current, Roguelike.Game.SetupKept = nil, nil
	open("BGAnimations/ScreenRoguelikeStyle overlay/default.lua")
	local dr = find("Row" .. row_index("Daily run"))
	menu_to("Daily run")
	print("daily row (" .. try .. "): " .. dr:GetChild("Value").text .. " | " .. dr:GetChild("Desc").text
		.. " ; help " .. find("Message").text .. " / " .. find("Tip").text)
	if SNAPSHOT and try == "first" then SNAPSHOT(ROOT, "RoguelikeMainMenuDaily") end
	NEXT_SCREEN = nil
	press("Start")
	if NEXT_SCREEN == nil then press("Start") end
	local dr_run = Roguelike.Game.Current.run
	local dprog = Roguelike.Save.Decode(files[profile_dir .. "Roguelike/progress.json"])
	print("daily run (" .. try .. "): next " .. tostring(NEXT_SCREEN) .. ", daily " .. tostring(dr_run.daily)
		.. ", practice " .. tostring(dr_run.dailyPractice) .. ", seeded " .. tostring(dr_run.seeded)
		.. ", mode " .. dr_run.mode .. ", lifebar " .. dr_run.lifebar .. ", loadout " .. dr_run.loadout .. ", heat " .. tostring(dr_run.heat)
		.. ", seed " .. Roguelike.Seed.Format(Roguelike.Seed.Encode(dr_run.seed)) .. ", days played " .. tostring(dprog.daily and dprog.daily.runs))
end
open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeMapDaily") end
-- folders: Songs row, the folder screen, a pick of Long Pack at 3:00, then a run on it
Roguelike.Game.SetupKept = nil
open("BGAnimations/ScreenRoguelikeSetup overlay/default.lua")
local function idx(label)
	for i = 1, 11 do
		local r = find("Row" .. i)
		if r and r.shown and r:GetChild("Label").text == label then return i end
	end
end
local songs_row = find("Row" .. idx("Songs"))
print("songs row before: " .. songs_row:GetChild("Value").text .. " | " .. songs_row:GetChild("Desc").text)
for _ = 1, idx("Songs") - 1 do press("MenuDown") end
NEXT_SCREEN = nil
press("Start")
print("Songs row Start: next " .. tostring(NEXT_SCREEN))
open("BGAnimations/ScreenRoguelikeFolders overlay/default.lua")
local function folder_rows()
	local out = {}
	for i = 1, Roguelike.FoldersView.Visible do
		local r = find("Row" .. i)
		if r and r.shown then
			local box = r:GetChild("Box")
			out[#out + 1] = r:GetChild("Label").text .. (r:GetChild("Value").text ~= "" and (" " .. r:GetChild("Value").text) or "")
				.. " (" .. r:GetChild("Desc").text .. ")" .. ((box.shown and box:GetChild("Fill").color_ == nil) and "" or "")
		end
	end
	return table.concat(out, " ; ")
end
print("folder screen: " .. folder_rows() .. " || " .. find("Status").text .. " || help " .. find("HelpTitle").text)
press("MenuDown", "MenuRight")
print("charts Expert only: " .. folder_rows() .. " || " .. find("Status").text .. " || help " .. find("HelpTitle").text)
press("MenuLeft", "MenuUp")
press("MenuRight")
-- past New song list, onto Long Pack
for _ = 1, 6 do press("MenuDown") end
press("Start")
press("MenuUp", "Start")
print("after 3:00, Long Pack on, Club Fantastic off: " .. find("Status").text .. " || help " .. find("HelpTitle").text)
press("MenuDown", "MenuRight")
do
	local chips = {}
	for i = 1, Roguelike.FoldersView.Visible do
		local r = find("Row" .. i)
		if r and r.shown and r:GetChild("ChipText").shown then chips[#chips + 1] = r:GetChild("Label").text .. "=" .. r:GetChild("ChipText").text end
	end
	local helptext = ""
	for _, x in ipairs(all) do if x.text and x.text:find("DDR 1%-10:") then helptext = x.text end end
	print("scale chips: " .. table.concat(chips, ", ") .. " || help: " .. helptext:gsub("\n", " / "))
end
NEXT_SCREEN = nil
press("Back")
print("Back: next " .. tostring(NEXT_SCREEN) .. ", saved " .. tostring(files[profile_dir .. "Roguelike/settings.json"]))
open("BGAnimations/ScreenRoguelikeSetup overlay/default.lua")
songs_row = find("Row" .. idx("Songs"))
print("songs row after: " .. songs_row:GetChild("Value").text .. " | " .. songs_row:GetChild("Desc").text)
-- the cursor comes back on the Songs row. Long Pack is now DDR 1-10, so
-- its 9s and 10s count as 10 and 12: move the band to 10-12.
press("MenuUp", "MenuRight", "Start", "MenuRight")
do
	local r = find("Row" .. idx("Difficulty"))
	print("band after DDR scale: " .. r:GetChild("Desc").text)
end
for _ = 1, idx("Difficulty") - idx("New Quick run") do press("MenuUp") end
NEXT_SCREEN = nil
press("Start")
if NEXT_SCREEN == nil then press("Start") end
do
	local texts = {}
	for _, a in ipairs(all) do if a.name == "Text" and a.text ~= "" then texts[#texts + 1] = a.text end end
	print("setup says: " .. table.concat(texts, " / ") .. " ; row at " .. tostring(idx("New Quick run")))
end
local frun = Roguelike.Game.Current.run
local packs_used = {}
for _, node in pairs(frun.map.nodes) do if node.song then packs_used[node.song.pack] = true end end
local pk = {}
for k in pairs(packs_used) do pk[#pk + 1] = k end
print("folder run: next " .. tostring(NEXT_SCREEN) .. ", list " .. frun.songListVersion .. ", folders " .. table.concat(frun.folders or {}, ",")
	.. ", max " .. tostring(frun.maxLength) .. ", code " .. Roguelike.RunState.RunCode(frun) .. ", map packs " .. table.concat(pk, ",")
	.. ", summary label " .. Roguelike.Folders.RunLabel(frun))
do
	local raw
	for _, node in pairs(frun.map.nodes) do if node.song and node.song.rawMeter then raw = node.song end end
	print("scaled song: " .. (raw and (raw.title .. " meter " .. raw.meter .. " from DDR " .. raw.rawMeter) or "none"))
end
open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
-- a Gauge run: setup's Lifebar row, the map's gauge bar, a song, results
Roguelike.Game.SetupKept = nil
open("BGAnimations/ScreenRoguelikeSetup overlay/default.lua")
do
	local i = idx("Lifebar")
	local r = find("Row" .. i)
	print("lifebar row: " .. r:GetChild("Value").text .. " | " .. r:GetChild("Desc").text)
end
local gs = Roguelike.Game.Session.New({ mode = "quick", lifebar = "gauge", bandFloor = 9, bandCeiling = 11 },
	(Roguelike.Game.Songs.Pool(Roguelike.Game.Session.Spec())))
local gp = Roguelike.RunState.GetPlayer(gs.run, gs.pn)
gp.powerups = {}
gp.life = 730
open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
do
	local g = find("Gauge")
	print("map gauge: shown " .. tostring(g.shown) .. ", text " .. g:GetChild("Text").text .. ", heart 1 shown " .. tostring(find("Heart1").shown)
		.. ", subtitle " .. find("Subtitle").text)
end
-- a snapshot of a Gauge map, since Gauge is the default lifebar
if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeMapGauge") end
-- an elite with its aura: the first choice made an elite for a moment
do
	local id = Roguelike.Run.Choices(gs.run, gs.pn)[1]
	local node = gs.run.map.nodes[id]
	local kind, tier = node.kind, node.tier
	node.kind, node.tier = "elite", nil
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
	print("elite foot: " .. find("Foot").text)
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeMapElite") end
	node.kind, node.tier = kind, tier
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
end
-- a rest stop's panel (two cards, centred), then back to the plain map
do
	Roguelike.Rewards.OfferRest(gs.run, gs.pn, "standin-rest")
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
	local cards = {}
	for i = 1, 3 do
		local c = find("Card" .. i)
		if c and c.shown ~= false then cards[#cards + 1] = c:GetChild("Name").text end
	end
	print("rest stop: " .. find("Heading").text .. " | " .. table.concat(cards, " | "))
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeMapRest") end
	table.remove(gp.rewards, 1)
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
end
local metrics_before = SL.Metrics.ITG.LifePercentChangeMiss
-- Lifeline: heals once when the gauge falls below 30%
Roguelike.Powerups.Gain(gp, "Lifeline", 0)
NEXT_SCREEN = nil
press("Start")
print("gauge prepare: next " .. tostring(NEXT_SCREEN) .. ", life type " .. tostring(po.life) .. ", drain " .. tostring(po.drain)
	.. ", Miss now " .. SL.Metrics.ITG.LifePercentChangeMiss .. ", Decent " .. SL.Metrics.ITG.LifePercentChangeW4
	.. ", Fantastic " .. SL.Metrics.ITG.LifePercentChangeW1 .. ", reloads " .. RELOADS)
GAUGE_ON = true
GAUGE_METER.life = 0.5
Roguelike.Game.Gameplay.SongStarted(gs)
print("gauge started at " .. GAUGE_METER.life .. ", preferred life back to " .. tostring(po.life))
-- the pressure tag under the lifebar: none at Pressure I, shown after a boss
do
	local none = Roguelike.Game.Gameplay.PressureTag(gs.player)
	gp.bossesBeaten = 1
	local real = LoadActor
	LoadActor = function(path, a, b) return assert(loadfile(root .. "BGAnimations/ScreenGameplay underlay/Roguelike/PressureTag.lua"))(a, b) end
	local tag = Roguelike.Game.Gameplay.PressureTag(gs.player)
	LoadActor = real
	gp.bossesBeaten = 0
	local saved_root = ROOT
	ROOT = make_actor(Def.ActorFrame{ tag })
	run(ROOT, "InitCommand")
	run(ROOT, "OnCommand")
	print("pressure tag: at I " .. tostring(none) .. ", after a boss " .. tostring(find("PressureTag") and find("PressureTag"):GetChild("Line").text))
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeGaugePressure") end
	ROOT = saved_root
end
do
	local seen
	local real = MESSAGEMAN.Broadcast
	MESSAGEMAN.Broadcast = function(m, name, params) if name == "RoguelikeLifeline" then seen = params.amount end return real(m, name, params) end
	local pop = make_actor(assert(loadfile(root .. "BGAnimations/ScreenGameplay underlay/Roguelike/Lifeline.lua"))(gs))
	run(pop, "InitCommand")
	GAUGE_METER.life = 0.2
	Roguelike.Game.Gameplay.LifeChanged(gs, { Player = PLAYER_1, LifeMeter = GAUGE_METER })
	local after = GAUGE_METER.life
	GAUGE_METER.life = 0.1
	Roguelike.Game.Gameplay.LifeChanged(gs, { Player = PLAYER_1, LifeMeter = GAUGE_METER })
	MESSAGEMAN.Broadcast = real
	run(pop, "RoguelikeLifelineMessageCommand", { player = PLAYER_1, amount = seen })
	print(("lifeline: 0.20 became %.2f (healed %s), once a song: %s; pop reads %s"):format(after, tostring(seen),
		tostring(GAUGE_METER.life == 0.1), pop:GetChild("Line").text))
end
GAUGE_METER.life = 0.61
Roguelike.Game.Gameplay.LifeChanged(gs, { Player = PLAYER_1, LifeMeter = GAUGE_METER })
local greport = Roguelike.Game.Gameplay.SongEnded(gs)
print("gauge report: cleared " .. tostring(greport and greport.cleared) .. ", life " .. gp.life .. ", lost " .. tostring(greport and greport.lost))
open("BGAnimations/ScreenRoguelikeResults overlay/default.lua")
do
	local texts = {}
	for _, a in ipairs(all) do if a.def.Class == "BitmapText" and (a.text or ""):find("GAUGE") or (a.text or ""):find("%%/") then texts[#texts + 1] = a.text end end
	print("gauge results: " .. table.concat(texts, " | ") .. " ; Miss restored " .. tostring(SL.Metrics.ITG.LifePercentChangeMiss == metrics_before)
		.. ", reloads " .. RELOADS)
end
-- a song that cast a curse: the purple card under the timing
do
	local r = gs.lastReport
	local saved = r.cursed
	r.cursed = "Hidden"
	open("BGAnimations/ScreenRoguelikeResults overlay/default.lua")
	local hit
	for _, x in ipairs(all) do if x.text == "CURSED" then hit = true end end
	print("cursed results card: " .. tostring(hit))
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeResultsCursed") end
	r.cursed = saved
end
GAUGE_ON = false
-- Second Wind: the shop before the mini boss, at 2 hearts
do
	local ws = Roguelike.Game.Session.New({ mode = "standard", lifebar = "battery", bandFloor = 9, bandCeiling = 11 },
		(Roguelike.Game.Songs.Pool(Roguelike.Game.Session.Spec())))
	local run, Run = ws.run, Roguelike.Run
	local wp = Roguelike.RunState.GetPlayer(run, ws.pn)
	Run.Go(run, ws.pn, run.map.start[1])
	Run.SongFinished(run, ws.pn, { score = 0.97, counts = { W1 = 400 }, maxCombo = 400, endCombo = 400, life = wp.life })
	Run.Go(run, ws.pn, Run.Choices(run, ws.pn)[1])
	Roguelike.Shop.Open(run, ws.pn, wp.position); Roguelike.Shop.Close(run, ws.pn)
	Run.Go(run, ws.pn, Run.Choices(run, ws.pn)[1])
	Run.SongFinished(run, ws.pn, { score = 0.97, counts = { W1 = 400 }, maxCombo = 400, endCombo = 400, life = wp.life })
	Run.Go(run, ws.pn, Run.Choices(run, ws.pn)[1])
	wp.life = 2
	local coins = wp.coins
	open("BGAnimations/ScreenRoguelikeShop overlay/default.lua")
	local w = find("SecondWind")
	print("second wind: shown " .. tostring(w.shown) .. ", text " .. w:GetChild("Text").text .. ", choices "
		.. w:GetChild("Choice1"):GetChild("Label").text .. " / " .. w:GetChild("Choice2"):GetChild("Label").text)
	tick(30)
	print("shop timer while it waits: " .. find("Top"):GetChild("Time").text)
	press("MenuRight", "Start")
	print("after taking coins: shown " .. tostring(find("SecondWind").shown) .. ", coins +" .. (wp.coins - coins) .. ", life " .. wp.life)
end
-- a crowded shop: 3 curses held and a deal
do
	local ds = Roguelike.Game.Session.New({ mode = "standard", lifebar = "battery", bandFloor = 9, bandCeiling = 11 },
		(Roguelike.Game.Songs.Pool(Roguelike.Game.Session.Spec())))
	local run, Run = ds.run, Roguelike.Run
	local dp = Roguelike.RunState.GetPlayer(run, ds.pn)
	Run.Go(run, ds.pn, run.map.start[1])
	Run.SongFinished(run, ds.pn, { score = 0.97, counts = { W1 = 400 }, maxCombo = 400, endCombo = 400, life = dp.life })
	Run.Go(run, ds.pn, Run.Choices(run, ds.pn)[1])
	for _, c in ipairs({ "Hidden", "Drunk", "Shuffle" }) do Roguelike.Curses.Add(dp, c) end
	Roguelike.Shop.Open(run, ds.pn, dp.position)
	dp.shop.deal = { curse = "TightBelt", reward = "coins", amount = 55, taken = false }
	open("BGAnimations/ScreenRoguelikeShop overlay/default.lua")
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeShopCursed") end
	local cards, right = {}, 0
	for k = 1, 9 do
		local c = find("Card" .. k)
		if c and c.shown ~= false and c:GetChild("Name").text ~= "" then
			cards[#cards + 1] = c:GetChild("Label").text .. ":" .. c:GetChild("Name").text .. "(" .. c:GetChild("Extra").text .. ")"
			right = math.max(right, (c.px - Roguelike.Game.UI.OX) / Roguelike.Game.UI.S)
		end
	end
	print("crowded shop: " .. table.concat(cards, " | "))
	print("crowded shop: last card starts at " .. math.floor(right) .. " of 1280")
	-- the 3 curses share one card; its Start opens a pick in the details panel
	local card_at = function(name)
		for k = 1, 9 do
			local c = find("Card" .. k)
			if c and c.shown ~= false and c:GetChild("Name").text == name then return k end
		end
	end
	local pick = card_at("Remove a curse")
	for _ = 2, pick do press("MenuRight") end
	press("Start")
	press("MenuRight")
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeShopCursePick") end
	print("curse pick: " .. find("Detail"):GetChild("Title").text .. " / " .. find("Detail"):GetChild("Tag").text .. " / " .. find("Detail"):GetChild("ButtonText").text)
	press("Start")
	print("curse lifted: Drunk " .. tostring(Roguelike.RunState.HasCurse(dp, "Drunk")) .. ", Hidden " .. tostring(Roguelike.RunState.HasCurse(dp, "Hidden"))
		.. ", card now " .. find("Card" .. pick):GetChild("Name").text)
	local coins = dp.coins
	local deal = card_at("Tight Belt until boss") or card_at("Tight Belt for 2 songs")
	for _ = pick + 1, deal or 5 do press("MenuRight") end
	press("Start")
	print("deal taken: coins +" .. (dp.coins - coins) .. ", Tight Belt " .. tostring(Roguelike.RunState.HasCurse(dp, "TightBelt")) .. ", deal card " .. find("Card" .. (deal or 5)):GetChild("Extra").text)
	-- full slots: picking a power-up waits for a sale, then buys it (a swap)
	local offered = {}
	for _, o in ipairs(dp.shop.offers) do if o then offered[o.id] = true end end
	for _, pw in ipairs(Roguelike.Powerups.List) do
		if #dp.powerups < 5 and not offered[pw.id] and pw.id ~= "ExtraLife" and not Roguelike.RunState.HasPowerup(dp, pw.id) then
			Roguelike.Powerups.Gain(dp, pw.id, 20)
		end
	end
	dp.coins = 12
	open("BGAnimations/ScreenRoguelikeShop overlay/default.lua")
	press("Start")
	print("shop swap waiting: " .. find("After").text)
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeShopSwap") end
	press("Start"); press("Start")
	print("shop swap: " .. tostring(find("Message") and find("Message").text) .. " ; held " .. #dp.powerups)
	-- Upgrade: the card, then a power-up, its + version shown before paying
	dp.coins = 200
	open("BGAnimations/ScreenRoguelikeShop overlay/default.lua")
	local up_at
	for i, it in ipairs(Roguelike.ShopView.Items(run, ds.pn)) do if it.kind == "upgrade" then up_at = i end end
	for _ = 2, up_at or 1 do press("MenuRight") end
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeShopUpgradeCard") end
	press("Start")
	print("shop upgrade pick: " .. find("After").text)
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeShopUpgrade") end
	local before = {}
	for _, e in ipairs(dp.powerups) do before[#before + 1] = e.id end
	press("Start"); press("Start")
	local after = {}
	for _, e in ipairs(dp.powerups) do after[#after + 1] = e.id .. (e.plus and "+" or "") end
	print("shop upgrade: " .. table.concat(before, ",") .. " -> " .. table.concat(after, ",") .. " ; coins " .. dp.coins)
	-- 7 slots: the held row narrows to fit
	dp.extraSlots = 2
	for _, pw in ipairs(Roguelike.Powerups.List) do
		if #dp.powerups < 7 and pw.id ~= "ExtraLife" and not Roguelike.RunState.HasPowerup(dp, pw.id) then
			Roguelike.Powerups.Gain(dp, pw.id, 20)
		end
	end
	open("BGAnimations/ScreenRoguelikeShop overlay/default.lua")
	print("shop seven slots: held " .. #dp.powerups .. ", panel 7 " .. find("Held7"):GetChild("Name").text)
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeShopSevenSlots") end
end
-- a level up on the map
do
	local ls = Roguelike.Game.Session.New({ mode = "standard", lifebar = "battery", bandFloor = 9, bandCeiling = 11 },
		(Roguelike.Game.Songs.Pool(Roguelike.Game.Session.Spec())))
	local lp = Roguelike.RunState.GetPlayer(ls.run, ls.pn)
	lp.life = 2
	Roguelike.Levels.Add(ls.run, ls.pn, 45)
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
	local cards = {}
	for k = 1, 3 do
		local ok_, c = pcall(function() return find("Card" .. k) end)
		if ok_ and c and c:GetChild("Rarity") then cards[#cards + 1] = c:GetChild("Rarity").text .. ":" .. c:GetChild("Name").text end
	end
	print("level up panel: " .. find("Heading").text .. " | " .. find("Sub").text .. " | skip shown " .. tostring(find("Skip").shown) .. " | " .. table.concat(cards, " ; "))
	press("MenuDown")
	print("level up: Down does nothing, still on card " .. tostring(Roguelike.MapView and "ok"))
	local before = { life = lp.life, max = lp.maxLife, coins = lp.coins }
	press("Start")
	print(("level up taken: life %d->%d, max %d->%d, coins %d->%d, rewards left %d, mode %s"):format(
		before.life, lp.life, before.max, lp.maxLife, before.coins, lp.coins, #lp.rewards,
		Roguelike.MapView.Mode(ls.run, ls.pn)))
end
-- songs only: 3 or 4 songs a stage, and the reroll card
do
	local ss = Roguelike.Game.Session.New({ mode = "quick", lifebar = "battery", bandFloor = 9, bandCeiling = 11, rules = "songs" },
		(Roguelike.Game.Songs.Pool(Roguelike.Game.Session.Spec())))
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
	local nodes = 0
	for k = 1, 32 do
		local n = find("Node" .. k)
		if n and n.shown then nodes = nodes + 1 end
	end
	local choices = Roguelike.Run.Choices(ss.run, ss.pn)
	print("songs only map: offer " .. tostring(ss.run.map.offer) .. ", " .. #choices .. " choices, " .. nodes .. " nodes shown")
	-- Song Path labels say what each song heals
	local labels = {}
	for k = 1, 32 do
		local n = find("Node" .. k)
		if n and n.shown and n:GetChild("Label") and n:GetChild("Label").text ~= "" then labels[#labels + 1] = n:GetChild("Label").text end
	end
	print("songs only labels: " .. table.concat(labels, " ; ") .. " | heading " .. find("Info"):GetChild("Heading").text)
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeMapSongPath") end
	for _ = 1, #choices + 1 do press("MenuDown") end
	local card = find("Reroll")
	print("reroll card: shown " .. tostring(card.shown) .. " | " .. card:GetChild("Title").text .. " | " .. card:GetChild("Line").text
		.. " || panel " .. find("Info"):GetChild("Heading").text .. " / " .. find("Info"):GetChild("Foot").text)
	local before = {}
	for _, id in ipairs(choices) do before[id] = Roguelike.Run.Song(ss.run, ss.pn, id).title end
	press("Start")
	print("reroll asks: " .. card:GetChild("Line").text)
	press("Start")
	local changed = {}
	for _, id in ipairs(choices) do
		changed[#changed + 1] = before[id] .. " -> " .. Roguelike.Run.Song(ss.run, ss.pn, id).title
	end
	print("rerolled: " .. table.concat(changed, " ; ") .. " | card shown " .. tostring(card.shown) .. " | " .. tostring(find("Message").text))
end
-- Song Path on Gauge: heals show as a share of the gauge
do
	Roguelike.Game.Session.New({ mode = "standard", lifebar = "gauge", bandFloor = 9, bandCeiling = 11, rules = "songs" },
		(Roguelike.Game.Songs.Pool(Roguelike.Game.Session.Spec())))
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
	print("songs only gauge heading: " .. find("Info"):GetChild("Heading").text)
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeMapSongPathGauge") end
end
-- build themes: a Hoard 3 shop with a sale, the build bar, Tinker 3's
-- pick-from-2 panel and a reward card's theme line
do
	local bs = Roguelike.Game.Session.New({ mode = "standard", lifebar = "battery", bandFloor = 9, bandCeiling = 11 },
		(Roguelike.Game.Songs.Pool(Roguelike.Game.Session.Spec())))
	local run, Run, Powerups = bs.run, Roguelike.Run, Roguelike.Powerups
	local bp = Roguelike.RunState.GetPlayer(run, bs.pn)
	local hold = function(ids)
		bp.powerups = {}
		for _, id in ipairs(ids) do Powerups.Gain(bp, id, 20) end
	end
	hold({ "Interest", "Bargain", "GradeInsurance", "MineSweeper", "CalmWaters" })
	Run.Go(run, bs.pn, run.map.start[1])
	Run.SongFinished(run, bs.pn, { score = 0.97, counts = { W1 = 400 }, maxCombo = 400, endCombo = 400, life = bp.life })
	Run.Go(run, bs.pn, Run.Choices(run, bs.pn)[1])
	bp.coins = 120
	Roguelike.Shop.Open(run, bs.pn, bp.position)
	open("BGAnimations/ScreenRoguelikeShop overlay/default.lua")
	local cards = {}
	for k = 1, 2 do
		local c = find("Card" .. k)
		cards[#cards + 1] = c:GetChild("Name").text .. " " .. c:GetChild("Price").text .. " (" .. c:GetChild("Extra").text .. ")"
	end
	print("themes shop: " .. table.concat(cards, " | ") .. " || build " .. Roguelike.Themes.BarText(bp))
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeShopThemes") end
	Roguelike.Shop.Close(run, bs.pn)

	-- back on the map with Tinker 3 and Iron 2
	hold({ "MineSweeper", "CalmWaters", "SpareParts", "Grip", "Mender" })
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
	print("themes map: build " .. tostring(Roguelike.Themes.BarText(bp)))
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeMapThemes") end
	press("Start")
	press("MenuUp", "Start", "Start")
	local shown = {}
	for k = 1, 5 do
		local r = find("Row" .. k)
		if r and r.shown ~= false and r:GetChild("State").text ~= "" then shown[#shown + 1] = r:GetChild("Name").text .. ":" .. r:GetChild("State").text end
	end
	print("themes pick: " .. find("Heading").text .. " | " .. table.concat(shown, " | "))
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeMapPick") end
	press("Back", "Back")

	-- an elite's reward, with theme lines on the cards
	bp.rewards = {}
	hold({ "Grip", "Mender" })
	Roguelike.Rewards.Offer(run, bs.pn, "elite", "standin-elite")
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
	local themes = {}
	for k = 1, 3 do
		local c = find("Card" .. k)
		if c and c:GetChild("Theme") then themes[#themes + 1] = c:GetChild("Name").text .. ": " .. c:GetChild("Theme").text end
	end
	print("themes reward: " .. table.concat(themes, " | "))
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeMapThemeReward") end
end
-- a worn title (Titles.lua): shown on run setup and the map's top bar
do
	local key = profile_dir .. "Roguelike/progress.json"
	local pr = Roguelike.Achievements.Normalize(files[key] and Roguelike.Save.Decode(files[key]) or nil)
	pr.earned.Untouchable, pr.title = "2026-12-24", "Untouchable"
	files[key] = Roguelike.Save.Encode(pr)
	open("BGAnimations/ScreenRoguelikeSetup overlay/default.lua")
	local sub
	for _, a in ipairs(all) do if a.text and a.text:find("Player 1", 1, true) then sub = a.text end end
	print("setup with a title: " .. tostring(sub))
end

-- events: a "?" node on the map, then the Merchant's panel (one card too
-- dear), Blood Bank, and the Mystery Box's prize
do
	local es = Roguelike.Game.Session.New({ mode = "standard", lifebar = "battery", bandFloor = 9, bandCeiling = 11 },
		(Roguelike.Game.Songs.Pool(Roguelike.Game.Session.Spec())))
	local run, Run = es.run, Roguelike.Run
	local ep = Roguelike.RunState.GetPlayer(run, es.pn)
	ep.rewards = {}
	-- turn the first shop column's side spot into an event, reached from the first song
	local first = run.map.start[1]
	Run.Go(run, es.pn, first)
	Run.SongFinished(run, es.pn, { score = 0.97, counts = { W1 = 400 }, maxCombo = 400, endCombo = 400, life = ep.life })
	ep.rewards = {}
	local shop = Roguelike.Map.Node(run.map, Run.Choices(run, es.pn)[1])
	local col = run.map.columns[shop.column]
	local ev = col[2] and Roguelike.Map.Node(run.map, col[2])
	if ev then
		-- the column's rest stop or event becomes the Merchant
		ev.kind, ev.event = "event", "Merchant"
	else
		ev = { id = "standin-event", kind = "event", event = "Merchant", column = shop.column, row = 4,
			stretch = shop.stretch, next = shop.next }
		run.map.nodes[ev.id] = ev
		col[#col + 1] = ev.id
		shop.row = 2
	end
	local here = Roguelike.Map.Node(run.map, first)
	local linked = false
	for _, n in ipairs(here.next) do if n == ev.id then linked = true end end
	if not linked then here.next[#here.next + 1] = ev.id end
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
	local info = Roguelike.MapView.Info(run, es.pn, ev.id)
	print("events map: " .. info.heading .. " / " .. info.title .. " / " .. info.subtitle .. " | worn title " .. tostring(find("Worn") and find("Worn").text))
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeMapEventNode") end

	local cards = function()
		local out = {}
		for k = 1, 3 do
			local c = find("Card" .. k)
			if c and c.shown ~= false and c:GetChild("Name").text ~= "" then
				out[#out + 1] = c:GetChild("Rarity").text .. ":" .. c:GetChild("Name").text
			end
		end
		return table.concat(out, " | ")
	end
	ep.coins = 20
	Run.Go(run, es.pn, ev.id)
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
	print("events merchant: " .. find("Heading").text .. " | " .. cards())
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeEventMerchant") end
	ep.rewards = {}

	ev.event = "BloodBank"
	Roguelike.Events.Open(run, es.pn, ev.id)
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
	print("events blood: " .. find("Heading").text .. " | " .. cards())
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeEventBloodBank") end
	ep.rewards = {}

	-- a random encounter: a song hiding an event; its heading is the longest
	ev.event, ev.encounter = nil, "Merchant"
	Roguelike.Events.Open(run, es.pn, ev.id)
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
	-- (find("Heading") is the song details panel's; look at them all)
	local heading
	for _, actor in ipairs(all) do
		if actor.name == "Heading" and (actor.text or ""):match("^ENCOUNTER") then heading = actor.text end
	end
	print("events encounter: " .. tostring(heading) .. " | " .. cards())
	assert(heading == "ENCOUNTER: WANDERING MERCHANT", "an encounter should say so")
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeEventEncounter") end
	ep.rewards = {}
	ev.event, ev.encounter = "BloodBank", nil

	ev.event = "Shrine"
	ep.curses = { { id = "Tax", untilBoss = true } }
	Roguelike.Events.Open(run, es.pn, ev.id)
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
	print("events shrine (cursed): " .. cards())
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeEventShrineCursed") end
	ep.rewards, ep.curses = {}, {}

	ev.event = "MysteryBox"
	ep.coins = 100
	Roguelike.Events.Open(run, es.pn, ev.id)
	Roguelike.Rewards.Take(run, es.pn, 1)
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
	print("events box prize: " .. find("Heading").text .. " | " .. cards() .. " | skip " .. find("Skip"):GetChild("Label").text)
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeEventBoxPrize") end
	ep.rewards = {}
end
-- Endless: run setup's Endless row; the map building the next cycle; a
-- grown final boss with two twists on the map; and the summary
do
	local Run, Map, RunState = Roguelike.Run, Roguelike.Map, Roguelike.RunState
	open("BGAnimations/ScreenRoguelikeSetup overlay/default.lua")
	-- the Long row, then Endless below it
	press("MenuDown", "MenuDown")
	print("long setup: " .. find("InfoTitle").text .. " | " .. find("Row3"):GetChild("Label").text .. " / "
		.. find("Row3"):GetChild("Value").text .. " / " .. find("Row3"):GetChild("Desc").text)
	assert(find("InfoTitle").text == "LONG RUN")
	-- every row is drawn, the Seed row last
	assert(find("Row11"):GetChild("Label").text == "Seed", "setup should draw all 11 rows")
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeSetupLong") end
	press("MenuDown")
	print("endless setup: " .. find("InfoTitle").text .. " | " .. find("Row4"):GetChild("Label").text .. " / "
		.. find("Row4"):GetChild("Value").text .. " / " .. find("Row4"):GetChild("Desc").text)
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeSetupEndless") end
	local xs = Roguelike.Game.Session.New({ mode = "endless", lifebar = "battery", bandFloor = 9, bandCeiling = 11 },
		(Roguelike.Game.Songs.Pool(Roguelike.Game.Session.Spec())))
	assert(xs, "an Endless run should start")
	local run = xs.run
	local xp = RunState.GetPlayer(run, xs.pn)
	-- clear songs along the first choices until the third stretch
	while true do
		xp.rewards = {}
		local id = Run.Choices(run, xs.pn)[1]
		Run.Go(run, xs.pn, id)
		local node = Map.Node(run.map, id)
		if Map.IsSong(node) then
			RunState.StartSong(xp)
			Run.SongFinished(run, xs.pn, { score = 0.97, counts = { W1 = 400 }, maxCombo = 400, endCombo = 400, life = xp.maxLife })
		end
		if node.stretch == 3 then break end
	end
	xp.rewards = {}
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
	assert(run.map.cycles == 2, "the map screen should build the next cycle")
	print("endless map: cycles " .. run.map.cycles .. ", " .. #run.map.stretches .. " stretches | " .. find("Subtitle").text)
	-- stand in the second cycle's last stretch: its final boss has grown
	local st = run.map.stretches[6]
	xp.position = run.map.columns[st.firstColumn][1]
	local boss = run.map.nodes[st.boss]
	local card = Roguelike.MapView.BossCard(run, 6)
	print("endless boss: " .. card.heading .. " | " .. card.name .. " | " .. card.line)
	assert(boss.growth == 1 and boss.twist2, "the second cycle's final boss grows and has two twists")
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeMapEndless") end
	-- the run ends on a failed song
	xp.rewards = {}
	local nxt
	for _, id in ipairs(Run.Choices(run, xs.pn)) do if not nxt and Map.IsSong(Map.Node(run.map, id)) then nxt = id end end
	Run.Go(run, xs.pn, nxt)
	RunState.StartSong(xp)
	Run.SongFinished(run, xs.pn, { score = 0.5, counts = { W1 = 100, Miss = 20 }, maxCombo = 40, endCombo = 0, life = 0, failed = true })
	open("BGAnimations/ScreenRoguelikeSummary overlay/default.lua")
	local tile
	for _, act in ipairs(all) do if act.text == "STAGES CLEARED" then tile = act end end
	print("endless summary: stages tile " .. tostring(tile ~= nil) .. ", best " .. tostring(run.endlessBest and run.endlessBest.previous))
	assert(tile, "the summary should count stages cleared")
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeSummaryEndless") end
end
-- song lists: New song list on the Songs screen, the builder, a rename,
-- and a run's pool from the list
do
	local lists_dir = profile_dir .. "Roguelike/lists/"
	open("BGAnimations/ScreenRoguelikeFolders overlay/default.lua")
	local new_row
	for i = 1, Roguelike.FoldersView.Visible do
		local r = find("Row" .. i)
		if r.shown and r:GetChild("Label").text == "+ New song list" then new_row = i end
	end
	assert(new_row, "the Songs screen should have a New song list row")
	for _ = 1, new_row - 1 do press("MenuDown") end
	print("lists new row: " .. find("HelpTitle").text .. " | " .. find("Row" .. new_row):GetChild("Desc").text)
	NEXT_SCREEN = nil
	press("Start")
	print("lists New: next " .. tostring(NEXT_SCREEN) .. ", file " .. tostring(files[lists_dir .. "List 1.txt"] ~= nil))
	assert(NEXT_SCREEN == "ScreenRoguelikeList", "New song list should open the builder")
	open("BGAnimations/ScreenRoguelikeList overlay/default.lua")
	local function row_text(i)
		local r = find("Row" .. i)
		if not r.shown then return "-" end
		local chips = {}
		for k = 1, 6 do
			local c = r:GetChild("ChipText" .. k)
			if c.shown then chips[#chips + 1] = c.text end
		end
		return r:GetChild("Label").text .. (#chips > 0 and (" [" .. table.concat(chips, " ") .. "]") or (" (" .. r:GetChild("Desc").text .. ")"))
	end
	print("lists builder: " .. find("Where").text .. " | " .. row_text(1) .. " ; " .. row_text(2) .. " ; " .. row_text(3) .. " ; " .. row_text(4)
		.. " || " .. find("Status").text)
	-- into Club Fantastic, the first song's Hard, then the whole folder
	press("MenuDown", "MenuDown", "MenuDown", "Start")
	press("MenuRight", "MenuRight", "MenuRight", "Start")
	print("lists song: " .. find("Where").text .. " | " .. row_text(1) .. " ; " .. row_text(2) .. " || " .. find("Status").text
		.. " || help " .. find("HelpTitle").text .. " || " .. find("Meters").text)
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeListSongs") end
	press("MenuUp", "Start")
	print("lists whole folder: " .. find("Status").text)
	press("Back")
	print("lists folders again: " .. row_text(3) .. " ; " .. row_text(4))
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeList") end
	-- rename through the text entry
	press("MenuUp", "MenuUp", "MenuUp")
	TEXT_ENTRY = nil
	press("Start")
	assert(TOP_SCREEN_ADDED == "ScreenTextEntry" and TEXT_ENTRY, "Name should open the text entry")
	TEXT_ENTRY.OnOK("Friday Night")
	print("lists renamed: " .. find("Where").text .. " | old file " .. tostring(files[lists_dir .. "List 1.txt"]):gsub("\n", " ")
		.. " | new file " .. tostring(files[lists_dir .. "Friday Night.txt"] ~= nil))
	-- the setlist order: charts 3 and 4 become choices for stage 2
	press("MenuDown", "MenuDown", "Start")
	press("MenuDown", "MenuDown", "Start", "MenuDown", "Start")
	print("lists order: " .. find("Where").text .. " | " .. row_text(1) .. " ; " .. row_text(2) .. " ; " .. row_text(3) .. " ; " .. row_text(4)
		.. " ; " .. row_text(5) .. " || help " .. find("HelpTitle").text)
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeListOrder") end
	press("Back")
	print("lists order row: " .. row_text(3))
	NEXT_SCREEN = nil
	press("Back")
	local saved = files[lists_dir .. "Friday Night.txt"]
	local n, joined = 0, 0
	for _ in saved:gmatch("\n%+? ?Club Fantastic Season 1/") do n = n + 1 end
	for _ in saved:gmatch("\n%+ Club Fantastic Season 1/") do joined = joined + 1 end
	print("lists saved: " .. joined .. " charts on + lines")
	assert(joined == 2, "the two joined charts are saved on + lines")
	print("lists Back: next " .. tostring(NEXT_SCREEN) .. ", " .. n .. " charts saved")
	open("BGAnimations/ScreenRoguelikeFolders overlay/default.lua")
	local list_row
	for i = 1, Roguelike.FoldersView.Visible do
		local r = find("Row" .. i)
		if r.shown and r:GetChild("Label").text == "Friday Night" then list_row = i end
	end
	print("lists on the Songs screen: " .. find("Row" .. list_row):GetChild("Desc").text .. " || " .. find("Status").text)
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeFoldersList") end
	press("Back")
	local spec = Roguelike.Game.Session.Spec()
	local pool = Roguelike.Game.Songs.Pool(spec)
	print("lists run pool: " .. #pool .. " charts from " .. table.concat(spec.packs, ", ") .. ", list " .. tostring(spec.listName))
	assert(#pool == n, "a list's pool holds just its charts")
	-- Start again on the list in use: a setlist, played in order
	open("BGAnimations/ScreenRoguelikeFolders overlay/default.lua")
	for _ = 1, 4 do press("MenuDown") end
	press("Start")
	print("setlist on the Songs screen: " .. find("Status").text)
	press("Back")
	spec = Roguelike.Game.Session.Spec()
	print("setlist spec: " .. tostring(spec.setlist and #spec.setlist) .. " stages in order, stage 2 offers " .. tostring(spec.setlist and #spec.setlist[2]))
	assert(spec.setlist and #spec.setlist == n - 2 and #spec.setlist[2] == 3, "the setlist has the list's stages")
	open("BGAnimations/ScreenRoguelikeSetup overlay/default.lua")
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeSetupSetlist") end
	local setlist_rows = {}
	for i = 1, 11 do
		local r = find("Row" .. i)
		if r and r.shown ~= false then
			local label = r:GetChild("Label").text
			if label == "Difficulty" or label == "Songs" then
				setlist_rows[#setlist_rows + 1] = label .. ": " .. r:GetChild("Value").text .. " (" .. r:GetChild("Desc").text .. ")"
			end
		end
	end
	print("setlist setup: " .. table.concat(setlist_rows, " | "))
	NEXT_SCREEN = nil
	press("Start")
	local current = Roguelike.Game.Current
	local srun = current and current.run
	assert(srun and srun.setlist, "Start on Quick should begin a setlist run")
	local stages, choices = {}, {}
	for _, ids in ipairs(srun.map.columns) do
		for i, nid in ipairs(ids) do
			local node = srun.map.nodes[nid]
			if Roguelike.Map.IsSong(node) then
				local entry = srun.setlist[(node.stage - 1) % #srun.setlist + 1]
				stages[node.stage] = (stages[node.stage] ~= false) and node.song.id == entry[i]
				choices[node.stage] = (choices[node.stage] or 0) + 1
			end
		end
	end
	local in_order = true
	for st = 1, 5 do in_order = in_order and stages[st] == true end
	print("setlist run: next " .. tostring(NEXT_SCREEN) .. ", seeded " .. tostring(srun.seeded) .. ", stages in list order " .. tostring(in_order)
		.. ", stage 2 choices " .. tostring(choices[2]) .. ", missing " .. srun.map.missing)
	assert(in_order and srun.seeded and choices[2] == 3, "a setlist run plays the list's stages in order and doesn't count")
	open("BGAnimations/ScreenRoguelikeMap overlay/default.lua")
	if SNAPSHOT then SNAPSHOT(ROOT, "RoguelikeMapSetlist") end
end
do local c = {} for _, l in ipairs(log) do local n = type(l) == "string" and l:match("^sound (.+)$") if n then c[n] = (c[n] or 0) + 1 end end for n, k in pairs(c) do print("SOUND " .. n .. " x" .. k) end end
print("SMOKE OK")
-- layout sweep: move through every row of each screen
for _, name in ipairs({ "Style", "Setup", "Folders", "List", "Achievements", "Collection", "Map", "Shop", "Results", "Summary" }) do
	local okk, err = pcall(open, "BGAnimations/ScreenRoguelike" .. name .. " overlay/default.lua")
	if okk then
		for i = 1, 16 do pcall(press, "MenuDown") end
		for i = 1, 6 do pcall(press, "MenuRight") end
		for i = 1, 6 do pcall(press, "MenuLeft") end
	else
		print("SWEEP could not open " .. name .. ": " .. tostring(err))
	end
end
AUDIT_REPORT()
