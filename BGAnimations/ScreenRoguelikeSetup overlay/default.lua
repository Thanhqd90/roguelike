-- -----------------------------------------------------------------------
-- Roguelike: the run setup screen. Continue a saved run, or start a new
-- Quick or Standard run in a difficulty band, with a random or entered
-- seed. The menu's logic is Scripts/Roguelike/Setup.lua; this file draws
-- it and passes it the player's button presses.
--
-- The map screen isn't built yet, so for now starting or continuing a
-- run saves it and says so here.
-- -----------------------------------------------------------------------

local Setup, Seed = Roguelike.Setup, Roguelike.Seed
local Game = Roguelike.Game
local UI = Game.UI
local C = UI.C

local player = Game.Session.Player()
local pn = Game.Session.Key(player)
local guest = not PROFILEMAN:IsPersistentProfile(player)

-- the song pool, read once when the screen loads
local pool, missing = Game.Songs.Pool(Roguelike.SongPool.CurrentList)

local blocked = Game.Session.Blocked()
if #pool == 0 then
	blocked = "No songs for runs: install the Club Fantastic Season 1 and 2 packs."
end

local state
local make_state = function(saved, keep)
	state = Setup.New({
		saved = saved,
		pn = pn,
		counts = Roguelike.SongPool.CountByMeter(pool),
		-- the band of the last run, unless the player just changed it
		floor = (keep and keep.floor) or (saved and saved.band.floor),
		blocked = blocked,
	})
	if keep then
		state.seed = keep.seed
		state.message, state.warn = keep.message, keep.warn
	end
end
make_state((Game.SaveFile.Read(player)))

local MAX_ROWS = 5
local ROW_TOP, ROW_H, ROW_GAP = 126, 48, 6
local ROW_X, ROW_W = 40, 748
local VALUE_X = 418

local row_y = function(i) return ROW_TOP + (i - 1) * (ROW_H + ROW_GAP) end

-- -----------------------------------------------------------------------
-- what each row says

local plural = function(n, word) return n .. " " .. word .. (n == 1 and "" or "s") end

local row_text = function(id)
	if id == "continue" then
		local s = Setup.SavedSummary(state)
		return "Continue",
			("%s \194\183 Stage %d of %d"):format(s.mode, math.min(s.stage + 1, s.stages), s.stages),
			plural(s.hearts, "heart") .. " \194\183 " .. plural(s.coins, "coin")
	elseif id == "quick" then
		return "New Quick run", "4 songs \194\183 1 boss", "About 12 minutes"
	elseif id == "standard" then
		return "New Standard run", "6 songs \194\183 2 bosses", "About 20 minutes"
	elseif id == "band" then
		return "Difficulty", Setup.BandLabel(state), plural(Setup.BandCount(state), "chart")
	elseif id == "seed" then
		local desc = state.editing and "Entering a seed" or (state.seed and "Same seed, same run" or "New one each run")
		return "Seed", "", desc
	end
end

local info_text = function(id)
	if id == "continue" then
		local s = Setup.SavedSummary(state)
		local tip = s.interrupted and "Your last song was cut short: continuing costs 2 hearts."
			or ("Run code " .. s.runCode)
		return "CONTINUE", "Pick up your saved run where you left it, with your hearts, coins and power-ups.", tip, s.interrupted
	elseif id == "quick" then
		return "QUICK RUN", "Four songs and a boss. You start with 30 coins and a free power-up.", "A good first run."
	elseif id == "standard" then
		return "STANDARD RUN", "Six songs, with a mini boss after the third and a boss at the end. You start with no coins.", "The full run."
	elseif id == "band" then
		local lo, hi = Setup.Band(state)
		local n = Setup.BandCount(state)
		local tip = n >= Setup.MinCharts and (plural(n, "chart") .. " in this band.")
			or ("Only " .. plural(n, "chart") .. ": a run needs " .. Setup.MinCharts .. ".")
		return "DIFFICULTY", ("Songs come from meters %d to %d. The band rises by 1 after each boss."):format(lo, hi),
			tip, n < Setup.MinCharts
	elseif id == "seed" then
		if state.editing then
			return "SEED", "Left and Right pick a slot, Up and Down change it. A keyboard can type it straight in.", "Start keeps it. Back keeps the seed you had."
		end
		return "SEED", "The same seed gives the same map, shops and rewards, so friends can race the same run.", state.seed and "Press Start to change it, or Left or Right to go back to Random." or "Press Start to enter a seed."
	end
