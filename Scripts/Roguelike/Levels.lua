-- -----------------------------------------------------------------------
-- Roguelike: XP and level ups
--
-- Every cleared song earns XP: for clearing it, for its difficulty label,
-- for the plate and for the score. A full bar is a level up, and each
-- level up offers 3 rewards to pick 1 from (no skip). Level ups wait in
-- the same queue as power-up rewards (Rewards.lua, kind "level"), so the
-- map shows them on its reward screen.
--
-- XP to the next level: 40 from level 1, then 10 more each level. A
-- Standard run levels up about 3 times, a Quick run about twice.
--
-- player.levelUps counts the levels gained (the player's level is
-- levelUps + 1) and player.xp is the XP into the current level.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Levels = {}

Levels.FirstLevel = 40
Levels.Step = 10

-- XP for a cleared song.
Levels.ClearXP = 10
Levels.TierXP = { easy = 0, normal = 5, hard = 10, elite = 15, miniboss = 20, boss = 30 }
Levels.PlateXP = { quad = 10, fec = 6, fc = 3, fewbreaks = 1, clear = 0 }
-- +1 per percent of score above 90%, up to +10
Levels.ScoreFrom, Levels.ScoreMax = 0.90, 10

Levels.Choices = 3

local floor, min, max = math.floor, math.min, math.max

-- The player's level: 1, 2, 3...
Levels.Level = function(player)
	return (player.levelUps or 0) + 1
end

-- XP needed to go from this level to the next.
Levels.Needed = function(level)
	return Levels.FirstLevel + Levels.Step * (level - 1)
end

