-- -----------------------------------------------------------------------
-- Roguelike: the run setup screen, opened from the main menu once the
-- player has picked Roguelike or Song Path (Game.SetupStyle). Start a new
-- Quick or Standard run in a difficulty band, with a random or entered
-- seed. The menu's logic is Scripts/Roguelike/Setup.lua; this file draws
-- it and passes it the player's button presses.
--
-- Starting a run goes on to the map; Back goes back to the main menu,
-- where saved runs are continued and the daily run, achievements, the
-- collection and mods are.
-- -----------------------------------------------------------------------

local Setup, Seed = Roguelike.Setup, Roguelike.Seed
local Game = Roguelike.Game
local UI = Game.UI
local C = UI.C

local player = Game.Session.Player()
local pn = Game.Session.Key(player)
local guest = not PROFILEMAN:IsPersistentProfile(player)

-- the song pool for the player's folder choice, read once per choice
local Folders = Roguelike.Folders
local installed = Game.Songs.Installed()
local folders = Game.Session.Folders()
local spec = Game.Session.Spec(folders)
local pool, missing = Game.Songs.Cached(spec)
local song_count = 0
do
	local groups = {}
	for _, record in ipairs(pool) do
		if not groups[record.group] then groups[record.group] = true; song_count = song_count + 1 end
	end
end

local blocked = Game.Session.Blocked()
if #pool == 0 then
	blocked = folders.mode == "starter" and spec.version > 0
		and "No songs for runs: install the Club Fantastic Season 1 and 2 packs, or pick folders on the Songs row."
		or "No songs in the chosen folders: pick others on the Songs row."
end

-- back from the folder screen: keep the band, seed and row the player had
local kept = Game.SetupKept
Game.SetupKept = nil

local heats = {}
for _, mode in ipairs(Roguelike.Heat.Modes) do
	heats[mode] = Roguelike.Heat.Unlocked(Game.SaveFile.Progress(player), mode)
end

local state
local make_state = function(saved, keep)
	state = Setup.New({
		saved = saved,
		pn = pn,
		counts = Roguelike.SongPool.CountByMeter(pool),
		-- the band of the last run, unless the player just changed it
		floor = (keep and keep.floor) or (saved and saved.band.floor),
		ceiling = (keep and keep.ceiling) or (saved and saved.band.ceiling),
		blocked = blocked,
		-- the loadouts this profile has unlocked; the last one used first
		loadouts = Roguelike.Loadouts.Available(Game.SaveFile.Progress(player)),
		loadout = (keep and keep.loadout) or (saved and saved.loadout),
		-- the lifebar of the last run, unless the player just changed it
		lifebar = (keep and keep.lifebar) or (saved and saved.lifebar),
		-- the style picked on the style screen
		rules = Game.SetupStyle or (keep and keep.rules) or (saved and saved.rules),
		-- heat: each mode's highest unlocked; the highest to start with, or
		-- the one chosen before the folder screen
		heats = heats,
		heat = keep and keep.heat,
		-- the final boss: any boss; ones not met yet show as ???
		seenBosses = Roguelike.Collection.Of(Game.SaveFile.Progress(player)).seen.bosses,
		finalBoss = keep and keep.finalBoss,
		-- Roguelike: a setlist plays its charts in order; its band is theirs
		setlist = spec.setlist ~= nil,
	})
	if keep then
		state.seed = keep.seed
		state.message, state.warn = keep.message, keep.warn
	end