end

local default_message = function()
	if guest then return "Playing as a guest: this run can't be saved.", true end
	if #missing > 0 then return table.concat(missing, ", ") .. " isn't installed; runs use the rest.", false end
	return "Lifebar: Battery, 10 hearts. Gauge runs are coming.", false
end

-- -----------------------------------------------------------------------
-- acting on the menu

local refresh = function() MESSAGEMAN:Broadcast("RoguelikeSetupRefresh") end

local play = function(name)
	SOUND:PlayOnce(THEME:GetPathS("Common", name))
end

local not_built_yet = " The map screen isn't built yet: that's the next step."

local act = function(action)
	if action.go == "back" then
		SCREENMAN:GetTopScreen():StartTransitioningScreen("SM_GoToPrevScreen")
		return
	end

	local session, reason
	if action.go == "continue" then
		session, reason = Game.Session.Continue(state.saved)
	else
		session, reason = Game.Session.New(action, pool)
	end
	if not session then
		play("invalid")
		state.message, state.warn = reason, true
		return
	end

	play("start")
	local player_state = Roguelike.RunState.GetPlayer(session.run, pn)
	local saved_note = guest and "" or " Saved."
	local message
	if action.go == "continue" then
		message = ("Run loaded: %s.%s"):format(plural(Roguelike.RunState.Hearts(player_state), "heart"), not_built_yet)
	else
		message = ("New %s run, code %s.%s%s"):format(Setup.ModeNames[action.mode],
			Roguelike.RunState.RunCode(session.run), saved_note, not_built_yet)
	end
	make_state(guest and session.run or Game.SaveFile.Read(player) or session.run,
		{ floor = state.floor, seed = state.seed, message = message, warn = false })
end

local BUTTONS = {
	MenuUp = "Up", MenuDown = "Down", MenuLeft = "Left", MenuRight = "Right",
	Start = "Start", Back = "Back",
}

-- A keyboard key that types into a seed: a letter or digit, on the main
-- keys or the keypad, or "back" for Backspace. nil for anything else.
local typed_key = function(event)
	local di = event.DeviceInput
	if not di or di.device ~= "InputDevice_Key" then return nil end
	local name = tostring(di.button):match("^DeviceButton_(.+)$")
	if not name then return nil end
	if name == "backspace" then return "back" end
	return name:match("^(%w)$") or name:match("^KP (%d)$")
end

local input = function(event)
	if event.type == "InputEventType_Release" then return false end

	-- Typing a seed on a keyboard. Letter and digit keys usually aren't
	-- mapped to a player, so this comes before the player check.
	local key = typed_key(event)
	if key and (state.editing or Setup.Row(state) == "seed") then
		if key == "back" then
			if Setup.Backspace(state) then refresh() end
		elseif event.type == "InputEventType_FirstPress" then
			if Setup.Type(state, key) then play("start") else play("invalid") end
			refresh()
		end
		return false
	end

	if not event.PlayerNumber or event.PlayerNumber ~= player then return false end

	local button = BUTTONS[event.GameButton]
	if not button then return false end
	-- holding a direction repeats it; Start and Back don't repeat
	if event.type == "InputEventType_Repeat" and (button == "Start" or button == "Back") then return false end

	local before = state.message
	local action = Setup.Input(state, button)
	if action then
		act(action)
	elseif state.warn and state.message ~= before then
		play("invalid")
	end
	refresh()
	return false
end

-- -----------------------------------------------------------------------
-- actors

