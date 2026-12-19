-- -----------------------------------------------------------------------
-- Roguelike: what the hearts meter shows during a Battery run song, in
-- place of Simply Love's lifebar. One pixel heart per heart of max life,
-- filled for the hearts left, in rows of up to PerRow, with a count such
-- as "7/12" beside them. Drawn by
-- BGAnimations/ScreenGameplay underlay/Roguelike/Hearts.lua.
--
-- Plain Lua, no engine calls.
-- -----------------------------------------------------------------------

Roguelike = Roguelike or {}
Roguelike.HeartsView = {}
local HeartsView = Roguelike.HeartsView

HeartsView.PerRow = 8

-- Where each heart goes, by column and row (both from 1), and how many
-- columns and rows that takes. Rows fill left to right, top row first.
HeartsView.Layout = function(max)
	max = math.max(1, max or 1)
	local cols = math.min(max, HeartsView.PerRow)
	local rows = math.ceil(max / HeartsView.PerRow)
	local spots = {}
	for i = 1, max do
		spots[i] = { col = (i - 1) % HeartsView.PerRow + 1, row = math.floor((i - 1) / HeartsView.PerRow) + 1 }
	end
	return { cols = cols, rows = rows, spots = spots }
end

-- lives: hearts left; max: max hearts; dangerAt: at this many hearts or
-- fewer (and more than none) the meter warns.
HeartsView.State = function(lives, max, dangerAt)
	lives = math.max(0, math.min(lives or 0, max or 0))
	return {
		lives = lives,
		max = max or 0,
		text = lives .. "/" .. (max or 0),
		danger = lives > 0 and lives <= (dangerAt or 0),
		out = lives == 0,
	}
end

-- The hearts that just emptied, going from `before` hearts to `after`.
HeartsView.Lost = function(before, after)
	local lost = {}
	if before and after then
		for i = after + 1, before do lost[#lost + 1] = i end
	end
	return lost
end

return HeartsView
