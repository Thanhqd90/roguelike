-- -----------------------------------------------------------------------
-- Roguelike: boss attacks and the counter meter
--
-- Bosses fight back during their song with short modifier bursts, like
-- Guitar Hero's Battle Mode and ITG's old marathon courses:
--
--   1. BossFight.Plan picks the attacks before the song, from the run's
--      seed and the boss node, so the same seed always throws the same
--      attacks at the same beats. Attacks come throughout the song: about
--      one every 24 seconds from a mini boss and every 16 from a boss.
--      Each lasts 6 to 8 seconds whatever the BPM, and starts on a
--      measure line.
--   2. Every frame, BossFight.Update says what changes at the current
--      beat: a warning one measure before an attack, the attack starting
--      and ending, or the counter meter blocking it.
--   3. No more than 3 visual effects (curses, the twist and attacks
--      together) are on at once: an attack that would make a fourth waits
--      for room, and is dropped if it would run past the song's end.
--   4. BossFight.Judge fills the counter meter from Fantastics,
--      Excellents and Greats, at falling rates. Each
--      attack spends it to run shorter, and it empties.
--   5. Bosses and mini bosses have HP (docs/boss-hp.md): the meter an
--      attack spends hits the boss (a counter hit), and an attack played
--      through with no Miss hits it for 40 (a parry). At half HP the boss
--      is enraged: a mini boss's remaining attacks come 25% more often, a
--      final boss's come in pairs. At no HP it's knocked out: attacks
--      stop, and the twist stays.
--
-- Power-ups, curses and level-up picks change the attacks through
-- BossFight.Tweaks: shorter or longer, more or fewer, the strong list on
-- easy songs, less warning, or a meter that starts part full.
--
-- Attacks are planned in beats, so BPM changes and song rate don't move
-- them off their measures; their lengths are chosen in seconds and turned
-- into beats with the song's timing.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local BossFight = {}

local floor, max, min = math.floor, math.max, math.min

-- name: shown in the warning; chip: shown on the boss card
BossFight.Attacks = {
	Hidden   = { name = "Hidden",          chip = "HIDDEN" },
	Sudden   = { name = "Sudden",          chip = "SUDDEN" },
	Drunk    = { name = "Drunk wobble",    chip = "DRUNK" },
	Tornado  = { name = "Tornado wobble",  chip = "TORNADO" },
	SpeedUp  = { name = "Speed up 10%",    chip = "FASTER" },  -- see SpeedChange
	SlowDown = { name = "Slow down 10%",   chip = "SLOWER" },
	Reverse  = { name = "Scroll flip",     chip = "REVERSE" },
	Hallway  = { name = "Hallway view",    chip = "HALLWAY" },
	Distant  = { name = "Distant view",    chip = "DISTANT" },
	Incoming = { name = "Incoming view",   chip = "INCOMING" },
	Mini     = { name = "Shrink",          chip = "MINI" },
	Blink    = { name = "Blink",           chip = "BLINK" },
	Invert   = { name = "Column swap",     chip = "INVERT" },
	Wave     = { name = "Wave",            chip = "WAVE" },
	Bumpy    = { name = "Bumpy ride",      chip = "BUMPY" },
	Beat     = { name = "Beat pulse",      chip = "BEAT" },
	Dizzy    = { name = "Dizzy spin",      chip = "DIZZY" },
	Confusion = { name = "Receptor spin",  chip = "CONFUSION" },
	Boost    = { name = "Boost",           chip = "BOOST" },     -- notes speed up as they come
	Brake    = { name = "Brake",           chip = "BRAKE" },     -- notes slow down as they come
	Tipsy    = { name = "Tipsy sway",      chip = "TIPSY" },
	Dark     = { name = "Dark receptors",  chip = "DARK" },
	Expand   = { name = "Expand",          chip = "EXPAND" },
	Split    = { name = "Split scroll",    chip = "SPLIT" },     -- right half scrolls the other way
	Alternate = { name = "Alternate scroll", chip = "ALTERNATE" },  -- every other column
	Twirl    = { name = "Twirl",           chip = "TWIRL" },
	Fade     = { name = "Fade",            chip = "FADE" },      -- arrows half see-through
	Vanish   = { name = "Vanish",          chip = "VANISH" },    -- arrows vanish midway, reappear near the receptors
	Scatter  = { name = "Scatter",         chip = "SCATTER" },   -- each arrow at its own speed
	Boomerang = { name = "Boomerang",      chip = "BOOMERANG" }, -- arrows fly past, then come back
	Zigzag   = { name = "Zigzag",          chip = "ZIGZAG" },
	Pulse    = { name = "Pulse",           chip = "PULSE" },     -- arrows grow and shrink
	Cross    = { name = "Cross scroll",    chip = "CROSS" },     -- the middle columns scroll the other way
	Throwback = { name = "Throwback: 1x speed", chip = "1X" },   -- your scroll speed at 1x (see OneX)
	-- turns: two states that swap every measure (see BossFight.Turns)
	PingPong = { name = "Ping-pong",       chip = "PING-PONG" }, -- the scroll flips, then flips back...
	Seesaw   = { name = "Seesaw",          chip = "SEESAW" },    -- Split, then Cross, then Split...
	TagTeam  = { name = "Tag team",        chip = "TAG TEAM" },  -- Alternate, then Split...
	-- combos: two mods at once (see AttackMods)
	Glitch      = { name = "Glitch",       chip = "GLITCH" },    -- Zigzag and Blink
	Snow        = { name = "Snow",         chip = "SNOW" },      -- Fade and Scatter
	DeadChannel = { name = "Dead channel", chip = "NO SIGNAL" }, -- Dark and Vanish
	Spiral      = { name = "Spiral",       chip = "SPIRAL" },    -- Tornado and Twirl
	Freefall    = { name = "Freefall",     chip = "FREEFALL" },  -- Hallway view and Boost
	TiltAWhirl  = { name = "Tilt-a-whirl", chip = "WHIRL" },     -- Distant view and Dizzy
	Crescendo   = { name = "Crescendo",    chip = "CRESCENDO" }, -- Boost and Beat
	Rubato      = { name = "Rubato",       chip = "RUBATO" },    -- Brake and Wave
	Fermata     = { name = "Fermata",      chip = "FERMATA" },   -- 10% slower and Pulse
	Spotlight   = { name = "Spotlight",    chip = "SPOTLIGHT" }, -- Hidden and Sudden
	Seasick     = { name = "Seasick",      chip = "SEASICK" },   -- Drunk and Wave
	Whiplash    = { name = "Whiplash",     chip = "WHIPLASH" },  -- Brake and a scroll flip
	Funhouse    = { name = "Funhouse",     chip = "FUNHOUSE" },  -- Mini and Expand
	-- fight attacks: on the boss fight, not the arrows (see BossFight.Fight)
	-- (line: what it does, for the card's banner and the meter's note)
	Jam         = { name = "Jam",          chip = "JAM",    line = "the meter can't fill" },
	Siphon      = { name = "Siphon",       chip = "SIPHON", line = "each Miss heals the boss" },
	Guard       = { name = "Guard",        chip = "GUARD",  line = "counter hits deal half" },
}