local t = Def.ActorFrame{
	OnCommand = function(self)
		local screen = SCREENMAN:GetTopScreen()
		screen:AddInputCallback(input)
		for p in ivalues(PlayerNumber) do SCREENMAN:set_input_redirected(p, true) end
		refresh()
	end,
	OffCommand = function(self)
		for p in ivalues(PlayerNumber) do SCREENMAN:set_input_redirected(p, false) end
	end,

	Def.Quad{ InitCommand = function(self) self:FullScreen():diffuse(C.bg) end },
}

-- top bar
local profile_name = guest and "guest" or PROFILEMAN:GetPlayerName(player)
t[#t + 1] = UI.TopBar({
	title = "ROGUELIKE",
	subtitleX = 236,
	subtitle = (player == PLAYER_1 and "Player 1" or "Player 2") .. " \194\183 " .. profile_name,
	tag = "Battery \194\183 " .. plural(#pool, "chart"),
})

t[#t + 1] = UI.Text{ font = "heading", size = 12, x = 36, y = 107, color = C.muted, text = "YOUR RUN" }

-- the rows
for i = 1, MAX_ROWS do
	local y = row_y(i)
	local cy = y + ROW_H / 2
	local row = Def.ActorFrame{
		Name = "Row" .. i,
		RoguelikeSetupRefreshMessageCommand = function(self)
			local rows = Setup.Rows(state)
			local id = rows[i]
			self:visible(id ~= nil)
			if not id then return end
			local selected = state.index == i
			local label, value, desc = row_text(id)

			UI.ColorPanel(self:GetChild("Panel"), selected and C.goldFill or C.panel, selected and C.gold or nil)
			self:GetChild("Label"):settext(label):diffuse(selected and C.gold or C.text)
			self:GetChild("Desc"):settext(desc):diffuse(selected and C.goldText or C.muted)

			local show_seed = id == "seed" and (state.editing or state.seed)
			local v = self:GetChild("Value")
			v:settext(show_seed and "" or (id == "seed" and "Random" or value))
			v:diffuse(selected and C.gold or C.text)

			-- band arrows
			local arrows = selected and id == "band"
			self:GetChild("ArrowL"):visible(arrows):diffuse(C.gold)
			self:GetChild("ArrowR"):visible(arrows):diffuse(C.gold)

			-- seed characters, and the slot being edited
			local seed_frame = self:GetChild("Seed")
			seed_frame:visible(show_seed and true or false)
			if show_seed then
				local code = state.editing and table.concat(state.editing.chars) or state.seed
				for j = 1, Seed.Length do
					local editing_this = state.editing and state.editing.slot == j
					seed_frame:GetChild("Char" .. j):settext(code:sub(j, j))
						:diffuse(editing_this and C.gold or (selected and C.goldText or C.text))
				end
				seed_frame:GetChild("Dash"):diffuse(selected and C.goldText or C.muted)
				local slot = state.editing and state.editing.slot
				for _, name in ipairs({ "SlotUp", "SlotDown" }) do
					local a = seed_frame:GetChild(name)
					a:visible(slot ~= nil):diffuse(C.gold)
					if slot then a:x(UI.X(VALUE_X + (slot - 4.5) * 20 + (slot <= 4 and -6 or 6))) end
				end
			end
		end,

		UI.Panel{ Name = "Panel", x = ROW_X, y = y, w = ROW_W, h = ROW_H, fill = C.panel, border = C.gold },
		UI.Text{ Name = "Label", font = "semibold", size = 21, x = 58, y = cy, maxwidth = 210 },
		UI.Text{ Name = "Value", font = "body", size = 20, x = VALUE_X, y = cy, align = 0.5, maxwidth = 230 },
		UI.Text{ Name = "Desc", font = "body", size = 16, x = 770, y = cy, align = 1, maxwidth = 210, color = C.muted },
		UI.Icon{ Name = "ArrowL", name = "arrow", x = VALUE_X - 62, y = cy, size = 2, rot = 270 },
		UI.Icon{ Name = "ArrowR", name = "arrow", x = VALUE_X + 62, y = cy, size = 2, rot = 90 },
	}

	local seed = Def.ActorFrame{ Name = "Seed" }
	for j = 1, Seed.Length do
		local x = VALUE_X + (j - 4.5) * 20 + (j <= 4 and -6 or 6)
		seed[#seed + 1] = UI.Text{ Name = "Char" .. j, font = "heading", size = 16, x = x, y = cy + 1, align = 0.5 }
	end
	seed[#seed + 1] = UI.Text{ Name = "Dash", font = "heading", size = 16, x = VALUE_X, y = cy + 1, align = 0.5, text = "-" }
	seed[#seed + 1] = UI.Icon{ Name = "SlotUp", name = "arrow", x = VALUE_X, y = cy - 17, size = 1 }
	seed[#seed + 1] = UI.Icon{ Name = "SlotDown", name = "arrow", x = VALUE_X, y = cy + 18, size = 1, rot = 180 }
	row[#row + 1] = seed

	t[#t + 1] = row
end

-- the message box under the rows
t[#t + 1] = Def.ActorFrame{
	RoguelikeSetupRefreshMessageCommand = function(self)
		local rows = #Setup.Rows(state)
		local y = row_y(rows + 1) + 8
		self:GetChild("Box"):y(UI.Y(y) - UI.Y(0))
		local text, warn = state.message, state.warn
		if not text then text, warn = default_message() end
		self:GetChild("Box"):GetChild("Text"):settext(text):diffuse(warn and C.redText or C.soft)
	end,
	Def.ActorFrame{
		Name = "Box",
		UI.Panel{ x = ROW_X, y = 0, w = ROW_W, h = 56, fill = C.bar, border = C.panel },
		UI.Text{ Name = "Text", font = "body", size = 16, x = 56, y = 28, color = C.soft,
			InitCommand = function(self) self:wrapwidthpixels(UI.P(716) / UI.Zoom("body", 16)) end },
	},
}

-- the help panel on the right
t[#t + 1] = UI.Panel{
	x = 828, y = 106, w = 408, h = 220, fill = C.panel, border = C.border,
	UI.Text{ Name = "InfoTitle", font = "heading", size = 13, x = 846, y = 132, color = C.gold,
		RoguelikeSetupRefreshMessageCommand = function(self)
			self:settext((info_text(Setup.Row(state))))
		end },
	UI.Text{ Name = "InfoBody", font = "body", size = 19, x = 846, y = 150, color = color("#E4EAF0"),
		InitCommand = function(self) self:valign(0):wrapwidthpixels(UI.P(372) / UI.Zoom("body", 19)):vertspacing(4) end,
		RoguelikeSetupRefreshMessageCommand = function(self)
			local _, body = info_text(Setup.Row(state))
			self:settext(body)
		end },
	UI.Text{ Name = "InfoTip", font = "body", size = 17, x = 846, y = 296, color = C.green,
		InitCommand = function(self) self:wrapwidthpixels(UI.P(372) / UI.Zoom("body", 17)) end,
		RoguelikeSetupRefreshMessageCommand = function(self)
			local _, _, tip, warn = info_text(Setup.Row(state))
			self:settext(tip or ""):diffuse(warn and C.redText or C.green)
		end },
}

-- prompt bars: one for the menu, one while entering a seed
t[#t + 1] = Def.ActorFrame{
	RoguelikeSetupRefreshMessageCommand = function(self) self:visible(state.editing == nil) end,
	UI.PromptBar({
		{ keys = { "up", "down" }, label = "Choose" },
		{ keys = { "left", "right" }, label = "Change" },
		{ keys = { "START" }, label = "Select" },
		{ keys = { "BACK" }, label = "Back" },
	}),
}
t[#t + 1] = Def.ActorFrame{
	RoguelikeSetupRefreshMessageCommand = function(self) self:visible(state.editing ~= nil) end,
	UI.PromptBar({
		{ keys = { "left", "right" }, label = "Slot" },
		{ keys = { "up", "down" }, label = "Character" },
		{ keys = { "START" }, label = "Keep seed" },
		{ keys = { "BACK" }, label = "Cancel" },
	}),
}

return t
