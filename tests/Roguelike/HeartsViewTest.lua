local T, sandbox = ...
local R = sandbox()
local test, eq = T.test, T.eq
local HeartsView = R.HeartsView

test("hearts meter: up to 8 hearts fit in one row", function()
	local l = HeartsView.Layout(5)
	eq(l.cols, 5); eq(l.rows, 1)
	eq(l.spots[5].col, 5); eq(l.spots[5].row, 1)
end)

test("hearts meter: more than 8 hearts wrap to a second row", function()
	local l = HeartsView.Layout(15)
	eq(l.cols, 8); eq(l.rows, 2)
	eq(l.spots[8].col, 8); eq(l.spots[8].row, 1)
	eq(l.spots[9].col, 1); eq(l.spots[9].row, 2)
	eq(l.spots[15].col, 7); eq(l.spots[15].row, 2)
end)

test("hearts meter: the count, danger and out", function()
	local s = HeartsView.State(7, 12, 2)
	eq(s.text, "7/12"); eq(s.danger, false); eq(s.out, false)
	s = HeartsView.State(2, 12, 2)
	eq(s.danger, true)
	s = HeartsView.State(0, 12, 2)
	eq(s.danger, false); eq(s.out, true); eq(s.text, "0/12")
	-- never shows more than the max or less than none
	eq(HeartsView.State(20, 12, 2).lives, 12)
	eq(HeartsView.State(-3, 12, 2).lives, 0)
end)

test("hearts meter: which hearts just emptied", function()
	eq(table.concat(HeartsView.Lost(7, 5), ","), "6,7")
	eq(#HeartsView.Lost(5, 5), 0)
	eq(#HeartsView.Lost(5, 6), 0)
end)