-- Fight attacks set no mods: they change the counter meter and boss HP
-- while they last, and don't count toward the visual effect limit.
--   Jam     the meter can't fill (Decents and Misses still drain it)
--   Siphon  each Miss heals the boss SiphonHeal HP
--   Guard   counter hits deal GuardScale of their damage (parries full)
BossFight.Fight = { Jam = true, Siphon = true, Guard = true }
BossFight.SiphonHeal = 10
BossFight.GuardScale = 0.5
BossFight.IsFight = function(kind) return BossFight.Fight[kind] == true end

-- What each boss attack sets on the Song level. "flip" means the opposite
-- of the player's own value (Reverse flips the scroll whichever way it is);
-- "speed" changes the player's own scroll speed, whichever kind of speed
-- mod (C, M or X) they play on, by BossFight.SpeedChange: +1 faster, -1
-- slower.
-- How far Sudden's line moves out (the engine's SuddenOffset, a share of
-- the distance to its usual line): the Sudden attack, Spotlight and the
-- Sudden curse. Plain Sudden showed arrows too late to read.
BossFight.SuddenOffset = 0.5

BossFight.AttackMods = {
	Mini      = { { "Mini", 0.6 } },
	Blink     = { { "Blink", 1 } },
	Invert    = { { "Invert", 1 } },
	Wave      = { { "Wave", 1 } },
	Bumpy     = { { "Bumpy", 1 } },
	Beat      = { { "Beat", 1 } },
	Dizzy     = { { "Dizzy", 1 } },
	Confusion = { { "Confusion", 1 } },
	Boost     = { { "Boost", 1 } },
	Brake     = { { "Brake", 1 } },
	Tipsy     = { { "Tipsy", 1 } },
	Dark      = { { "Dark", 1 } },
	Expand    = { { "Expand", 1 } },
	Split     = { { "Split", 1 } },
	Alternate = { { "Alternate", 1 } },
	Twirl     = { { "Twirl", 1 } },
	Fade      = { { "Stealth", 0.5 } },
	Vanish    = { { "RandomVanish", 1 } },
	Scatter   = { { "RandomSpeed", 1 } },
	Boomerang = { { "Boomerang", 1 } },
	Zigzag    = { { "Zigzag", 1 } },
	Pulse     = { { "PulseOuter", 1 } },
	Cross     = { { "Cross", 1 } },
	Hidden   = { { "Hidden", 1 } },
	-- arrows appear further from the receptors than plain Sudden's line
	Sudden   = { { "Sudden", 1 }, { "SuddenOffset", BossFight.SuddenOffset } },
	Drunk    = { { "Drunk", 1 } },
	Tornado  = { { "Tornado", 1 } },
	SpeedUp  = { { "speed", 1 } },
	SlowDown = { { "speed", -1 } },
	Throwback = { { "speed", "1x" } },
	Reverse  = { { "Reverse", "flip" } },
	Hallway  = { { "Tilt", -1 }, { "Skew", 0 } },
	Distant  = { { "Tilt", 1 }, { "Skew", 0 } },
	Incoming = { { "Tilt", -1 }, { "Skew", 1 } },
	-- combo attacks, two mods at once (the bosses that are only ever final)
	Glitch      = { { "Zigzag", 1 }, { "Blink", 1 } },
	Snow        = { { "Stealth", 0.5 }, { "RandomSpeed", 1 } },
	DeadChannel = { { "Dark", 1 }, { "RandomVanish", 1 } },
	Spiral      = { { "Tornado", 1 }, { "Twirl", 1 } },
	Freefall    = { { "Tilt", -1 }, { "Skew", 0 }, { "Boost", 1 } },
	TiltAWhirl  = { { "Tilt", 1 }, { "Skew", 0 }, { "Dizzy", 1 } },
	Crescendo   = { { "Boost", 1 }, { "Beat", 1 } },
	Rubato      = { { "Brake", 1 }, { "Wave", 1 } },
	Fermata     = { { "speed", -1 }, { "PulseOuter", 1 } },
	Spotlight   = { { "Hidden", 1 }, { "Sudden", 1 }, { "SuddenOffset", BossFight.SuddenOffset } },
	Seasick     = { { "Drunk", 1 }, { "Wave", 1 } },
	Whiplash    = { { "Brake", 1 }, { "Reverse", "flip" } },
	Funhouse    = { { "Mini", 0.6 }, { "Expand", 1 } },
	Jam         = {},
	Siphon      = {},
	Guard       = {},
	-- turns: every option either state sets (for Clash); what's on at a
	-- given beat comes from BossFight.TurnMods
	PingPong    = { { "Reverse", "flip" } },
	Seesaw      = { { "Split", 1 }, { "Cross", 1 } },
	TagTeam     = { { "Alternate", 1 }, { "Split", 1 } },
}

-- Throwback sets the player's speed mod to what reads as 1x: XMod 1, a
-- CMod of the song's BPM where the attack starts, or an MMod of the
-- song's top BPM. The engine layer works the numbers out.

