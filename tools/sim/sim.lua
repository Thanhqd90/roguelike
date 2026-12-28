-- -----------------------------------------------------------------------
-- Roguelike balance simulator. Plays many seeded runs through the plain-Lua
-- run logic (Scripts/Roguelike/) with made-up players, and prints how many
-- coins and power-ups a run gives. Report only: it changes no game numbers.
--
--   lua5.1 tools/sim/sim.lua            200 runs per mode and profile
--   lua5.1 tools/sim/sim.lua 500        500 runs each
--
-- It also replays the same runs with Beta 0.1's prices, payouts and start
-- (no free power-up on Standard, no Upgrade service) for comparison.
--
-- The players are rough models, not real play: a profile sets an average
-- score and how many hearts a song costs, and harder songs and bosses cost
-- more. Choices are simple: always take a shop over an event or rest stop,
-- pick songs at random, buy the cheapest power-up that fits while slots
-- are open, heal in the shop at 2 hearts or less, take free power-ups when
-- a slot is open, leave events, and never sell. Battery runs, band 9-11,
-- elites on, the full power-up pool, no heat.
--
-- This folder is outside Scripts/, so ITGmania never loads it.
-- -----------------------------------------------------------------------

local here = (arg and arg[0] or ""):match("^(.-)[^/\\]*$")
local root = here .. "../../"
local RUNS = tonumber(arg and arg[1]) or 200

local MODULES = {
	"Random", "Seed", "RunState", "Payout", "Powerups",
	"Curses", "Shop", "Rewards", "Map", "Run", "Save",
	"SongPool", "SongResult", "Setup", "MapView", "ShopView", "ResultsView", "SummaryView", "Achievements", "AchievementsView", "BossFight", "Loadouts", "Folders", "FoldersView", "Version", "HeartsView", "Levels", "Recovery", "StyleView", "Heat", "Daily", "Themes", "Events", "Collection", "CollectionView", "Lifetime", "Titles", "SongLists", "ListView", "Hints",
}

-- the modules in a fresh table each time, so a comparison can change
-- numbers without touching the other run
local load_modules = function()
	local env = setmetatable({ Roguelike = {} }, { __index = _G })
	for _, name in ipairs(MODULES) do
		local chunk = assert(loadfile(root .. "Scripts/Roguelike/" .. name .. ".lua"))
		setfenv(chunk, env)
		chunk()
	end
	return env.Roguelike
end

-- Beta 0.1's economy, for the comparison
local beta01 = function(R)
	R.Shop.BasePrices.common, R.Shop.BasePrices.uncommon, R.Shop.BasePrices.rare = 20, 45, 80
	local old = { 18, 16, 14, 12, 10, 8, 5 }
	for i, tier in ipairs(R.Payout.ScoreTiers) do tier.base = old[i] end
	-- no Upgrade service in 0.1
	R.Shop.BuyUpgrade = nil
end

-- -----------------------------------------------------------------------
-- the player's own dice: a small LCG, separate from the game's streams

