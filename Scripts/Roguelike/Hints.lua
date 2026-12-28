-- -----------------------------------------------------------------------
-- Roguelike: first-run tips
--
-- A few one-time tips for new players, each shown once per profile in a
-- small TIP panel that Start (or Back) closes:
--   map   the first look at a run's map: picking, what the stops are,
--         and how hearts (or the gauge) carry over
--   shop  the first shop: slots, selling, services, interest
--   boss  the first time a boss or mini boss is one of the choices: the
--         counter meter, HP, parries and knockouts
-- A profile with finished runs already knows the map and the shop, so it
-- only gets the boss tip (boss HP is new in Beta 0.2).
--
-- seen is the profile's record, { map = true, ... } (settings.json, or the
-- session's for a guest). The screens keep a tip open on their view as
-- view.hint; their timers don't run while it's open.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Hints = {}

local DOT = " \194\183 "

local player_of = function(run, pn) return Roguelike.RunState.GetPlayer(run, pn) end

local hearts_line = function(player)
	if player.lifebar == "gauge" then
		return "Your gauge carries over from song to song. If it empties, the run is over."
	end
	return "Misses cost hearts, and lost hearts stay lost from song to song. At 0 hearts the run is over."
end

-- Each tip: { id, title, lines = { ... } }, built for this run.
local TIPS = {}

TIPS.map = function(run, pn)
	local player = player_of(run, pn)
	if Roguelike.RunState.SongsOnly(run) then
		local heals = player.lifebar == "gauge"
			and "Clearing a song refills your gauge: Easy 5%, Normal 10%, Hard 15%. Refill past full and your max grows."
			or "Clearing a song heals: Easy 1 heart, Normal 2, Hard 3. A heal with hearts to spare adds a max heart."
		return { id = "map", title = "SONG PATH", lines = {
			"Pick the next song with Left and Right, then press Start.",
			heals,
			hearts_line(player),
			"Beat the boss at the end to win.",
		} }
	end
	return { id = "map", title = "HOW A RUN WORKS", lines = {
		"Pick your next stop with Left and Right, then press Start.",
		"Songs pay coins, and Hard songs pay more. Shops sell power-ups, ? is an event and Zz a rest stop.",
		hearts_line(player),
		"Beat the boss at the end of the last stretch to win.",
	} }
end

TIPS.shop = function(run, pn)
	local Payout = Roguelike.Payout
	return { id = "shop", title = "THE SHOP", lines = {
		(function()
			local RunState = Roguelike.RunState
			local mode = RunState.Modes[run.mode]
			local line = ("Power-ups last the whole run. You hold up to %d, one of each."):format(RunState.Slots(RunState.GetPlayer(run, pn)))
			-- Standard, Long and Endless open a slot per mini boss
			if mode and mode.growSlots and RunState.Slots(RunState.GetPlayer(run, pn)) < RunState.MaxSlots then
				line = line .. (" Each mini boss opens one more, up to %d."):format(RunState.MaxSlots)
			end
			return line
		end)(),
		"Selling one gives back half its price. Heal and Upgrade are services.",
		("Coins you don't spend earn interest: +1 after each song for every %d saved, up to %d."):format(
			Payout.InterestPer, Payout.InterestMax),
	} }
end

TIPS.boss = function(run, pn)
	return { id = "boss", title = "BOSS AHEAD", lines = {
		"Bosses throw attacks: mods that switch on for a few seconds. Their twist lasts the whole song.",
		"Good steps fill your counter meter. When an attack starts, the meter hits the boss and shortens the attack.",
		("Get through an attack with no Miss for a parry (%d damage)."):format(Roguelike.BossFight.Parry),
		"Empty the boss's HP for a knockout: no more attacks.",
	} }
end

Hints.Order = { "map", "shop", "boss" }

-- Tips a profile with finished runs still gets.
Hints.ForVeterans = { boss = true }

-- True while a boss or mini boss is one of the map's choices.
local boss_ahead = function(run, pn)
	local Map = Roguelike.Map
	for _, id in ipairs(Roguelike.Run.Choices(run, pn)) do
		if Map.IsBoss(Map.Node(run.map, id)) then return true end
	end
	return false
end

-- The tip to show now, or nil. screen: "map" (the map choosing a stop)
-- or "shop". veteran: the profile has finished runs before.
Hints.Next = function(run, pn, screen, seen, veteran)
	seen = seen or {}
	local want = function(id) return not seen[id] and (not veteran or Hints.ForVeterans[id]) end
	if screen == "shop" then
		return want("shop") and TIPS.shop(run, pn) or nil
	end
	if screen ~= "map" then return nil end
	if want("map") then return TIPS.map(run, pn) end
	if want("boss") and boss_ahead(run, pn) then return TIPS.boss(run, pn) end
	return nil
end

-- A tip by id, for the stand-in and tests.
Hints.Get = function(run, pn, id)
	return TIPS[id] and TIPS[id](run, pn) or nil
end

-- Open a tip on a screen's view.
Hints.Open = function(view, hint)
	view.hint = hint
end

-- While a tip is open: Start or Back closes it and returns its id (to
-- mark it seen); other buttons do nothing. nil when none is open.
Hints.Input = function(view, button)
	local hint = view.hint
	if not hint then return nil end
	if button == "Start" or button == "Back" then
		view.hint = nil
		return hint.id
	end
	return nil
end

-- seen with id marked.
Hints.Mark = function(seen, id)
	seen = type(seen) == "table" and seen or {}
	seen[id] = true
	return seen
end

-- The prompt under the panel.
Hints.Prompt = "Got it"

Hints.Footer = function(hint)
	local n, i = #Hints.Order, 1
	for k, id in ipairs(Hints.Order) do if id == hint.id then i = k end end
	return ("Tip %d of %d%sshown once"):format(i, n, DOT)
end

Roguelike.Hints = Hints
return Hints
