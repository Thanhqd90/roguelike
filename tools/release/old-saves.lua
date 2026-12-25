-- -----------------------------------------------------------------------
-- Old saves check, before a release: makes mid-run saves with an older
-- release's modules, then reads and finishes them with today's (map,
-- shop, rewards, boss fights, results, summary, history, achievements),
-- so a tester who updates in the middle of a run can carry on.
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