local rng = function(seed)
	local s = seed % 2147483647
	if s <= 0 then s = s + 2147483646 end
	local r = {}
	r.next = function() s = (s * 48271) % 2147483647; return s / 2147483647 end
	r.normal = function()
		local u1, u2 = math.max(r.next(), 1e-9), r.next()
		return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
	end
	-- a Poisson count with mean m
	r.poisson = function(m)
		local l, k, p = math.exp(-m), 0, 1
		repeat k = k + 1; p = p * r.next() until p <= l
		return k - 1
	end
	r.pick = function(t) return t[math.floor(r.next() * #t) + 1] end
	return r
end

-- score: average on a song at the band's floor; sd: spread; misses:
-- average hearts a floor song costs (after the in-song refill)
local PROFILES = {
	{ name = "casual", score = 0.90, sd = 0.025, misses = 1.4 },
	{ name = "solid",  score = 0.95, sd = 0.015, misses = 0.8 },
	{ name = "strong", score = 0.98, sd = 0.008, misses = 0.35 },
	-- a solid player who never loses a heart: what a full run gives at 95%
	{ name = "solid, no losses", score = 0.95, sd = 0.015, misses = 0 },
}

local POOL = {}
for meter = 6, 16 do
	for i = 1, 12 do
		POOL[#POOL + 1] = {
			id = string.format("Sim Pack/Song %02d-%02d/Hard", meter, i),
			title = "Song", artist = "Sim", pack = "Sim Pack",
			meter = meter, bpm = 150, stream = 20, length = 110,
		}
	end
end
local FLOOR, CEILING = 9, 11

-- -----------------------------------------------------------------------
-- one run

-- style: how the player buys: "greedy" (the cheapest thing that fits),
-- "saver" (from stage 3, only uncommons and rares) or "swapper" (greedy,
-- and with full slots sells its cheapest common for an uncommon or rare)
-- opts (tools/sim/songpath.lua): { rules = "songs" for Song Path,
-- pick = function(run, choices) giving the node to take }
local play = function(R, mode, seed, profile, old_rules, style, opts)
	style = style or "greedy"
	opts = opts or {}
	local Run, RunState, Map, Shop, Rewards = R.Run, R.RunState, R.Map, R.Shop, R.Rewards
	local run = Run.New({ seed = seed, mode = mode, lifebar = "battery", songListVersion = 1,
		bandFloor = FLOOR, bandCeiling = CEILING, songs = POOL, elites = true, rules = opts.rules,
		startPowerup = not (old_rules and mode == "standard") })
	local pn = "P1"
	local p = RunState.GetPlayer(run, pn)
	local dice = rng(seed * 7919 + #profile.name)
	local out = { bought = 0, free = 0, shops = 0, broke = 0, swaps = 0, upgrades = 0, atBoss = {}, bosses = {}, start = #p.powerups,
		-- per song: { kind, meter, before, after, max } hearts, for songpath.lua
		songs = {} }

	local take_rewards = function()
		while Rewards.Current(p) do
			local r = Rewards.Current(p)
			if r.kind == "level" or r.kind == "rest" then
				Rewards.Take(run, pn, 1)
			elseif r.kind == "event" then
				local pick = 1
				for i, o in ipairs(r.options) do if o.id == "Leave" or o.id == "WalkAway" then pick = i end end
				Rewards.Take(run, pn, pick)
			else
				local took = false
				if #p.powerups < RunState.Slots(p) then
					for i = 1, #r.choices do
						if Rewards.Take(run, pn, i) then took = true; out.free = out.free + 1; break end
					end
				end
				if not took then Rewards.Skip(run, pn) end
			end
		end
	end

	local shop = function()
		out.shops = out.shops + 1
		if Shop.SecondWindOffered(run, pn) then Shop.TakeSecondWind(run, pn, "heal") end
		if RunState.Hearts(p) <= 2 then Shop.BuyHeal(run, pn) end
		local any = false
		local stage = #p.history
		local wanted = function(offer)
			if style == "saver" and stage >= 2 then return R.Powerups.Get(offer.id).rarity ~= "common" end
			return true
		end
		while #p.powerups < RunState.Slots(p) do
			local best
			for slot, offer in ipairs(p.shop.offers) do
				if offer and not offer.sold and offer.price <= p.coins and RunState.CanAddPowerup(p, offer.id) and wanted(offer)
					and (not best or offer.price < p.shop.offers[best].price) then best = slot end
			end
			if not best or not Shop.BuyPowerup(run, pn, best) then break end
			out.bought, any = out.bought + 1, true
		end
		-- the swapper: full slots, so trade the cheapest common up
		if style == "swapper" and #p.powerups >= RunState.Slots(p) then
			local common
			for _, e in ipairs(p.powerups) do
				if R.Powerups.Get(e.id).rarity == "common" and (not common or e.paid < common.paid) then common = e end
			end
			if common then
				local refund = R.Powerups.SellValue(p, common.id)
				for slot, offer in ipairs(p.shop.offers) do
					if offer and not offer.sold and R.Powerups.Get(offer.id).rarity ~= "common"
						and not RunState.HasPowerup(p, offer.id) and offer.price <= p.coins + refund then
						R.Powerups.Sell(p, common.id)
						if Shop.BuyPowerup(run, pn, slot) then out.bought, out.swaps, any = out.bought + 1, out.swaps + 1, true end
						break
					end
				end
			end
		end
		-- Upgrade (once per shop) with full slots and coins to spare
		if R.Shop.BuyUpgrade and #p.powerups >= RunState.Slots(p) then
			for _, e in ipairs(p.powerups) do
				if Shop.BuyUpgrade(run, pn, e.id) then out.upgrades = out.upgrades + 1; break end
			end
		end
		if not any and #p.powerups < RunState.Slots(p) then out.broke = out.broke + 1 end
	end

	local song = function(node)
		local step = (node.meter or FLOOR) - FLOOR
		local boss = Map.IsBoss(node)
		local score = profile.score - 0.012 * step - (boss and 0.01 or 0) + dice.normal() * profile.sd
		score = math.max(0.5, math.min(1, score))
		local mean = profile.misses * (1 + 0.5 * step) * (boss and 1.6 or 1) * (node.kind == "elite" and 1.3 or 1)
		local lost = dice.poisson(mean)
		local notes = 500
		local w1 = math.floor(notes * math.max(0, (score - 0.80) / 0.20))
		local w2 = math.floor((notes - w1) * 0.8)
		local counts = { W1 = w1, W2 = w2, W3 = notes - w1 - w2, Miss = lost }
		local life = p.life - lost
		return Run.SongFinished(run, pn, { score = score, counts = counts, maxCombo = lost == 0 and notes or 120,
			endCombo = 60, life = math.max(0, life), failed = life <= 0, meter = node.meter })
	end

	local guard = 0
	while not p.outcome and guard < 200 do
		guard = guard + 1
		take_rewards()
		if p.outcome then break end
		local choices = Run.Choices(run, pn)
		if #choices == 0 then break end
		local pick
		for _, id in ipairs(choices) do
			if Map.Node(run.map, id).kind == "shop" then pick = id end
		end
		if opts.pick then pick = opts.pick(run, choices, dice) end
		pick = pick or dice.pick(choices)
		local node = assert(Run.Go(run, pn, pick))
		if node.kind == "shop" then shop()
		elseif Map.IsSong(node) then
			if Map.IsBoss(node) then
				out.atBoss[#out.atBoss + 1] = #p.powerups
				-- for tools/sim/bosshp.lua: the fight as this run has it
				local held = {}
				for _, e in ipairs(p.powerups) do held[#held + 1] = e.id end
				out.bosses[#out.bosses + 1] = { node = node, seed = run.seed, tweaks = R.BossFight.Tweaks(p), held = held }
			end
			-- Phoenix: a run-ending fail plays the same song again
			local before = RunState.Hearts(p)
			local report = song(node)
			out.songs[#out.songs + 1] = { kind = node.kind, meter = node.meter, before = before, after = RunState.Hearts(p),
				max = RunState.MaxHearts(p), cleared = report and report.cleared,
				lostHearts = report and (report.lost or 0) / RunState.Lifebars[p.lifebar].perHeart or 0 }
			while report and report.replay and not p.outcome do report = song(node) end
		end
	end
	out.won = p.outcome == "won"
	out.coins = p.coinsEarned
	out.left = p.coins
	out.held = #p.powerups
	out.better = 0
	for _, e in ipairs(p.powerups) do if R.Powerups.Get(e.id).rarity ~= "common" then out.better = out.better + 1 end end
	out.stages = 0
	for _, h in ipairs(p.history) do if h.cleared then out.stages = out.stages + 1 end end
	-- the run as the game saves it in history.json, for tools/sim/calibrate.lua
	out.entry = R.SummaryView.HistoryEntry(run, pn, "sim")
	return out
end

-- -----------------------------------------------------------------------
-- report

local avg = function(list, f)
	local s, n = 0, 0
	for _, x in ipairs(list) do local v = f(x); if v then s, n = s + v, n + 1 end end
	return n > 0 and s / n or 0
end

local line = function(label, results)
	local boss_cols = {}
	for b = 1, 3 do
		local v = avg(results, function(r) return r.atBoss[b] end)
		local reached = avg(results, function(r) return r.atBoss[b] and 1 or 0 end)
		if reached > 0 then boss_cols[#boss_cols + 1] = ("%.1f"):format(v) end
	end
	return ("| %s | %d%% | %.1f | %.0f | %.0f | %.1f | %.1f | %.1f | %s | %d%% |"):format(label,
		math.floor(avg(results, function(r) return r.won and 100 or 0 end) + 0.5),
		avg(results, function(r) return r.stages end),
		avg(results, function(r) return r.coins end),
		avg(results, function(r) return r.left end),
		avg(results, function(r) return r.start end),
		avg(results, function(r) return r.bought end),
		avg(results, function(r) return r.free end),
		table.concat(boss_cols, " / "),
		math.floor(100 * avg(results, function(r) return r.shops > 0 and r.broke / r.shops or nil end) + 0.5))
end

-- tools/sim/bosshp.lua loads this file for its runs, without the report
if SIM_LIBRARY then
	return { load_modules = load_modules, play = play, PROFILES = PROFILES, FLOOR = FLOOR, CEILING = CEILING }
end

print(("Runs per row: %d. Battery, band %d-%d, elites on, no heat."):format(RUNS, FLOOR, CEILING))
print("")
print("| Mode · player · rules | Won | Stages | Coins earned | Coins left | Start | Bought | Free | Held at each boss | Shops with no buy |")
print("|---|---|---|---|---|---|---|---|---|---|")
for _, mode in ipairs({ "quick", "standard" }) do
	for _, profile in ipairs(PROFILES) do
		for _, old in ipairs({ true, false }) do
			local R = load_modules()
			if old then beta01(R) end
			local results = {}
			for i = 1, RUNS do results[i] = play(R, mode, 1000 + i, profile, old) end
			print(line(("%s · %s · %s"):format(mode, profile.name, old and "0.1" or "0.2"), results))
		end
	end
end

-- -----------------------------------------------------------------------
-- buying styles: Standard on 0.2's rules

print("")
print("Buying styles, Standard, Beta 0.2 rules:")
print("")
print("| Player · style | Won | Coins left | Bought | Swaps | Upgrades | Held at the end | Uncommon or rare at the end |")
print("|---|---|---|---|---|---|---|---|")
for _, profile in ipairs(PROFILES) do
	if profile.name ~= "casual" then
		for _, style in ipairs({ "greedy", "saver", "swapper" }) do
			local R = load_modules()
			local results = {}
			for i = 1, RUNS do results[i] = play(R, "standard", 1000 + i, profile, false, style) end
			print(("| %s · %s | %d%% | %.0f | %.1f | %.1f | %.1f | %.1f | %.1f |"):format(profile.name, style,
				math.floor(avg(results, function(r) return r.won and 100 or 0 end) + 0.5),
				avg(results, function(r) return r.left end),
				avg(results, function(r) return r.bought end),
				avg(results, function(r) return r.swaps end),
				avg(results, function(r) return r.upgrades end),
				avg(results, function(r) return r.held end),
				avg(results, function(r) return r.better end)))
		end
	end
end

-- -----------------------------------------------------------------------
-- slots: 5 for the whole run, against one more per mini boss (up to 7)

print("")
print("Slots, greedy buyer: 5 all run, or +1 per mini boss:")
print("")
print("| Mode · player · slots | Won | Coins left | Bought | Upgrades | Held at each boss | Held at the end | Uncommon or rare at the end |")
print("|---|---|---|---|---|---|---|---|")
for _, mode in ipairs({ "standard", "long" }) do
	for _, profile in ipairs(PROFILES) do
		if profile.name ~= "casual" then
			for _, grow in ipairs({ false, true }) do
				local R = load_modules()
				if not grow then R.RunState.Modes[mode].growSlots = nil end
				local results = {}
				for i = 1, RUNS do results[i] = play(R, mode, 1000 + i, profile, false) end
				local at = {}
				for b = 1, 4 do
					local n, sum = 0, 0
					for _, r in ipairs(results) do if r.atBoss[b] then n, sum = n + 1, sum + r.atBoss[b] end end
					if n > 0 then at[#at + 1] = ("%.1f"):format(sum / n) end
				end
				print(("| %s · %s · %s | %d%% | %.0f | %.1f | %.1f | %s | %.1f | %.1f |"):format(mode, profile.name, grow and "grow" or "5",
					math.floor(avg(results, function(r) return r.won and 100 or 0 end) + 0.5),
					avg(results, function(r) return r.left end),
					avg(results, function(r) return r.bought end),
					avg(results, function(r) return r.upgrades end),
					table.concat(at, " / "),
					avg(results, function(r) return r.held end),
					avg(results, function(r) return r.better end)))
			end
		end
	end
end
