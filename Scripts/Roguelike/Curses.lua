-- -----------------------------------------------------------------------
-- Roguelike: curses and bosses
--
-- Curses are forced modifiers. Each lasts a number of songs or until the
-- next boss, and can be removed at a shop. The version 1 curses are each
-- set before a song or change only the lifebar, so none needs mid-song
-- engine work. Their effects in a song are only described here, by
-- SongMods(); the engine layer applies them.
--
-- The version 1 bosses are listed here too. Their attacks use only effects
-- ITG's marathon courses already changed mid-song.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Curses = {}

-- duration: a number of songs, or "boss" for until the next boss
Curses.List = {
	{ id = "Hidden",    name = "Hidden",     duration = 3,      text = "Hidden for the next 3 songs." },
	{ id = "Drunk",     name = "Drunk",      duration = 2,      text = "Drunk for the next 2 songs." },
	{ id = "Shuffle",   name = "Shuffle",    duration = "boss", text = "Shuffle until the next boss." },
	{ id = "TightBelt", name = "Tight Belt", duration = "boss", text = "Max hearts -2 until the next boss." },
}

Curses.ById = {}
for _, c in ipairs(Curses.List) do Curses.ById[c.id] = c end

Curses.Get = function(id)
	local c = Curses.ById[id]
	assert(c, "Curses: unknown curse '" .. tostring(id) .. "'")
	return c
end

local min, max = math.min, math.max

-- Tight Belt takes 2 hearts of max life, never the last one; what it took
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
	local cap = Roguelike.RunState.Lifebars[player.lifebar].cap
	player.maxLife = min(cap, player.maxLife + player.tightBeltUnits)
	player.tightBeltUnits = 0
end

-- Take a curse. Taking one already held restarts its duration.
Curses.Add = function(player, id)
	local RunState = Roguelike.RunState
	local c = Curses.Get(id)
	local held = RunState.HasCurse(player, id)
	RunState.AddCurse(player, id, c.duration)
	if id == "TightBelt" and not held then tighten(player) end
end

-- Remove a curse (the shop's Remove curse). Returns false if not held.
Curses.Remove = function(player, id)
	if not Roguelike.RunState.RemoveCurse(player, id) then return false end
	if id == "TightBelt" then loosen(player) end
	return true
end

-- After every song. Returns the ids of curses that ended.
Curses.Tick = function(player, wasBoss)
	local ended = Roguelike.RunState.TickCurses(player, wasBoss)
	for _, id in ipairs(ended) do
		if id == "TightBelt" then loosen(player) end
	end
	return ended
end

-- What the engine has to change for the next song.
Curses.SongMods = function(player)
	local has = function(id) return Roguelike.RunState.HasCurse(player, id) end
	return { hidden = has("Hidden"), drunk = has("Drunk"), shuffle = has("Shuffle") }
end

-- -----------------------------------------------------------------------
-- Boss twists: one rule change for the whole boss song, shown on the map
-- from the start of the stretch.
--   hiddenFinalSeconds  Hidden switches on this many seconds before the end
--   rate                song rate, multiplied with any other rate change
--   noRefill            no healing: on Gauge the bar doesn't refill during the
--                       song; on Battery (which never refills mid-song)
--                       power-ups don't heal after it

Curses.Twists = {
	Blackout = { id = "Blackout", name = "Blackout", text = "Hidden for the final 12 seconds.", hiddenFinalSeconds = 12 },
	Tempo    = { id = "Tempo",    name = "Tempo",    text = "Song rate 1.1x.",                  rate = 1.1 },
	Drain    = { id = "Drain",    name = "Drain",    text = "No healing: none after the song, and none during it on Gauge.", noRefill = true },
}

-- -----------------------------------------------------------------------
-- Version 1 bosses. Each can be a mini boss or a final boss.

Curses.Bosses = {
	{ id = "Ghost",    name = "Ghost",     twist = "Blackout", personality = "Quiet and sneaky",  attacks = { "Hidden", "Sudden" },
		taunt = "You won't see me coming. You won't see much of anything." },
	{ id = "Tornado",  name = "Tornado",   twist = "Drain",    personality = "Chaotic",           attacks = { "Drunk", "Tornado" },
		taunt = "Hold on to something. Anything. It won't help." },
	{ id = "DJRewind", name = "DJ Rewind", twist = "Tempo",    personality = "Showboat who loves tempo tricks", attacks = { "Speed", "Reverse", "Perspective" },
		taunt = "Keep up. I'm just getting warmed up. Let's flip the tempo!" },
}

Curses.BossById = {}
for _, b in ipairs(Curses.Bosses) do Curses.BossById[b.id] = b end

-- A boss's twist, or nil for an unknown boss.
Curses.TwistFor = function(bossId)
	local boss = Curses.BossById[bossId]
	return boss and Curses.Twists[boss.twist] or nil
end

Curses.BossIds = {}
for i, b in ipairs(Curses.Bosses) do Curses.BossIds[i] = b.id end

Roguelike.Curses = Curses
return Curses
