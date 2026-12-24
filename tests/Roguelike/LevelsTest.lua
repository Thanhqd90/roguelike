local T, sandbox = ...
local R = sandbox()
local Levels, RunState, Rewards = R.Levels, R.RunState, R.Rewards
local test, eq, ok = T.test, T.eq, T.ok

local new_run = function(seed, lifebar)
	local run = R.Run.New({ seed = seed or 4, mode = "standard", lifebar = lifebar or "battery",
		songListVersion = 1, songs = T.songPool() })
	return run, RunState.GetPlayer(run, "P1")
end

test("levels: 40 XP to level 2, then 10 more each level", function()
	eq(Levels.Needed(1), 40)
	eq(Levels.Needed(2), 50)
	eq(Levels.Needed(3), 60)
	local _, p = new_run()
	eq(Levels.Level(p), 1)
	eq(p.xp, 0)
end)

test("levels: a song's XP from clearing, difficulty, plate and score", function()
	local xp, parts = Levels.SongXP({ tier = "hard", plate = "fec", score = 0.9742 })
	eq(xp, 10 + 10 + 6 + 7)
	eq(#parts, 4)
	eq(parts[2][1], "Hard")
	eq(Levels.SongXP({ tier = "easy", plate = "clear", score = 0.85 }), 10)
	eq(Levels.SongXP({ tier = "boss", plate = "quad", score = 1 }), 10 + 30 + 10 + 10)
end)

test("levels: a full bar levels up and queues 3 rewards to pick from", function()
	local run, p = new_run()
	eq(Levels.Add(run, "P1", 39), 0)
	eq(#p.rewards, 0)
	eq(Levels.Add(run, "P1", 5), 1)
	eq(Levels.Level(p), 2)
	eq(p.xp, 4)
	local r = Rewards.Current(p)
	eq(r.kind, "level")
	eq(r.level, 2)
	eq(#r.choices, 3)
	-- two at once
	eq(Levels.Add(run, "P1", 46 + 60), 2)
	eq(Levels.Level(p), 4)
	eq(#p.rewards, 3)
end)

test("levels: the choices are the same every time for a seed", function()
	local a, pa = new_run(9)
	local b, pb = new_run(9)
	Levels.Add(a, "P1", 40)
	Levels.Add(b, "P1", 40)
	eq(table.concat(Rewards.Current(pa).choices, ","), table.concat(Rewards.Current(pb).choices, ","))
end)

test("levels: each reward does what it says", function()
	local run, p = new_run()
	RunState.Damage(p, 3)
	Levels.Apply(run, "P1", "MaxHeart")
	eq(p.maxLife, 6); eq(p.life, 3)
	eq(Levels.ById.Heal, nil, "no Heal reward: rest stops and the shop heal")
	local coins = p.coins
	Levels.Apply(run, "P1", "Coins")
	eq(p.coins, coins + 30)
	Levels.Apply(run, "P1", "Lucky")
	eq(p.eliteRareBoost, true)
	eq(R.Shop.RareOdds(p), R.Shop.EliteRare)
end)

test("levels: no +1 Max Heart at the cap, no Lucky Find while it's already on", function()
	for seed = 1, 20 do
		local run, p = new_run(seed)
		p.maxLife = RunState.Cap(p)
		p.eliteRareBoost = true
		p.thickSkin, p.focus = R.BossFight.ThickSkinMax, R.BossFight.FocusMax
		Levels.Add(run, "P1", 40)
		local choices = Rewards.Current(p).choices
		eq(table.concat(choices, ","), "Coins")
	end
end)

test("levels: Thick Skin and Focus stack up to 3 picks, then stop being offered", function()
	local run, p = new_run(1)
	eq(p.thickSkin, 0)
	eq(p.focus, 0)
	Levels.Apply(run, "P1", "ThickSkin")
	Levels.Apply(run, "P1", "ThickSkin")
	Levels.Apply(run, "P1", "Focus")
	eq(p.thickSkin, 2)
	eq(p.focus, 1)
	local t = R.BossFight.Tweaks(p)
	eq(t.lengthScale, 0.8)
	eq(t.meterStart, 20)
	eq(Levels.Describe(p, "ThickSkin").text, "Attacks last 10% shorter for the rest of the run. Stacks: 2 of 3 taken.")
	eq(Levels.Describe(p, "Focus").text, "The counter meter starts each song 20% fuller, for the rest of the run. Stacks: 1 of 3 taken.")
	Levels.Apply(run, "P1", "ThickSkin")
	for level = 1, 30 do
		for _, id in ipairs(Levels.Draw(run, "P1", level)) do ok(id ~= "ThickSkin", "Thick Skin at 3 picks") end
	end
end)

test("levels: a level up can't be skipped; taking one applies it", function()
	local run, p = new_run()
	Levels.Add(run, "P1", 40)
	T.raises(function() Rewards.Skip(run, "P1") end)
	local id = Rewards.Current(p).choices[1]
	ok(Rewards.Take(run, "P1", 1))
	eq(Rewards.Current(p), nil)
	if id == "MaxHeart" then eq(p.maxLife, 6) end
end)

test("levels: cards describe themselves on each lifebar", function()
	local _, p = new_run()
	eq(Levels.Describe(p, "MaxHeart").name, "+1 Max Heart")
	eq(Levels.Describe(p, "Coins").name, "+30 Coins")
	local grun, g = new_run(nil, "gauge")
	eq(Levels.Describe(g, "MaxHeart").name, "+10% Max Gauge")
	g.life = 800
	Levels.Apply(grun, "P1", "MaxHeart")
	eq(g.maxLife, 1200, "on Gauge a level-up grows the bar 10%")
	eq(g.life, 900, "and the new part is full")
	g.maxLife = 1500
	ok(not R.RunState.GrowMaxLife(g), "the cap is still 150%")
	g.bossesBeaten = 1
	eq(Levels.Describe(g, "Coins").name, "+35 Coins")
end)

test("levels: no level ups after the final boss", function()
	local run, p = new_run(nil)
	p.xp = 39
	-- walk to the final boss and beat it
	while not p.outcome do
		T.passRewards(R, run, "P1")
		local node = R.Run.Go(run, "P1", R.Run.Choices(run, "P1")[1])
		if R.Map.IsSong(node) then
			R.Run.SongFinished(run, "P1", { score = 0.97, counts = { W1 = 400 }, maxCombo = 400, endCombo = 400, life = p.life })
		end
	end
	eq(p.outcome, "won")
	eq(#p.rewards, 0)
end)
