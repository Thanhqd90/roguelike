-- -----------------------------------------------------------------------
-- Old saves check, before a release, so a tester who updates keeps
-- everything:
--   - mid-run saves made with an older release's modules are read and
--     finished with today's (map, shop, rewards, boss fights, results,
--     summary, history, achievements);
--   - a profile's progress.json (achievements, collection, lifetime
--     totals, worn title) and history.json from 40 old runs are read by
--     today's screens, then 40 runs with today's code are added; no total
--     may go down and the worn title must stay.
-- Set PROFILE_HISTORY (lua5.1 -e "PROFILE_HISTORY='x.json'" ...) to write
-- the mixed history, e.g. to try tools/sim/calibrate.lua on it.
--
--   git archive v0.1.0-beta Scripts/Roguelike | tar -x -C <old folder>
--   lua5.1 tools/release/old-saves.lua <old folder> .
--
-- It should end with "errors 0". Each error line names the file it came
-- from: one in the old folder happened before the save was made.
-- -----------------------------------------------------------------------

local old_root, new_root = assert(arg[1], "usage: old-saves.lua <old folder> <theme folder>"), arg[2] or "."
local MODULES = { "Random", "Seed", "RunState", "Payout", "Powerups", "Curses", "Shop", "Rewards", "Map", "Run", "Save",
	"SongPool", "SongResult", "Setup", "MapView", "ShopView", "ResultsView", "SummaryView", "Achievements", "AchievementsView",
	"BossFight", "Loadouts", "Folders", "FoldersView", "Version", "HeartsView", "Levels", "Recovery", "StyleView", "Heat",
	"Daily", "Themes", "Events", "Collection", "CollectionView", "Lifetime", "Titles", "SongLists", "ListView" }
local load = function(root)
	local env = setmetatable({ Roguelike = {} }, { __index = _G })
	for _, name in ipairs(MODULES) do
		local chunk = assert(loadfile(root .. "/Scripts/Roguelike/" .. name .. ".lua"))
		setfenv(chunk, env); chunk()
	end
	return env.Roguelike
end
local OLD, NEW = load(old_root), load(new_root)
local POOL = {}
for meter = 6, 16 do for i = 1, 12 do
	POOL[#POOL + 1] = { id = ("Sim Pack/Song %02d-%02d/Hard"):format(meter, i), title = "Song", artist = "Sim", pack = "Sim Pack",
		meter = meter, bpm = 150, stream = 20, length = 110 }
end end

local lcg = function(seed)
	local s = seed % 2147483647; if s <= 0 then s = s + 2147483646 end
	return function() s = (s * 48271) % 2147483647; return s / 2147483647 end
end