-- Mirror Twins' attacks take turns: two states that swap every TurnBeats
-- beats while the attack lasts, starting with the first. An empty state
-- sets nothing (Ping-pong's flip goes back).
BossFight.TurnBeats = 4
BossFight.Turns = {
	PingPong = { { { "Reverse", "flip" } }, {} },
	Seesaw   = { { { "Split", 1 } }, { { "Cross", 1 } } },
	TagTeam  = { { { "Alternate", 1 } }, { { "Split", 1 } } },
}

-- Which of a turn attack's states is on at this beat (1 or 2), or nil for
-- an attack that doesn't take turns. attack: { kind, start }.
BossFight.TurnOf = function(attack, beat)
	if not BossFight.Turns[attack.kind] then return nil end
	return floor(max(0, beat - attack.start) / BossFight.TurnBeats) % 2 + 1
end

-- The mods an attack sets at this beat: a turn attack's current state, or
-- the attack's own mods.
BossFight.ModsAt = function(attack, beat)
	local turns = BossFight.Turns[attack.kind]
	if turns then return turns[BossFight.TurnOf(attack, beat)] end
	return BossFight.AttackMods[attack.kind] or {}
end

-- -----------------------------------------------------------------------
-- The mod probe (docs/bosses-proposal.md): engine mods no attack has used
-- mid-song yet, for The Acrobat, Clockwork and The Puppeteer. With the
-- probe file in place (see Gameplay.Prepare), a run song throws each in
-- turn for ProbeSeconds instead of its attacks, and the log says what the
-- engine took. Each becomes an attack kind "Probe<n>".
BossFight.Probe = {
	{ name = "Somersault",  mods = { { "ConfusionX", 1 } },  look = "arrows flip end over end" },
	{ name = "Coin flip",   mods = { { "ConfusionY", 1 } },  look = "arrows spin like a coin" },
	{ name = "Barrel roll", mods = { { "Roll", 1 } },        look = "arrows roll as they rise" },
	{ name = "Tick",        mods = { { "Square", 1 } },      look = "arrows jump side to side in hard steps" },
	{ name = "Staircase",   mods = { { "Digital", 1 } },     look = "arrows move in stair steps" },
	{ name = "Ratchet",     mods = { { "Sawtooth", 1 } },    look = "arrows slide, then snap back" },
	{ name = "Pendulum",    mods = { { "Bounce", 1 } },      look = "arrows bounce side to side" },
	{ name = "Depth wobble", mods = { { "DrunkZ", 1 } },     look = "arrows swing toward you and away" },
	{ name = "Depth swirl", mods = { { "TornadoZ", 1 } },    look = "arrows swirl toward you and away" },
	{ name = "Depth beat",  mods = { { "BeatZ", 1 } },       look = "arrows jump toward you on the beat" },
	{ name = "Space",       mods = { { "Space", 1 } },       look = "the notefield tilts into space" },
	{ name = "Tiny",        mods = { { "Tiny", 1 } },        look = "columns squeeze together" },
	{ name = "Centered",    mods = { { "Centered", 1 } },    look = "the receptors move to the middle of the screen" },
	{ name = "X mode",      mods = { { "Xmode", 1 } },       look = "columns cross over each other" },
	{ name = "Tangle",      mods = { { "MoveX1", 1 }, { "MoveX2", -1 } }, look = "the two left columns slide past each other" },
	{ name = "Blind",       mods = { { "Blind", 1 } },       look = "no judgment text or combo" },
}
BossFight.ProbeSeconds = 4
for i, p in ipairs(BossFight.Probe) do
	BossFight.Attacks["Probe" .. i] = { name = ("Probe %d/%d: %s"):format(i, #BossFight.Probe, p.name), chip = "P" .. i, line = p.look }
	BossFight.AttackMods["Probe" .. i] = p.mods
end

-- The probe's plan: each probe mod for ProbeSeconds, on a measure line,
-- with a measure of warning and a gap of at least 2 seconds after the one
-- before; ones that don't fit before the song's end are left out.
BossFight.ProbePlan = function(lastBeat, timing)
	timing = timing or { toSeconds = function(b) return b / 2 end, toBeat = function(s) return s * 2 end }
	local plan = { attacks = {}, limit = max(0, lastBeat - 4), warnBeats = 4, meterStart = 0, probe = true,
		seconds = timing.toSeconds(lastBeat) }
	local beat = 16
	for i = 1, #BossFight.Probe do
		local start = math.ceil(beat / 4) * 4
		local stop = floor(timing.toBeat(timing.toSeconds(start) + BossFight.ProbeSeconds) + 0.5)
		if stop > plan.limit then break end
		plan.attacks[#plan.attacks + 1] = { kind = "Probe" .. i, start = start, stop = stop,
			seconds = BossFight.ProbeSeconds, at = timing.toSeconds(start) }
		beat = timing.toBeat(timing.toSeconds(stop) + 2) + 4
	end
	return plan
end

-- The options an attack sets ("speed" for the scroll speed).
BossFight.OptionsOf = function(kind)
	local out = {}
	for _, m in ipairs(BossFight.AttackMods[kind] or {}) do out[m[1]] = true end
	return out
end

-- True if an attack changes how fast the arrows come (Boost, Brake, a
-- speed change, Throwback, and the combos with one). These come alone:
-- they never pair with a second attack, even when a boss is enraged
-- (playtest: stacked with anything, they were the attacks missed).
local SPEED_OPTIONS = { speed = true, Boost = true, Brake = true }
BossFight.IsSpeed = function(kind)
	if kind == "Speed" then return true end
	for option in pairs(BossFight.OptionsOf(kind)) do
		if SPEED_OPTIONS[option] then return true end
	end
	return false
end

-- True if attacks from this list can ever pair: some kind isn't a speed
-- attack (The Conductor's are all speed attacks, so it never pairs).
BossFight.CanPair = function(list)
	for _, kind in ipairs(list or {}) do
		if not BossFight.IsSpeed(kind) then return true end
	end
	return false
end

-- True if two attacks set any of the same options, so they can't run at
-- once (the second would save and put back the first one's value).
BossFight.Clash = function(a, b)
	local oa = BossFight.OptionsOf(a)
	for option in pairs(BossFight.OptionsOf(b)) do
		if oa[option] then return true end
	end
	return false
end

-- a boss's "Perspective" attack is one of these, chosen in the plan
BossFight.Perspectives = { "Hallway", "Distant", "Incoming" }
-- a boss's "Speed" attack is one of these: the player's own scroll speed
-- (M, C or X) goes up or down by SpeedChange, so an M650 reads at 715 or 585
BossFight.Speeds = { "SpeedUp", "SlowDown" }
BossFight.SpeedChange = 0.10

-- Regular songs throw attacks too. Easy and Normal draw from the mild
-- list, Hard and elites from the strong one.
BossFight.SongAttacks = {
	mild = { "Hidden", "Sudden", "Drunk", "Tipsy", "Wave", "Dark", "Boost", "Brake",
		"Fade", "Zigzag", "Pulse" },
	strong = { "Hidden", "Sudden", "Drunk", "Tipsy", "Wave", "Dark", "Boost", "Brake",
		"Fade", "Zigzag", "Pulse",
		"Speed", "Expand", "Bumpy", "Beat", "Mini", "Blink", "Tornado",
		"Vanish", "Scatter", "Boomerang", "Cross", "Throwback" },
}

-- How often attacks come, by kind of song: about one per this many seconds
-- of song, and at least MinAttacks when the song has room. Harder songs
-- throw them more often.
BossFight.Spacing = { easy = 30, normal = 24, hard = 18, elite = 14, miniboss = 15, boss = 12 }
BossFight.MinAttacks = { easy = 2, normal = 3, hard = 4, elite = 5, miniboss = 4, boss = 5 }

-- How long an attack lasts: its own base length in seconds (calm ones
-- longer, disorienting ones shorter), times the song's LengthScale, give or
-- take half a second.
BossFight.BaseSeconds = { standard = 8, medium = 6, harsh = 5 }
BossFight.Weight = {
	Hallway = "medium", Distant = "medium", Incoming = "medium",
	Tornado = "medium", Blink = "medium", Twirl = "medium",
	Vanish = "medium", Scatter = "medium", Boomerang = "medium", Throwback = "medium",
	Reverse = "harsh", Invert = "harsh", Split = "harsh", Alternate = "harsh", Cross = "harsh",
	Glitch = "harsh", Snow = "harsh", DeadChannel = "harsh", Spiral = "harsh", Freefall = "harsh",
	TiltAWhirl = "harsh", Crescendo = "harsh", Rubato = "harsh", Fermata = "harsh",
	Dizzy = "harsh", Confusion = "harsh",
	Spotlight = "harsh", Seasick = "harsh", Whiplash = "harsh", Funhouse = "harsh",
	Jam = "medium", Guard = "medium",
}  -- anything else is standard
BossFight.LengthScale = { easy = 0.75, normal = 0.875, hard = 1, elite = 1.125, miniboss = 1.125, boss = 1.25 }

-- What kind of song a map node is, for the tables above.
BossFight.KindOf = function(node)
	if node.boss then return node.kind == "miniboss" and "miniboss" or "boss" end
	if node.kind == "elite" then return "elite" end
	return BossFight.Spacing[node.tier] and node.tier or "normal"
end

-- True if a map node's song throws attacks: every song, elite and boss.
BossFight.Throws = function(node)
	return node ~= nil and (node.boss ~= nil or node.kind == "elite" or node.kind == "song")
end

-- The base length of an attack in seconds, before the song's scale.
BossFight.SecondsOf = function(kind)
	return BossFight.BaseSeconds[BossFight.Weight[kind] or "standard"]
end

BossFight.MaxEffects = 3

-- Stacking: a final boss pairs about half its attacks with a second,
-- different one that starts a measure later, so two can run at once; a
-- boss with pairAll (The Hydra) pairs every one. Mini bosses and songs
-- throw one at a time. Two attacks that set the same option never pair.
BossFight.PairChance = 0.5
BossFight.PairGap = 4  -- beats from the first attack's start to the second's

-- The counter meter, 0 to 100: what each judgment adds. Every judgment
-- that keeps the combo fills it, the better the more: 100 Fantastics fill
-- it, or 200 Excellents. A Decent or a Miss knocks a chunk off. When an
-- attack arrives the meter is spent on it, cutting its length by up to
-- MaxCut percent (a full meter takes 30% off, a half-full one 15%), and
-- goes back to 0. Attacks are never blocked outright.
BossFight.Meter = { W1 = 1, W2 = 0.5, W3 = 0.25, W4 = -5, W5 = -5, Miss = -10 }
BossFight.MaxCut = 30

-- An attack that arrives with the meter at least this full counts as
-- charged (Lightning Rod).
BossFight.ChargedAt = 50

-- Boss HP (docs/boss-hp.md, tuned with tools/sim/bosshp.lua): the share
-- of the most damage a perfect player could deal that knocks a boss out
BossFight.HPShare = { miniboss = 0.70, boss = 0.80 }
-- Endless: per point of a boss's growth (Map.AddCycle), its HP share
-- rises by GrowthHP (to at most GrowthHPMax) and it attacks GrowthOften
-- more often
BossFight.GrowthHP = 0.05
BossFight.GrowthHPMax = 0.95
BossFight.GrowthOften = 0.10
BossFight.Parry = 40          -- damage for an attack played with no Miss
BossFight.EnrageAt = 0.5      -- share of HP dealt that enrages the boss
BossFight.EnrageOften = 1.25  -- a mini boss's attacks, this much more often
-- taps a second, when the chart's tap count can't be read
BossFight.GuessTapsPerSecond = 6

-- How much a meter cuts off an attack, in percent of its length.
BossFight.CutFor = function(meter)
	return floor(min(100, max(0, meter)) * BossFight.MaxCut / 100)
end

-- attacks start this many measures in, and end this many before the end
local LEAD_MEASURES, TAIL_MEASURES = 4, 2

-- Without the song's timing (the tests): a steady 120 BPM.
local STEADY = {
	toSeconds = function(beat) return beat / 2 end,
	toBeat = function(seconds) return seconds * 2 end,
}

-- What power-ups, curses and level-up picks do to a player's attacks:
--   lengthScale    attack lengths times this (Steady Eyes, Thick Skin)
--   extraSeconds   added to every attack (Lingering)
--   often          attacks come this many times as often (Restless)
--   fewer          attacks taken off each song, never below 1 (Calm Waters)
--   scout          attacks taken off the next boss (the Boss Scout event)
--   strong         Easy and Normal songs throw the strong list (Escalation)
--   warnBeats      beats of warning before each attack (Ambush)
--   meterStart     the counter meter at the start of each song (Charged
--                  Up, Focus)
--   excellentFull  Excellents fill the meter as much as Fantastics (Charged Up)
--   chaser         attacks added to Hard songs and elites (Storm Chaser)
BossFight.SteadyEyesCut = 25     -- percent off attack lengths
BossFight.ThickSkinCut = 10      -- percent off per pick...
BossFight.ThickSkinMax = 3       -- ...up to this many picks
BossFight.MinLengthScale = 0.4
BossFight.ChargedUpStart = 50    -- the meter's start, percent
BossFight.FocusStart = 20        -- per pick...
BossFight.FocusMax = 3           -- ...up to this many picks
BossFight.RestlessOften = 1.25
BossFight.LingeringSeconds = 2
BossFight.AmbushBeats = 1

BossFight.Tweaks = function(player)
	local RunState = Roguelike.RunState
	local t = { lengthScale = 1, extraSeconds = 0, often = 1, fewer = 0, more = 0, strong = false,
		warnBeats = 4, meterStart = 0, excellentFull = false, bossScale = 1, chaser = 0, scout = 0 }
	if not player then return t end
	-- Boss Scout (Events.lua): fewer attacks from the next boss only
	t.scout = player.bossScout or 0
	-- heat: more attacks (2), and a boss's last longer (5)
	t.more = Roguelike.Heat.MoreAttacks(player)
	t.bossScale = Roguelike.Heat.BossScale(player)
	local has = function(id) return RunState.HasPowerup(player, id) end
	local cursed = function(id) return RunState.HasCurse(player, id) end
	local cut = 0
	local plus = function(id) return Roguelike.Powerups.IsPlus(player, id) end
	local P = Roguelike.Powerups.Plus
	if has("SteadyEyes") then cut = cut + (plus("SteadyEyes") and P.steadyEyesCut or BossFight.SteadyEyesCut) end
	cut = cut + BossFight.ThickSkinCut * min(BossFight.ThickSkinMax, player.thickSkin or 0)
	t.lengthScale = max(BossFight.MinLengthScale, (100 - cut) / 100)
	if has("CalmWaters") then
		t.fewer = 1
		-- Calm Waters+: 2 fewer in songs, bosses keep 1
		if plus("CalmWaters") then t.fewerSongs = P.calmFewer end
	end
	if has("StormChaser") then t.chaser = 1 end
	if has("ChargedUp") then
		t.meterStart = plus("ChargedUp") and P.chargedUpStart or BossFight.ChargedUpStart
		t.excellentFull = true
	end
	t.meterStart = min(100, t.meterStart + BossFight.FocusStart * min(BossFight.FocusMax, player.focus or 0))
	if cursed("Restless") then t.often = BossFight.RestlessOften end
	if cursed("Lingering") then t.extraSeconds = BossFight.LingeringSeconds end
	if cursed("Ambush") then t.warnBeats = BossFight.AmbushBeats end
	if cursed("Escalation") then t.strong = true end
	return t
end

-- What's changing a player's attacks, for the side panel in songs:
-- { helps = { "Steady Eyes", "Thick Skin x2", ... }, hurts = { "Ambush" } }
BossFight.TweakNames = function(player)
	local RunState = Roguelike.RunState
	local out = { helps = {}, hurts = {} }
	if not player then return out end
	for _, id in ipairs({ "SteadyEyes", "ChargedUp", "CalmWaters", "ThrillSeeker" }) do
		if RunState.HasPowerup(player, id) then out.helps[#out.helps + 1] = Roguelike.Powerups.Name(id, Roguelike.Powerups.IsPlus(player, id)) end
	end
	local stacks = function(n, name)
		n = min(n or 0, 3)
		if n == 1 then out.helps[#out.helps + 1] = name
		elseif n > 1 then out.helps[#out.helps + 1] = name .. " x" .. n end
	end
	stacks(player.thickSkin, "Thick Skin")
	stacks(player.focus, "Focus")
	if RunState.HasPowerup(player, "StormChaser") then out.hurts[#out.hurts + 1] = "Storm Chaser" end
	if Roguelike.Heat.Has(player, 2) then out.hurts[#out.hurts + 1] = Roguelike.Heat.Label(Roguelike.Heat.Of(player)) end
	for _, id in ipairs({ "Restless", "Lingering", "Ambush", "Escalation" }) do
		if RunState.HasCurse(player, id) then out.hurts[#out.hurts + 1] = Roguelike.Curses.Get(id).name end
	end
	return out
end

-- The attacks for a song.
--   seed: the run's seed; node: the map node { id, kind, tier, boss };
--   lastBeat: the song's last beat
--   timing: { toSeconds(beat), toBeat(seconds) } from the song's timing
--           data; default a steady 120 BPM
--   tweaks: from BossFight.Tweaks; default none
-- Returns { attacks = { { kind, start, stop, seconds } ... } (beats, in
--           order), limit = the beat no attack may run past, warnBeats,
--           meterStart, excellentFull }
BossFight.Plan = function(seed, node, lastBeat, timing, tweaks)
	local Random = Roguelike.Random
	local boss = node.boss and Roguelike.Curses.BossById[node.boss]
	assert(boss or not node.boss, "BossFight.Plan: unknown boss '" .. tostring(node.boss) .. "'")
	tweaks = tweaks or BossFight.Tweaks(nil)
	local kind_of = BossFight.KindOf(node)
	local strong = kind_of == "hard" or kind_of == "elite" or tweaks.strong
	local list = boss and boss.attacks
		or (strong and BossFight.SongAttacks.strong or BossFight.SongAttacks.mild)
	-- the boss's twist: Regrowth, Heavy (fewer, longer attacks, more HP),
	-- Thick Hide (counter hits deal less)
	local twist = boss and Roguelike.Curses.NodeTwist(node)
	local scale = BossFight.LengthScale[kind_of] * tweaks.lengthScale * (node.boss and (tweaks.bossScale or 1) or 1)
		* (twist and twist.attackLength or 1)
	local rng = Random.Wrap(Random.NewState(seed, "events/attacks/" .. tostring(node.id)))
	timing = timing or STEADY

	local plan = { attacks = {}, limit = max(0, lastBeat - 4), warnBeats = tweaks.warnBeats,
		meterStart = tweaks.meterStart, excellentFull = tweaks.excellentFull,
		-- for boss HP and the enraged phase
		seed = seed, nodeId = node.id, list = list, seconds = timing.toSeconds(lastBeat),
		hpShare = node.boss and min(BossFight.GrowthHPMax, BossFight.HPShare[node.kind] + (node.growth or 0) * BossFight.GrowthHP
			+ (twist and twist.hpBonus or 0)) or nil,
		counterScale = twist and twist.counterScale or nil,
		bossKind = node.boss and node.kind or nil }
	-- Endless: grown bosses attack more often
	local often = tweaks.often * (1 + (node.boss and node.growth or 0) * BossFight.GrowthOften)
		* (twist and twist.attackOften or 1)
	if not BossFight.Throws(node) then return plan end
	local first = LEAD_MEASURES * 4
	local last = (floor(lastBeat / 4) - TAIL_MEASURES) * 4
	if last <= first then return plan end
	local t0, t1 = timing.toSeconds(first), timing.toSeconds(last)
	local duration = t1 - t0

	-- a slot holds a measure of warning, the longest attack and a breath
	local longest = BossFight.BaseSeconds.standard * scale + tweaks.extraSeconds + 0.5
	local count = max(math.ceil(BossFight.MinAttacks[kind_of] * often),
		floor(duration * often / BossFight.Spacing[kind_of]))
	local chased = (kind_of == "hard" or kind_of == "elite") and (tweaks.chaser or 0) or 0
	local scouted = node.boss and (tweaks.scout or 0) or 0
	local fewer = (not node.boss and tweaks.fewerSongs) or tweaks.fewer
	count = max(1, count - fewer - scouted + (tweaks.more or 0) + chased)
	local need = function(n)
		local d = duration / n
		local warn = timing.toSeconds(first + 4) - t0
		return d >= longest + warn + 1
	end
	while count > 0 and not need(count) do count = count - 1 end
	if count <= 0 then return plan end

	-- final bosses stack: pairs come from their own stream, so the single
	-- attacks are the same with or without them
	local pair_chance = (boss and boss.pairAll) and 1 or (node.kind == "boss" and BossFight.PairChance or 0)
	local pair_rng = Random.Wrap(Random.NewState(seed, "events/attacks/" .. tostring(node.id) .. "/pairs"))
	local resolve = function(kind)
		if kind == "Perspective" then return pair_rng:Pick(BossFight.Perspectives) end
		if kind == "Speed" then return pair_rng:Pick(BossFight.Speeds) end
		return kind
	end
	-- Regrowth: each attack lasts longer than the one before
	local grow = function(n)
		if not (twist and twist.regrow) then return 0 end
		return min(twist.regrowMax or 0, (n - 1) * twist.regrow)
	end

	local slot = duration / count
	local prev_stop = first - 4
	for i = 1, count do
		local kind = rng:Pick(list)
		if kind == "Perspective" then kind = rng:Pick(BossFight.Perspectives) end
		if kind == "Speed" then kind = rng:Pick(BossFight.Speeds) end
		local seconds = BossFight.SecondsOf(kind) * scale + tweaks.extraSeconds + (rng:Int(0, 10) - 5) / 10
			+ grow(#plan.attacks + 1)
		local slot_start = timing.toBeat(t0 + (i - 1) * slot)
		local slot_end = floor(timing.toBeat(t0 + i * slot))
		-- the first measure line with a measure of warning after the slot
		-- opens and after the last attack
		local a = math.ceil((max(slot_start, prev_stop) + 4) / 4)
		local b = floor(timing.toBeat(t0 + i * slot - seconds) / 4)
		if b < a then b = a end
		local start = rng:Int(a, b) * 4
		local stop = floor(timing.toBeat(timing.toSeconds(start) + seconds) + 0.5)
		stop = min(stop, slot_end, last)
		if stop > start then
			plan.attacks[#plan.attacks + 1] = { kind = kind, start = start, stop = stop, seconds = seconds, at = timing.toSeconds(start) }
			prev_stop = stop
			-- a second attack a measure later, if this one pairs (speed
			-- attacks come alone)
			if pair_chance > 0 and pair_rng:Chance(pair_chance) and not BossFight.IsSpeed(kind) then
				local second
				for _ = 1, 8 do
					local k = resolve(pair_rng:Pick(list))
					if k ~= kind and not BossFight.Clash(k, kind) and not BossFight.IsSpeed(k) then second = k; break end
				end
				local s2 = start + BossFight.PairGap
				if second and s2 < stop then
					local secs2 = BossFight.SecondsOf(second) * scale + tweaks.extraSeconds + grow(#plan.attacks + 1)
					local stop2 = floor(timing.toBeat(timing.toSeconds(s2) + secs2) + 0.5)
					stop2 = min(stop2, slot_end, last)
					if stop2 > s2 then
						plan.attacks[#plan.attacks + 1] = { kind = second, start = s2, stop = stop2, seconds = secs2, paired = true, at = timing.toSeconds(s2) }
						prev_stop = max(prev_stop, stop2)
					end
				end
			end
		end
	end
	return plan
end

-- What a counter hit is worth, as a share of the meter spent: Thick
-- Hide (plan.counterScale) and Guard (the attack landing, or one on).
BossFight.CounterScale = function(plan, kind, guarded)
	local scale = plan.counterScale or 1
	if kind == "Guard" or guarded then scale = scale * BossFight.GuardScale end
	return scale
end

local has_active = function(fight, kind)
	for _, a in ipairs(fight.active) do
		if a.kind == kind then return true end
	end
	return false
end

-- How many attacks on now set mods (fight attacks don't).
local visual_active = function(fight)
	local n = 0
	for _, a in ipairs(fight.active) do
		if not BossFight.IsFight(a.kind) then n = n + 1 end
	end
	return n
end

-- The most damage a perfect player could deal (docs/boss-hp.md): for each
-- attack, a full meter's worth of the notes since the last one (at most
-- 100), plus a parry. taps: the chart's tap count, or nil to guess it.
BossFight.MostDamage = function(plan, taps)
	local seconds = plan.seconds or 0
	if seconds <= 0 then return 0 end
	if not taps or taps <= 0 then taps = seconds * BossFight.GuessTapsPerSecond end
	local total, prev = 0, 0
	for _, a in ipairs(plan.attacks) do
		local at = a.at or prev
		local counter = min(100, taps * max(0, at - prev) / seconds) * BossFight.CounterScale(plan, a.kind)
		total = total + counter + BossFight.Parry
		prev = at
	end
	return total
end

-- The fight's state for one play of the song. taps: the chart's tap
-- count, for a boss's HP (nil: guessed from the song's length).
BossFight.New = function(plan, taps)
	local fight = { plan = plan, meter = plan.meterStart or 0, next = 1, active = {}, warned = {}, blocked = 0, landed = 0, dropped = 0, charged = 0, healed = 0,
		-- attacks that have ended, for the attack log (BossFight.AttackLog)
		done = {},
		-- judgments during attacks and outside them, for the log
		inside = {}, outside = {} }
	if plan.hpShare and #plan.attacks > 0 then
		fight.hp = max(1, floor(plan.hpShare * BossFight.MostDamage(plan, taps)))
		fight.damage = 0
		fight.parried = 0
		fight.tapsGuessed = not (taps and taps > 0)
	end
	return fight
end

-- At half HP: a mini boss's attacks still to come move closer together,
-- with more after them to the end; every final boss attack gets a partner.
-- Attacks already warned about stay as they are.
local enrage = function(fight, beat)
	local plan = fight.plan
	local attacks = plan.attacks
	local Random = Roguelike.Random
	local rng = Random.Wrap(Random.NewState(plan.seed or 0, "events/attacks/" .. tostring(plan.nodeId) .. "/enraged"))
	local resolve = function(kind)
		if kind == "Perspective" then return rng:Pick(BossFight.Perspectives) end
		if kind == "Speed" then return rng:Pick(BossFight.Speeds) end
		return kind
	end
	local first = fight.next
	while fight.warned[first] do first = first + 1 end
	local rest = {}
	for i = first, #attacks do rest[#rest + 1] = attacks[i] end
	for i = #attacks, first, -1 do attacks[i] = nil end
	local prev_stop = beat
	for i = 1, first - 1 do prev_stop = max(prev_stop, attacks[i].stop) end
	for _, a in ipairs(fight.active) do prev_stop = max(prev_stop, a.stop) end
	local measure = function(b) return math.ceil(b / 4) * 4 end

	-- a final boss whose attacks can't pair (all speed attacks) speeds up
	-- like a mini boss instead
	if plan.bossKind == "miniboss" or not BossFight.CanPair(plan.list) then
		-- the plan's spacing, before it changed
		local all = {}
		for i = 1, first - 1 do all[#all + 1] = attacks[i] end
		for _, a in ipairs(rest) do all[#all + 1] = a end
		local gap = #all > 1 and (all[#all].start - all[1].start) / (#all - 1) or 32
		gap = gap / BossFight.EnrageOften
		local last_start = beat
		local len = all[#all] and (all[#all].stop - all[#all].start) or 16
		local add = function(kind, length, seconds)
			local start = measure(max(prev_stop + 4, beat + 4))
			if start + length > plan.limit then return false end
			attacks[#attacks + 1] = { kind = kind, start = start, stop = start + length, seconds = seconds }
			prev_stop, last_start = start + length, start
			return true
		end
		for _, a in ipairs(rest) do
			local want = beat + (a.start - beat) / BossFight.EnrageOften
			prev_stop = max(prev_stop, want - 4)
			if not add(a.kind, a.stop - a.start, a.seconds) then break end
		end
		-- more at the same quicker spacing, to the end of the song
		for _ = 1, 32 do
			prev_stop = max(prev_stop, last_start + gap - 4)
			local kind = resolve(rng:Pick(plan.list or { "Drunk" }))
			if not add(kind, len, BossFight.SecondsOf(kind)) then break end
		end
	else
		for k, a in ipairs(rest) do
			attacks[#attacks + 1] = a
			local next_one = rest[k + 1]
			if not a.paired and not (next_one and next_one.paired) and not BossFight.IsSpeed(a.kind) then
				local second
				for _ = 1, 8 do
					local kind = resolve(rng:Pick(plan.list or { "Drunk" }))
					if kind ~= a.kind and not BossFight.Clash(kind, a.kind) and not BossFight.IsSpeed(kind) then second = kind; break end
				end
				local s2 = a.start + BossFight.PairGap
				if second and s2 < a.stop then
					attacks[#attacks + 1] = { kind = second, start = s2, stop = a.stop, seconds = a.seconds, paired = true }
				end
			end
		end
	end
end

-- Damage to the boss; adds "hit", "enrage" and "ko" events. A knockout
-- ends the attacks that are on and throws no more.
local hurt = function(fight, n, beat, events, attack, parry)
	if not fight.hp or fight.ko or n <= 0 then return end
	fight.damage = fight.damage + n
	events[#events + 1] = { type = "hit", amount = n, parry = parry or nil, attack = attack }
	if fight.damage >= fight.hp then
		fight.ko = beat
		for i = #fight.active, 1, -1 do
			local a = table.remove(fight.active, i)
			fight.done[#fight.done + 1] = a
			events[#events + 1] = { type = "end", attack = a, knockedOut = true }
		end
		-- after the ends, so the card's banner shows it last
		events[#events + 1] = { type = "ko", attack = attack }
		fight.next = #fight.plan.attacks + 1
		fight.waiting = nil
	elseif not fight.enraged and fight.damage >= fight.hp * BossFight.EnrageAt then
		fight.enraged = beat
		enrage(fight, beat)
		events[#events + 1] = { type = "enrage", attack = attack }
	end
end

-- What changes at this beat. others: how many visual effects that aren't
-- attacks are on now (curses, the twist). Returns a list of events:
--   { type = "warn",  attack, ready = true if the meter is full }
--   { type = "wait",  attack }  (3 effects are on; it starts when there's room)
--   { type = "start", attack }  (attack.cut: the meter it spent, in percent)
--   { type = "end",   attack }
--   { type = "drop",  attack }  (it never found room before the end)
-- attack is { kind, start, stop } with start and stop as it really runs.
BossFight.Update = function(fight, beat, others)
	local events = {}
	others = others or 0

	-- attacks that have run their length
	for i = #fight.active, 1, -1 do
		local a = fight.active[i]
		if a and not fight.ko and beat >= a.stop then
			table.remove(fight.active, i)
			fight.done[#fight.done + 1] = a
			events[#events + 1] = { type = "end", attack = a, parried = (fight.hp and not a.missed) or nil }
			if fight.hp and not a.missed then
				fight.parried = fight.parried + 1
				hurt(fight, BossFight.Parry, beat, events, a, true)
			end
		end
	end

	while not fight.ko do
		local planned = fight.plan.attacks[fight.next]
		if not planned then break end
		if not fight.warned[fight.next] then
			if beat < planned.start - (fight.plan.warnBeats or 4) then break end
			fight.warned[fight.next] = true
			events[#events + 1] = { type = "warn", attack = planned, ready = fight.meter >= 100 }
		end
		if beat < planned.start then break end

		local length = planned.stop - planned.start
		-- the meter cuts its share off the attack
		local cut = BossFight.CutFor(fight.meter)
		local left = length * (100 - cut) / 100
		if not BossFight.IsFight(planned.kind) and others + visual_active(fight) >= BossFight.MaxEffects then
			if beat + length > fight.plan.limit then
				fight.dropped = fight.dropped + 1
				fight.next = fight.next + 1
				events[#events + 1] = { type = "drop", attack = planned }
			else
				if not fight.waiting then events[#events + 1] = { type = "wait", attack = planned } end
				fight.waiting = true
				break
			end
		else
			local a = { kind = planned.kind, start = beat, stop = beat + left, cut = cut }
			-- on at the same time as another attack: both count as paired
			for _, other in ipairs(fight.active) do other.paired, a.paired = true, true end
			-- met with the meter at least half full (Lightning Rod)
			if fight.meter >= BossFight.ChargedAt then fight.charged = fight.charged + 1 end
			local spent = floor(fight.meter)
			fight.meter = 0
			fight.active[#fight.active + 1] = a
			fight.landed = fight.landed + 1
			fight.next = fight.next + 1
			fight.waiting = nil
			events[#events + 1] = { type = "start", attack = a }
			-- the meter it spent hits the boss (less under Thick Hide or Guard)
			local guarded = has_active(fight, "Guard") and planned.kind ~= "Guard"
			hurt(fight, floor(spent * BossFight.CounterScale(fight.plan, planned.kind, guarded)), beat, events, a)
		end
	end
	return events
end

-- A tap judgment: "W1" to "W5" or "Miss". Returns the meter, and the HP
-- the boss got back (Siphon), or 0.
BossFight.Judge = function(fight, judgment)
	local during = #fight.active > 0
	local tally = during and fight.inside or fight.outside
	tally[judgment] = (tally[judgment] or 0) + 1
	local healed = 0
	-- a Miss during an attack loses its parry; during a Siphon it heals
	-- the boss
	-- each attack on counts what was hit during it (the attack log)
	for _, a in ipairs(fight.active) do
		a.tally = a.tally or {}
		a.tally[judgment] = (a.tally[judgment] or 0) + 1
	end
	if judgment == "Miss" then
		for _, a in ipairs(fight.active) do a.missed = true end
		if fight.hp and not fight.ko and fight.damage > 0 and has_active(fight, "Siphon") then
			healed = min(fight.damage, BossFight.SiphonHeal)
			fight.damage = fight.damage - healed
			fight.healed = fight.healed + healed
		end
	end
	local change = BossFight.Meter[judgment]
	if judgment == "W2" and fight.plan.excellentFull then change = BossFight.Meter.W1 end
	-- Jam: the meter can't fill
	if change and change > 0 and has_active(fight, "Jam") then change = 0 end
	if change then fight.meter = max(0, min(100, fight.meter + change)) end
	return fight.meter, healed
end

-- Every attack that landed, in the order they ended (still on at the end:
-- last, marked open), for the run history: { kind, paired (on at the same
-- time as another), clean (no Miss), open, taps (judged during it), w1
-- (Fantastics), off (Greats, Decents and Way Offs), miss, cut (percent
-- the meter took off) }.
BossFight.AttackLog = function(fight)
	local out = {}
	local add = function(a, open)
		local t = a.tally or {}
		local taps = 0
		for _, k in ipairs({ "W1", "W2", "W3", "W4", "W5", "Miss" }) do taps = taps + (t[k] or 0) end
		out[#out + 1] = { kind = a.kind, paired = a.paired or nil, clean = not a.missed, open = open or nil,
			taps = taps, w1 = t.W1 or 0, off = (t.W3 or 0) + (t.W4 or 0) + (t.W5 or 0), miss = t.Miss or 0,
			cut = (a.cut or 0) > 0 and a.cut or nil }
	end
	for _, a in ipairs(fight.done or {}) do add(a) end
	for _, a in ipairs(fight.active) do add(a, true) end
	return out
end

-- For the boss card: { left, total, effects, meter, chips = { "FASTER", ... },
-- hp (percent left, or nil with no HP), enraged, ko }
-- left counts attacks not yet thrown or blocked; chips are the plan's
-- attack kinds in the order they first appear.
BossFight.Status = function(fight, others)
	local total = #fight.plan.attacks
	local chips, seen = {}, {}
	for _, a in ipairs(fight.plan.attacks) do
		if not seen[a.kind] then
			seen[a.kind] = true
			chips[#chips + 1] = BossFight.Attacks[a.kind].chip
		end
	end
	return {
		left = total - fight.next + 1,
		total = total,
		effects = min(BossFight.MaxEffects, (others or 0) + visual_active(fight)),
		jammed = has_active(fight, "Jam") or nil,
		guarded = has_active(fight, "Guard") or nil,
		siphon = has_active(fight, "Siphon") or nil,
		-- whole percents for the card; the meter itself keeps fractions
		meter = floor(fight.meter),
		chips = chips,
		hp = fight.hp and max(0, math.ceil((fight.hp - fight.damage) * 100 / fight.hp)) or nil,
		enraged = fight.enraged and true or nil,
		ko = fight.ko and true or nil,
	}
end

-- How many visual effects a song's mods turn on (see Run.SongMods), not
-- counting attacks: Hidden, Sudden and Drunk, plus Blackout once it's on,
-- and an aura.
BossFight.OtherEffects = function(mods, blackoutOn)
	local n = 0
	if mods.hidden then n = n + 1 end
	if mods.sudden then n = n + 1 end
	if mods.drunk then n = n + 1 end
	if mods.tipsy then n = n + 1 end
	if mods.dark then n = n + 1 end
	if mods.sway then n = n + 1 end
	if blackoutOn and not mods.hidden then n = n + 1 end
	if mods.aura then n = n + 1 end
	return n
end

Roguelike.BossFight = BossFight
return BossFight
