-- -----------------------------------------------------------------------
-- Roguelike: the map screen's logic. What the screen shows (where each
-- node sits, how it looks, what the side panels say) and what each button
-- press does. The screen draws what these functions return and acts on
-- the actions Input returns.
--
-- Controls are the standard menu buttons: the arrows move, Start
-- confirms, Back goes back. The screen has three modes:
--   map      choose the next node; the arrows move between paths (Up and
--            Down follow them top to bottom), Start takes the highlighted one
--   reward   a reward is waiting: Left and Right move between the cards,
--            Down moves to Skip and Up back to the cards; Start takes the
--            card, or skips for coins
--   over     the run is won or lost; Start or Back finishes
--   shop     the shop at the player's node is open: the screen goes to it
--
-- Back asks first, then saves and quits. The timer takes the highlighted
-- path when it runs out, or skips a waiting reward.
--
-- The map shows the stretch the player is choosing in, on 7 slots. When
-- that stretch is shorter (Standard's have 5 columns), the slots to its
-- left show the node the player is on and the path that led there.
--
-- An event that has its own sound (buying, healing, a reroll...) sets
-- view.sound to its name; the screen plays it and clears it. Other
-- presses get the plain menu sounds.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local MapView = {}

MapView.Slots = 7
MapView.Seconds = 15

-- mock-up pixels (1280x720) of the map area's slots and rows
MapView.SlotX = function(slot) return 80 + (slot - 1) * 120 end
-- rows 6 to 9 are songs only's four songs a stage, spaced so labels fit
MapView.RowY = { [1] = 232, [2] = 292, [3] = 372, [4] = 452, [5] = 512,
	[6] = 212, [7] = 312, [8] = 412, [9] = 512 }

local floor, max, min = math.floor, math.max, math.min
local DOT = "\194\183"

local player_of = function(run, pn) return Roguelike.RunState.GetPlayer(run, pn) end

-- -----------------------------------------------------------------------
-- where the player stands

-- True when the song at the player's node has to be played (again):
-- Phoenix brought them back, or they quit it mid-way and continued.
MapView.PendingReplay = function(run, pn)
	local player = player_of(run, pn)
	if player.outcome then return false end
	local last = player.history[#player.history]
	local at = last ~= nil and last.node == player.position
	if at and last.replayed then return true end
	return player.restart ~= nil and player.restart == player.position and not at
end

-- The nodes the player can choose now.
MapView.Choices = function(run, pn)
	if player_of(run, pn).outcome then return {} end
	if MapView.PendingReplay(run, pn) then return { player_of(run, pn).position } end
	-- top to bottom, so Up and Down follow the screen
	local map, out = run.map, {}
	for i, id in ipairs(Roguelike.Run.Choices(run, pn)) do out[i] = id end
	table.sort(out, function(a, b)
		local ra, rb = Roguelike.Map.Node(map, a).row or 0, Roguelike.Map.Node(map, b).row or 0
		if ra ~= rb then return ra < rb end
		return tostring(a) < tostring(b)
	end)
	return out
end

MapView.Mode = function(run, pn)
	local player = player_of(run, pn)
	if player.outcome then return "over" end
	if Roguelike.Rewards.Current(player) then return "reward" end
	if player.shop then return "shop" end
	return "map"
end

-- -----------------------------------------------------------------------
-- how a node looks

local KIND_NAMES = {
	song = "Song", elite = "Elite", shop = "Shop", rest = "Rest stop", event = "Event",
	miniboss = "Mini boss", boss = "Boss",
}
local TIER_NAMES = { easy = "Easy", normal = "Normal", hard = "Hard", elite = "Elite" }

-- Song Path: what clearing a song of this label heals, in life units, or
-- nil in a full run (RunState.HeartAmounts.songsHealByTier)
MapView.SongHeal = function(run, pn, tier)
	if not (run and Roguelike.RunState.SongsOnly(run)) then return nil end
	local RunState = Roguelike.RunState
	local amounts = RunState.HeartAmounts
	local hearts = (amounts.songsHealByTier or {})[tier] or amounts.songsHeal
	return hearts * RunState.Lifebars[player_of(run, pn).lifebar].perHeart
end

-- "Hard +30%", "Easy": a song's label and the bonus it pays. On Song Path
-- (run given), what it heals instead: "Hard +3" (hearts: the full word
-- doesn't fit under a node), "Easy +5%" on Gauge.
MapView.TierText = function(tier, run, pn)
	local name = TIER_NAMES[tier]
	if not name then return nil end
	local heal = MapView.SongHeal(run, pn, tier)
	if heal then
		local player = player_of(run, pn)
		if player.lifebar == "battery" then return name .. " +" .. heal end
		return name .. " +" .. Roguelike.Run.HeartsText(player, heal)
	end
	local bonus = Roguelike.Payout.TierBonusPercent[tier] or 0
	return bonus > 0 and (name .. " +" .. bonus .. "%") or name
end

-- The text in the node's box and the label under it.
local node_face = function(node, state, run, pn)
	local text
	if state == "visited" then
		text = "X"
	elseif node.kind == "song" then
		text = tostring(node.meter or "?")
	elseif node.kind == "elite" then
		text = "E"
	elseif node.kind == "miniboss" then
		text = "MB"
	elseif node.kind == "rest" then
		text = "Zz"
	elseif node.kind == "event" then
		text = "?"
	end
	local label = KIND_NAMES[node.kind]
	if state == "here" then
		label = "You are here"
	elseif state ~= "visited" and (node.kind == "song" or node.kind == "elite") then
		label = MapView.TierText(node.tier, run, pn) or label
	end
	return text, label
end

-- -----------------------------------------------------------------------
-- layout
--
-- Returns {
--   nodes = list of { id, kind, x, y, size, state, text, label },
--   links = list of { from, to, x1, y1, x2, y2, state },
--   stretch = the stretch shown,
-- }
-- Node state: "here", "choice", "visited" (on the path behind), "passed"
-- (a column behind, not taken) or "ahead".
-- Link state: "path" (taken), "choice" (from here to a choice), "past" or
-- "ahead"; the screen colors the link to the highlighted choice.

-- show: a stretch to show instead of the one being chosen in (looking
-- back over a finished run's map)
MapView.Layout = function(run, pn, show)
	local map, player = run.map, player_of(run, pn)
	local pos = player.position
	local here = pos and map.nodes[pos] or nil
	local choices = MapView.Choices(run, pn)

	local visited = {}
	for _, h in ipairs(player.history) do if h.node then visited[h.node] = true end end
	for _, id in ipairs(player.path or {}) do visited[id] = true end
	if pos then visited[pos] = true end

	local choice_set = {}
	for _, id in ipairs(choices) do choice_set[id] = true end

	local target = show or (choices[1] and map.nodes[choices[1]].stretch) or (here and here.stretch) or 1
	local st = map.stretches[target]
	local K = st.bossColumn - st.firstColumn + 1
	local first_slot = MapView.Slots - K + 1
	local slot_of = function(column) return first_slot + (column - st.firstColumn) end

	local out = { nodes = {}, links = {}, stretch = target }
	local placed = {}

	local place = function(id, slot)
		local node = map.nodes[id]
		local state
		if id == pos then
			state = choice_set[id] and "choice" or "here"
		elseif choice_set[id] then
			state = "choice"
		elseif visited[id] then
			state = "visited"
		elseif here and node.column <= here.column then
			state = "passed"
		else
			state = "ahead"
		end
		local text, label = node_face(node, state == "choice" and "ahead" or state, run, pn)
		if id == pos and state == "choice" then label = "Play again" end
		local p = {
			id = id, kind = node.kind, state = state, text = text, label = label,
			x = MapView.SlotX(slot), y = MapView.RowY[node.row or 3],
			size = node.kind == "boss" and 80 or 56,
		}
		out.nodes[#out.nodes + 1] = p
		placed[id] = p
	end

	-- the stretch being chosen in: every node
	for column = st.firstColumn, st.bossColumn do
		for _, id in ipairs(map.columns[column]) do place(id, slot_of(column)) end
	end

	-- behind it, in the free slots: the node the player is on and the
	-- path that led there
	if here and here.stretch ~= target and not show then
		local slot = first_slot - 1
		local column = here.column
		while slot >= 1 and column >= 1 do
			for _, id in ipairs(map.columns[column]) do
				if visited[id] then place(id, slot) end
			end
			slot, column = slot - 1, column - 1
		end
	end

	for _, from in ipairs(out.nodes) do
		local node = map.nodes[from.id]
		for _, to_id in ipairs(node.next) do
			local to = placed[to_id]
			if to then
				local state
				if visited[from.id] and visited[to_id] and from.id ~= pos then
					state = "path"
				elseif from.id == pos and choice_set[to_id] then
					state = "choice"
				elseif here and map.nodes[to_id].column <= here.column then
					state = "past"
				else
					state = "ahead"
				end
				out.links[#out.links + 1] = {
					from = from.id, to = to_id, state = state,
					x1 = from.x, y1 = from.y, x2 = to.x, y2 = to.y,
				}
			end
		end
	end

	return out
end

-- The lines to draw for a layout's links. Two columns where every node
-- links to every node would be a tangle of crossing lines, so they share a
-- rail instead: a short line from each node to a vertical line halfway
-- between the columns. Other links stay straight lines. Returns a list of
-- { x1, y1, x2, y2, state, choices = { [to id] = true } }: state is the
-- brightest of the links it carries ("ahead" over "path" over "past"), and
-- choices are the choice links it carries, so the screen can light the
-- route to the highlighted choice.
local SEGMENT_RANK = { past = 1, path = 2, ahead = 3, choice = 3 }
MapView.Segments = function(layout)
	local out = {}
	local add = function(x1, y1, x2, y2, carried)
		local rank, choices = 0, {}
		for _, l in ipairs(carried) do
			rank = max(rank, SEGMENT_RANK[l.state] or 3)
			if l.state == "choice" then choices[l.to] = true end
		end
		if #carried == 0 then return end
		local state = rank >= 3 and "ahead" or (rank == 2 and "path" or "past")
		out[#out + 1] = { x1 = x1, y1 = y1, x2 = x2, y2 = y2, state = state, choices = choices }
	end
	-- links between the same two columns, in the order first seen
	local groups, order = {}, {}
	for _, l in ipairs(layout.links) do
		local key = l.x1 .. ">" .. l.x2
		if not groups[key] then groups[key] = {}; order[#order + 1] = key end
		local g = groups[key]
		g[#g + 1] = l
	end
	for _, key in ipairs(order) do
		local g = groups[key]
		local from, to, nfrom, nto = {}, {}, 0, 0
		for _, l in ipairs(g) do
			if not from[l.from] then from[l.from] = l.y1; nfrom = nfrom + 1 end
			if not to[l.to] then to[l.to] = l.y2; nto = nto + 1 end
		end
		if #g < 2 or #g ~= nfrom * nto then
			for _, l in ipairs(g) do add(l.x1, l.y1, l.x2, l.y2, { l }) end
		else
			local x1, x2 = g[1].x1, g[1].x2
			local mid = floor((x1 + x2) / 2)
			for id, y in pairs(from) do
				local carried = {}
				for _, l in ipairs(g) do if l.from == id then carried[#carried + 1] = l end end
				add(x1, y, mid, y, carried)
			end
			for id, y in pairs(to) do
				local carried = {}
				for _, l in ipairs(g) do if l.to == id then carried[#carried + 1] = l end end
				add(mid, y, x2, y, carried)
			end
			-- the rail, in pieces between the rows it meets, each carrying
			-- the links whose route runs along it
			local ys, seen = {}, {}
			for _, y in pairs(from) do if not seen[y] then seen[y] = true; ys[#ys + 1] = y end end
			for _, y in pairs(to) do if not seen[y] then seen[y] = true; ys[#ys + 1] = y end end
			table.sort(ys)
			for k = 1, #ys - 1 do
				local top, bottom = ys[k], ys[k + 1]
				local carried = {}
				for _, l in ipairs(g) do
					if min(l.y1, l.y2) <= top and max(l.y1, l.y2) >= bottom then carried[#carried + 1] = l end
				end
				add(mid, top, mid, bottom, carried)
			end
		end
	end
	-- a steady order, so the screen draws the same thing every time
	table.sort(out, function(a, b)
		if a.x1 ~= b.x1 then return a.x1 < b.x1 end
		if a.y1 ~= b.y1 then return a.y1 < b.y1 end
		if a.x2 ~= b.x2 then return a.x2 < b.x2 end
		return a.y2 < b.y2
	end)
	return out
end

-- -----------------------------------------------------------------------
-- the side panels

local length_text = function(seconds)
	if not seconds then return "?" end
	seconds = floor(seconds + 0.5)
	return ("%d:%02d"):format(floor(seconds / 60), seconds % 60)
end

local bpm_text = function(song)
	if not song or not song.bpm then return "?" end
	if song.bpmMin and song.bpmMin ~= song.bpm then return song.bpmMin .. "-" .. song.bpm end
	return tostring(song.bpm)
end

local boss_info = function(node)
	local boss = node.boss and Roguelike.Curses.BossById[node.boss]
	return boss, Roguelike.Curses.NodeTwist(node)
end

-- The song a node will play: the armed dial's chart or a Reroll's song if
-- there is one.
local song_of = function(run, pn, node)
	return Roguelike.Run.Song(run, pn, node.id) or node.song
end

-- The panel for one node: {
--   heading, title, subtitle, foot, footWarn,
--   stats = list of { label, value } (songs only), color ("cyan", "red",
--   "gold", "green", "purple") }
MapView.Info = function(run, pn, id)
	local Map = Roguelike.Map
	local node = Map.Node(run.map, id)

	if node.kind == "shop" then
		return { heading = "SHOP", title = "Shop", color = "gold",
			subtitle = "Power-ups, heals and services.",
			foot = "You have " .. player_of(run, pn).coins .. " coins." }
	end
	if node.kind == "rest" then
		local hearts = Roguelike.RunState.HeartText(player_of(run, pn).lifebar, Roguelike.Heat.RestHealFor(player_of(run, pn)))
		return { heading = "REST STOP", title = "Rest stop", color = "green",
			subtitle = "No song and no shop: a breather.",
			foot = "Heal " .. hearts .. ", or pick a level-up reward." }
	end
	if node.kind == "event" then
		return { heading = "EVENT", title = "An event", color = "purple",
			subtitle = "No song and no shop. Step in to find out what's here.",
			foot = "Some events cost coins or hearts; you can always leave." }
	end

	local kinds = { song = "SONG", elite = "ELITE", miniboss = "MINI BOSS", boss = "BOSS" }
	local tier = node.kind == "song" and TIER_NAMES[node.tier]
	local heading = "STAGE " .. node.stage .. " " .. DOT .. " " .. (tier and tier:upper() or kinds[node.kind])
	local bonus = Roguelike.Payout.TierBonusPercent[node.tier]
	local heal = MapView.SongHeal(run, pn, node.tier)
	if heal then
		-- Song Path: what clearing it heals
		heading = heading .. " " .. DOT .. " HEALS " .. Roguelike.Run.HeartsText(player_of(run, pn), heal):upper()
	elseif bonus and bonus > 0 then heading = heading .. " " .. DOT .. " +" .. bonus .. "%" end
	local color = (node.kind == "elite" or Map.IsBoss(node)) and "red" or "cyan"
	local song = song_of(run, pn, node)
	local vis = Roguelike.Run.Visibility(run, pn, id)
	local info = { heading = heading, color = color }

	if song and vis.details then
		info.title = song.title or "?"
		local sub = {}
		if song.artist and song.artist ~= "" then sub[#sub + 1] = song.artist end
		if song.pack then sub[#sub + 1] = song.pack end
		-- the chart's slot, as players know it (the engine calls Expert Challenge)
		if song.difficulty then sub[#sub + 1] = song.difficulty == "Challenge" and "Expert" or song.difficulty end
		info.subtitle = table.concat(sub, " " .. DOT .. " ")
		info.stats = {
			{ "BPM", bpm_text(song) },
			{ "METER", song.rawMeter and (song.meter .. " (" .. "DDR " .. song.rawMeter .. ")")
				or tostring(song.meter or node.meter) },
			-- with the chart's shape, the tile draws it under the count
			{ "STREAM", song.stream and tostring(song.stream) or "?", shape = song.shape },
			{ "LENGTH", length_text(song.length) },
		}
	else
		info.title = song and "Unknown song" or "No song found"
		info.subtitle = "Too far ahead to see."
		info.stats = {
			{ "BPM", "?" }, { "METER", tostring(node.meter or "?") },
			{ "STREAM", "?" }, { "LENGTH", "?" },
		}
		info.foot = ("Details show %d columns ahead."):format(Map.DetailColumns)
	end

	if node.kind == "elite" then
		-- its aura, all song (Curses.NodeAura)
		local aura = not Roguelike.RunState.SongsOnly(run) and Roguelike.Curses.NodeAura(node, run.seed)
		if aura then
			-- short, so it stays three lines with the attack and curse lines
			info.aura = aura.id
			info.foot = "+" .. Roguelike.Payout.TierBonusPercent.elite .. "% pay, rarer reward. Aura: " .. aura.name .. " (" .. aura.short .. ")."
		else
			info.foot = "One meter above Hard, below the boss's meter. Pays +" .. Roguelike.Payout.TierBonusPercent.elite .. "% and an uncommon or rare power-up."
		end
	elseif Map.IsBoss(node) then
		-- the twist is in the boss box below, so the foot keeps room for the
		-- attacks; a boss with no character (Song Path) has neither
		local boss, twist = boss_info(node)
		if twist and not boss then info.foot = twist.name .. ": " .. Roguelike.Curses.Text(twist, run.lifebar) end
		if boss then info.subtitle = boss.name .. (info.subtitle and (" " .. DOT .. " " .. info.subtitle) or "") end
	end
	-- songs and elites throw attacks, more often the harder they are
	local BossFight = Roguelike.BossFight
	if not node.boss and BossFight.Throws(node) and not Roguelike.RunState.SongsOnly(run) then
		-- what the player's curses do to it (Restless, Escalation)
		local kind = BossFight.KindOf(node)
		local tweaks = BossFight.Tweaks(player_of(run, pn))
		info.attackEvery = floor(BossFight.Spacing[kind] / tweaks.often + 0.5)
		local line = "Attacks about every " .. info.attackEvery .. " s"
		if tweaks.strong and (kind == "easy" or kind == "normal") then line = line .. ", strong ones" end
		if tweaks.chaser > 0 and (kind == "hard" or kind == "elite") then line = line .. ", 1 more from Storm Chaser" end
		-- final bosses stack attacks (BossFight.PairChance)
		if kind == "boss" and node.boss then
			local b = Roguelike.Curses.BossById[node.boss]
			if b and BossFight.CanPair(b.attacks) then
				line = line .. (b.pairAll and ", two at a time" or ", some two at once")
			end
		end
		info.foot = info.foot and (info.foot .. " " .. line .. ".") or (line .. ".")
	end
	-- events waiting on the next song or boss
	local player = player_of(run, pn)
	local Events = Roguelike.Events
	local extra = {}
	if Events.SongRate(player, node) > 1 and not Map.IsBoss(node) then
		extra[#extra + 1] = ("Speed Trap: %gx rate, +%d%% pay."):format(Events.SpeedRate, Events.SpeedPercent)
	end
	if player.bet and not Map.IsBoss(node) then
		extra[#extra + 1] = ("Bet: %d%% wins %d."):format(floor(player.bet.score * 100 + 0.5), player.bet.win)
	end
	if Events.ScoutFor(player, node) > 0 then
		extra[#extra + 1] = ("Boss Scout: %d fewer attack."):format(Events.ScoutFor(player, node))
	end
	for _, line in ipairs(extra) do info.foot = info.foot and (info.foot .. " " .. line) or line end
	-- the chance a clear curses the player (Hard songs and elites)
	local chance = not Roguelike.RunState.SongsOnly(run) and Roguelike.Curses.ChanceFor(node, Roguelike.Heat.Of(run)) or 0
	if chance > 0 then
		info.curseChance = floor(chance * 100 + 0.5)
		local line = info.curseChance .. "% chance a clear curses you"
		if Roguelike.Curses.Any(player_of(run, pn)) then line = line .. " (not while cursed)" end
		info.foot = info.foot and (info.foot .. " " .. line .. ".") or (line .. ".")
	end
	if not song then info.foot, info.footWarn = "The band has no song for this node.", true end
	return info
end

-- The boss card: the boss at the end of the stretch shown. {
--   heading = "BOSS · STAGE 6", name = "DJ Rewind",
--   line = "Final song · Tempo: song rate 1.1x." }
MapView.BossCard = function(run, stretch)
	local map = run.map
	local st = map.stretches[stretch]
	if not st then return nil end
	local node = map.nodes[st.boss]
	local boss, twist = boss_info(node)
	local final = Roguelike.Map.IsFinalBoss(map, node)
	local kind = node.kind == "miniboss" and "MINI BOSS" or "BOSS"
	local parts = { final and "Final song" or ("Meter " .. tostring(node.meter or "?")) }
	-- two twists (Endless): just their names, or the box overflows
	if twist and twist.combined then parts[#parts + 1] = "Twists: " .. twist.name
	elseif twist then parts[#parts + 1] = twist.name .. ": " .. Roguelike.Curses.Text(twist, run.lifebar) end
	-- final bosses stack attacks
	if boss and node.kind == "boss" and Roguelike.BossFight.CanPair(boss.attacks) then
		parts[#parts + 1] = boss.pairAll and "Attacks come two at a time." or "Some attacks come two at once."
	end
	-- a final boss's aura, all song
	local aura = boss and Roguelike.Curses.NodeAura(node, run.seed)
	if aura then parts[#parts + 1] = "Aura: " .. aura.name end
	-- Endless: later bosses grow
	if node.growth then parts[#parts + 1] = ("Grown x%d"):format(node.growth) end
	return {
		heading = kind .. " " .. DOT .. " STAGE " .. node.stage,
		name = boss and boss.name or (kind == "BOSS" and "Boss" or "Mini boss"),
		line = table.concat(parts, " " .. DOT .. " "),
	}
end

-- The curse line, or nil: "Curse: Hidden · 2 songs left".
MapView.CurseLine = function(run, pn)
	local player = player_of(run, pn)
	local parts = {}
	for _, c in ipairs(player.curses) do
		local def = Roguelike.Curses.Get(c.id)
		local left = (c.untilFinal and "until the final boss") or (c.untilBoss and "until the boss")
			or (c.songsLeft .. " song" .. (c.songsLeft == 1 and "" or "s") .. " left")
		parts[#parts + 1] = def.name .. " " .. DOT .. " " .. left
	end
	if #parts == 0 then return nil end
	return "Curse: " .. table.concat(parts, ", ")
end

-- The curse chip for the map and shop top bars, or nil:
-- { label = "CURSED", text = "Hidden · 2 left" } ("Tax · until boss";
-- "Hidden +1" when more than one is held).
MapView.CurseChip = function(run, pn)
	local player = player_of(run, pn)
	local c = player.curses[1]
	if not c then return nil end
	local name = Roguelike.Curses.Get(c.id).name
	local text
	if #player.curses > 1 then
		text = name .. " +" .. (#player.curses - 1)
	else
		text = name .. " " .. DOT .. " " .. ((c.untilFinal and "until final") or (c.untilBoss and "until boss") or (c.songsLeft .. " left"))
	end
	return { label = "CURSED", text = text }
end

-- A Gauge player's life for a top bar: { life = 73, max = 110 }, in
-- percent of the starting bar; nil on Battery.
MapView.Gauge = function(player)
	if player.lifebar ~= "gauge" then return nil end
	local life, max_life = Roguelike.RunState.GaugePercent(player)
	return { life = life, max = max_life }
end

-- The top bar: { title = "QUICK RUN", subtitle = "Stage 1 of 4 cleared ·
-- Battery · Level 1", hearts, maxHearts, coins, powerups = list of
-- { id, short, rarity }, slots, gauge = { life = 73, max = 110 } on Gauge
-- runs (percentages of the starting bar) }
MapView.TopBar = function(run, pn)
	local RunState = Roguelike.RunState
	local player = player_of(run, pn)
	local stages = RunState.Modes[run.mode].stages
	local cleared = 0
	for _, h in ipairs(player.history) do if h.cleared then cleared = cleared + 1 end end
	local powerups = {}
	for i, entry in ipairs(player.powerups) do
		local p = Roguelike.Powerups.Get(entry.id)
		powerups[i] = { id = p.id, short = Roguelike.Powerups.Short(p.id, entry.plus), rarity = p.rarity }
	end
	local songs_only = RunState.SongsOnly(run)
	-- the hearts or gauge beside it show the lifebar, so only Gauge's
	-- pressure is named (long song lists make this line long enough)
	local pressure = run.lifebar == "gauge"
		and ("Pressure " .. RunState.PressureName(RunState.GaugePressure(player).level)) or nil
	-- songs only: no levels, so the rules instead
	local last = songs_only and "Song Path"
		or ("Level %d (%d/%d XP)"):format(Roguelike.Levels.Level(player), player.xp or 0,
			Roguelike.Levels.Needed(Roguelike.Levels.Level(player)))
	local parts = { run.map.endless and ("Stage %d cleared"):format(cleared) or ("Stage %d of %d cleared"):format(cleared, stages) }
	if Roguelike.Heat.Of(run) > 0 then parts[#parts + 1] = Roguelike.Heat.Label(Roguelike.Heat.Of(run)) end
	if pressure then parts[#parts + 1] = pressure end
	parts[#parts + 1] = last
	return {
		title = run.daily and "DAILY RUN" or (((Roguelike.Setup and Roguelike.Setup.ModeNames[run.mode]) or run.mode):upper() .. " RUN"),
		-- Endless has no last stage
		subtitle = table.concat(parts, " " .. DOT .. " "),
		songsOnly = songs_only or nil,
		gauge = MapView.Gauge(player),
		hearts = RunState.Hearts(player),
		maxHearts = RunState.MaxHearts(player),
		coins = player.coins,
		powerups = powerups,
		slots = RunState.Slots(player),
		-- theme bonuses on: "IRON 2/3 · STORM 3/3", or nil
		build = Roguelike.Themes.BarText(player),
		curse = MapView.CurseChip(run, pn),
	}
end

-- -----------------------------------------------------------------------
-- the reward panel: { heading, sub (the line under it), choices = list
-- of { id, name, rarity, text, theme ("IRON 1 → 2: heals +1", power-ups
-- only), themeColor }, index (a card), skip = true when Skip is
-- selected, noSkip = true for a level up, which can't be skipped }

MapView.Reward = function(view, run, pn)
	local player = player_of(run, pn)
	local reward = Roguelike.Rewards.Current(player)
	if not reward then return nil end
	local choices = {}
	if reward.kind == "rest" then
		local hearts = Roguelike.RunState.HeartText(player.lifebar, Roguelike.Heat.RestHealFor(player))
		local texts = {
			RestHeal = { "Rest", "Heal " .. hearts .. ", up to your max." },
			RestLevel = { "Train", "Pick one level-up reward, without spending XP." },
		}
		for i, id in ipairs(reward.choices) do
			choices[i] = { id = id, name = texts[id][1], rarity = "rest", text = texts[id][2] }
		end
		return { heading = "REST STOP", sub = "Pick one.", choices = choices,
			index = min(view.rewardIndex, #choices), skip = false, noSkip = true }
	end
	if reward.kind == "event" then
		-- an event's cards; a power-up card keeps its rarity's colors
		for i, o in ipairs(reward.options) do
			choices[i] = { id = reward.choices[i], name = o.name, rarity = o.rarity or (o.id == "Leave" and "leave" or "event"),
				label = o.label, text = o.disabled and (o.text .. " " .. o.disabled) or o.text, disabled = o.disabled ~= nil }
			if o.powerup then
				local theme = Roguelike.Themes.Card(player, o.powerup)
				choices[i].theme, choices[i].themeColor = theme.line, theme.color
			end
		end
		local e = Roguelike.Events.Get(reward.event)
		return { heading = (reward.encounter and "ENCOUNTER: " or "EVENT: ") .. e.name:upper(), sub = e.flavor, choices = choices,
			index = min(view.rewardIndex, #choices), skip = false, noSkip = true }
	end
	if reward.kind == "level" then
		for i, id in ipairs(reward.choices) do
			local d = Roguelike.Levels.Describe(player, id)
			choices[i] = { id = id, name = d.name, rarity = "level", text = d.text }
		end
		local heading = reward.rest and "REST STOP: TRAINING" or ("LEVEL UP! LEVEL " .. reward.level)
		return { heading = heading, sub = "Pick one reward.", choices = choices,
			index = min(view.rewardIndex, #choices), skip = false, noSkip = true }
	end
	if view.swap then return nil end
	local headings = { elite = "ELITE REWARD", miniboss = "MINI BOSS REWARD", boss = "BOSS REWARD" }
	for i, id in ipairs(reward.choices) do
		local p = Roguelike.Powerups.Get(id)
		local theme = Roguelike.Themes.Card(player, id)
		choices[i] = { id = id, name = p.name, rarity = p.rarity, text = Roguelike.Powerups.Text(id, player.lifebar),
			theme = theme.line, themeColor = theme.color }
	end
	local skip = view.rewardIndex > #choices
	-- an event's gift (the Mystery Box) is left behind for nothing
	local heading = reward.heading or (reward.knockout and "KNOCKOUT REWARD") or headings[reward.kind] or "REWARD"
	local sub = reward.sub or ((reward.knockout and "Knocked out, so they're rare. " or "")
		.. "Pick one power-up, or skip it for " .. Roguelike.Payout.SkipReward .. " coins.")
	return { heading = heading, sub = sub,
		skipLabel = reward.noSkipCoins and "LEAVE IT" or nil,
		choices = choices, index = (not skip) and view.rewardIndex or nil, skip = skip }
end

-- Slots full: the power-ups the player could sell to make room for the
-- reward they picked. { heading, sub, items = list of { id, name, rarity,
-- price, warn }, index } or nil when not choosing.
MapView.Swap = function(view, run, pn)
	if not view.swap then return nil end
	local player = player_of(run, pn)
	local reward = Roguelike.Rewards.Current(player)
	if not reward then return nil end
	local wanted = Roguelike.Powerups.Get(reward.choices[view.swap.choice])
	local items = {}
	for i, entry in ipairs(player.powerups) do
		local p = Roguelike.Powerups.Get(entry.id)
		items[i] = { id = entry.id, name = Roguelike.Powerups.Name(entry.id, entry.plus), rarity = p.rarity, text = Roguelike.Powerups.Text(entry.id, player.lifebar, entry.plus),
			price = Roguelike.Powerups.SellValue(player, entry.id),
			-- selling it would switch a theme bonus off
			warn = Roguelike.Themes.SellWarning(player, entry.id) }
	end
	local index = max(1, min(#items, view.swap.index))
	local warn = items[index] and items[index].warn
	return { heading = "YOUR SLOTS ARE FULL",
		sub = "Sell one to make room for " .. wanted.name .. "." .. (warn and (" " .. warn) or ""),
		items = items, index = index }
end

-- -----------------------------------------------------------------------
-- input

-- view: what the screen remembers between presses.
-- pool: the run's song pool, for the Difficulty Dial and Reroll
-- From the run summary: look back over a finished run's map, starting on
-- the stretch it ended in.
MapView.StartViewing = function(view, run, pn)
	local player = player_of(run, pn)
	local here = player.position and run.map.nodes[player.position]
	view.viewing = true
	view.stretch = here and here.stretch or #run.map.stretches
	view.message = MapView.ViewLine(view, run)
end

-- "Stretch 2 of 3 · your path is marked", for the message line
MapView.ViewLine = function(view, run)
	return ("Stretch %d of %d \194\183 your path is marked"):format(view.stretch, #run.map.stretches)
end

MapView.New = function(run, pn, pool)
	local view = { index = 1, rewardIndex = 1, lastCard = 1, confirm = nil,
		message = nil, warn = false, timer = MapView.Seconds, pool = pool or {} }
	MapView.Refresh(view, run, pn)
	view.message = MapView.StartLine(run, pn)
	return view
end

-- A new run's first look at the map says what it starts with, once:
-- "You start with Grip: Dropped holds and rolls don't cost hearts." (names
-- only for more than one). nil afterwards, and on Song Path.
MapView.StartLine = function(run, pn)
	local player = player_of(run, pn)
	if player.startAnnounced or #player.history > 0 or #player.powerups == 0 then return nil end
	player.startAnnounced = true
	local Powerups = Roguelike.Powerups
	if #player.powerups == 1 then
		local id = player.powerups[1].id
		return "You start with " .. Powerups.Get(id).name .. ": " .. Powerups.Text(id, player.lifebar)
	end
	local names = {}
	for i, e in ipairs(player.powerups) do names[i] = Powerups.Get(e.id).name end
	return "You start with " .. table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names] .. "."
end

-- Call after the run changes: keeps the highlight on a choice, the
-- middle one when the choices are new.
MapView.Refresh = function(view, run, pn)
	local choices = MapView.Choices(run, pn)
	local key = table.concat(choices, ",")
	if key ~= view.choicesKey then
		view.choicesKey = key
		view.index = max(1, floor((#choices + 1) / 2))
		view.timer = MapView.Seconds
	end
	-- past the last choice sits the reroll card, when there is one
	view.index = max(1, min(view.index, #choices + (MapView.CanReroll(view, run, pn) and 1 or 0)))
	-- a new mode, or the next of several waiting rewards, starts fresh
	local mode = MapView.Mode(run, pn)
	local mode_key = mode
	if mode == "reward" then
		local player = player_of(run, pn)
		local reward = Roguelike.Rewards.Current(player)
		mode_key = mode .. #player.rewards .. ":" .. table.concat(reward.choices, ",")
	end
	if mode_key ~= view.modeKey then
		view.modeKey = mode_key
		view.rewardIndex, view.lastCard = 1, 1
		view.swap = nil
		view.timer = MapView.Seconds
	end
end

MapView.Highlighted = function(view, run, pn)
	return MapView.Choices(run, pn)[view.index]
end

-- -----------------------------------------------------------------------
-- songs only: the reroll card, after the song choices. Start twice swaps
-- every song offered for another at the same meter, once per run (see
-- Run.RerollChoices).

-- True while the map offers the reroll card.
MapView.CanReroll = function(view, run, pn)
	if MapView.Mode(run, pn) ~= "map" or view.prep or MapView.PendingReplay(run, pn) then return false end
	return Roguelike.Run.RerollsLeft(run, pn) > 0 and #MapView.Choices(run, pn) > 0
end

-- What the card shows, or nil when there's none:
--   { left, selected, confirm, title, line }
MapView.RerollCard = function(view, run, pn)
	if not MapView.CanReroll(view, run, pn) then return nil end
	local n = #MapView.Choices(run, pn)
	local selected = view.index == n + 1
	local confirm = selected and view.confirm == "reroll"
	local left = Roguelike.Run.RerollsLeft(run, pn)
	return {
		left = left, selected = selected, confirm = confirm,
		title = "REROLL SONGS \194\183 " .. left .. " left",
		line = confirm and "Press Start again to reroll"
			or (n == 1 and "A new song at the same meter" or "New songs at the same meters"),
	}
end

-- What the song panel shows while the card is highlighted.
MapView.RerollInfo = function(run, pn)
	local n = #MapView.Choices(run, pn)
	return {
		heading = "REROLL", color = "gold",
		title = "Reroll songs",
		subtitle = "Once per run",
		foot = ("Swaps the %s offered for %s at the same %s and Easy, Normal or Hard, from your folders. "
			.. "The stages and their levels stay; only the songs change."):format(
			n == 1 and "song" or (n .. " songs"), n == 1 and "another" or "others", n == 1 and "meter" or "meters"),
	}
end

local say = function(view, text, warn)
	view.message, view.warn = text, warn or false
end

-- -----------------------------------------------------------------------
-- before a song: a panel to arm power-ups for the chosen song, then play.
-- It opens only when the player holds one of these; otherwise Start plays
-- straight away. Nothing is committed until Play: Back puts it all away.

MapView.PrepIds = { MineSweeper = true, DifficultyDial = true, Reroll = true }

local prep_ids = function(run, pn)
	local out = {}
	for _, entry in ipairs(player_of(run, pn).powerups) do
		-- Mine Sweeper+ is always on: nothing to arm
		if MapView.PrepIds[entry.id] and not (entry.id == "MineSweeper" and entry.plus) then out[#out + 1] = entry.id end
	end
	-- Tinker 2's free swap sits after the power-ups
	if Roguelike.Themes.FreeSwaps(player_of(run, pn)) > 0 then out[#out + 1] = "Swap" end
	return out
end

-- what a song swap's pick rows say about a song
local song_note = function(song)
	local parts = { "Meter " .. tostring(song.meter) }
	if song.artist and song.artist ~= "" then parts[#parts + 1] = song.artist end
	if song.pack and song.pack ~= "" then parts[#parts + 1] = song.pack end
	return table.concat(parts, " " .. DOT .. " ")
end

local DIAL_TEXT = { up = "One chart up (+50% pay)", down = "One chart down" }

-- The panel's rows, top to bottom; the last is Play. Each row:
--   { id, name, state, note, on (armed or used), dim (can't be used now) }
MapView.PrepRows = function(view, run, pn)
	local Powerups, Run = Roguelike.Powerups, Roguelike.Run
	local prep = view.prep
	if not prep then return {} end
	local player = player_of(run, pn)
	-- Tinker 3: a swap offers 2 songs; pick one, or keep the song
	if prep.pick then
		local rows = {}
		for i, song in ipairs(prep.pick.songs) do
			rows[i] = { id = "pick", pick = i, name = "Take", state = song.title, note = song_note(song), on = false, dim = false }
		end
		local now = Run.Song(run, pn, prep.node)
		rows[#rows + 1] = { id = "keep", name = "Keep", state = now and now.title or "",
			note = "Keep this song. The swap isn't used.", on = false, dim = false }
		return rows
	end
	local can_change = Run.CanChangeSong(run, prep.node)
	local rows = {}
	for _, id in ipairs(prep_ids(run, pn)) do
		local row
		if id == "Swap" then
			row = { id = id, name = "Free swap", on = false, dim = false,
				note = "TINKER 2: a different song at the same meter. One per stretch." }
		else
			local p = Powerups.Get(id)
			local plus = Powerups.IsPlus(player, id)
			row = { id = id, name = Powerups.Name(id, plus), note = Powerups.Text(id, player.lifebar, plus), on = false, dim = false }
		end
		if id == "Swap" and Run.SwapsLeft(run, pn) < 1 then
			row.state, row.dim = "Recharging", true
			row.note = "Used this stretch. Ready again after the next boss."
		elseif id ~= "Reroll" and id ~= "Swap" and player.spent[id] then
			row.state, row.dim = "Recharging", true
			row.note = "Used this stretch. Ready again after the next boss."
		elseif (id == "DifficultyDial" or id == "Reroll" or id == "Swap") and not can_change then
			row.state, row.dim = "Not on bosses", true
			row.note = "A boss song can't be swapped or dialed."
		elseif id == "DifficultyDial" then
			local dir = player.armed.DifficultyDial
			row.state, row.on = dir and DIAL_TEXT[dir] or "Off", dir ~= nil
			row.note = "Start: off, one chart down, one chart up."
		elseif id == "Reroll" or id == "Swap" then
			row.state = prep.confirm == id and "Press Start again" or "Swap this song"
			if id == "Reroll" then
				-- Reroll+: two uses
				local uses = 1
				for _, e in ipairs(player.powerups) do
					if e.id == "Reroll" and e.plus then uses = Powerups.Plus.rerollUses - (e.uses or 0) end
				end
				row.note = (uses > 1 and "Twice" or "Once") .. ": a different song at the same meter."
			end
			if Roguelike.Themes.SwapChoices(player) > 1 then row.note = row.note .. " TINKER 3: pick from 2." end
		else
			row.on = player.armed[id] == true
			row.state = row.on and "Armed" or "Off"
		end
		rows[#rows + 1] = row
	end
	local song = Run.Song(run, pn, prep.node)
	rows[#rows + 1] = { id = "play", name = "Play", state = song and song.title or "",
		note = song and ("Meter " .. song.meter) or nil, on = false, dim = false }
	return rows
end

local open_prep = function(view, run, pn, id)
	view.prep = { node = id, confirm = nil }
	view.prep.index = #MapView.PrepRows(view, run, pn)
	view.timer = MapView.Seconds
	say(view, nil)
end

local close_prep = function(view, run, pn)
	Roguelike.Run.Disarm(run, pn)
	view.prep = nil
end

local prep_play = function(view, run, pn)
	local Run = Roguelike.Run
	local id = view.prep.node
	view.prep = nil
	local node, reason = Run.Go(run, pn, id)
	if not node then
		Run.Disarm(run, pn)
		say(view, "You can't go there (" .. tostring(reason) .. ").", true)
		return nil
	end
	MapView.Refresh(view, run, pn)
	return { go = "play" }
end

local prep_input = function(view, run, pn, button)
	local Run, Powerups = Roguelike.Run, Roguelike.Powerups
	local prep = view.prep
	local rows = MapView.PrepRows(view, run, pn)
	if button == "Back" then
		if prep.pick then
			prep.pick = nil
			prep.index = #MapView.PrepRows(view, run, pn)
			say(view, "Kept the song.")
			return nil
		end
		close_prep(view, run, pn)
		say(view, "Power-ups put away.")
		return nil
	end
	if button == "Up" or button == "Left" or button == "Down" or button == "Right" then
		local d = (button == "Up" or button == "Left") and -1 or 1
		prep.index = max(1, min(#rows, prep.index + d))
		prep.confirm = nil
		say(view, nil)
		return nil
	end
	if button ~= "Start" then return nil end

	local row = rows[prep.index]
	if row.id == "play" then return prep_play(view, run, pn) end
	if row.id == "keep" then
		prep.pick = nil
		prep.index = #MapView.PrepRows(view, run, pn)
		say(view, "Kept the song.")
		return nil
	end
	if row.id == "pick" then
		local pick = prep.pick
		local song = Run.TakeSwap(run, pn, prep.node, pick.songs[row.pick], pick.source)
		prep.pick = nil
		prep.index = #MapView.PrepRows(view, run, pn)
		say(view, "Swapped in " .. song.title .. ".")
		view.sound = "reroll"
		return { go = "save" }
	end
	if row.dim then
		say(view, row.note, true)
		return nil
	end
	local player = player_of(run, pn)
	if row.id == "Reroll" or row.id == "Swap" then
		if prep.confirm ~= row.id then
			prep.confirm = row.id
			say(view, row.id == "Reroll" and "Press Start again to swap this song. Reroll is used up."
				or "Press Start again to swap this song. The free swap is back after the next boss.")
			return nil
		end
		prep.confirm = nil
		local options, reason = Run.SwapOptions(run, pn, view.pool, prep.node, row.id)
		if not options then
			say(view, "No other song at this meter to swap in (" .. tostring(reason) .. ").", true)
			return nil
		end
		if #options > 1 then
			-- Tinker 3: choose; nothing is used until a song is taken
			prep.pick = { source = row.id, songs = options }
			prep.index = 1
			say(view, "Pick a song, or keep this one.")
			return nil
		end
		local song = Run.TakeSwap(run, pn, prep.node, options[1], row.id)
		-- the row is gone or recharging; stay on Play
		prep.index = #MapView.PrepRows(view, run, pn)
		say(view, "Swapped in " .. song.title .. ".")
		view.sound = "reroll"
		return { go = "save" }
	elseif row.id == "DifficultyDial" then
		local now = player.armed.DifficultyDial
		local nxt = (now == nil and "down") or (now == "down" and "up") or false
		local song, reason = Run.SetDial(run, pn, view.pool, prep.node, nxt)
		if nxt and not song then
			-- no chart that way: try the other direction before turning it off
			if nxt == "down" then
				song = Run.SetDial(run, pn, view.pool, prep.node, "up")
				if song then say(view, "No chart one meter down; dialed up instead.") return nil end
			end
			Run.SetDial(run, pn, view.pool, prep.node, false)
			say(view, "No chart one meter " .. nxt .. (reason == "no chart" and "." or (" (" .. tostring(reason) .. ").")), true)
			return nil
		end
		say(view, song and ("Dialed to " .. song.title .. ", meter " .. song.meter .. ".") or "Difficulty Dial off.")
		return nil
	else
		local on = not player.armed[row.id]
		local ok, reason = Powerups.Arm(player, row.id, on)
		if not ok then say(view, tostring(reason), true) return nil end
		say(view, row.name .. (on and " armed." or " off."))
		return nil
	end
end

-- quick: skip the before-the-song panel (the timer ran out)
local choose = function(view, run, pn, quick)
	local Run, Map = Roguelike.Run, Roguelike.Map
	local id = MapView.Highlighted(view, run, pn)
	if not id then return nil end
	if MapView.PendingReplay(run, pn) then return { go = "play" } end
	local target = Map.Node(run.map, id)
	if not quick and target and Map.IsSong(target) and #prep_ids(run, pn) > 0 then
		open_prep(view, run, pn, id)
		return nil
	end

	local node, reason = Run.Go(run, pn, id)
	if not node then
		say(view, "You can't go there (" .. tostring(reason) .. ").", true)
		return nil
	end
	MapView.Refresh(view, run, pn)
	if Map.IsSong(node) then return { go = "play" } end
	if node.kind == "shop" then
		-- opened here, so a save-and-quit before the shop screen still
		-- comes back to it
		Roguelike.Shop.Open(run, pn, node.id)
		return { go = "shop" }
	end
	return { go = "save" }
end

-- Start on the reroll card: the first asks, the second rerolls.
local reroll = function(view, run, pn)
	if view.confirm ~= "reroll" then
		view.confirm = "reroll"
		say(view, "Press Start again to reroll every song offered. You get one per run.")
		return nil
	end
	view.confirm = nil
	local out, reason = Roguelike.Run.RerollChoices(run, pn, view.pool)
	if not out then
		say(view, reason == "no song" and "There are no other songs at these meters to reroll to."
			or "You can't reroll now.", true)
		return nil
	end
	local changed = 0
	for _, r in ipairs(out) do if r.song then changed = changed + 1 end end
	local choices = MapView.Choices(run, pn)
	view.index = max(1, floor((#choices + 1) / 2))
	say(view, changed == #out and ("Rerolled: " .. changed .. (changed == 1 and " new song." or " new songs."))
		or ("Rerolled " .. changed .. " of " .. #out .. " songs; the rest have no other song at their meter."))
	view.sound = "reroll"
	MapView.Refresh(view, run, pn)
	return { go = "save" }
end

local skip_reward = function(view, run, pn)
	view.swap = nil
	local reward = Roguelike.Rewards.Current(player_of(run, pn))
	Roguelike.Rewards.Skip(run, pn)
	if reward and reward.noSkipCoins then
		say(view, "You leave it behind.")
		view.sound = "select"
	else
		say(view, "Skipped: +" .. Roguelike.Payout.SkipReward .. " coins.")
		view.sound = "buy"
	end
	MapView.Refresh(view, run, pn)
	return { go = "save" }
end

-- Slots full: Left and Right pick a power-up to sell, Start sells it and
-- takes the reward, Back goes back to the cards.
local swap_input = function(view, run, pn, button)
	local Rewards = Roguelike.Rewards
	local player = player_of(run, pn)
	local n = #player.powerups
	if button == "Left" or button == "Right" then
		view.swap.index = max(1, min(n, view.swap.index + (button == "Left" and -1 or 1)))
		say(view, nil)
	elseif button == "Back" then
		view.swap = nil
		say(view, nil)
	elseif button == "Start" then
		local sell = player.powerups[view.swap.index].id
		local choice = view.swap.choice
		local reward = Rewards.Current(player)
		local name = Roguelike.Powerups.Get(reward.choices[choice]).name
		local sold = Roguelike.Powerups.Get(sell).name
		local ok, refund = Rewards.Take(run, pn, choice, sell)
		view.swap = nil
		if not ok then
			-- an event's price can still be out of reach after selling
			say(view, refund == "coins" and "Not enough coins, even after selling." or nil, refund == "coins")
			return nil
		end
		say(view, ("Sold %s for %d coins and took %s."):format(sold, refund or 0, name))
		view.sound = "powerup"
		MapView.Refresh(view, run, pn)
		return { go = "save" }
	end
	return nil
end

-- The cards are 1..n; n + 1 is Skip, under them.
local reward_input = function(view, run, pn, button)
	local Rewards = Roguelike.Rewards
	if view.swap then return swap_input(view, run, pn, button) end
	local reward = Rewards.Current(player_of(run, pn))
	local n = #reward.choices
	local on_skip = view.rewardIndex > n
	-- level ups, rest stops and events have no Skip
	local level = reward.kind == "level" or reward.kind == "rest"
	if (level or reward.kind == "event") and (button == "Down" or button == "Up") then return nil end
	if button == "Left" or button == "Right" then
		if on_skip then return nil end
		local d = button == "Left" and -1 or 1
		view.rewardIndex = max(1, min(n, view.rewardIndex + d))
		view.lastCard = view.rewardIndex
		say(view, nil)
	elseif button == "Down" then
		if not on_skip then view.lastCard = view.rewardIndex end
		view.rewardIndex = n + 1
		say(view, nil)
	elseif button == "Up" then
		view.rewardIndex = max(1, min(n, view.lastCard or 1))
		say(view, nil)
	elseif button == "Start" then
		if on_skip then return skip_reward(view, run, pn) end
		local id = reward.choices[view.rewardIndex]
		if reward.kind == "event" then
			local o = reward.options[view.rewardIndex]
			local ok, a, line = Rewards.Take(run, pn, view.rewardIndex)
			if not ok then
				if a == "full" then
					view.swap = { choice = view.rewardIndex, index = 1 }
					say(view, nil)
					return nil
				end
				local why = { held = "You already have that.", coins = "Not enough coins." }
				say(view, why[a] or a, true)
				view.sound = "deny"
				return nil
			end
			view.rewardIndex = 1
			say(view, line)
			view.sound = (o.powerup and "powerup") or (o.curse and "curse") or ((o.price or o.stake) and "buy")
				or (o.id == "Stretch" and "heal") or "select"
			MapView.Refresh(view, run, pn)
			return { go = "save" }
		end
		if reward.kind == "rest" then
			Rewards.Take(run, pn, view.rewardIndex)
			view.rewardIndex = 1
			if id == "RestHeal" then
				say(view, "You rest and heal " .. Roguelike.RunState.HeartText(player_of(run, pn).lifebar, Roguelike.Heat.RestHealFor(player_of(run, pn))) .. ".")
				view.sound = "heal"
			else
				say(view, "Pick a level-up reward.")
				view.sound = "select"
			end
			MapView.Refresh(view, run, pn)
			return { go = "save" }
		end
		if level then
			local name = Roguelike.Levels.Describe(player_of(run, pn), id).name
			Rewards.Take(run, pn, view.rewardIndex)
			say(view, (reward.rest and "Training: " or ("Level " .. reward.level .. ": ")) .. name .. ".")
			view.sound = "powerup"
			MapView.Refresh(view, run, pn)
			return { go = "save" }
		end
		local name = Roguelike.Powerups.Get(id).name
		local ok, reason = Rewards.Take(run, pn, view.rewardIndex)
		if not ok then
			if reason == "full" then
				-- choose a power-up to sell for it
				view.swap = { choice = view.rewardIndex, index = 1 }
				say(view, nil)
				return nil
			end
			say(view, "You already have " .. name .. ".", true)
			return nil
		end
		say(view, "You took " .. name .. ".")
		view.sound = "powerup"
		MapView.Refresh(view, run, pn)
		return { go = "save" }
	end
	return nil
end

-- button: "Up", "Down", "Left", "Right", "Start" or "Back"
MapView.Input = function(view, run, pn, button)
	local mode = MapView.Mode(run, pn)

	if mode == "over" then
		if button == "Start" or button == "Back" then return { go = "end" } end
		-- looking back over the map: Left and Right turn the stretches
		if view.viewing and (button == "Left" or button == "Right") then
			local n = #run.map.stretches
			local to = math.max(1, math.min(n, view.stretch + (button == "Left" and -1 or 1)))
			if to ~= view.stretch then
				view.stretch = to
				view.sound = "move"
			end
			view.message = MapView.ViewLine(view, run)
		end
		return nil
	end
	if mode == "shop" then return { go = "shop" } end
	if view.prep and mode == "map" then return prep_input(view, run, pn, button) end
	-- Back while choosing what to sell goes back to the reward cards
	if mode == "reward" and view.swap then return swap_input(view, run, pn, button) end

	if button == "Back" then
		if view.confirm == "quit" then
			view.confirm = nil
			return { go = "quit" }
		end
		view.confirm = "quit"
		say(view, "Press Back again to save and quit.")
		return nil
	end
	if view.confirm == "quit" then view.confirm = nil; say(view, nil) end

	if mode == "reward" then return reward_input(view, run, pn, button) end

	local choices = MapView.Choices(run, pn)
	local card = MapView.CanReroll(view, run, pn)
	if button == "Left" or button == "Right" or button == "Up" or button == "Down" then
		local d = (button == "Left" or button == "Up") and -1 or 1
		view.index = max(1, min(#choices + (card and 1 or 0), view.index + d))
		if view.confirm == "reroll" then view.confirm = nil end
		say(view, nil)
	elseif button == "Start" and card and view.index == #choices + 1 then
		return reroll(view, run, pn)
	elseif button == "Start" then
		return choose(view, run, pn)
	end
	return nil
end

-- -----------------------------------------------------------------------
-- dev shortcut: credit the highlighted song as cleared without playing it
-- (the screen offers it only in a dev copy; see the map screen)

-- The result a dev clear gives: 96%, a Full Combo, no hearts lost.
MapView.DevResult = function(run, pn)
	return {
		score = 0.96, counts = { W1 = 400, W2 = 100, W3 = 20 },
		maxCombo = 520, endCombo = 520,
		life = player_of(run, pn).life, failed = false,
	}
end

-- Moves to the highlighted song and finishes it with MapView.DevResult.
-- Returns { go = "save" } and says what happened, or nil if no song is
-- highlighted.
MapView.DevFinish = function(view, run, pn)
	if MapView.Mode(run, pn) ~= "map" then return nil end
	local Run, Map, RunState = Roguelike.Run, Roguelike.Map, Roguelike.RunState
	local id = view.prep and view.prep.node or MapView.Highlighted(view, run, pn)
	view.prep = nil
	local node = id and Map.Node(run.map, id)
	if not (node and Map.IsSong(node)) then
		say(view, "Dev: highlight a song to clear it.", true)
		return nil
	end
	if not MapView.PendingReplay(run, pn) then
		local ok, reason = Run.Go(run, pn, id)
		if not ok then
			say(view, "Dev: can't go there (" .. tostring(reason) .. ").", true)
			return nil
		end
	end
	local player = player_of(run, pn)
	RunState.StartSong(player)
	local song = Run.Song(run, pn)
	local report = Run.SongFinished(run, pn, MapView.DevResult(run, pn))
	MapView.Refresh(view, run, pn)
	local coins = (report.payout and report.payout.coins or 0) + (report.interest or 0)
	say(view, "Dev: cleared " .. tostring(song and song.title or "the song") .. " " .. DOT .. " +" .. coins .. " coins.")
	return { go = "save" }
end

-- Count the timer down. When it runs out the map takes the highlighted
-- path and a waiting reward is skipped. Returns an action like Input.
MapView.Tick = function(view, run, pn, seconds)
	local mode = MapView.Mode(run, pn)
	if mode == "over" or mode == "shop" then return nil end
	view.timer = view.timer - seconds
	if view.timer > 0 then return nil end
	view.timer = MapView.Seconds
	view.confirm = nil
	if mode == "reward" then
		-- a level up can't be skipped: out of time, take the highlighted one
		local reward = Roguelike.Rewards.Current(player_of(run, pn))
		if reward.kind == "level" or reward.kind == "rest" then
			view.rewardIndex = max(1, min(#reward.choices, view.rewardIndex))
			return reward_input(view, run, pn, "Start")
		end
		-- an event: leave, or (Practice Room) take the first choice
		if reward.kind == "event" then
			view.swap = nil
			view.rewardIndex = 1
			for i, o in ipairs(reward.options) do if o.id == "Leave" or o.id == "WalkAway" then view.rewardIndex = i end end
			return reward_input(view, run, pn, "Start")
		end
		return skip_reward(view, run, pn)
	end
	-- out of time before a song: play it with whatever is armed
	if view.prep then return prep_play(view, run, pn) end
	-- out of time on the reroll card: play the middle song, not reroll
	local n = #MapView.Choices(run, pn)
	if view.index > n then view.index = max(1, floor((n + 1) / 2)) end
	return choose(view, run, pn, true)
end

-- -----------------------------------------------------------------------
-- after a song is chosen: as on Simply Love's song wheel, a moment to
-- press Start again for the options screen before the song. The screen
-- opens it when an action says { go = "play" }, and plays the song when
-- it says { go = "song" }.

MapView.OptionsSeconds = 1.5

MapView.OpenOptionsWindow = function(view)
	view.starting = MapView.OptionsSeconds
	view.confirm = nil
	say(view, nil)
end

-- Seconds left in the moment, or nil when it isn't open.
MapView.OptionsWindow = function(view)
	return view.starting
end

-- While it's open, Start returns { go = "options" }; other buttons do
-- nothing.
MapView.OptionsInput = function(view, button)
	if not view.starting then return nil end
	if button == "Start" then
		view.starting = nil
		return { go = "options" }
	end
	return nil
end

-- While it's open: { go = "song" } once the moment is over, else nil.
MapView.OptionsTick = function(view, seconds)
	if not view.starting then return nil end
	view.starting = view.starting - seconds
	if view.starting > 0 then return nil end
	view.starting = nil
	return { go = "song" }
end

Roguelike.MapView = MapView
return MapView
