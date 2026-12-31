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
--   Run.RerollChoices  Songs only: swap every song offered, once per run
--   Run.SongFinished apply a finished song: life, payout, heals, bosses,
--                    rewards, curses, history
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
--   options.loadout       a Loadouts id (see Loadouts.lua), default Standard
--   options.powerupPool   ids of the power-ups this run can offer;
--                         default all of version 1
--   options.elites        true once elites are unlocked
--   options.bosses        boss character ids; default the version 1 three
--   options.finalBoss     a boss id the player picked as the final boss,
--                         or nil for a random one; the run keeps it
--   options.seeded        true for a run from a typed seed, a retry or a
--                         setlist: it doesn't count toward achievements
--   options.setlist       stages in order, each { id, ... }: each stage
--                         offers the next one's charts (see Map.lua);
--                         the songs must hold them
--   options.rules         "songs" for songs only: no shops, power-ups,
--                         elites, curses, boss characters or levels; songs
--                         heal instead (see SongFinished)

Run.New = function(options)
	local RunState, Powerups = Roguelike.RunState, Roguelike.Powerups
	local run = RunState.New(options)
	run.seeded = options.seeded and true or nil
	if options.setlist then run.setlist = Roguelike.Map.SetlistStages(options.setlist) end

	local songs_only = RunState.SongsOnly(run)
	run.powerupPool = {}
	if songs_only then
		-- none
	elseif options.powerupPool then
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
		elites = options.elites and not songs_only,
		bosses = not songs_only and (options.bosses or Roguelike.Curses.BossIds) or nil,
		finalBoss = not songs_only and options.finalBoss or nil,
		noShops = songs_only,
		setlist = run.setlist,
	})
	if options.finalBoss and not songs_only then
		assert(Roguelike.Curses.BossById[options.finalBoss], "Run.New: unknown final boss '" .. tostring(options.finalBoss) .. "'")
		run.finalBoss = options.finalBoss
	end

	-- the loadout: hearts, prices and any starting power-up
	assert(Roguelike.Loadouts.ById[run.loadout], "Run.New: unknown loadout '" .. tostring(run.loadout) .. "'")
	for _, player in pairs(run.players) do Roguelike.Loadouts.Apply(player, run.loadout) end
	-- Heat 4: start lower (the maximum stays, so it can be healed back)
	for _, player in pairs(run.players) do
		player.life = math.max(1, player.life - Roguelike.Heat.StartCut(player))
	end

	-- every run starts with one common power-up, so a build forms early
	-- (startPowerup = false skips it: tests that need an empty start)
	if not songs_only and options.startPowerup ~= false then
		for pn, player in pairs(run.players) do
			local id = Roguelike.Rewards.Draw(run, pn, "start", "run", 1)[1]
			if id then Powerups.Gain(player, id, 0) end
		end
	end

	return run
end

