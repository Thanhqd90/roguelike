-- -----------------------------------------------------------------------
-- Roguelike: the run, start to finish
--
-- Ties the other modules together, in the order a run happens:
--
--   Run.New          make the run and its map
--   Run.Choices      where the player can go next
--   Run.Go           move to a node (opens the shop at a shop node)
--   Run.Visibility   what the map shows for a node (Scout sees further)
--   Run.Song         the song to play at the current node
--   Run.SongMods     what the engine changes for that song
--   Run.UseReroll    Reroll: swap that song for another at the same meter
--   Run.SongFinished apply a finished song: life, payout, heals, bosses,
--                    rewards, curses, history
--   Run.Rest         heal 4 hearts at a rest stop
--   Run.Resume       continue a saved run (an interrupted song costs 2 hearts)
--   Run.Summary      totals for the run summary screen
--
-- Screens call these and nothing else changes the run, so every change goes
-- through code that's tested here.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Run = {}

local min, max = math.min, math.max

local get = function(run, pn) return Roguelike.RunState.GetPlayer(run, pn) end

-- -----------------------------------------------------------------------
-- Make a run. Takes everything RunState.New takes, plus:
--   options.songs         the song pool, one record per chart: { id, group,
--                         meter, title, artist, pack, bpm, stream, length }
--                         (charts of one song share group; see Map.SongKey)
--   options.powerupPool   ids of the power-ups this run can offer;
--                         default all of version 1
--   options.elites        true once elites are unlocked
--   options.bosses        boss character ids; default the version 1 three

Run.New = function(options)
	local RunState, Powerups = Roguelike.RunState, Roguelike.Powerups
	local run = RunState.New(options)

	run.powerupPool = {}
	if options.powerupPool then
		for i, id in ipairs(options.powerupPool) do
			Powerups.Get(id)
			run.powerupPool[i] = id
		end
	else
		for i, p in ipairs(Powerups.List) do run.powerupPool[i] = p.id end
	end

	run.map = Roguelike.Map.Generate({
		seed = run.seed,
		mode = run.mode,
		band = run.band,
		songs = options.songs or {},
		elites = options.elites,
		bosses = options.bosses or Roguelike.Curses.BossIds,
	})

	-- Quick starts with one common power-up, so a build still forms
	if run.mode == "quick" then
		for pn, player in pairs(run.players) do
			local id = Roguelike.Rewards.Draw(run, pn, "start", "run", 1)[1]
			if id then Powerups.Gain(player, id, 0) end
		end
	end

	return run
end

-- -----------------------------------------------------------------------
-- moving on the map

Run.Choices = function(run, pn)
	return Roguelike.Map.Next(run.map, get(run, pn).position)
end

Run.Node = function(run, pn)
	local player = get(run, pn)
	return player.position and Roguelike.Map.Node(run.map, player.position) or nil
end

-- Move to one of the next nodes. Returns the node, or nil and a reason:
-- "not next", "reward waiting", "run over".
Run.Go = function(run, pn, id)
	local player = get(run, pn)
	if player.outcome then return nil, "run over" end
	if #player.rewards > 0 then return nil, "reward waiting" end
	local ok = false
	for _, next_id in ipairs(Run.Choices(run, pn)) do
		if next_id == id then ok = true end
	end
	if not ok then return nil, "not next" end

	Roguelike.Shop.Close(run, pn)
	player.position = id
	local node = Roguelike.Map.Node(run.map, id)
	if node.kind == "shop" then Roguelike.Shop.Open(run, pn, id) end
	return node
end

-- What the map shows this player for a node (see Map.Visibility).
Run.Visibility = function(run, pn, id)
	local player = get(run, pn)
	return Roguelike.Map.Visibility(run.map, player.position, id,
		Roguelike.RunState.HasPowerup(player, "Scout"))
end

-- Everything the engine has to change for the next song, from armed
-- power-ups and curses together:
--   noMines, hidden, sudden, drunk, shuffle: booleans
--   rate:        song rate (1 normally)
--   chartOffset: -1, 0 or +1 charts from the node's chart
-- and on a boss song, from its twist:
--   twist:              the twist's id
--   hiddenFinalSeconds: Hidden for this many seconds at the end (Blackout)
--   noRefill:           no healing during the song (Drain)
Run.SongMods = function(run, pn)
	local player = get(run, pn)
	local mods = Roguelike.Powerups.SongMods(player)
	local curse = Roguelike.Curses.SongMods(player)
	mods.hidden = mods.hidden or curse.hidden
	mods.drunk = curse.drunk
	mods.shuffle = curse.shuffle

	local node = Run.Node(run, pn)
	local twist = node and Roguelike.Map.IsBoss(node) and Roguelike.Curses.TwistFor(node.boss)
	if twist then
		mods.twist = twist.id
		mods.rate = mods.rate * (twist.rate or 1)
		mods.hiddenFinalSeconds = twist.hiddenFinalSeconds
		mods.noRefill = twist.noRefill or false
	end
	return mods
