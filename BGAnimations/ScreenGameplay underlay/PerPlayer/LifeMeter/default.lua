local player = ...
if SL[ToEnumShortString(player)].ActiveModifiers.HideLifebar then return end
-- Roguelike: a Battery run song shows hearts instead, loaded here so they draw above the header.
-- A full path ("/" first: the theme directory comes without one): LoadActor can't find a relative one from a tail call. If the hearts fail to load anyway,
-- the normal lifebar shows instead, because a load error here would drop the whole underlay.
if Roguelike and Roguelike.Game and Roguelike.Game.Gameplay.ShowsHearts(player) then
	local ok, hearts = pcall(LoadActor, "/" .. THEME:GetCurrentThemeDirectory() .. "BGAnimations/ScreenGameplay underlay/Roguelike/Hearts.lua", Roguelike.Game.Current)
	if ok and hearts then return hearts end
	Warn("Roguelike: the hearts meter didn't load: " .. tostring(hearts))
end

local lifemeter_actor

-- in ITG, we have the choice a "Standard" LifeMeter (at the top of the screen)
-- a "Surround" LifeMeter, which occupies the space behind the arrows,
-- or a "Vertical" LifeMeter, which mimics the sizing and positioning used in ITG2.
if SL.Global.GameMode == "ITG" then
	local lifemeter_type = SL[ToEnumShortString(player)].ActiveModifiers.LifeMeterType or CustomOptionRow("LifeMeterType").Choices[1]
	lifemeter_actor = LoadActor(lifemeter_type .. ".lua", player)
	-- Roguelike: a Gauge run song shows its pressure under the Standard lifebar, once a boss has raised it.
	if lifemeter_type == "Standard" and Roguelike and Roguelike.Game and Roguelike.Game.Gameplay.PressureTag then
		local tag = Roguelike.Game.Gameplay.PressureTag(player)
		if tag then lifemeter_actor = Def.ActorFrame{ lifemeter_actor, tag } end
	end
end

-- Casual doesn't have a LifeMeter, so in Casual GameMode,
-- lifemeter_actor will be returned as nil
return lifemeter_actor