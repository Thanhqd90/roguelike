-- -----------------------------------------------------------------------
-- Roguelike: curses and bosses
--
-- Curses are forced modifiers. Each lasts a number of songs or until the
-- next boss, and can be removed at a shop. The version 1 curses are each
-- set before a song, change only what costs a heart, or change the shop,
-- so none needs mid-song engine work. Their effects in a song are only
-- described here, by SongMods(); the engine layer applies them.
--
-- How a player gets one: clearing a Hard song or an elite can cast one
-- (Curses.Cast, chances in CastChance, shown on the map), or the player
-- takes one in a shop deal for a reward. A player holds at most one curse
-- at a time: while cursed, nothing casts or offers another.
--
-- The version 1 bosses are listed here too. Their attacks use only effects
-- ITG's marathon courses already changed mid-song; their twists are set
-- before the song or change only the lifebar.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Curses = {}

-- duration: a number of songs, or "boss" for until the next boss (an
-- Endless wave curse lasts until the next final boss instead: CastWave)
Curses.List = {
	{ id = "Hidden",     name = "Hidden",      duration = 3,      text = "Arrows fade out near the receptors for 3 songs." },
	{ id = "Sudden",     name = "Sudden",      duration = 3,      text = "Arrows appear late, near the receptors, for 3 songs." },
	{ id = "Drunk",      name = "Drunk",       duration = 2,      text = "The arrow columns sway for 2 songs." },
	{ id = "Brittle",    name = "Brittle",     duration = 2,      text = "Greats cost a heart for 2 songs." },
	{ id = "Shuffle",    name = "Shuffle",     duration = "boss", text = "Arrows shuffled between columns until the next boss." },
	{ id = "Tax",        name = "Tax",         duration = "boss", text = "Shop prices +25% until the next boss." },
	{ id = "HeavyHeart", name = "Heavy Heart", duration = "boss", text = "Power-ups don't heal until the next boss." },
	{ id = "TightBelt",  name = "Tight Belt",  duration = "boss", text = "Max hearts -1 until the next boss." },
	-- harsher attacks: see BossFight.Tweaks
	{ id = "Restless",   name = "Restless",    duration = 2,      text = "Attacks come 25% more often for 2 songs." },
	{ id = "Lingering",  name = "Lingering",   duration = 2,      text = "Attacks last 2 seconds longer for 2 songs." },
	{ id = "Ambush",     name = "Ambush",      duration = 2,      text = "Attack warnings come 1 beat ahead instead of a measure, for 2 songs." },
	{ id = "Escalation", name = "Escalation",  duration = "boss", text = "Easy and Normal songs throw the strong attacks until the next boss." },
}

-- Chance that clearing a song casts a curse, by the node's difficulty. Only
-- when the player holds no curse; drawn from the events stream, keyed by
-- the node, so a seed always curses the same songs.
Curses.CastChance = { hard = 0.15, elite = 0.40 }

-- Shop prices while Tax is held: percent added.
Curses.TaxPercent = 25

Curses.ById = {}
for _, c in ipairs(Curses.List) do Curses.ById[c.id] = c end

-- Gauge runs show no hearts: these curses and twists say what they do to
-- the gauge instead. Brittle's Greats drain what a Decent does there.
local GAUGE_TEXT = {
	Brittle = function(c, RunState)
		local pct = -RunState.SongLifeRules.gauge.W4 * 100
		if c.duration then return ("Greats drain %d%% of the gauge for %d songs."):format(pct, c.duration) end
		return ("Greats drain %d%% of the gauge."):format(pct)
	end,
	TightBelt = function(_, RunState)
		return "Max gauge -" .. RunState.HeartText("gauge", RunState.HeartAmounts.tightBelt) .. " until the next boss."
	end,
}

-- What a curse or twist says on this lifebar ("battery" or "gauge").
Curses.Text = function(c, lifebar)
	if c.combined then
		local parts = {}
		for i, id in ipairs(c.combined) do parts[i] = Curses.Text(Curses.Twists[id], lifebar) end
		return table.concat(parts, " ")
	end
	local gauge_text = lifebar == "gauge" and GAUGE_TEXT[c.id]
	if not gauge_text then return c.text end
	return gauge_text(c, Roguelike.RunState)