end
-- a guest's run isn't saved, so theirs is the one in memory
make_state(Game.SaveFile.Read(player) or (guest and Game.Current and Game.Current.run) or nil, kept)
if kept then state.index = math.min(kept.index, #Setup.Rows(state)) end

-- the most rows setup shows: Quick, Standard, Long, Endless, then the settings
local MAX_ROWS = 11
local ROW_TOP, ROW_H, ROW_GAP = 122, 36, 4
local ROW_X, ROW_W = 40, 748
local VALUE_X = 418
-- the band's low and high meters sit this far either side of VALUE_X
local BAND_GAP = 44

local row_y = function(i) return ROW_TOP + (i - 1) * (ROW_H + ROW_GAP) end

-- -----------------------------------------------------------------------
-- what each row says

local plural = function(n, word) return n .. " " .. word .. (n == 1 and "" or "s") end

-- the loadout row's right-hand text, by lifebar
local LOADOUT_SHORT = {
	battery = {
		Standard = "Usual hearts and prices",
		Tank = "+2 hearts, prices +20%",
		Precision = "-1 heart, Plate Upgrade",
	},
	gauge = {
		Standard = "Usual gauge and prices",
		Tank = "+10% gauge, prices +20%",
		Precision = "-5% gauge, Plate Upgrade",
	},
}

-- a mode row's right-hand text, led by the heat its run would use
local with_heat = function(mode, text)
	local h = Setup.HeatFor(state, mode)
	return h > 0 and (Roguelike.Heat.Label(h) .. " \194\183 " .. text:lower()) or text
end

-- Battery's starting hearts: 4, and 5 in a Roguelike Standard run
local hearts_text = function()
	if state.rules == "songs" then return "4 hearts" end
	return "4 or 5 hearts"
end

local row_text = function(id)
	if id == "quick" then
		return "New Quick run", "5 songs \194\183 2 bosses", with_heat("quick", "About 17 minutes")
	elseif id == "standard" then
		return "New Standard run", "10 songs \194\183 3 bosses", with_heat("standard", "About 35 minutes")
	elseif id == "long" then
		return "New Long run", "14 songs \194\183 4 bosses", "About 50 minutes"
	elseif id == "endless" then
		return "New Endless run", "A boss every 4th song", "Until your hearts run out"
	elseif id == "lifebar" then
		return "Lifebar", Setup.LifebarNames[state.lifebar],
			state.lifebar == "battery" and (hearts_text() .. ", 1 per mistake") or "The ITG lifebar, carried over"
	elseif id == "band" then
		if state.setlist then return "Difficulty", Setup.BandLabel(state), "From the setlist" end
		return "Difficulty", Setup.BandLabel(state), plural(Setup.BandCount(state), "chart")
	elseif id == "songs" and spec.setlist then
		return "Songs", Folders.Summary(folders, installed), plural(#spec.setlist, "stage") .. " in order \194\183 doesn't count"
	elseif id == "songs" then
		return "Songs", Folders.Summary(folders, installed),
			plural(song_count, "song") .. " \194\183 up to " .. Folders.LengthLabel(spec.maxLength)
				.. (spec.charts and (" \194\183 " .. Folders.ChartsLabel(spec.charts, Folders.SpecNaming(spec))) or "")
	elseif id == "loadout" then
		local l = Roguelike.Loadouts.ById[Setup.Loadout(state)]
		return "Loadout", l.name, #state.loadouts > 1 and LOADOUT_SHORT[state.lifebar][l.id] or "Unlock more with achievements"
	elseif id == "heat" then
		local right = Setup.MaxHeat(state) == 0 and "Win a run to unlock Heat 1"
			or ("Quick up to %d \194\183 Standard up to %d"):format(state.heats.quick, state.heats.standard)
		return "Heat", "Heat " .. state.heat, right
	elseif id == "boss" then
		local pick = Setup.FinalBoss(state)
		local twist = pick and state.seenBosses[pick] and Roguelike.Curses.TwistFor(pick)
		return "Final boss", Setup.BossLabel(state),
			not pick and "A surprise each run" or (twist and ("Twist: " .. twist.name) or "Not met yet")
	elseif id == "seed" then
		local desc = state.editing and "Entering a seed" or (state.seed and "Same seed, same run" or "New one each run")
		return "Seed", "", desc
	end
end

local info_text = function(id)
	if id == "quick" then
		if state.rules == "songs" then
			return "QUICK RUN", "Five songs: a mini boss on the third and a boss on the fifth, from the top of the band.", "A good first run."
		end
		return "QUICK RUN", "Five songs, with a mini boss on the third and a boss on the fifth. You start with 30 coins and a free power-up.", "A good first run."
	elseif id == "standard" then
		if state.rules == "songs" then
			return "STANDARD RUN", "Ten songs: mini bosses on the fourth and seventh, and a boss on the tenth, from the top of the band.", "The full run."
		end
		local extra = state.lifebar == "gauge" and "10% more gauge" or "an extra heart"
		return "STANDARD RUN", "Ten songs, with mini bosses on the fourth and seventh and a boss on the tenth. You start with " .. extra .. ", no coins and a free power-up.", "The full run."
	elseif id == "long" then
		if state.rules == "songs" then
			return "LONG RUN", "Fourteen songs: mini bosses on the fourth, seventh and tenth, and a boss on the fourteenth, from the top of the band.", "The long haul."
		end
		local extra = state.lifebar == "gauge" and "10% more gauge" or "an extra heart"
		return "LONG RUN", "Fourteen songs, with mini bosses on the fourth, seventh and tenth and a boss on the fourteenth. You start with " .. extra .. ", no coins and a free power-up.", "More shops and power-ups. No heat."
	elseif id == "endless" then
		local start = state.rules == "songs" and "" or (" You start with " .. (state.lifebar == "gauge" and "10% more gauge" or "an extra heart") .. ", no coins and a free power-up.")
		return "ENDLESS RUN", "No last song: three songs, then a boss, again and again until your hearts run out. Every third boss is a final boss, and bosses grow tougher each round." .. start,
			state.rules == "songs" and "How far can you go?" or "No heat. Each final boss curses you until the next."
	elseif id == "lifebar" then
		if state.lifebar == "battery" then
			return "LIFEBAR \194\183 BATTERY", (state.rules == "songs" and "4 hearts" or "4 hearts (5 in Standard, Long and Endless)") .. " to start, up to 8 as you level up. Every Miss, Decent, hit mine and dropped hold costs one; nothing refills during a song. Pays 10% more.",
				"Left, Right or Start switch to Gauge."
		end
		return "LIFEBAR \194\183 GAUGE", "The normal ITG lifebar, carried from song to song. It refills at a quarter of the usual rate, and each boss makes misses drain more. The gentler choice.",
			"Heals and power-ups show their amounts as a share of the gauge."
	elseif id == "band" and state.setlist then
		local lo, hi = Setup.Band(state)
		return "DIFFICULTY \194\183 SETLIST", ("Your setlist's charts go from meter %d to %d. Shops, levels and labels use that range; each stage plays the next chart on the list."):format(lo, hi),
			"Change the charts in the song list."
	elseif id == "songs" and spec.setlist then
		return "SONGS \194\183 SETLIST", ("Each stage plays the next chart of %s, in the list's order, bosses included; after its last chart it starts again from the top. Shops, rests, events, twists and attacks work as usual. Setlist runs don't count toward achievements, heat or records, like a typed seed."):format(folders.list),
			"Start to choose. On the list, Start again plays it as a pool."
	elseif id == "band" then
		local lo, hi = Setup.Band(state)
		local n = Setup.BandCount(state)
		local tip = n >= Setup.MinCharts and (plural(n, "chart") .. " in this band.")
			or ("Only " .. plural(n, "chart") .. ": a run needs " .. Setup.MinCharts .. ".")
		local which = state.bandEnd == "low" and "lowest" or "highest"
		return "DIFFICULTY", ("Songs come from meters %d to %d, 2 to 5 meters wide. Bosses play meter %d, and no song goes above it. Left and Right change the %s meter; Start switches ends."):format(lo, hi, hi, which),
			tip, n < Setup.MinCharts
	elseif id == "songs" then
		local tip = spec.version > 0 and "The starter list: run codes name it, so anyone can play your seed."
			or "Your own folders: the run summary names them, since run codes can't."
		return "SONGS", "Runs draw from the starter list, all your folders, or the ones you pick, with songs up to "
			.. Folders.LengthLabel(spec.maxLength) .. (spec.maxLength and "" or " length")
			.. (spec.charts and (", " .. Folders.ChartsLabel(spec.charts, Folders.SpecNaming(spec))) or ", any chart but Edit")
			.. ". Start to choose.", tip
	elseif id == "loadout" then
		local l = Roguelike.Loadouts.ById[Setup.Loadout(state)]
		local tip = #state.loadouts > 1 and "Left and Right choose. Retry keeps it."
			or "Boss Hunter unlocks Tank; Precision Run unlocks Precision."
		return "LOADOUT \194\183 " .. l.name:upper(), (state.lifebar == "gauge" and l.gaugeText) or l.text, tip
	elseif id == "heat" then
		if state.heat == 0 then
			return "HEAT 0", "No extra rules. Each win at your highest heat unlocks the next, up to 5, for Quick and Standard separately; each level adds one rule.",
				Setup.MaxHeat(state) > 0 and "Left and Right choose." or "Win a run to unlock Heat 1."
		end
		local tip = "Left and Right choose."
		for _, mode in ipairs(Roguelike.Heat.Modes) do
			if state.heats[mode] < state.heat then
				tip = ("%s runs play at Heat %d, their highest."):format(Setup.ModeNames[mode], state.heats[mode])
			end
		end
		return "HEAT " .. state.heat, Roguelike.Heat.Describe(state.heat, state.lifebar), tip
	elseif id == "boss" then
		local pick = Setup.FinalBoss(state)
		if not pick then
			return "FINAL BOSS", "The run's final boss is a surprise, like the mini bosses. Pick one to meet a boss you're missing, or to face a favorite.",
				"Left and Right choose. Runs with a picked boss still count."
		end
		local boss = Roguelike.Curses.BossById[pick]
		if not state.seenBosses[pick] then
			return "FINAL BOSS \194\183 ???", "A boss you haven't met yet. The map shows who it is once you reach its stretch.",
				"Mini bosses are drawn from the others."
		end
		local twist = Roguelike.Curses.TwistFor(pick)
		return "FINAL BOSS \194\183 " .. boss.name:upper(), boss.personality .. (twist and (". Twist: " .. twist.name .. ". " .. twist.text) or "."),
			"Mini bosses are drawn from the others."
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
	if state.saved then return "A new run replaces your saved run.", true end
	if state.lifebar == "gauge" then return "Lifebar: Gauge. New runs start with a full bar.", false end
	return "Lifebar: Battery, " .. hearts_text() .. ".", false
end

-- -----------------------------------------------------------------------
-- acting on the menu

local refresh = function() MESSAGEMAN:Broadcast("RoguelikeSetupRefresh") end

-- Simply Love's names to the run's 8-bit sounds
local SOUND_NAMES = { start = "select", invalid = "deny" }
local play = function(name) Game.Sound.Play(SOUND_NAMES[name] or name) end

local leaving = false

local act = function(action)
	if action.go == "back" then
		play("back")
		leaving = true
		SCREENMAN:GetTopScreen():StartTransitioningScreen("SM_GoToPrevScreen")
		return
	end

	if action.go == "folders" then
		Game.SetupKept = { floor = state.floor, ceiling = state.ceiling, seed = state.seed, index = state.index, loadout = Setup.Loadout(state), lifebar = state.lifebar, rules = state.rules, heat = state.heat, finalBoss = Setup.FinalBoss(state) }
		play("start")
		leaving = true
		SCREENMAN:GetTopScreen():SetNextScreenName("ScreenRoguelikeFolders"):StartTransitioningScreen("SM_GoToNextScreen")
		return
	end

	local session, reason = Game.Session.New(action, pool)
	if not session then
		play("invalid")
		state.message, state.warn = reason, true
		return
	end

	play("start")
	leaving = true
	SCREENMAN:GetTopScreen():SetNextScreenName("ScreenRoguelikeMap"):StartTransitioningScreen("SM_GoToNextScreen")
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
	if leaving or event.type == "InputEventType_Release" then return false end

	-- Typing a seed on a keyboard. Letter and digit keys usually aren't
	-- mapped to a player, so this comes before the player check.
	local key = typed_key(event)
	if key and (state.editing or Setup.Row(state) == "seed") then
		if key == "back" then
			if Setup.Backspace(state) then refresh() end
		elseif event.type == "InputEventType_FirstPress" then
			if Setup.Type(state, key) then play("move") else play("invalid") end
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
	else
		Game.Sound.Menu(state, button, nil, before)
	end
	refresh()
	return false
end

-- -----------------------------------------------------------------------
-- actors

local t = Def.ActorFrame{
	OnCommand = function(self)
		-- which build this is, for bug reports
		Trace("[Roguelike] " .. Roguelike.Version.name .. " (" .. Roguelike.Version.number .. ")")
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
	title = state.rules == "songs" and "SONG PATH" or "ROGUELIKE",
	subtitleX = 236,
	-- Roguelike: the profile's worn title after its name (Titles.lua)
	subtitle = Roguelike.Titles.Append((player == PLAYER_1 and "Player 1" or "Player 2") .. " \194\183 " .. profile_name,
		not guest and Game.SaveFile.Progress(player) or nil),
	tag = plural(#pool, "chart"),
})

t[#t + 1] = UI.Text{ font = "heading", size = 12, x = 36, y = 107, color = C.muted, text = "NEW RUN" }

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
			UI.Fit(self:GetChild("Desc"), desc, { font = "body", size = 16, min = 13, width = 210 })
				:diffuse(selected and C.goldText or C.muted)

			local show_seed = id == "seed" and (state.editing or state.seed)
			local v = self:GetChild("Value")
			UI.Fit(v, (show_seed or id == "band") and "" or (id == "seed" and "Random" or value),
				{ font = "body", size = 20, min = 16, width = 230, cut = true })
			v:diffuse(selected and C.gold or C.text)

			-- the band's two ends; the arrows go around the end being changed
			local band = self:GetChild("Band")
			band:visible(id == "band")
			local arrow_x = VALUE_X
			if id == "band" then
				local lo, hi = Setup.Band(state)
				local low_on = selected and not state.setlist and state.bandEnd == "low"
				local high_on = selected and not state.setlist and state.bandEnd == "high"
				band:GetChild("Low"):settext(tostring(lo)):diffuse(low_on and C.gold or (selected and C.goldText or C.text))
				band:GetChild("High"):settext(tostring(hi)):diffuse(high_on and C.gold or (selected and C.goldText or C.text))
				band:GetChild("Dash"):diffuse(selected and C.goldText or C.muted)
				arrow_x = VALUE_X + (state.bandEnd == "low" and -BAND_GAP or BAND_GAP)
			end
			local spread = id == "band" and 28 or (id == "boss" and math.max(62, v:GetZoomedWidth() / UI.S / 2 + 18) or 62)
			local arrows = selected and ((id == "band" and not state.setlist) or id == "lifebar" or id == "boss" or (id == "loadout" and #state.loadouts > 1) or (id == "heat" and Setup.MaxHeat(state) > 0))
			self:GetChild("ArrowL"):visible(arrows):diffuse(C.gold):x(UI.X(arrow_x - spread))
			self:GetChild("ArrowR"):visible(arrows):diffuse(C.gold):x(UI.X(arrow_x + spread))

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

	row[#row + 1] = Def.ActorFrame{
		Name = "Band",
		UI.Text{ Name = "Low", font = "heading", size = 16, x = VALUE_X - BAND_GAP, y = cy + 1, align = 0.5 },
		UI.Text{ Name = "Dash", font = "heading", size = 16, x = VALUE_X, y = cy + 1, align = 0.5, text = "-" },
		UI.Text{ Name = "High", font = "heading", size = 16, x = VALUE_X + BAND_GAP, y = cy + 1, align = 0.5 },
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
			InitCommand = function(self)
				self:wrapwidthpixels(UI.P(716) / UI.Zoom("body", 16)):maxheight(UI.P(46) / UI.Zoom("body", 16))
			end },
	},
}

-- the help panel on the right
t[#t + 1] = UI.Panel{
	x = 828, y = 106, w = 408, h = 220, fill = C.panel, border = C.border,
	UI.Text{ Name = "InfoTitle", font = "heading", size = 13, x = 846, y = 132, color = C.gold, maxwidth = 372,
		RoguelikeSetupRefreshMessageCommand = function(self)
			self:settext((info_text(Setup.Row(state))))
		end },
	-- the body fills down to the tip, which sits on the panel's bottom
	UI.Text{ Name = "InfoBody", font = "body", size = 18, x = 846, y = 148, color = color("#E4EAF0"),
		InitCommand = function(self)
			self:valign(0):wrapwidthpixels(UI.P(372) / UI.Zoom("body", 18)):vertspacing(2)
				:maxheight(UI.P(124) / UI.Zoom("body", 18))
		end,
		RoguelikeSetupRefreshMessageCommand = function(self)
			local _, body = info_text(Setup.Row(state))
			self:settext(body)
		end },
	UI.Text{ Name = "InfoTip", font = "body", size = 16, x = 846, y = 316, color = C.green,
		InitCommand = function(self)
			self:valign(1):wrapwidthpixels(UI.P(372) / UI.Zoom("body", 16)):maxheight(UI.P(40) / UI.Zoom("body", 16))
		end,
		RoguelikeSetupRefreshMessageCommand = function(self)
			local _, _, tip, warn = info_text(Setup.Row(state))
			self:settext(tip or ""):diffuse(warn and C.redText or C.green)
		end },
}

-- your mods, under the help panel, so they can be checked without
-- opening the options
local MOD_ROWS = 10
local mods_panel = UI.Panel{
	x = 828, y = 356, w = 408, h = 284, fill = C.bar, border = C.panel,
	UI.Text{ font = "heading", size = 12, x = 846, y = 382, color = C.muted, text = "YOUR MODS" },
	UI.Text{ font = "body", size = 15, x = 1218, y = 382, align = 1, color = C.muted, maxwidth = 220,
		text = guest and "Guest: not saved" or "Saved to your profile" },
}
for i = 1, MOD_ROWS do
	local y = 412 + (i - 1) * 24
	mods_panel[#mods_panel + 1] = UI.Text{ Name = "ModLabel" .. i, font = "body", size = 17, x = 846, y = y, color = C.muted, maxwidth = 124 }
	mods_panel[#mods_panel + 1] = UI.Text{ Name = "ModValue" .. i, font = "body", size = 17, x = 1218, y = y, align = 1, maxwidth = 236 }
end
mods_panel.OnCommand = function(self)
	local lines = Game.Options.Lines(player)
	for i = 1, MOD_ROWS do
		local line = lines[i]
		self:GetChild("ModLabel" .. i):settext(line and line[1] or "")
		self:GetChild("ModValue" .. i):settext(line and line[2] or "")
	end
end
t[#t + 1] = mods_panel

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

-- the build, bottom right, so screenshots in bug reports show it
t[#t + 1] = UI.Text{ font = "body", size = 16, x = 1248, y = 692, align = 1, color = C.muted,
	text = Roguelike.Version.name }

return t