-- XP for a cleared song: the total and its parts, a list of { label, xp }.
-- song: { tier = a key of Levels.TierXP, plate, score (0 to 1) }
Levels.SongXP = function(song)
	local parts = { { "Clear", Levels.ClearXP } }
	local tier = Levels.TierXP[song.tier] or 0
	if tier > 0 then
		local names = { normal = "Normal", hard = "Hard", elite = "Elite", miniboss = "Mini boss", boss = "Boss" }
		parts[#parts + 1] = { names[song.tier], tier }
	end
	local plate = Levels.PlateXP[song.plate] or 0
	if plate > 0 then parts[#parts + 1] = { "Plate", plate } end
	local score = max(0, min(Levels.ScoreMax, floor(((song.score or 0) - Levels.ScoreFrom) * 100 + 1e-9)))
	if score > 0 then parts[#parts + 1] = { "Score", score } end
	local total = 0
	for _, p in ipairs(parts) do total = total + p[2] end
	return total, parts
end

-- -----------------------------------------------------------------------
-- rewards

local per_heart = function(player) return Roguelike.RunState.Lifebars[player.lifebar].perHeart end

local coins_of = function(player)
	return floor(30 * Roguelike.Shop.PriceRise ^ player.bossesBeaten + 0.5)
end

-- available(player) says whether it can be offered now.
Levels.Rewards = {
	{ id = "MaxHeart",
		available = function(player) return player.maxLife < Roguelike.RunState.Cap(player) end },
	{ id = "Heal", available = function() return true end },
	{ id = "Coins", available = function() return true end },
	{ id = "Lucky", available = function(player) return not player.eliteRareBoost end },
	-- these two stack for the rest of the run, up to BossFight's max picks
	{ id = "ThickSkin",
		available = function(player) return (player.thickSkin or 0) < Roguelike.BossFight.ThickSkinMax end },
	{ id = "Focus",
		available = function(player) return (player.focus or 0) < Roguelike.BossFight.FocusMax end },
}

Levels.ById = {}
for _, r in ipairs(Levels.Rewards) do Levels.ById[r.id] = r end

-- The Heal reward in hearts, with Iron 2's extra heart (Themes.lua).
Levels.HealHearts = function(player)
	local n = Roguelike.RunState.HeartAmounts.levelHeal
	return n + Roguelike.Themes.HealBonus(player, n)
end

-- What a reward card shows: { name, short, text }.
Levels.Describe = function(player, id)
	local RunState = Roguelike.RunState
	local gauge = player.lifebar == "gauge"
	local pct = function(hearts) return hearts * per_heart(player) / 10 end
	if id == "MaxHeart" then
		local n = RunState.HeartAmounts.levelUp
		if gauge then
			return { name = "+" .. pct(n) .. "% Max Gauge", short = "MAX", text = ("Your gauge grows by %d%%, and the new part is full."):format(pct(n)) }
		end
		return { name = "+" .. n .. " Max Heart", short = "MAX", text = "Your max grows by " .. n .. ", and the new heart is full." }
	elseif id == "Heal" then
		local n = Levels.HealHearts(player)
		if gauge then
			return { name = "Heal " .. pct(n) .. "%", short = "HP", text = ("Heal %d%% of the gauge, up to your max."):format(pct(n)) }
		end
		return { name = "Heal " .. n .. " Hearts", short = "HP", text = "Heal " .. n .. " hearts, up to your max." }
	elseif id == "Coins" then
		local c = coins_of(player)
		return { name = "+" .. c .. " Coins", short = "$", text = c .. " coins now, to spend in the next shop." }
	elseif id == "Lucky" then
		return { name = "Lucky Find", short = "LCK", text = "The next shop's power-ups have a " .. Roguelike.Shop.EliteRare .. "% chance to be rare." }
	elseif id == "ThickSkin" then
		local BossFight, n = Roguelike.BossFight, player.thickSkin or 0
		return { name = "Thick Skin", short = "SKN",
			text = ("Attacks last %d%% shorter for the rest of the run. Stacks: %d of %d taken."):format(
				BossFight.ThickSkinCut, n, BossFight.ThickSkinMax) }
	elseif id == "Focus" then
		local BossFight, n = Roguelike.BossFight, player.focus or 0
		return { name = "Focus", short = "FOC",
			text = ("The counter meter starts each song %d%% fuller, for the rest of the run. Stacks: %d of %d taken."):format(
				BossFight.FocusStart, n, BossFight.FocusMax) }
	end
	error("Levels: unknown reward '" .. tostring(id) .. "'")
end

-- Draw the choices for a level up. Each level draws from its own stream.
Levels.Draw = function(run, pn, level)
	local RunState = Roguelike.RunState
	local player = RunState.GetPlayer(run, pn)
	local list = {}
	for _, r in ipairs(Levels.Rewards) do
		if r.available(player) then list[#list + 1] = r.id end
	end
	local stream = RunState.Stream(run, pn, "rewards", "level/" .. level)
	local shuffled = stream:Shuffle(list)
	local out = {}
	-- keep the list's order on the cards, so the same rewards always sit
	-- in the same places
	local picked = {}
	for i = 1, min(Levels.Choices, #shuffled) do picked[shuffled[i]] = true end
	for _, id in ipairs(list) do
		if picked[id] then out[#out + 1] = id end
	end
	return out
end

-- Take a level-up reward.
Levels.Apply = function(run, pn, id)
	local RunState = Roguelike.RunState
	local player = RunState.GetPlayer(run, pn)
	if id == "MaxHeart" then
		RunState.GrowMaxLife(player, RunState.HeartAmounts.levelUp)
	elseif id == "Heal" then
		RunState.Heal(player, Levels.HealHearts(player))
	elseif id == "Coins" then
		RunState.AddCoins(player, coins_of(player))
	elseif id == "Lucky" then
		player.eliteRareBoost = true
	elseif id == "ThickSkin" then
		player.thickSkin = (player.thickSkin or 0) + 1
	elseif id == "Focus" then
		player.focus = (player.focus or 0) + 1
	else
		error("Levels: unknown reward '" .. tostring(id) .. "'")
	end
end

-- -----------------------------------------------------------------------
-- gaining XP

-- Add XP. Each level gained queues a level-up reward. Returns the levels
-- gained.
Levels.Add = function(run, pn, xp)
	local RunState = Roguelike.RunState
	local player = RunState.GetPlayer(run, pn)
	player.xp = (player.xp or 0) + xp
	player.levelUps = player.levelUps or 0
	local gained = 0
	while player.xp >= Levels.Needed(Levels.Level(player)) do
		player.xp = player.xp - Levels.Needed(Levels.Level(player))
		player.levelUps = player.levelUps + 1
		gained = gained + 1
		local level = Levels.Level(player)
		local reward = { id = "level/" .. level, kind = "level", level = level, choices = Levels.Draw(run, pn, level) }
		player.rewards[#player.rewards + 1] = reward
	end
	return gained
end

Roguelike.Levels = Levels
return Levels
