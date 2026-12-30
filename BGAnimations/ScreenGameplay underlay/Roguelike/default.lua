-- -----------------------------------------------------------------------
-- Roguelike: a run's song. Loaded from ../default.lua. Does nothing unless
-- Gameplay.Prepare set up the song this screen is playing; see
-- Scripts/RoguelikeGame/Gameplay.lua for the steps.
-- -----------------------------------------------------------------------

local session = Roguelike and Roguelike.Game and Roguelike.Game.Current
if not (session and session.playing) then return Def.Actor{} end

local Gameplay = Roguelike.Game.Gameplay

local t = Def.ActorFrame{
	Name="RoguelikeSong",
	-- the life meter exists by now
	OnCommand=function(self)
		Gameplay.SongStarted(session)
		self:SetUpdateFunction(function() Gameplay.Update(session) end)
	end,
	LifeChangedMessageCommand=function(self, params) Gameplay.LifeChanged(session, params) end,
	JudgmentMessageCommand=function(self, params) Gameplay.Judgment(session, params) end,
	-- the song ended or was failed; backing out doesn't come here
	OffCommand=function(self) Gameplay.SongEnded(session) end,
}

-- Battery: hearts in place of Simply Love's lifebar (unless it's hidden).
-- They're loaded from PerPlayer/LifeMeter/default.lua, after Simply
-- Love's header, so the header doesn't draw over them.

-- the attack card, warning and counter meter: boss songs, and Hard songs
-- and elites with their few attacks
if session.playing.attackNode then
	t[#t + 1] = LoadActor("BossCard.lua", session)
end

-- the curses held, in purple, so they're never a surprise
do
	local line = Roguelike.Curses.SongLine(Roguelike.RunState.GetPlayer(session.run, session.pn))
	if line then t[#t + 1] = LoadActor("CurseLine.lua", session, line) end
end

-- Lifeline's heal, when it fires
if session.playing.mods and session.playing.mods.lifeline then
	t[#t + 1] = LoadActor("Lifeline.lua", session)
end

-- the player's worn title (Titles.lua), with their name; guests have none
do
	local Game = Roguelike.Game
	local title = Game.SaveFile.Path(session.player) and Roguelike.Titles.Worn(Game.SaveFile.Progress(session.player))
	if title then t[#t + 1] = LoadActor("TitlePlate.lua", session, title) end
end

-- quitting now would end the run: warn while Back or Start is held
if Roguelike.RunState.InterruptWouldEnd(Roguelike.RunState.GetPlayer(session.run, session.pn)) then
	t[#t + 1] = LoadActor("PauseWarning.lua", session)
end

return t
