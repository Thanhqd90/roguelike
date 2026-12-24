-- -----------------------------------------------------------------------
-- Roguelike: rewards
--
-- A reward offers 3 power-ups plus a skip, which pays 10 coins. Level
-- ups (Levels.lua) wait in the same queue, as kind "level". What it
-- draws from depends on where it came from:
--   elite      uncommon or better (25% rare per choice)
--   miniboss   uncommon
--   boss       rare
-- A mini boss knocked out (BossFight's HP) draws rare instead.
-- If a rarity runs out (the player holds them all, or they're locked), the
-- choices fall back to the next rarity down.
--
-- Each reward draws from its own stream, keyed by where it came from, and
-- rewards waiting to be taken are saved in player.rewards.
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Rewards = {}

Rewards.Choices = 3
Rewards.EliteRareChance = 0.25

local FALLBACK = {
	rare = { "rare", "uncommon", "common" },
	uncommon = { "uncommon", "rare", "common" },
	common = { "common", "uncommon", "rare" },
}

local rarity_for = function(kind, stream, knockout)
	if knockout and (kind == "miniboss" or kind == "boss") then return "rare" end
	if kind == "elite" then
		return stream:Chance(Rewards.EliteRareChance) and "rare" or "uncommon"
	elseif kind == "miniboss" then
		return "uncommon"
	elseif kind == "boss" then
		return "rare"
	elseif kind == "start" then
		return "common"
	end
	error("Rewards: unknown reward kind '" .. tostring(kind) .. "'")
end

-- Power-ups of a rarity the player could take, not already chosen.
local candidates = function(run, player, rarity, chosen)
	local list = {}
	for _, id in ipairs(run.powerupPool) do
		if Roguelike.Powerups.Get(id).rarity == rarity and not chosen[id]
		and not Roguelike.RunState.HasPowerup(player, id) then
			list[#list + 1] = id
		end
	end
	return list
end

-- Draw n power-ups for a reward. key makes the draw independent of every
-- other reward, e.g. the map node's id.
Rewards.Draw = function(run, pn, kind, key, n, knockout)
	local player = Roguelike.RunState.GetPlayer(run, pn)
	local stream = Roguelike.RunState.Stream(run, pn, "rewards", kind .. "/" .. key)
	local chosen, out = {}, {}
	for _ = 1, n do
		for _, rarity in ipairs(FALLBACK[rarity_for(kind, stream, knockout)]) do
			local list = candidates(run, player, rarity, chosen)
			if #list > 0 then
				local id = stream:Pick(list)
				chosen[id] = true
				out[#out + 1] = id
				break
			end
		end
	end
	return out
end

-- Rewards wait in a queue in player.rewards, so two at once (an elite
-- and a level up) are offered one after the other.

-- Queue a reward. Queuing the same kind and key twice does nothing.
-- Returns the queued reward: { id, kind, choices = { power-up ids } }.
-- knockout: the boss was knocked out, so the draw is one rarity higher
Rewards.Offer = function(run, pn, kind, key, knockout)
	local player = Roguelike.RunState.GetPlayer(run, pn)
	local id = kind .. "/" .. key
	for _, r in ipairs(player.rewards) do
		if r.id == id then return r end
	end
	local reward = { id = id, kind = kind, knockout = knockout or nil,
		choices = Rewards.Draw(run, pn, kind, key, Rewards.Choices, knockout) }
	player.rewards[#player.rewards + 1] = reward
	for _, c in ipairs(reward.choices) do Roguelike.Collection.See(player, "powerups", c) end
	return reward
end

-- The reward to show now, or nil.
Rewards.Current = function(player)
	return player.rewards[1]
end

-- Take choice i of the current reward. Returns true, or false and "held"
-- or "full"; when it's "full" the player sells one first (Powerups.Sell)
-- and takes it again.
-- sell: optional, a power-up to sell first to make room (full slots); it
-- refunds its usual sell price. Returns true and the refund, or false and
-- "held" or "full".
-- A rest stop: heal, or a level-up reward without spending XP. It comes
-- first in the queue and can't be skipped.
Rewards.RestChoices = { "RestHeal", "RestLevel" }
Rewards.OfferRest = function(run, pn, node_id)
	local player = Roguelike.RunState.GetPlayer(run, pn)
	table.insert(player.rewards, 1, { id = "rest/" .. node_id, kind = "rest", node = node_id,
		choices = { Rewards.RestChoices[1], Rewards.RestChoices[2] } })
end

Rewards.Take = function(run, pn, i, sell)
	local player = Roguelike.RunState.GetPlayer(run, pn)
	local reward = assert(Rewards.Current(player), "Rewards.Take: no reward is open")
	-- an event's choices (Events.lua): returns true, refund, a line
	if reward.kind == "event" then return Roguelike.Events.Take(run, pn, i, sell) end
	local id = reward.choices[i]
	assert(id, "Rewards.Take: no choice " .. tostring(i))
	if reward.kind == "rest" then
		table.remove(player.rewards, 1)
		if id == "RestHeal" then
			Roguelike.RunState.Heal(player, Roguelike.Heat.RestHealFor(player))
		else
			-- a level-up reward with no level: drawn from its own stream
			local key = "rest/" .. tostring(reward.node)
			table.insert(player.rewards, 1, { id = "level/" .. key, kind = "level", rest = true,
				choices = Roguelike.Levels.Draw(run, pn, key) })
		end
		return true
	end
	if reward.kind == "level" then
		Roguelike.Levels.Apply(run, pn, id)
		table.remove(player.rewards, 1)
		return true
	end
	local RunState = Roguelike.RunState
	if RunState.HasPowerup(player, id) then return false, "held" end
	local refund
	if sell then
		assert(RunState.HasPowerup(player, sell), "Rewards.Take: can't sell '" .. tostring(sell) .. "'")
		refund = Roguelike.Powerups.Sell(player, sell)
	end
	local ok, reason = Roguelike.Powerups.Gain(player, id, 0)
	if not ok then return false, reason end
	table.remove(player.rewards, 1)
	return true, refund
end

-- Skip the current reward for 10 coins. A level up, rest stop or event
-- can't be skipped (an event has its own Leave). A gift from an event
-- (kind "gift", noSkipCoins) is left behind for nothing.
Rewards.Skip = function(run, pn)
	local player = Roguelike.RunState.GetPlayer(run, pn)
	local reward = assert(Rewards.Current(player), "Rewards.Skip: no reward is open")
	assert(reward.kind ~= "level" and reward.kind ~= "rest" and reward.kind ~= "event",
		"Rewards.Skip: a level up, rest stop or event can't be skipped")
	table.remove(player.rewards, 1)
	if not reward.noSkipCoins then Roguelike.RunState.AddCoins(player, Roguelike.Payout.SkipReward) end
end

Roguelike.Rewards = Rewards
return Rewards