-- one step of a run: rewards, then a node. Returns false when the run is over.
local step = function(R, run, pn, rnd, views)
	local p = R.RunState.GetPlayer(run, pn)
	if p.outcome then return false end
	local guard = 0
	while R.Rewards.Current(p) and guard < 20 do
		guard = guard + 1
		local r = R.Rewards.Current(p)
		local n = #(r.options or r.choices or {})
		local i = n > 0 and math.floor(rnd() * n) + 1 or 1
		local took = R.Rewards.Take(run, pn, i)
		for j = 1, n do if took then break end; took = R.Rewards.Take(run, pn, j) end
		if not took then
			-- a power-up with full slots: skip it; anything else must be taken
			if r.kind == "level" or r.kind == "rest" or r.kind == "event" then
				if #p.powerups > 0 then R.Powerups.Sell(p, p.powerups[1].id) else return false end
			else
				R.Rewards.Skip(run, pn)
			end
		end
	end
	if p.outcome then return false end
	if views then R.MapView.Layout(run, pn); R.MapView.CurseChip(run, pn); R.MapView.Gauge(p) end
	local choices = R.Run.Choices(run, pn)
	if #choices == 0 then return false end
	local id = choices[math.floor(rnd() * #choices) + 1]
	if views then R.MapView.Info(run, pn, id) end
	local node = assert(R.Run.Go(run, pn, id))
	if node.kind == "shop" then
		if views then
			R.ShopView.Items(run, pn); R.ShopView.TopBar(run, pn)
			local v = R.ShopView.New(run, pn)
			for _, b in ipairs({ "MenuRight", "MenuRight", "Start", "MenuRight", "Start", "Start", "MenuDown", "Start", "Start", "MenuUp" }) do
				R.ShopView.Input(v, run, pn, b); R.ShopView.Detail(v, run, pn)
			end
		end
		for slot, offer in ipairs(p.shop and p.shop.offers or {}) do
			if offer and not offer.sold and offer.price <= p.coins then R.Shop.BuyPowerup(run, pn, slot) end
		end
	elseif R.Map.IsSong(node) then
		if views and R.Map.IsBoss(node) then
			local plan = R.BossFight.Plan(run.seed, node, 400, nil, R.BossFight.Tweaks(p))
			local fight = R.BossFight.New(plan, 600)
			for beat = 0, 400, 2 do
				R.BossFight.Update(fight, beat, 0)
				R.BossFight.Judge(fight, ({ "W1", "W1", "W2", "W3", "Miss" })[math.floor(rnd() * 5) + 1])
				R.BossFight.Status(fight, 0)
			end
		end
		local score = 0.9 + rnd() * 0.09
		local lost = math.floor(rnd() * 3) * R.RunState.Lifebars[p.lifebar].perHeart
		local life = math.max(0, p.life - lost)
		local report = R.Run.SongFinished(run, pn, { score = score, counts = { W1 = 300, W2 = 150, W3 = 40, Miss = 3 },
			maxCombo = 200, endCombo = 50, life = life, failed = life <= 0, meter = node.meter })
		if views and report then
			R.ResultsView.PayoutRows(run, pn, report); R.ResultsView.LifeText(p, report); R.ResultsView.Summary(run, pn, report)
		end
	end
	return not p.outcome
end

local made, finished, fails = 0, 0, 0
for seed = 1, 160 do
	local mode = seed % 2 == 0 and "standard" or "quick"
	local lifebar = seed % 4 < 2 and "battery" or "gauge"
	local rules = seed % 3 == 0 and "songs" or nil
	local rnd = lcg(seed * 131)
	local ok, err = pcall(function()
		local run = OLD.Run.New({ seed = seed * 977, mode = mode, lifebar = lifebar, songListVersion = 1,
			bandFloor = 9, bandCeiling = 11, songs = POOL, elites = true, rules = rules, startPowerup = true })
		local stop = 1 + seed % 9
		for _ = 1, stop do if not step(OLD, run, "P1", rnd, false) then break end end
		-- sometimes save inside a shop or with a reward waiting
		local text = OLD.Save.Write(run)
		made = made + 1
		local run2 = assert(NEW.Save.Read(text))
		local guard = 0
		while guard < 60 and step(NEW, run2, "P1", rnd, true) do guard = guard + 1 end
		-- the summary, history, achievements and lifetime with today's code
		NEW.SummaryView.Build(run2, "P1")
		local entry = NEW.SummaryView.HistoryEntry(run2, "P1", "2026-12-24")
		NEW.SummaryView.AddToHistory({}, entry)
		local progress = NEW.Achievements.NewProgress()
		NEW.Achievements.Record(progress, run2, "P1", "2026-12-24")
		NEW.Lifetime.Merge(progress, run2)
		-- and it saves and reads again
		assert(NEW.Save.Read(NEW.Save.Write(run2)))
		finished = finished + 1
	end)
	if not ok then
		fails = fails + 1
		if fails <= 8 then print(("seed %d (%s, %s, %s): %s"):format(seed, mode, lifebar, rules or "roguelike", tostring(err))) end
	end
end
print(("saves made %d, finished with today's code %d, errors %d"):format(made, finished, fails))

-- -----------------------------------------------------------------------
-- profile files: progress.json (achievements, collection, lifetime
-- totals, worn title) and history.json from finished runs with the old
-- modules, then read by today's screens and added to by today's runs

local skipped = 0
local finish = function(R, seed, progress, history)
	local mode = seed % 2 == 0 and "standard" or "quick"
	local lifebar = seed % 4 < 2 and "battery" or "gauge"
	local rules = seed % 3 == 0 and "songs" or nil
	local rnd = lcg(seed * 37)
	local run = R.Run.New({ seed = seed * 1013, mode = mode, lifebar = lifebar, songListVersion = 1,
		bandFloor = 9, bandCeiling = 11, songs = POOL, elites = true, rules = rules, startPowerup = true })
	local guard = 0
	while guard < 80 and step(R, run, "P1", rnd, false) do guard = guard + 1 end
	-- a run the driver couldn't finish (it never sells to make room) is skipped
	if not R.RunState.GetPlayer(run, "P1").outcome then skipped = skipped + 1; return history end
	R.Collection.Record(progress, run, "P1")
	R.Lifetime.Merge(progress, run)
	if R.Lifetime.Announce then R.Lifetime.Announce(progress) end
	R.Achievements.Record(progress, run, "P1", "2026-12-0" .. (seed % 9 + 1))
	return R.SummaryView.AddToHistory(history, R.SummaryView.HistoryEntry(run, "P1", "2026-12-01"))
end

local totals = function(R, progress)
	local t = { earned = R.Achievements.EarnedCount(progress) }
	for _, kind in ipairs({ "bosses", "powerups", "curses" }) do t[kind] = R.Collection.Count(progress, kind) end
	t.lifetime = R.Lifetime.Count(progress)
	return t
end

local profile_ok, profile_err = pcall(function()
	local progress, history = OLD.Achievements.NewProgress(), {}
	for seed = 1, 40 do history = finish(OLD, seed, progress, history) end
	-- wear the first title the old profile earned
	for _, t in ipairs(OLD.Titles.All()) do
		if OLD.Titles.Earned(progress, t.id) then OLD.Titles.Toggle(progress, t.id); break end
	end
	local progress_text, history_text = OLD.Save.Encode(progress), OLD.Save.Encode(history)

	-- today's code reads them the way SaveFile.Progress and History do
	local p2 = NEW.Achievements.Normalize(assert(NEW.Save.Decode(progress_text)))
	local h2 = assert(NEW.Save.Decode(history_text))
	local before = totals(NEW, p2)
	local worn = NEW.Titles.Worn(p2)
	assert(worn == OLD.Titles.Worn(progress), "the worn title changed")
	NEW.Titles.Append("Player 1", p2)

	-- every screen that shows them
	local av = NEW.AchievementsView.New()
	for _, b in ipairs({ "MenuRight", "MenuDown", "Start", "MenuRight", "MenuRight", "MenuDown", "Start", "MenuLeft", "MenuUp" }) do
		NEW.AchievementsView.Input(av, b, p2)
		NEW.AchievementsView.Tabs(av, p2); NEW.AchievementsView.Detail(av, p2); NEW.AchievementsView.Heading(p2)
		for page = 1, #NEW.AchievementsView.Pages do NEW.AchievementsView.Tiles(p2, page) end
	end
	local cv = NEW.CollectionView.New()
	for _, b in ipairs({ "MenuRight", "MenuDown", "MenuRight", "MenuRight", "MenuDown", "MenuLeft", "MenuUp", "MenuRight" }) do
		NEW.CollectionView.Input(cv, b)
		NEW.CollectionView.Tabs(cv, p2); NEW.CollectionView.Tiles(cv, p2); NEW.CollectionView.Detail(cv, p2, "battery")
		NEW.CollectionView.Heading(p2)
	end
	for _, mode in ipairs({ "quick", "standard" }) do NEW.Heat.Unlocked(p2, mode) end
	NEW.Loadouts.Available(p2)
	assert(NEW.Collection.Of(p2).seen.bosses)

	-- worn title changed back by today's code (switch it off and on)
	if worn then NEW.Titles.Toggle(p2, worn); NEW.Titles.Toggle(p2, worn) end

	-- 40 more runs with today's code, onto the same files
	for seed = 41, 80 do h2 = finish(NEW, seed, p2, h2) end
	local after = totals(NEW, p2)
	for k, v in pairs(before) do
		assert(after[k] >= v, ("%s went down: %s to %s"):format(k, tostring(v), tostring(after[k])))
	end
	assert(NEW.Save.Decode(NEW.Save.Encode(p2)) and NEW.Save.Decode(NEW.Save.Encode(h2)))
	print(("profile: %d old runs read, then %d new (%d unfinished skipped); achievements %d -> %d, lifetime %d -> %d, bosses seen %d -> %d, title %s"):format(
		40, 40, skipped, before.earned, after.earned, before.lifetime, after.lifetime, before.bosses, after.bosses, tostring(worn)))
	-- for tools/sim/calibrate.lua: a history with old and new runs
	if PROFILE_HISTORY then local f = assert(io.open(PROFILE_HISTORY, "w")); f:write(NEW.Save.Encode(h2)); f:close() end
end)
if not profile_ok then
	fails = fails + 1
	print("profile files: " .. tostring(profile_err))
end
print(("errors %d"):format(fails))