end

Curses.Get = function(id)
	local c = Curses.ById[id]
	assert(c, "Curses: unknown curse '" .. tostring(id) .. "'")
	return c
end

local min, max = math.min, math.max

-- Tight Belt takes 1 heart of max life, never the last one; what it took
-- comes back, empty, when it ends.
local tighten = function(player)
	local RunState = Roguelike.RunState
	local per = RunState.Lifebars[player.lifebar].perHeart
	local take = min(RunState.HeartAmounts.tightBelt * per, max(0, player.maxLife - per))
	player.tightBeltUnits = take
	player.maxLife = player.maxLife - take
	player.life = min(player.life, player.maxLife)
end

local loosen = function(player)
	player.maxLife = min(Roguelike.RunState.Cap(player), player.maxLife + player.tightBeltUnits)
	player.tightBeltUnits = 0
end

-- True if the player holds any curse.
Curses.Any = function(player)
	return #player.curses > 0
end

-- The chance (0 to 1) that clearing this node casts a curse, or 0. heat:
-- the run's heat (Heat 3 doubles it).
Curses.ChanceFor = function(node, heat)
	if not node then return 0 end
	local chance = 0
	if node.kind == "elite" then chance = Curses.CastChance.elite
	elseif node.kind == "song" then chance = Curses.CastChance[node.tier] or 0 end
	return Roguelike.Heat.CurseChance(chance, heat)
end

-- After clearing a song: maybe cast a curse. Returns the curse's id, or
-- nil. Never casts while the player holds one.
Curses.Cast = function(run, pn, player, node)
	local chance = Curses.ChanceFor(node, Roguelike.Heat.Of(player))
	if chance <= 0 or Curses.Any(player) then return nil end
	local stream = Roguelike.RunState.Stream(run, pn, "events", "curse/" .. tostring(node.id))
	if not stream:Chance(chance) then return nil end
	local ids = {}
	for i, c in ipairs(Curses.List) do ids[i] = c.id end
	local id = stream:Pick(ids)
	Curses.Add(player, id)
	return id
end

