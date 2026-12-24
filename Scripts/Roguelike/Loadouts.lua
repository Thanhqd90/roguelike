-- -----------------------------------------------------------------------
-- Roguelike: starting loadouts
--
-- A loadout is picked on run setup and changes how a run starts, like a
-- character in Slay the Spire or a deck in Balatro. Standard is always
-- there; achievements unlock the others (Boss Hunter gives Tank, Precision
-- Run gives Precision).
--
--   hearts     hearts added to (or taken from) the start and the cap
--   priceUp    percent added to every shop price
--   powerup    a power-up the run starts with, free (it sells for 10)
--   text       what setup says on Battery; gaugeText on Gauge
--
-- Plain Lua only: no engine calls, so it can be tested outside ITGmania.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}

local Loadouts = {}

local floor = math.floor

Loadouts.List = {
	{ id = "Standard",  name = "Standard",  hearts = 0,
		text = "The usual hearts and normal prices.", gaugeText = "The usual gauge and normal prices." },
	{ id = "Tank",      name = "Tank",      hearts = 2, priceUp = 20, achievement = "BossHunter",
		text = "2 more hearts, but shop prices are 20% higher.", gaugeText = "10% more gauge, but shop prices are 20% higher." },
	{ id = "Precision", name = "Precision", hearts = -1, powerup = "PlateUpgrade", achievement = "PrecisionRun",
		text = "1 fewer heart, but you start with Plate Upgrade.", gaugeText = "5% less gauge, but you start with Plate Upgrade." },
}

Loadouts.ById = {}
for _, l in ipairs(Loadouts.List) do Loadouts.ById[l.id] = l end

Loadouts.Default = "Standard"

-- The ids a profile can pick, in list order. nil progress (a guest) gives
-- Standard only.
Loadouts.Available = function(progress)
	local earned = progress and progress.earned or {}
	local ids = {}
	for _, l in ipairs(Loadouts.List) do
		if not l.achievement or earned[l.achievement] then ids[#ids + 1] = l.id end
	end
	return ids
end

-- Set a new run's player up for the loadout.
Loadouts.Apply = function(player, id)
	local l = Loadouts.ById[id]
	assert(l, "Loadouts.Apply: unknown loadout '" .. tostring(id) .. "'")
	local RunState = Roguelike.RunState
	local units = l.hearts * RunState.Lifebars[player.lifebar].perHeart
	player.life = player.life + units
	player.maxLife = player.maxLife + units
	player.capBonus = (player.capBonus or 0) + units
	player.priceUp = (player.priceUp or 0) + (l.priceUp or 0)
	if l.powerup then Roguelike.Powerups.Gain(player, l.powerup, 0) end
end

Roguelike.Loadouts = Loadouts
return Loadouts