end

-- The song at the current node (after any Reroll), or nil.
Run.Song = function(run, pn)
	local player = get(run, pn)
	local node = Run.Node(run, pn)
	if not (node and Roguelike.Map.IsSong(node)) then return nil end
	return player.songOverrides[node.id] or node.song
end

-- Reroll (once): swap the current node's song for another at the same
-- meter that isn't anywhere on the map. Returns the new song, or nil and a
-- reason: "not held", "not a song", "no song".
Run.UseReroll = function(run, pn, pool)
	local RunState, Map = Roguelike.RunState, Roguelike.Map
	local player = get(run, pn)
	if not RunState.HasPowerup(player, "Reroll") then return nil, "not held" end
	local node = Run.Node(run, pn)
	if not (node and Map.IsSong(node)) then return nil, "not a song" end

	local used = {}
	for _, n in pairs(run.map.nodes) do
		if n.song then used[Map.SongKey(n.song)] = true end
	end
	for _, song in pairs(player.songOverrides) do used[Map.SongKey(song)] = true end

	local current = Run.Song(run, pn)
	local meter = current and current.meter or node.meter
	local exact = {}
	for _, song in ipairs(pool) do
		if song.meter == meter then exact[#exact + 1] = song end
	end
	table.sort(exact, function(a, b) return tostring(a.id) < tostring(b.id) end)

	local stream = RunState.Stream(run, pn, "map", "reroll/" .. node.id)
	local song = Map.PickSong(stream, exact, meter, used)
	if not song or song.meter ~= meter then return nil, "no song" end
	player.songOverrides[node.id] = song
	Roguelike.Powerups.UseUp(player, "Reroll")
	return song
end

-- -----------------------------------------------------------------------
-- After a song.
--
--   result.score     0 to 1
--   result.counts    judgment counts, { W1=, W2=, ..., Miss=, HitMine= }
--   result.maxCombo, result.endCombo
--   result.life      life units left when the song ended, from the engine
--   result.failed    true if the player failed
--   result.meter     meter of the chart actually played (Difficulty Dial);
--                    default the node's
--
-- Returns a report for the results screen:
--   node, plate, cleared, payout (see Payout.Calculate, or nil),
--   interest, lost and healed (life units), fired { id, text },
--   levelUp, replay (Phoenix), outcome ("won", "lost" or nil)

Run.SongFinished = function(run, pn, result)
	local RunState, Payout, Powerups, Map = Roguelike.RunState, Roguelike.Payout, Roguelike.Powerups, Roguelike.Map
	local player = get(run, pn)
	local node = Run.Node(run, pn)
	assert(node and Map.IsSong(node), "Run.SongFinished: the player isn't on a song node")
	local song = Run.Song(run, pn)

	RunState.FinishSong(player)
	local before = player.life
	player.life = max(0, min(player.maxLife, result.life))

	local plate = Payout.PlateFromCounts(result.counts or {})
	local cleared = not result.failed and player.life > 0
	local report = {
		node = node.id, plate = plate, cleared = cleared,
		lost = max(0, before - player.life), healed = 0, interest = 0, fired = {},
	}
	local record = {
		stage = node.stage, node = node.id, kind = node.kind, boss = node.boss,
		song = song and song.id, title = song and song.title,
		meter = result.meter or node.meter, score = result.score, plate = plate,
		cleared = cleared, lost = report.lost, healed = 0, coins = 0,
	}
	player.history[#player.history + 1] = record

	if not cleared then
		if RunState.HasPowerup(player, "Phoenix") then
			-- the song is played again at a few hearts
			Powerups.UseUp(player, "Phoenix")
			local hearts = RunState.HeartAmounts.phoenix
			local per = RunState.Lifebars[player.lifebar].perHeart
			player.life = min(hearts * per, player.maxLife)
			report.replay = true
			report.fired[1] = { id = "Phoenix", text = "Phoenix: replay at " .. hearts .. " hearts" }
			record.replayed = true
			return report
		end
		player.outcome = "lost"
		report.outcome = "lost"
		return report
	end

	-- payout
	local mods = Powerups.ForPayout(player, {
		score = result.score, plate = plate, endCombo = result.endCombo, cleared = true,
	})
	local band_floor = RunState.Band(run, player)
	report.payout = Payout.Calculate({
		score = result.score,
		plate = mods.plate,
		meter = result.meter or node.meter,
		bandFloor = band_floor,
		lifebar = player.lifebar,
		minBase = mods.minBase,
		multipliers = mods.multipliers,
	})
	for _, id in ipairs(mods.usedUp) do Powerups.UseUp(player, id) end
	for _, f in ipairs(mods.fired) do report.fired[#report.fired + 1] = f end
	RunState.AddCoins(player, report.payout.coins)

	-- heals
	local hearts, healers = Powerups.HealsAfterSong(player, { plate = plate, maxCombo = result.maxCombo })
	report.healed = RunState.Heal(player, hearts)
	for _, f in ipairs(healers) do report.fired[#report.fired + 1] = f end

	-- interest, on what's saved after the payout
	if RunState.HasPowerup(player, "Interest") then
		report.interest = Payout.Interest(player.coins)
		RunState.AddCoins(player, report.interest)
		report.fired[#report.fired + 1] = { id = "Interest", text = "Interest: +" .. report.interest }
	end

	-- armed power-ups are spent for the rest of the stretch...
	for id, choice in pairs(player.armed) do
		if choice then player.spent[id] = true end
	end

	-- bosses and elites
	local is_boss = Map.IsBoss(node)
	if is_boss then
		-- ...and recharge after each boss
		player.spent = {}
		player.bossesBeaten = player.bossesBeaten + 1
		report.levelUp = RunState.LevelUp(player)
		if Map.IsFinalBoss(run.map, node) then
			player.outcome = "won"
			report.outcome = "won"
		else
			Roguelike.Rewards.Offer(run, pn, node.kind == "boss" and "boss" or "miniboss", node.id)
		end
	elseif node.kind == "elite" then
		player.eliteRareBoost = true
		Roguelike.Rewards.Offer(run, pn, "elite", node.id)
	end
	if player.armed.Blindfold and not report.outcome then
		Roguelike.Rewards.Offer(run, pn, "blindfold", node.id)
	end

	report.cursesEnded = Roguelike.Curses.Tick(player, is_boss)
	player.armed = {}

	local coins = report.payout.coins + report.interest
	player.coinsEarned = player.coinsEarned + coins
	record.healed, record.coins = report.healed, coins
	return report
end

-- -----------------------------------------------------------------------
-- rest stops and continuing

-- Heal 4 hearts, once per rest stop. Returns the life units healed, or nil
-- and a reason: "not a rest stop", "already rested".
Run.Rest = function(run, pn)
	local player = get(run, pn)
	local node = Run.Node(run, pn)
	if not (node and node.kind == "rest") then return nil, "not a rest stop" end
	if player.restedAt == node.id then return nil, "already rested" end
	player.restedAt = node.id
	return Roguelike.RunState.Heal(player, Roguelike.RunState.HeartAmounts.rest)
end

-- Call when a saved run is continued. If a song was interrupted it costs
-- 2 hearts, which can end the run. Returns true if they were charged.
Run.Resume = function(run, pn)
	local RunState = Roguelike.RunState
	local player = get(run, pn)
	local charged = RunState.ResumeInterrupted(player)
	if charged and RunState.IsDead(player) then player.outcome = "lost" end
	return charged
end

Run.Outcome = function(run, pn)
	return get(run, pn).outcome
end

-- -----------------------------------------------------------------------
-- Totals for the run summary screen.

Run.Summary = function(run, pn)
	local RunState = Roguelike.RunState
	local player = get(run, pn)
	local best, cleared, bosses = nil, 0, {}
	for _, h in ipairs(player.history) do
		if h.score and (not best or h.score > best) then best = h.score end
		if h.cleared then
			cleared = cleared + 1
			if h.kind == "miniboss" or h.kind == "boss" then
				bosses[#bosses + 1] = { id = h.boss, mini = h.kind == "miniboss" }
			end
		end
	end
	local build = {}
	for i, entry in ipairs(player.powerups) do build[i] = entry.id end
	return {
		outcome = player.outcome,
		runCode = RunState.RunCode(run),
		mode = run.mode,
		lifebar = run.lifebar,
		stagesCleared = cleared,
		coinsEarned = player.coinsEarned,
		hearts = RunState.Hearts(player),
		maxHearts = RunState.MaxHearts(player),
		bestScore = best,
		build = build,
		bossesBeaten = bosses,
		songs = player.history,
	}
end

Roguelike.Run = Run
return Run