-- Endless: each final boss beaten casts one of the curses that last until
-- a boss, held until the next final boss instead, even on top of another.
-- Drawn from the events stream, keyed by the boss. Returns its id.
Curses.CastWave = function(run, pn, player, node)
	local stream = Roguelike.RunState.Stream(run, pn, "events", "curse/wave/" .. tostring(node.id))
	local ids = {}
	for _, c in ipairs(Curses.List) do
		if c.duration == "boss" then ids[#ids + 1] = c.id end
	end
	local id = stream:Pick(ids)
	Curses.Add(player, id, "final")
	return id
end

-- What a held curse says: its text, with "until the next boss" made
-- "until the next final boss" for an Endless wave curse (held: the entry
-- in player.curses, or { untilFinal = true }).
Curses.HeldText = function(id, held, lifebar)
	local text = Curses.Text(Curses.Get(id), lifebar)
	if held and held.untilFinal then text = text:gsub("until the next boss", "until the next final boss") end
	return text
end

-- Take a curse. Taking one already held restarts its duration. duration:
-- default the curse's own; "final" until the next final boss.
Curses.Add = function(player, id, duration)
	local RunState = Roguelike.RunState
	local c = Curses.Get(id)
	local held = RunState.HasCurse(player, id)
	RunState.AddCurse(player, id, duration or c.duration)
	Roguelike.Collection.See(player, "curses", id)
	if id == "TightBelt" and not held then tighten(player) end
end

-- Remove a curse (the shop's Remove curse). Returns false if not held.
Curses.Remove = function(player, id)
	if not Roguelike.RunState.RemoveCurse(player, id) then return false end
	if id == "TightBelt" then loosen(player) end
	return true
end

-- After every song. Returns the ids of curses that ended. wasFinal: the
-- song was a final boss (ends Endless wave curses).
Curses.Tick = function(player, wasBoss, wasFinal)
	local ended = Roguelike.RunState.TickCurses(player, wasBoss, wasFinal)
	for _, id in ipairs(ended) do
		if id == "TightBelt" then loosen(player) end
	end
	return ended
end

-- What the engine has to change for the next song.
Curses.SongMods = function(player)
	local has = function(id) return Roguelike.RunState.HasCurse(player, id) end
	return { hidden = has("Hidden"), sudden = has("Sudden"), drunk = has("Drunk"),
		shuffle = has("Shuffle"), brittle = has("Brittle") }
end

-- "Hidden: 2 songs left" or "Tax: until the boss", for a held curse.
Curses.LeftText = function(c)
	if c.untilFinal then return "until the final boss" end
	if c.untilBoss then return "until the boss" end
	return c.songsLeft .. (c.songsLeft == 1 and " song left" or " songs left")
end

-- The line shown during a song, or nil: "Cursed: Hidden · 2 songs left"
-- (the song being played counts; its last one says "last song").
Curses.SongLine = function(player)
	local parts = {}
	for _, c in ipairs(player.curses) do
		local left = (c.songsLeft == 1) and "last song" or Curses.LeftText(c)
		parts[#parts + 1] = Curses.Get(c.id).name .. " \194\183 " .. left
	end
	if #parts == 0 then return nil end
	return "Cursed: " .. table.concat(parts, ", ")
end

-- -----------------------------------------------------------------------
-- Boss twists: one rule change for the whole boss song, shown on the map
-- from the start of the stretch.
--   hiddenFinalSeconds  Hidden switches on this many seconds before the end
--   rate                song rate, multiplied with any other rate change
--   halfHeal            half healing: on Gauge the bar refills at half its
--                       rate during the song; on Battery (which never
--                       refills mid-song) power-ups heal half, rounded up,
--                       after it
--   brittle             Greats cost a heart (2% on Gauge)
--   turn                the chart is turned: "Mirror", or "LeftRight" for
--                       Left or Right, picked from the seed
--   tipsy               a light Tipsy sway for the whole song (0 to 1)

Curses.Twists = {
	Blackout = { id = "Blackout", name = "Blackout", text = "Hidden for the final 12 seconds.", hiddenFinalSeconds = 12 },
	Tempo    = { id = "Tempo",    name = "Tempo",    text = "Song rate 1.1x.",                  rate = 1.1 },
	Drain    = { id = "Drain",    name = "Drain",    text = "Half healing: the gauge refills at half speed, and power-ups heal half after the song.", halfHeal = true },
	Brittle  = { id = "Brittle",  name = "Brittle",  text = "Greats cost a heart.",              brittle = true },
	Mirror   = { id = "Mirror",   name = "Mirror",   text = "The chart is mirrored.",            turn = "Mirror" },
	Undertow = { id = "Undertow", name = "Undertow", text = "The arrows sway for the whole song.", tipsy = 0.5 },
	Turned   = { id = "Turned",   name = "Turned",   text = "The chart is turned left or right.", turn = "LeftRight" },
	Interference = { id = "Interference", name = "Interference", text = "The receptors are half dark for the whole song.", dark = 0.5 },
	HighWire = { id = "HighWire", name = "High Wire", text = "The arrows wobble side to side for the whole song.", sway = 0.4 },
	Regrowth = { id = "Regrowth", name = "Regrowth", text = "Each attack lasts a second longer than the one before.", regrow = 1, regrowMax = 6 },
	-- these change only the boss fight (BossFight.Plan)
	ThickHide = { id = "ThickHide", name = "Thick Hide", text = "Counter hits deal half damage and parries full, but it has less HP.", counterScale = 0.5, hpBonus = -0.10 },
	Heavy    = { id = "Heavy",    name = "Heavy",    text = "Half as many attacks, each half again as long, and more HP.", attackOften = 0.5, attackLength = 1.5, hpBonus = 0.10 },
}

-- -----------------------------------------------------------------------
-- Version 1 bosses. Each can be a mini boss or a final boss, except the
-- ones marked final: harder, they only ever end a run (see Map.Generate).
-- Final bosses stack attacks (BossFight.PairChance); pairAll pairs every one.

Curses.Bosses = {
	{ id = "Ghost",    name = "Ghost",     twist = "Blackout", personality = "Quiet and sneaky",  attacks = { "Hidden", "Sudden", "Dark", "Fade", "Vanish" },
		taunt = "You won't see me coming. You won't see much of anything." },
	{ id = "Tornado",  name = "Tornado",   twist = "Drain",    personality = "Chaotic",           attacks = { "Drunk", "Tornado", "Tipsy", "Zigzag", "Scatter" },
		taunt = "Hold on to something. Anything. It won't help." },
	{ id = "DJRewind", name = "DJ Rewind", twist = "Tempo",    personality = "Showboat who loves tempo tricks", attacks = { "Speed", "Reverse", "Perspective", "Boost", "Brake", "Boomerang", "Throwback" },
		taunt = "Keep up. I'm just getting warmed up. Let's flip the tempo!" },
	{ id = "Perfectionist", name = "The Perfectionist", twist = "Brittle", personality = "A fussy judge", attacks = { "Mini", "Blink", "Pulse" },
		taunt = "Great? I've seen better from a metronome." },
	{ id = "MirrorTwins", name = "Mirror Twins", twist = "Mirror", personality = "Two voices finishing each other's lines", attacks = { "Reverse", "PingPong", "Seesaw", "TagTeam" },
		taunt = "Left is right. Right is left. We take turns being right." },
	{ id = "CaptainSwell", name = "Captain Swell", twist = "Undertow", personality = "A seasick pirate", attacks = { "Wave", "Bumpy", "Beat", "Expand" },
		taunt = "Ahoy! Mind the waves. I never do." },
	{ id = "Jester", name = "The Jester", twist = "Turned", personality = "A prankster who laughs at your misses", attacks = { "Dizzy", "Confusion", "Twirl" },
		taunt = "Round and round! Which way is up? Ha!" },
	{ id = "Leech", name = "The Leech", twist = "ThickHide", personality = "A polite parasite", attacks = { "Jam", "Siphon", "Guard", "Dark", "Fade" },
		taunt = "Don't mind me. I'll just help myself." },
	-- final only: combo attacks, two mods at once (and a fight attack or two)
	{ id = "Static", name = "Static", twist = "Interference", personality = "A broken TV", final = true, attacks = { "Glitch", "Snow", "DeadChannel", "Jam" },
		taunt = "Is this thing on? Can you see me now? How about now?" },
	{ id = "Vertigo", name = "Vertigo", twist = "HighWire", personality = "A tightrope walker", final = true, attacks = { "Spiral", "Freefall", "TiltAWhirl" },
		taunt = "Don't look down. Seriously. Don't." },
	{ id = "Conductor", name = "The Conductor", twist = "Tempo", personality = "A strict orchestra leader", final = true, attacks = { "Crescendo", "Rubato", "Fermata", "Throwback" },
		taunt = "From the top. And this time, in time." },
	{ id = "Hydra", name = "The Hydra", twist = "Regrowth", personality = "Many heads, one appetite", final = true, pairAll = true,
		attacks = { "Hidden", "Drunk", "Wave", "Mini", "Boost", "Tipsy", "Siphon" },
		taunt = "Cut one off and two more grow." },
	{ id = "Wall", name = "The Wall", twist = "Heavy", personality = "Big and slow", final = true,
		attacks = { "Spotlight", "Seasick", "Whiplash", "Funhouse", "Guard" },
		taunt = "I don't move. You do." },
}

Curses.BossById = {}
for _, b in ipairs(Curses.Bosses) do Curses.BossById[b.id] = b end

-- A boss's twist, or nil for an unknown boss.
Curses.TwistFor = function(bossId)
	local boss = Curses.BossById[bossId]
	return boss and Curses.Twists[boss.twist] or nil
end

-- The twist a boss node plays with: its boss's, merged with the node's
-- second twist in Endless (node.twist2): rates multiply, amounts take
-- the larger, and combined lists both ids. nil for a node without a boss.
-- -----------------------------------------------------------------------
-- Auras: a light effect for the whole song, on top of the twist. Final
-- bosses have their own (BossAura; a boss that can also be a mini boss
-- has it only as the final), and every elite rolls one (NodeAura). As
-- light as Undertow's sway: seen, but the chart reads the same.
--   mods   what goes on for the song: { option, value }
--   short  a few words, for the map's song details and the boss card

Curses.Auras = {
	Haunt     = { id = "Haunt",     name = "Haunt",      short = "faded arrows",      text = "The arrows are a little see-through.", mods = { { "Stealth", 0.2 } } },
	Breeze    = { id = "Breeze",    name = "Breeze",     short = "swirling arrows",      text = "The arrows swirl a little.",          mods = { { "Tornado", 0.25 } } },
	BassDrop  = { id = "BassDrop",  name = "Bass drop",  short = "beat bumps",       text = "The arrows bump on the beat.",        mods = { { "Beat", 0.5 } } },
	FinePrint = { id = "FinePrint", name = "Fine print", short = "smaller arrows",      text = "The arrows are a little smaller.",    mods = { { "Mini", 0.4 } } },
	Giddy     = { id = "Giddy",     name = "Giddy",      short = "spinning arrows",       text = "The arrows slowly spin.",             mods = { { "Dizzy", 0.2 } } },
	Sap       = { id = "Sap",       name = "Sap",        short = "dragging arrows",       text = "The arrows slow a little as they come.", mods = { { "Brake", 0.3 } } },
	Baton     = { id = "Baton",     name = "Baton",      short = "pulsing arrows",      text = "The arrows gently grow and shrink.",  mods = { { "PulseOuter", 0.15 } } },
	Looming   = { id = "Looming",   name = "Looming",    short = "bigger arrows",        text = "The arrows are a little bigger.",     mods = { { "Mini", -0.4 } } },
}
-- the order elites roll from (a list, so a seed always gets the same one)
Curses.AuraOrder = { "Haunt", "Breeze", "BassDrop", "FinePrint", "Giddy", "Sap", "Baton", "Looming" }
-- Captain Swell, Static and Vertigo's twists already last the whole song;
-- Mirror Twins and The Hydra are busy enough
Curses.BossAura = { Ghost = "Haunt", Tornado = "Breeze", DJRewind = "BassDrop", Perfectionist = "FinePrint",
	Jester = "Giddy", Leech = "Sap", Conductor = "Baton", Wall = "Looming" }

-- A map node's aura, or nil: a final boss's own, or an elite's, rolled
-- from the run's seed (the events stream, one per node).
Curses.NodeAura = function(node, seed)
	if not node then return nil end
	if node.kind == "boss" and node.boss then
		local id = Curses.BossAura[node.boss]
		return id and Curses.Auras[id] or nil
	end
	if node.kind == "elite" then
		local Random = Roguelike.Random
		local rng = Random.Wrap(Random.NewState(seed or 0, "events/aura/" .. tostring(node.id)))
		return Curses.Auras[rng:Pick(Curses.AuraOrder)]
	end
	return nil
end

Curses.NodeTwist = function(node)
	if not (node and node.boss) then return nil end
	local own = Curses.TwistFor(node.boss)
	local extra = node.twist2 and Curses.Twists[node.twist2]
	if not (own and extra) then return own or extra end
	local t = { id = own.id .. "+" .. extra.id, name = own.name .. " + " .. extra.name,
		text = own.text .. " " .. extra.text, combined = { own.id, extra.id } }
	for _, tw in ipairs({ own, extra }) do
		for k, v in pairs(tw) do
			if k == "rate" then t.rate = (t.rate or 1) * v
			elseif k ~= "id" and k ~= "name" and k ~= "text" then
				if type(v) == "number" then t[k] = max(t[k] or 0, v)
				elseif t[k] == nil then t[k] = v end
			end
		end
	end
	return t
end

Curses.BossIds = {}
for i, b in ipairs(Curses.Bosses) do Curses.BossIds[i] = b.id end

Roguelike.Curses = Curses
return Curses
