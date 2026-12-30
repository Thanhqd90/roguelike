local T, sandbox = ...
local R = sandbox()
local Themes, Powerups, Run, RunState, Shop, Rewards, Levels, BossFight, Map, Heat =
	R.Themes, R.Powerups, R.Run, R.RunState, R.Shop, R.Rewards, R.Levels, R.BossFight, R.Map, R.Heat
local test, eq, ok = T.test, T.eq, T.ok

local POOL = T.songPool()

local new_run = function(extra)
	local o = { seed = 4242, mode = "standard", lifebar = "battery", songListVersion = 1,
		bandFloor = 9, bandCeiling = 11, songs = POOL }
	for k, v in pairs(extra or {}) do o[k] = v end
	if o.startPowerup == nil then o.startPowerup = false end
	local run = Run.New(o)
	return run, RunState.GetPlayer(run, "P1")
end

local give = function(p, ids)
	for _, id in ipairs(ids) do assert(Powerups.Gain(p, id, 20), id) end
end

local per = function(p) return RunState.Lifebars[p.lifebar].perHeart end

-- a clean song that ends on life, with optional changes
local result = function(life, extra)
	local r = { score = 0.93, counts = { W1 = 300, W2 = 40, W3 = 5, Miss = 2 }, maxCombo = 120, endCombo = 60,
		life = life, failed = false }
	for k, v in pairs(extra or {}) do r[k] = v end
	return r
end

-- go to the first song choice and finish it
local play = function(run, p, r)
	T.passRewards(R, run, "P1")
	local node
	for _, id in ipairs(Run.Choices(run, "P1")) do
		if Map.IsSong(Map.Node(run.map, id)) then node = id break end
	end
	Run.Go(run, "P1", node)
	RunState.StartSong(p)
	return Run.SongFinished(run, "P1", r)
end

-- -----------------------------------------------------------------------
-- the catalog

test("every power-up has one of the five themes", function()
	local n = {}
	for _, p in ipairs(Powerups.List) do
		ok(Themes.ById[p.theme], p.id .. " has a theme")
		n[p.theme] = (n[p.theme] or 0) + 1
	end
	eq(n.iron, 7)
	eq(n.flow, 5)
	eq(n.storm, 5)
	eq(n.hoard, 4)
	eq(n.tinker, 5)
end)

test("a bonus is on at 2 and 3 of a theme, and the build bar says which", function()
	local _, p = new_run()
	eq(Themes.BarText(p), nil)
	give(p, { "Grip" })
	eq(Themes.TierFor(Themes.Count(p, "iron")), 0)
	give(p, { "Mender", "SteadyEyes", "ChargedUp", "ThrillSeeker" })
	eq(Themes.TierFor(Themes.Count(p, "iron")), 2)
	eq(Themes.TierFor(Themes.Count(p, "storm")), 3)
	eq(Themes.BarText(p), "IRON 2/3 \194\183 STORM 3/3")
end)

test("a card says what taking the power-up would switch on", function()
	local _, p = new_run()
	give(p, { "Grip" })
	local card = Themes.Card(p, "Mender")
	eq(card.name, "IRON")
	eq(card.unlocks, 2)
	ok(card.line:find("IRON 1 \226\134\146 2: heals %+1 heart"), card.line)
	eq(Themes.Card(p, "Interest").line, "HOARD 0 \226\134\146 1")
	eq(Themes.Card(p, "Grip").line, "IRON 1/3", "a held one shows the count")
	give(p, { "Mender", "Shield" })
	eq(Themes.Card(p, "SoftStep").line, "IRON 3/3", "past 3 nothing more switches on")
end)

test("gauge runs say a heart as a share of the gauge", function()
	local _, p = new_run({ lifebar = "gauge" })
	give(p, { "Grip" })
	ok(Themes.Card(p, "Mender").line:find("heals %+5%%"), Themes.Card(p, "Mender").line)
	ok(Themes.Text("storm", 2, p):find("heals 5%%"))
end)