-- Endless: the map is built a cycle at a time. Call with the run's song
-- pool when the map screen opens: once any player reaches the map's last
-- stretch, the next cycle is added. Returns true if the map grew.
Run.Extend = function(run, pool)
	local map = run.map
	if not map.endless then return false end
	for _, player in pairs(run.players) do
		local node = player.position and map.nodes[player.position]
		if node and node.stretch >= #map.stretches and not player.outcome then
			Roguelike.Map.AddCycle(map, { seed = run.seed, mode = run.mode, band = run.band, songs = pool })
			return true
		end
	end
	return false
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
-- "not next", "reward waiting", "run over", "song to replay" (a song
-- quit mid-way, which restarts first: RunState.ResumeInterrupted).
Run.Go = function(run, pn, id)
	local player = get(run, pn)
	if player.outcome then return nil, "run over" end
	if #player.rewards > 0 then return nil, "reward waiting" end
	if player.restart ~= nil and player.restart == player.position then return nil, "song to replay" end
	local ok = false
	for _, next_id in ipairs(Run.Choices(run, pn)) do
		if next_id == id then ok = true end
	end
	if not ok then return nil, "not next" end

	-- Song Path's High Road: was a song at a higher meter on offer?
	local picked = Roguelike.Map.Node(run.map, id)
	if Roguelike.Map.IsSong(picked) then
		for _, other_id in ipairs(Run.Choices(run, pn)) do
			local other = Roguelike.Map.Node(run.map, other_id)
			if Roguelike.Map.IsSong(other) and (other.meter or 0) > (picked.meter or 0) then player.tookEasier = true end
		end
	end

	Roguelike.Shop.Close(run, pn)
	player.position = id
	player.path = player.path or {}
	player.path[#player.path + 1] = id
	local node = Roguelike.Map.Node(run.map, id)
	if node.kind == "shop" then Roguelike.Shop.Open(run, pn, id) end
	if node.kind == "rest" then Roguelike.Rewards.OfferRest(run, pn, id) end
	if node.kind == "event" then Roguelike.Events.Open(run, pn, id) end
	-- the collection: a boss counts as met once you step onto its fight
	if node.boss then Roguelike.Collection.See(player, "bosses", node.boss) end
	return node
end

-- What the map shows this player for a node (see Map.Visibility).
Run.Visibility = function(run, pn, id)
	local player = get(run, pn)
	return Roguelike.Map.Visibility(run.map, player.position, id, false)
end

-- Everything the engine has to change for the next song, from power-ups,
-- curses and a boss's twist together:
--   noMines, hidden, sudden, drunk, shuffle: booleans
--   brittle, softStep, grip: what costs a heart (Brittle and Soft Step
--                cancel each other: Greats and Decents cost as normal;
--                Soft Step does nothing on a boss song)
--   shield:      Shield's lives for the song (0, 1, or 2 with Shield+; Battery)
--   lifeRules:   RunState.LifeRules for the song
--   rate:        song rate (1 normally)
--   chartOffset: -1, 0 or +1 charts from the node's chart
-- and on a boss song, from its twist:
--   twist:              the twist's id
--   hiddenFinalSeconds: Hidden for this many seconds at the end (Blackout)
--   halfHeal:           healing at half the rate during the song (Drain)
--   turn:               "Mirror", "Left" or "Right" (Mirror, Turned)
--   tipsy:              Tipsy for the whole song (Undertow)
--   dark:               Dark for the whole song (Interference)
--   sway:               Drunk for the whole song (High Wire), unless a
--                       Drunk curse already has it on
-- and on a final boss or an elite (not in Song Path):
--   aura:               Curses.NodeAura: a light effect all song
Run.SongMods = function(run, pn)
	local player = get(run, pn)
	local mods = Roguelike.Powerups.SongMods(player)
	local curse = Roguelike.Curses.SongMods(player)
	mods.hidden = curse.hidden
	mods.sudden = curse.sudden
	mods.suddenOffset = curse.sudden and Roguelike.BossFight.SuddenOffset or nil
	mods.drunk = curse.drunk
	mods.shuffle = curse.shuffle
	local brittle = curse.brittle

	local node = Run.Node(run, pn)
	-- Speed Trap (Events.lua)
	mods.rate = mods.rate * Roguelike.Events.SongRate(player, node)
	local twist = node and Roguelike.Map.IsBoss(node) and Roguelike.Curses.NodeTwist(node)
	if twist then
		mods.twist = twist.id
		mods.rate = mods.rate * (twist.rate or 1)
		mods.hiddenFinalSeconds = twist.hiddenFinalSeconds
		mods.halfHeal = twist.halfHeal or false
		mods.tipsy = twist.tipsy
		-- Interference and High Wire (a Drunk curse already wobbles the arrows)
		mods.dark = twist.dark
		if not mods.drunk then mods.sway = twist.sway end
		brittle = brittle or twist.brittle or false
		if twist.turn == "LeftRight" then
			-- a fresh stream every time, so asking again gives the same turn
			local Random = Roguelike.Random
			local rng = Random.Wrap(Random.NewState(run.seed, "events/turn/" .. tostring(node.id)))
			mods.turn = rng:Chance(0.5) and "Left" or "Right"
		else
			mods.turn = twist.turn
		end
	end

	if node and not Roguelike.RunState.SongsOnly(run) then mods.aura = Roguelike.Curses.NodeAura(node, run.seed) end

	-- Soft Step sits out boss songs, so a boss's Brittle twist keeps its
	-- bite; Soft Step+ plays them too
	local soft = mods.softStep and (mods.softStepBoss or not (node and Roguelike.Map.IsBoss(node)))
	mods.brittle = (brittle and not soft) or false
	mods.softStep = (soft and not brittle) or false
	mods.shield = (mods.shield and player.lifebar == "battery") and mods.shieldLives or 0
	mods.lifeRules = Roguelike.RunState.LifeRules(player.lifebar, mods)
	-- Heavy Heart: power-ups don't heal, Lifeline included
	if Roguelike.RunState.HasCurse(player, "HeavyHeart") then mods.lifeline = nil end
	return mods
end

-- The song a node will play, or nil: a Difficulty Dial's chart while the
-- dial is armed for it, else a Reroll's song, else the node's own.
-- id: a node id; default the current node.
Run.Song = function(run, pn, id)
	local player = get(run, pn)
	local node = id and Roguelike.Map.Node(run.map, id) or Run.Node(run, pn)
	if not (node and Roguelike.Map.IsSong(node)) then return nil end
	local dialed = player.dialSong
	if dialed and dialed.node == node.id and player.armed.DifficultyDial then return dialed.song end
	return player.songOverrides[node.id] or node.song
end

-- -----------------------------------------------------------------------
-- Before a song: arming power-ups for the song at node id, chosen on the
-- map but not yet entered. Mine Sweeper just arms; the
-- Difficulty Dial also picks the chart it will play.

-- Reroll and the dial work on regular songs and elites, not bosses: a
-- boss song is the stretch's planned fight.
Run.CanChangeSong = function(run, id)
	local node = Roguelike.Map.Node(run.map, id)
	return node ~= nil and (node.kind == "song" or node.kind == "elite")
end

-- The pool's songs not already on the map or rerolled in.
local used_songs = function(run, player)
	local Map = Roguelike.Map
	local used = {}
	for _, n in pairs(run.map.nodes) do
		if n.song then used[Map.SongKey(n.song)] = true end
	end
	for _, song in pairs(player.songOverrides) do used[Map.SongKey(song)] = true end
	return used
end

-- Arm the Difficulty Dial for node id: dir "up" or "down", or false to put
-- it away. The chart is one meter up or down: the same song's chart at
-- that meter if it has one, else another song at that meter that isn't on
-- the map, chosen the same way every time for a seed.
-- Returns the song, or nil and a reason: "spent", "boss", "no chart".
Run.SetDial = function(run, pn, pool, id, dir)
	local Map, Powerups = Roguelike.Map, Roguelike.Powerups
	local player = get(run, pn)
	if not dir then
		Powerups.Arm(player, "DifficultyDial", false)
		player.dialSong = nil
		return nil
	end
	local ok, reason = Powerups.CanArm(player, "DifficultyDial")
	if not ok then return nil, reason end
	if not Run.CanChangeSong(run, id) then return nil, "boss" end

	player.armed.DifficultyDial = nil
	local base = Run.Song(run, pn, id)
	local target = base.meter + (dir == "up" and 1 or -1)
	local song
	for _, s in ipairs(pool) do
		if base.group and s.group == base.group and s.meter == target then song = s; break end
	end
	-- a fallback song is kept, so turning the dial off and on again can't
	-- fish for a different one
	player.dialPicks = player.dialPicks or {}
	local key = id .. "/" .. dir
	if not song and player.dialPicks[key] then song = player.dialPicks[key] end
	if not song then
		local exact = {}
		for _, s in ipairs(pool) do
			if s.meter == target then exact[#exact + 1] = s end
		end
		table.sort(exact, function(a, b) return tostring(a.id) < tostring(b.id) end)
		local stream = Roguelike.RunState.Stream(run, pn, "map", "dial/" .. id .. "/" .. dir)
		song = Map.PickSong(stream, exact, target, used_songs(run, player))
		if song and song.meter ~= target then song = nil end
		player.dialPicks[key] = song
	end
	if not song then return nil, "no chart" end
	local copy = {}
	for k, v in pairs(song) do copy[k] = v end
	Powerups.Arm(player, "DifficultyDial", dir)
	player.dialSong = { node = id, song = copy }
	return copy
end

-- Put away everything armed for the next song.
Run.Disarm = function(run, pn)
	local player = get(run, pn)
	player.armed = {}
	player.dialSong = nil
end

-- Song swaps: the Reroll power-up (once), and Tinker 2's free swap (one
-- per stretch, back after each boss). Either swaps a node's song for
-- another at the same meter that isn't anywhere on the map; with Tinker 3
-- the player picks from 2. Bosses can't be swapped.
--   source: "Reroll" or "Swap"

-- Free swaps left this stretch (Tinker 2).
Run.SwapsLeft = function(run, pn)
	local player = get(run, pn)
	return math.max(0, Roguelike.Themes.FreeSwaps(player) - (player.swapsUsed or 0))
end

-- The songs a swap could put on node id (default the current node), the
-- same every time for a seed: 1, or 2 with Tinker 3. Returns the list, or
-- nil and a reason: "not held", "none left", "not a song", "boss",
-- "no song".
Run.SwapOptions = function(run, pn, pool, id, source)
	local RunState, Map = Roguelike.RunState, Roguelike.Map
	local player = get(run, pn)
	if source == "Reroll" then
		if not RunState.HasPowerup(player, "Reroll") then return nil, "not held" end
	elseif Run.SwapsLeft(run, pn) < 1 then
		return nil, "none left"
	end
	local node = id and Map.Node(run.map, id) or Run.Node(run, pn)
	if not (node and Map.IsSong(node)) then return nil, "not a song" end
	if not Run.CanChangeSong(run, node.id) then return nil, "boss" end

	local used = used_songs(run, player)
	-- the song before any dial
	local current = player.songOverrides[node.id] or node.song
	local meter = current and current.meter or node.meter
	local exact = {}
	for _, song in ipairs(pool or {}) do
		if song.meter == meter then exact[#exact + 1] = song end
	end
	table.sort(exact, function(a, b) return tostring(a.id) < tostring(b.id) end)

	-- a fresh stream each time, so asking again (Back, then swap again)
	-- shows the same songs; Reroll's key is the one it always had, so a
	-- seed's Reroll gives the same song as before themes
	local Random = Roguelike.Random
	local key = "map/" .. (source == "Reroll" and "reroll/" or "swap/") .. node.id
	local stream = Random.Wrap(Random.NewState(run.seed, key))
	local out = {}
	for _ = 1, Roguelike.Themes.SwapChoices(player) do
		-- PickSong marks what it picks as used, so the second is different
		local song = Map.PickSong(stream, exact, meter, used)
		if not song or song.meter ~= meter then break end
		out[#out + 1] = song
	end
	if #out == 0 then return nil, "no song" end
	return out
end

-- Puts a song from SwapOptions on node id and uses up the swap. Returns
-- the song.
Run.TakeSwap = function(run, pn, id, song, source)
	local player = get(run, pn)
	-- the dial's chart came from the song before the swap; put it away
	if player.dialSong and player.dialSong.node == id then
		Roguelike.Powerups.Arm(player, "DifficultyDial", false)
		player.dialSong = nil
	end
	player.songOverrides[id] = song
	if source == "Reroll" then
		-- Reroll+ has a second use
		Roguelike.Powerups.UseReroll(player)
	else
		player.swapsUsed = (player.swapsUsed or 0) + 1
	end
	return song
end

-- Reroll (once), taking the first song offered. Returns the new song, or
-- nil and a reason (see SwapOptions).
-- id: a node id; default the current node.
Run.UseReroll = function(run, pn, pool, id)
	local node = id and Roguelike.Map.Node(run.map, id) or Run.Node(run, pn)
	local options, reason = Run.SwapOptions(run, pn, pool, node and node.id, "Reroll")
	if not options then return nil, reason end
	return Run.TakeSwap(run, pn, node.id, options[1], "Reroll")
end

-- Songs only gets one free reroll per run: every song offered next is
-- swapped for another at the same meter (bosses too, since songs-only
-- bosses are just the band's hardest songs). Full runs have the Reroll
-- power-up instead.
Run.FreeRerolls = 1

-- Free rerolls left for the player: Run.FreeRerolls in songs only, else 0.
Run.RerollsLeft = function(run, pn)
	if run.rules ~= "songs" then return 0 end
	return math.max(0, Run.FreeRerolls - (get(run, pn).rerollsUsed or 0))
end

-- Uses a free reroll on the songs offered now: each one gets a song at the
-- same meter that isn't anywhere on the map, picked the same way every time
-- for a seed. A song with no other song at its meter stays. Returns a list
-- of { node = id, song = the new song or nil }, or nil and a reason:
-- "none left", "no choices", "no song" (nothing could change; the reroll
-- isn't used up).
Run.RerollChoices = function(run, pn, pool)
	local RunState, Map = Roguelike.RunState, Roguelike.Map
	local player = get(run, pn)
	if Run.RerollsLeft(run, pn) < 1 then return nil, "none left" end
	if player.outcome or #player.rewards > 0 then return nil, "no choices" end
	local ids = {}
	for _, id in ipairs(Run.Choices(run, pn)) do
		local node = Map.Node(run.map, id)
		if node and Map.IsSong(node) then ids[#ids + 1] = id end
	end
	if #ids == 0 then return nil, "no choices" end
	table.sort(ids, function(a, b) return tostring(a) < tostring(b) end)

	local used = used_songs(run, player)
	local out, changed = {}, 0
	for _, id in ipairs(ids) do
		local current = Run.Song(run, pn, id)
		local meter = current and current.meter or Map.Node(run.map, id).meter
		local exact = {}
		for _, song in ipairs(pool or {}) do
			if song.meter == meter then exact[#exact + 1] = song end
		end
		table.sort(exact, function(a, b) return tostring(a.id) < tostring(b.id) end)
		local stream = RunState.Stream(run, pn, "map", "rerollall/" .. id)
		local song = Map.PickSong(stream, exact, meter, used)
		if song and song.meter ~= meter then song = nil end
		out[#out + 1] = { node = id, song = song }
		if song then changed = changed + 1 end
	end
	if changed == 0 then return nil, "no song" end
	for _, r in ipairs(out) do
		if r.song then player.songOverrides[r.node] = r.song end
	end
	player.rerollsUsed = (player.rerollsUsed or 0) + 1
	return out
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
--   multiplied (ids of the power-ups behind payout multipliers),
--   interest, lost and healed (life units), fired { id, text },
--   levelUp, replay (Phoenix), outcome ("won", "lost" or nil)

Run.SongFinished = function(run, pn, result)
	local RunState, Payout, Powerups, Map = Roguelike.RunState, Roguelike.Payout, Roguelike.Powerups, Roguelike.Map
	local player = get(run, pn)
	local node = Run.Node(run, pn)
	assert(node and Map.IsSong(node), "Run.SongFinished: the player isn't on a song node")
	local song = Run.Song(run, pn)

	RunState.FinishSong(player)
	player.restart = nil
	local before = player.life
	player.life = max(0, min(player.maxLife, result.life))
	-- Shield on Gauge: the first heart lost comes back after the song (on
	-- Battery the meter had a spare life, so result.life already has it)
	local shielded = result.shielded
	-- Shield+ blocks 2 hearts
	local shield_hearts = Powerups.IsPlus(player, "Shield") and Powerups.Plus.shield or RunState.HeartAmounts.shield
	if player.lifebar == "gauge" and RunState.HasPowerup(player, "Shield") and not result.failed
	and player.life > 0 and player.life < before then
		local per = RunState.Lifebars.gauge.perHeart
		player.life = min(before, player.life + shield_hearts * per)
		shielded = true
	end
	-- Iron 3: the first heart lost (after any Shield) comes back
	local refund = Roguelike.Themes.IronRefundFor(player)
	local ironed = 0
	if refund > 0 and not result.failed and player.life > 0 and player.life < before then
		local per = RunState.Lifebars[player.lifebar].perHeart
		local was = player.life
		player.life = min(before, player.life + refund * per)
		ironed = player.life - was
	end

	local plate = Payout.PlateFromCounts(result.counts or {})
	local cleared = not result.failed and player.life > 0
	local report = {
		node = node.id, plate = plate, cleared = cleared,
		lost = max(0, before - player.life), healed = 0, interest = 0, fired = {},
	}
	local record = {
		stage = node.stage, node = node.id, kind = node.kind, boss = node.boss,
		song = song and song.id, title = song and song.title, pack = song and song.pack,
		meter = result.meter or node.meter, score = result.score, plate = plate,
		cleared = cleared, lost = report.lost, healed = 0, coins = 0,
		-- life when the song ended, before any healing (Clutch)
		lifeEnd = player.life,
		-- misses in the song (Song Path's Clean Path)
		misses = (result.counts or {}).Miss or 0,
		-- a boss knocked out (docs/boss-hp.md); only a cleared song counts
		knockout = (cleared and Map.IsBoss(node) and result.knockout) or nil,
		parried = Map.IsBoss(node) and result.parried or nil,
		-- each attack and how it went (BossFight.AttackLog), for tuning
		attacks = (result.attackLog and #result.attackLog > 0) and result.attackLog or nil,
	}
	report.knockout = record.knockout
	player.history[#player.history + 1] = record
	-- lifetime totals, in both modes (Lifetime.lua)
	Roguelike.Lifetime.AddSong(player, { counts = result.counts, maxCombo = result.maxCombo,
		cleared = cleared, boss = Map.IsBoss(node) })

	if not cleared then
		if RunState.HasPowerup(player, "Phoenix") then
			-- the song is played again at a few hearts
			local hearts = Powerups.IsPlus(player, "Phoenix") and Powerups.Plus.phoenix or RunState.HeartAmounts.phoenix
			Powerups.UseUp(player, "Phoenix")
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

	-- songs only: a clear heals, a boss grows max life, and that's all
	if RunState.SongsOnly(run) then
		local amounts = RunState.HeartAmounts
		local per = RunState.Lifebars[player.lifebar].perHeart
		local heal = (amounts.songsHealByTier or {})[node.tier] or amounts.songsHeal
		local missing = (player.maxLife - player.life) / per
		report.healed = RunState.Heal(player, heal)
		if report.healed > 0 then
			report.fired[#report.fired + 1] = { id = "SongHeal",
				text = ("Song cleared: +%s"):format(Run.HeartsText(player, report.healed)) }
		end
		-- a heal with a heart or more to spare grows the max instead
		if amounts.songsOverflow and heal - missing >= 1 and RunState.GrowMaxLife(player, amounts.songsOverflow) then
			report.overflowed = true
			report.fired[#report.fired + 1] = { id = "Overflow",
				text = ("Full hearts: +%s max"):format(Run.HeartsText(player, amounts.songsOverflow * per)) }
		end
		if Map.IsBoss(node) then
			player.bossesBeaten = player.bossesBeaten + 1
			if Map.IsFinalBoss(run.map, node) then
				player.outcome = "won"
				report.outcome = "won"
			elseif RunState.GrowMaxLife(player, RunState.HeartAmounts.songsBoss) then
				report.grew = true
				report.fired[#report.fired + 1] = { id = "BossHeart",
					text = ("Boss beaten: +%s max"):format(Run.HeartsText(player, RunState.HeartAmounts.songsBoss * RunState.Lifebars[player.lifebar].perHeart)) }
			end
		end
		record.healed = report.healed
		return report
	end

	if (result.lifeline or 0) > 0 then
		report.fired[#report.fired + 1] = { id = "Lifeline",
			text = "Lifeline: +" .. Run.HeartsText(player, result.lifeline) .. " in the song" }
	end
	if shielded then
		report.fired[#report.fired + 1] = { id = "Shield",
			text = "Shield: blocked " .. Run.HeartsText(player, shield_hearts * RunState.Lifebars[player.lifebar].perHeart) }
	end
	if ironed > 0 then
		report.fired[#report.fired + 1] = { id = "Iron", text = "IRON 3: " .. Run.HeartsText(player, ironed) .. " back" }
	end

	-- payout; a chart dialed down pays one tier less
	local tier = node.tier or (Roguelike.Map.IsBoss(node) and node.kind) or "normal"
	if player.armed.DifficultyDial == "down" and Payout.TierDown[tier] then
		tier = Payout.TierDown[tier]
		report.fired[#report.fired + 1] = { id = "DifficultyDial",
			text = "Difficulty Dial: one chart down, pays as " .. tier:sub(1, 1):upper() .. tier:sub(2) }
	end
	local mods = Powerups.ForPayout(player, {
		score = result.score, plate = plate, endCombo = result.endCombo, cleared = true,
		attacks = result.attacks, misses = (result.counts or {}).Miss or 0,
		maxCombo = result.maxCombo, tier = tier,
	})
	-- Speed Trap's bonus joins the other % bonuses
	local trap, trap_name = Roguelike.Events.PayBonus(player)
	if trap > 0 then
		mods.bonusPercent = mods.bonusPercent + trap
		mods.bonusNames[#mods.bonusNames + 1] = trap_name
	end
	report.payout = Payout.Calculate({
		score = result.score,
		plate = mods.plate,
		tier = tier,
		lifebar = player.lifebar,
		minBase = mods.minBase,
		multipliers = mods.multipliers,
		bonusPercent = mods.bonusPercent,
	})
	report.multiplied = mods.multiplied
	report.bonusNames = mods.bonusNames
	for _, id in ipairs(mods.usedUp) do Powerups.UseUp(player, id) end
	for _, f in ipairs(mods.fired) do report.fired[#report.fired + 1] = f end
	RunState.AddCoins(player, report.payout.coins)

	-- coins outside the payout: Lightning Rod and Hoard 2
	if RunState.HasPowerup(player, "LightningRod") and (result.charged or 0) > 0 then
		local coins = (Powerups.IsPlus(player, "LightningRod") and Powerups.Plus.lightningRodCoins or Powerups.LightningRodCoins) * result.charged
		RunState.AddCoins(player, coins)
		report.extraCoins = (report.extraCoins or 0) + coins
		report.fired[#report.fired + 1] = { id = "LightningRod",
			text = ("Lightning Rod: %d charged %s, +%d"):format(result.charged, result.charged == 1 and "attack" or "attacks", coins) }
	end
	-- events: Double or Nothing pays out here, and Speed Trap ends
	local bet, bet_line = Roguelike.Events.AfterSong(player, result.score)
	if bet > 0 then report.extraCoins = (report.extraCoins or 0) + bet end
	if bet_line then report.fired[#report.fired + 1] = { id = "Bet", text = bet_line } end
	local hoard = Roguelike.Themes.HoardCoinsFor(player)
	if hoard > 0 then
		RunState.AddCoins(player, hoard)
		report.extraCoins = (report.extraCoins or 0) + hoard
		report.fired[#report.fired + 1] = { id = "Hoard", text = "HOARD 2: +" .. hoard }
	end

	-- heals; Battery never refills mid-song, so Drain halves the healing
	-- after the song instead (rounded up)
	local twist = Map.IsBoss(node) and Roguelike.Curses.NodeTwist(node)
	if RunState.HasCurse(player, "HeavyHeart") then
		report.healed = 0
		local hearts = Powerups.HealsAfterSong(player, { plate = plate, maxCombo = result.maxCombo, attacks = result.attacks, misses = (result.counts or {}).Miss or 0 })
		if hearts > 0 then
			report.fired[#report.fired + 1] = { id = "HeavyHeart", text = "Heavy Heart: no healing from power-ups" }
		end
	else
		local hearts, healers = Powerups.HealsAfterSong(player, { plate = plate, maxCombo = result.maxCombo, attacks = result.attacks, misses = (result.counts or {}).Miss or 0 })
		local halved = twist and twist.halfHeal and player.lifebar == "battery" and math.ceil(hearts / 2) or hearts
		report.healed = RunState.Heal(player, halved)
		for _, f in ipairs(healers) do report.fired[#report.fired + 1] = f end
		if halved < hearts then
			report.fired[#report.fired + 1] = { id = "Drain", text = "Drain: half healing after the song" }
		end
	end

	-- interest, on what's saved after the payout
	if RunState.HasPowerup(player, "Interest") then
		report.interest = Payout.Interest(player.coins, Powerups.IsPlus(player, "Interest") and Powerups.Plus.interestMax or nil)
		RunState.AddCoins(player, report.interest)
		Powerups.SaveInterest(player, report.interest)
		report.fired[#report.fired + 1] = { id = "Interest", text = "Interest: +" .. report.interest }
	end

	-- armed power-ups are spent for the rest of the stretch...
	for id, choice in pairs(player.armed) do
		if choice then player.spent[id] = true end
	end

	-- XP; a level up queues its reward before any power-up reward, except
	-- after the final boss, when the run is over
	local Levels = Roguelike.Levels
	local is_boss = Map.IsBoss(node)
	local xp, parts = Levels.SongXP({ tier = tier, plate = plate, score = result.score })
	local final = is_boss and Map.IsFinalBoss(run.map, node)
	local levels = 0
	if final then
		player.xp = (player.xp or 0) + xp
	else
		levels = Levels.Add(run, pn, xp)
	end
	report.xp = { gained = xp, parts = parts, levels = levels, level = Levels.Level(player),
		into = player.xp, needed = Levels.Needed(Levels.Level(player)) }
	report.levelUp = levels > 0 or nil
	record.xp = xp
	record.levelUp = levels > 0 and levels or nil

	-- bosses and elites
	if is_boss then
		-- ...and recharge after each boss, with the free swap (Tinker 2)
		player.spent = {}
		player.swapsUsed = 0
		player.bossScout = nil
		-- Spare Parts brings back used-up one-time power-ups
		local back = Powerups.Restock(player)
		for _, id in ipairs(back) do
			report.fired[#report.fired + 1] = { id = "SpareParts", text = "Spare Parts: " .. Powerups.Get(id).name .. " is back" }
		end
		player.bossesBeaten = player.bossesBeaten + 1
		-- Standard, Long and Endless: a mini boss opens a power-up slot,
		-- before its reward, so the reward can go straight in
		if node.kind == "miniboss" then
			local slots = RunState.OpenSlot(run, player)
			if slots then
				report.fired[#report.fired + 1] = { id = "Slot", text = ("New slot: you can hold %d power-ups"):format(slots) }
				record.slot = slots
			end
		end
		if final then
			player.outcome = "won"
			report.outcome = "won"
		else
			-- a knockout makes the reward one rarity higher
			Roguelike.Rewards.Offer(run, pn, node.kind == "boss" and "boss" or "miniboss", node.id, record.knockout)
		end
	elseif node.kind == "elite" then
		-- Spare Parts+ restocks after elites too
		for _, id in ipairs(Powerups.Restock(player, true)) do
			report.fired[#report.fired + 1] = { id = "SpareParts", text = "Spare Parts: " .. Powerups.Get(id).name .. " is back" }
		end
		player.eliteRareBoost = true
		Roguelike.Rewards.Offer(run, pn, "elite", node.id)
	end
	report.cursesEnded = Roguelike.Curses.Tick(player, is_boss, node.kind == "boss")
	-- Endless: each final boss casts a curse that lasts until the next one
	if run.map.endless and node.kind == "boss" and not report.outcome then
		local id = Roguelike.Curses.CastWave(run, pn, player, node)
		local c = Roguelike.Curses.Get(id)
		report.cursed, record.cursed, report.wave = id, id, true
		report.fired[#report.fired + 1] = { id = "Curse", text = "Cursed until the next final boss: " .. c.name .. " \194\183 " .. Roguelike.Curses.HeldText(id, { untilFinal = true }, player.lifebar) }
	end
	-- a Hard song or an elite may curse the player, after the old curses
	-- tick, so a new one lasts its full length
	if not report.outcome and not report.wave then
		local cursed = Roguelike.Curses.Cast(run, pn, player, node)
		if cursed then
			local c = Roguelike.Curses.Get(cursed)
			report.cursed = cursed
			record.cursed = cursed
			report.fired[#report.fired + 1] = { id = "Curse", text = "Cursed: " .. c.name .. " \194\183 " .. Roguelike.Curses.Text(c, player.lifebar) }
		end
	end
	-- a random encounter (Map.Encounters): a cleared song hiding an event
	-- opens it first, before any level-up reward
	if node.encounter and not report.outcome then
		Roguelike.Events.Open(run, pn, node.id)
		report.encounter, record.encounter = node.encounter, node.encounter
	end
	player.armed = {}
	player.dialSong = nil

	local coins = report.payout.coins + report.interest
	player.coinsEarned = player.coinsEarned + coins
	record.healed, record.coins = report.healed, coins
	return report
end

-- "2 hearts" or, on Gauge, "10%", for life units
Run.HeartsText = function(player, units)
	if player.lifebar == "gauge" then return ("%d%%"):format(math.floor(units / 10 + 0.5)) end
	return units .. (units == 1 and " heart" or " hearts")
end

-- -----------------------------------------------------------------------
-- continuing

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
				bosses[#bosses + 1] = { id = h.boss, mini = h.kind == "miniboss", knockout = h.knockout }
			end
		end
	end
	local build = {}
	local build_plus = {}
	for i, entry in ipairs(player.powerups) do
		build[i] = entry.id
		if entry.plus then build_plus[entry.id] = true end
	end
	return {
		outcome = player.outcome,
		runCode = RunState.RunCode(run),
		mode = run.mode,
		lifebar = run.lifebar,
		rules = run.rules,
		stagesCleared = cleared,
		coinsEarned = player.coinsEarned,
		hearts = RunState.Hearts(player),
		maxHearts = RunState.MaxHearts(player),
		bestScore = best,
		build = build,
		-- the upgraded ("+") ones among them
		buildPlus = next(build_plus) and build_plus or nil,
		-- level-up picks that stacked for the run (Levels.lua)
		thickSkin = player.thickSkin or 0,
		focus = player.focus or 0,
		bossesBeaten = bosses,
		songs = player.history,
	}
end

Roguelike.Run = Run
return Run
