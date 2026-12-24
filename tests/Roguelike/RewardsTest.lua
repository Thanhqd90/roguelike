local T, sandbox = ...
local R = sandbox()
local Rewards, RunState, Powerups = R.Rewards, R.RunState, R.Powerups
local test, eq, ok = T.test, T.eq, T.ok

local new_run = function(seed, pool)
	local run = R.Run.New({ startPowerup = false, seed = seed or 99, mode = "standard", lifebar = "battery", songListVersion = 1,
		songs = T.songPool(), powerupPool = pool })
	return run, RunState.GetPlayer(run, "P1")
end

local rarities = function(ids)
	local t = {}
	for i, id in ipairs(ids) do t[i] = Powerups.Get(id).rarity end
	return t
end

test("a reward offers 3 different power-ups", function()
	for seed = 1, 30 do
		local run = new_run(seed)
		local c = Rewards.Offer(run, "P1", "elite", "1-1-3").choices
		eq(#c, 3)
		ok(c[1] ~= c[2] and c[2] ~= c[3] and c[1] ~= c[3], "seed " .. seed)
	end
end)

test("mini boss rewards are uncommon, boss rewards rare", function()
	local run = new_run()
	for _, r in ipairs(rarities(Rewards.Draw(run, "P1", "miniboss", "x", 3))) do eq(r, "uncommon") end
	-- version 1 has exactly 3 rares
	for _, r in ipairs(rarities(Rewards.Draw(run, "P1", "boss", "x", 3))) do eq(r, "rare") end
end)

test("elite rewards are uncommon or better", function()
	local saw_rare = false
	for seed = 1, 60 do
		local run = new_run(seed)
		for _, r in ipairs(rarities(Rewards.Draw(run, "P1", "elite", "e", 3))) do
			ok(r ~= "common")
			if r == "rare" then saw_rare = true end
		end
	end
	ok(saw_rare, "elites should sometimes offer rares")
end)

test("a rarity that runs out falls back to the next one down", function()
	local run, p = new_run()
	Powerups.Gain(p, "Phoenix", 0)
	Powerups.Gain(p, "CalmWaters", 0)
	local r = rarities(Rewards.Draw(run, "P1", "boss", "x", 3))
	eq(r[1], "rare")
	eq(r[2], "rare")
	eq(r[3], "uncommon")
end)

test("rewards never offer a power-up the player holds", function()
	local run, p = new_run()
	Powerups.Gain(p, "Vampire", 0)
	for seed = 1, 20 do
		for _, id in ipairs(Rewards.Draw(run, "P1", "miniboss", "k" .. seed, 3)) do
			ok(id ~= "Vampire")
		end
	end
end)

test("the same reward on the same seed offers the same choices", function()
	local a, b = new_run(5), new_run(5)
	T.same(Rewards.Offer(a, "P1", "elite", "1-3-1").choices, Rewards.Offer(b, "P1", "elite", "1-3-1").choices)
end)

test("taking a reward adds it for free", function()
	local run, p = new_run()
	local choice = Rewards.Offer(run, "P1", "miniboss", "1-5-3").choices[2]
	ok(Rewards.Take(run, "P1", 2))
	eq(p.powerups[1].id, choice)
	eq(p.powerups[1].paid, 0)
	eq(Rewards.Current(p), nil)
end)

test("skipping pays 10 coins", function()
	local run, p = new_run()
	Rewards.Offer(run, "P1", "miniboss", "1-5-3")
	Rewards.Skip(run, "P1")
	eq(p.coins, 10)
	eq(Rewards.Current(p), nil)
end)

test("rewards queue up and are offered one after the other", function()
	local run, p = new_run()
	Rewards.Offer(run, "P1", "elite", "2-1-3")
	Rewards.Offer(run, "P1", "miniboss", "2-1-3")
	Rewards.Offer(run, "P1", "elite", "2-1-3")  -- the same one again: ignored
	eq(#p.rewards, 2)
	eq(Rewards.Current(p).kind, "elite")
	Rewards.Skip(run, "P1")
	eq(Rewards.Current(p).kind, "miniboss")
end)

test("taking with full slots is refused until one is sold", function()
	local run, p = new_run()
	local reward = Rewards.Offer(run, "P1", "miniboss", "1-5-3")
	local offered = {}
	for _, id in ipairs(reward.choices) do offered[id] = true end
	for _, entry in ipairs(Powerups.List) do
		if #p.powerups < 5 and not offered[entry.id] then Powerups.Gain(p, entry.id, 20) end
	end
	local took, reason = Rewards.Take(run, "P1", 1)
	eq(took, false)
	eq(reason, "full")
	Powerups.Sell(p, p.powerups[1].id)
	ok(Rewards.Take(run, "P1", 1))
end)