test("selling warns only when it switches a bonus off", function()
	local _, p = new_run()
	give(p, { "Grip", "Mender", "Interest" })
	ok(Themes.SellWarning(p, "Grip"):find("Selling drops IRON 2"))
	eq(Themes.SellWarning(p, "Interest"), nil)
	give(p, { "Shield" })
	ok(Themes.SellWarning(p, "Grip"):find("IRON 3"), "3 down to 2 drops the 3 bonus")
end)

-- -----------------------------------------------------------------------
-- IRON

test("Iron 2: rest stops, the shop and heal power-ups heal 1 more; Mender doesn't", function()
	local _, p = new_run()
	local rest, shop = Heat.RestHealFor(p), Shop.HealHearts(p)
	give(p, { "Grip", "Mender", "FullComboHeal" })
	eq(Heat.RestHealFor(p), rest + 1)
	eq(Shop.HealHearts(p), shop + 1)
	local hearts, fired = Powerups.HealsAfterSong(p, { plate = "fc", maxCombo = 50 })
	local amounts = RunState.HeartAmounts
	eq(hearts, amounts.fullComboHeal + 1 + amounts.mender)
	eq(#fired, 2)
end)

test("Iron 3: the first heart lost in a song comes back after it", function()
	local run, p = new_run()
	give(p, { "Grip", "Mender", "SoftStep" })
	local before = p.life
	local report = play(run, p, result(before - 2 * per(p)))
	ok(p.life >= before - 1 * per(p), "lost 2, 1 came back (and Mender healed)")
	local back = false
	for _, f in ipairs(report.fired) do if f.id == "Iron" then back = true end end
	ok(back, "the results say so")
	eq(report.lost, 1 * per(p))
end)

test("Iron 3 does nothing for a song with no hearts lost, or a fail", function()
	local run, p = new_run()
	give(p, { "Grip", "Mender", "SoftStep" })
	local report = play(run, p, result(p.life))
	for _, f in ipairs(report.fired) do ok(f.id ~= "Iron") end
	eq(Themes.IronRefundFor(p), 1)
end)

-- -----------------------------------------------------------------------
-- FLOW

test("Flow 2 pays +10% at 96%; Flow 3 pays +1% per 20 max combo, up to +30%", function()
	local _, p = new_run()
	give(p, { "FullComboHeal", "Vampire" })
	eq((Themes.PayBonus(p, { score = 0.95, maxCombo = 400 })), 0)
	eq((Themes.PayBonus(p, { score = 0.96, maxCombo = 400 })), 10)
	give(p, { "StreakFever" })
	eq((Themes.PayBonus(p, { score = 0.5, maxCombo = 250 })), 12)
	eq((Themes.PayBonus(p, { score = 0.5, maxCombo = 2000 })), 30)
	eq((Themes.PayBonus(p, { score = 0.97, maxCombo = 19 })), 10)
end)

test("Clean Sweep pays +20% for a song with no Misses", function()
	local _, p = new_run()
	give(p, { "CleanSweep" })
	eq(Powerups.ForPayout(p, { score = 0.9, plate = "none", misses = 0 }).bonusPercent, 20)
	eq(Powerups.ForPayout(p, { score = 0.9, plate = "none", misses = 1 }).bonusPercent, 0)
end)

test("theme bonuses show on the results' Bonuses row", function()
	local run, p = new_run()
	give(p, { "FullComboHeal", "Vampire" })
	local report = play(run, p, result(p.life, { score = 0.97 }))
	local named = false
	for _, n in ipairs(report.bonusNames) do if n == "Flow 2" then named = true end end
	ok(named)
end)

-- -----------------------------------------------------------------------
-- STORM

test("Storm 2: a song with 3 or more attacks heals 1 after it", function()
	local _, p = new_run()
	give(p, { "SteadyEyes", "ChargedUp" })
	eq((Powerups.HealsAfterSong(p, { plate = "none", maxCombo = 0, attacks = 2 })), 0)
	eq((Powerups.HealsAfterSong(p, { plate = "none", maxCombo = 0, attacks = 3 })), 1)
end)

test("Storm 3: boss and elite songs pay +25%", function()
	local _, p = new_run()
	give(p, { "SteadyEyes", "ChargedUp", "ThrillSeeker" })
	eq((Themes.PayBonus(p, { tier = "hard" })), 0)
	eq((Themes.PayBonus(p, { tier = "elite" })), 25)
	eq((Themes.PayBonus(p, { tier = "miniboss" })), 25)
	eq((Themes.PayBonus(p, { tier = "boss" })), 25)
end)

test("Storm Chaser: Hard songs and elites throw 1 more attack and pay +20%", function()
	local _, p = new_run()
	local hard = { id = "3-1", kind = "song", tier = "hard" }
	local normal = { id = "3-2", kind = "song", tier = "normal" }
	local before = #BossFight.Plan(5, hard, 400, nil, BossFight.Tweaks(p)).attacks
	local calm = #BossFight.Plan(5, normal, 400, nil, BossFight.Tweaks(p)).attacks
	give(p, { "StormChaser" })
	eq(#BossFight.Plan(5, hard, 400, nil, BossFight.Tweaks(p)).attacks, before + 1)
	eq(#BossFight.Plan(5, normal, 400, nil, BossFight.Tweaks(p)).attacks, calm, "Normal songs don't change")
	eq(Powerups.ForPayout(p, { score = 0.9, plate = "none", tier = "hard" }).bonusPercent, 20)
	eq(Powerups.ForPayout(p, { score = 0.9, plate = "none", tier = "easy" }).bonusPercent, 0)
	ok(BossFight.TweakNames(p).hurts[1] == "Storm Chaser")
end)

test("the counter meter counts attacks met at least half full", function()
	local plan = { attacks = { { kind = "Hidden", start = 8, stop = 16 }, { kind = "Drunk", start = 40, stop = 48 } },
		limit = 200, meterStart = 60 }
	local fight = BossFight.New(plan)
	BossFight.Update(fight, 8.1, 0)
	eq(fight.charged, 1, "started at 60")
	BossFight.Update(fight, 40.1, 0)
	eq(fight.charged, 1, "the meter was spent")
end)

test("Lightning Rod: +2 coins per charged attack, after the payout", function()
	local run, p = new_run()
	give(p, { "LightningRod" })
	local coins = p.coins
	local report = play(run, p, result(p.life, { charged = 3 }))
	eq(report.extraCoins, 6)
	eq(p.coins, coins + report.payout.coins + 6 + (report.interest or 0))
end)

-- -----------------------------------------------------------------------
-- HOARD

test("Hoard 2: +3 coins after every cleared song", function()
	local run, p = new_run()
	give(p, { "Interest", "Bargain" })
	local report = play(run, p, result(p.life))
	eq(report.extraCoins, 3)
end)

test("Hoard 3: one shop power-up on sale at half price, the stock unchanged", function()
	local run, p = new_run()
	local run2, p2 = new_run()
	give(p, { "Interest", "Bargain", "GradeInsurance" })
	give(p2, { "Interest", "Bargain", "Grip" })
	p.coins, p2.coins = 500, 500  -- early shops only offer what fits
	local shop = Shop.Open(run, "P1", "9-9")
	local plain = Shop.Open(run2, "P1", "9-9")
	local sales = 0
	for i, offer in ipairs(shop.offers) do
		eq(offer.id, plain.offers[i].id, "same stock")
		if offer.sale then
			sales = sales + 1
			eq(offer.price, math.ceil(plain.offers[i].price / 2))
		else
			eq(offer.price, plain.offers[i].price)
		end
	end
	eq(sales, 1)
	for _, offer in ipairs(plain.offers) do ok(not offer.sale) end
end)

test("Piggy Bank sells for what you paid plus the interest saved in it", function()
	local run, p = new_run()
	give(p, { "Interest", "PiggyBank" })
	p.coins = 50
	local report = play(run, p, result(p.life))
	ok(report.interest > 0)
	eq(Powerups.SellValue(p, "PiggyBank"), 20 + report.interest)
	eq(Powerups.SellValue(p, "Interest"), 10, "others still sell for half")
	local coins = p.coins
	eq(Powerups.Sell(p, "PiggyBank"), 20 + report.interest)
	eq(p.coins, coins + 20 + report.interest)
	eq(p.piggy, nil)
end)

-- -----------------------------------------------------------------------
-- TINKER

test("Tinker 2: one free song swap per stretch", function()
	local run, p = new_run()
	give(p, { "MineSweeper", "CalmWaters" })
	eq(Run.SwapsLeft(run, "P1"), 1)
	local id
	for _, c in ipairs(Run.Choices(run, "P1")) do
		if Run.CanChangeSong(run, c) then id = c break end
	end
	local before = Run.Song(run, "P1", id)
	local options = Run.SwapOptions(run, "P1", POOL, id, "Swap")
	eq(#options, 1)
	Run.TakeSwap(run, "P1", id, options[1], "Swap")
	ok(Run.Song(run, "P1", id).id ~= before.id)
	eq(Run.Song(run, "P1", id).meter, before.meter)
	eq(Run.SwapsLeft(run, "P1"), 0)
	eq(select(2, Run.SwapOptions(run, "P1", POOL, id, "Swap")), "none left")
	ok(RunState.HasPowerup(p, "MineSweeper"), "no power-up is used up")
end)

test("Tinker 3: a swap offers 2 different songs at the same meter, the same every time", function()
	local run, p = new_run()
	give(p, { "MineSweeper", "CalmWaters", "Reroll" })
	local id
	for _, c in ipairs(Run.Choices(run, "P1")) do
		if Run.CanChangeSong(run, c) then id = c break end
	end
	local meter = Run.Song(run, "P1", id).meter
	local a = Run.SwapOptions(run, "P1", POOL, id, "Swap")
	local b = Run.SwapOptions(run, "P1", POOL, id, "Swap")
	eq(#a, 2)
	ok(a[1].id ~= a[2].id)
	eq(a[1].meter, meter)
	eq(a[2].meter, meter)
	eq(a[1].id, b[1].id)
	eq(a[2].id, b[2].id)
	local r = Run.SwapOptions(run, "P1", POOL, id, "Reroll")
	eq(#r, 2, "Reroll offers 2 too")
	Run.TakeSwap(run, "P1", id, r[2], "Reroll")
	ok(not RunState.HasPowerup(p, "Reroll"))
	eq(Run.SwapsLeft(run, "P1"), 1, "the free swap is still there")
end)

test("Reroll alone still gives the same song as before themes", function()
	local run, p = new_run()
	local run2, p2 = new_run()
	give(p, { "Reroll" })
	give(p2, { "Reroll" })
	local id
	for _, c in ipairs(Run.Choices(run, "P1")) do
		if Run.CanChangeSong(run, c) then id = c break end
	end
	eq(#Run.SwapOptions(run, "P1", POOL, id, "Reroll"), 1)
	eq(Run.UseReroll(run, "P1", POOL, id).id, Run.UseReroll(run2, "P1", POOL, id).id)
end)

test("Spare Parts brings used-up one-time power-ups back after a boss", function()
	local _, p = new_run()
	give(p, { "Reroll", "SpareParts" })
	Powerups.UseUp(p, "Reroll")
	ok(not RunState.HasPowerup(p, "Reroll"))
	T.same(Powerups.Restock(p), { "Reroll" })
	ok(RunState.HasPowerup(p, "Reroll"))
	eq(p.usedUp, nil)
end)

test("without Spare Parts, used-up power-ups stay gone", function()
	local _, p = new_run()
	give(p, { "Reroll" })
	Powerups.UseUp(p, "Reroll")
	T.same(Powerups.Restock(p), {})
	give(p, { "SpareParts" })
	T.same(Powerups.Restock(p), {}, "buying it later doesn't bring back older ones")
end)

test("nothing in a theme touches boss twists", function()
	local run, p = new_run()
	give(p, { "MineSweeper", "CalmWaters", "Reroll", "Grip", "Mender" })
	local boss
	for _, n in pairs(run.map.nodes) do if n.kind == "boss" then boss = n end end
	p.position = boss.id
	local mods = Run.SongMods(run, "P1")
	eq(mods.twist, R.Curses.TwistFor(boss.boss) and R.Curses.TwistFor(boss.boss).id or nil)
end)
