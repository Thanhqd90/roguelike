-- Layout audit for the stand-in: measures text with the theme's font
-- files and reports text that spills out of the quad it sits on, off the
-- screen, or over other text. Loaded by map_smoke.lua.
local root = AUDIT_ROOT

local fonts = {}
local utf8_chars = function(s)
	local out = {}
	for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do out[#out + 1] = ch end
	return out
end
local load_font = function(path)
	if fonts[path] then return fonts[path] end
	local f = io.open(root .. "Fonts/" .. path .. ".ini", "rb")
	local font = { widths = {}, ls = 20, base = 16, top = 4, fallback = 12 }
	if f then
		local lines, widths = {}, {}
		for line in f:read("*a"):gmatch("[^\r\n]+") do
			local k, v = line:match("^(%w+)=(.*)$")
			local n, chars = line:match("^Line (%d+)=(.*)$")
			if n then lines[tonumber(n)] = chars
			elseif k == "LineSpacing" then font.ls = tonumber(v)
			elseif k == "Baseline" then font.base = tonumber(v)
			elseif k == "Top" then font.top = tonumber(v)
			else
				local idx, w = line:match("^(%d+)=(%d+)$")
				if idx then widths[tonumber(idx)] = tonumber(w) end
			end
		end
		f:close()
		for n, chars in pairs(lines) do
			for i, ch in ipairs(utf8_chars(chars)) do
				local w = widths[n * 16 + i - 1]
				if w then font.widths[ch] = w end
			end
		end
		font.fallback = font.widths["M"] or 12
	end
	fonts[path] = font
	return font
end

local word_width = function(font, s)
	local w = 0
	for _, ch in ipairs(utf8_chars(s)) do w = w + (font.widths[ch] or font.fallback) end
	return w
end

-- the lines a text draws, after wrapping (unzoomed units)
local lay_out = function(a)
	local font = load_font(a.def.Font or "")
	local out = {}
	for para in (a.text .. "\n"):gmatch("(.-)\n") do
		if not a.wrap or a.wrap <= 0 then
			out[#out + 1] = para
		else
			local line = ""
			for word in para:gmatch("%S+") do
				local try = line == "" and word or (line .. " " .. word)
				if line ~= "" and word_width(font, try) > a.wrap then
					out[#out + 1] = line
					line = word
				else
					line = try
				end
			end
			out[#out + 1] = line
		end
	end
	return out, font
end

-- unzoomed size of a text
Measure = function(a)
	local lines, font = lay_out(a)
	local w = 0
	for _, l in ipairs(lines) do w = math.max(w, word_width(font, l)) end
	local natural = w
	if a.maxw and a.maxw > 0 and w > a.maxw then w = a.maxw end
	local h = (#lines - 1) * (font.ls + (a.vspace or 0)) + (font.base - font.top)
	if a.maxh and a.maxh > 0 and h > a.maxh then h = a.maxh end
	return w, h, #lines, natural
end

local function abs(a)
	local x, y, sx, sy = a.px or 0, a.py or 0, 1, 1
	local p = a.parent
	while p do
		local zx, zy = (p.zx or 1), (p.zy or 1)
		x, y = (p.px or 0) + x * zx, (p.py or 0) + y * zy
		sx, sy = sx * zx, sy * zy
		p = p.parent
	end
	return x, y, sx, sy
end

local function visible(a)
	while a do
		if a.shown == false or (a.alpha or 1) <= 0.01 then return false end
		a = a.parent
	end
	return true
end

local function path_of(a)
	local parts = {}
	while a do
		local name = a.name
		if not name then
			local idx = 0
			if a.parent then
				for i, c in ipairs(a.parent.children) do if c == a then idx = i end end
			end
			name = (a.def.Class or "?") .. "#" .. idx
		end
		table.insert(parts, 1, name)
		a = a.parent
	end
	return table.concat(parts, "/")
end

local rect_of = function(a)
	local x, y, sx, sy = abs(a)
	local cls = a.def.Class
	local w, h
	if cls == "BitmapText" then
		local uw, uh = Measure(a)
		w, h = uw * (a.zx or 1) * sx, uh * (a.zy or 1) * sy
	else
		w, h = (a.w or 1) * (a.zx or 1) * sx, (a.h or 1) * (a.zy or 1) * sy
	end
	local ha, va = a.ha or 0.5, a.va or 0.5
	return { l = x - ha * w, t = y - va * h, r = x - ha * w + w, b = y - va * h + h, ax = x, ay = y, w = w, h = h }
end

ISSUES, ISSUE_ORDER = {}, {}
local note = function(key, msg)
	if not ISSUES[key] then
		ISSUES[key] = msg
		ISSUE_ORDER[#ISSUE_ORDER + 1] = key
	end
end

local TOL = 1.5
BRANCH = function(a)
	local b = a
	while b.parent and b.parent.parent do b = b.parent end
	return b
end
local audit_tree
AUDIT = function(all_actors, screen_name)
	if OPENING then return end
	local groups, order = {}, {}
	for _, a in ipairs(all_actors) do
		local r = a
		while r.parent do r = r.parent end
		if not groups[r] then groups[r] = {}; order[#order + 1] = r end
		table.insert(groups[r], a)
	end
	for _, r in ipairs(order) do
		local name = r == ROOT and screen_name or ("Gameplay:" .. tostring(r.name))
		audit_tree(groups[r], name)
		if SNAPSHOT then local ok, err = pcall(SNAPSHOT, r, name); if not ok then print("SNAPSHOT ERROR " .. tostring(err)) end end
	end
end
audit_tree = function(all_actors, screen_name)
	local S = math.min(_screen.w / 1280, _screen.h / 720)
	local quads, texts = {}, {}
	-- draw order: a depth-first walk from the tree's root, as the engine
	-- draws an ActorFrame's children in order
	local seq, n = {}, 0
	local root = all_actors[1]
	while root and root.parent do root = root.parent end
	local function walk(a)
		n = n + 1; seq[a] = n
		for _, c in ipairs(a.children or {}) do walk(c) end
	end
	if root then walk(root) end
	for _, a in ipairs(all_actors) do
		if visible(a) then
			local cls = a.def.Class
			if cls == "Quad" and a.w and a.h then
				local r = rect_of(a)
				r.branch = BRANCH(a)
				r.seq, r.alpha = seq[a] or 0, a.alpha or 1
				if r.w >= 6 and r.h >= 6 then quads[#quads + 1] = r end
			elseif cls == "BitmapText" and a.text ~= "" and a.text:match("%S") then
				local r = rect_of(a)
				r.actor = a
				r.branch = BRANCH(a)
				r.seq = seq[a] or 0
				texts[#texts + 1] = r
			end
		end
	end
	-- Text under a nearly opaque quad drawn after it (the map behind a
	-- panel's dimming overlay) can't be seen, so it isn't checked.
	do
		local kept = {}
		for _, t in ipairs(texts) do
			local mx, my = (t.l + t.r) / 2, (t.t + t.b) / 2
			local covered = false
			for _, q in ipairs(quads) do
				if q.seq > t.seq and q.alpha >= 0.9
					and mx >= q.l and mx <= q.r and my >= q.t and my <= q.b then
					covered = true; break
				end
			end
			if not covered then kept[#kept + 1] = t end
		end
		texts = kept
	end
	for _, t in ipairs(texts) do
		local best
		-- the field: the smallest quad holding the text's middle point,
		-- from the text's own branch of the screen if it has one there
		local mx, my = (t.l + t.r) / 2, t.ay
		local holds = function(q)
			return mx >= q.l - 0.5 and mx <= q.r + 0.5 and my >= q.t - 0.5 and my <= q.b + 0.5
		end
		for _, q in ipairs(quads) do
			if q.branch == t.branch and holds(q) and (not best or q.w * q.h < best.w * best.h) then best = q end
		end
		if not best then
			for _, q in ipairs(quads) do
				if holds(q) and (not best or q.w * q.h < best.w * best.h) then best = q end
			end
		end
		t.field = best
		do
			local uw, uh, nl, natural = Measure(t.actor)
			local ac = t.actor
			if ac.maxw and ac.maxw > 0 and natural > ac.maxw * 1.2 then
				local site = ac.def.Site or path_of(ac)
				local pct = math.floor(100 * ac.maxw / natural)
				local rec = SQUISH[site]
				if not rec then rec = { pct = 100 }; SQUISH[site] = rec; SQUISH_ORDER[#SQUISH_ORDER + 1] = site end
				if pct < rec.pct then rec.pct = pct; rec.sample = ac.text:gsub("\n", " / "):sub(1, 70); rec.screen = screen_name end
			end
		end
		local a = t.actor
		if a.dyn and not (a.maxw and a.maxw > 0) and not (a.wrap and a.wrap > 0) then
			local site = a.def.Site or path_of(a)
			local room
			local ha = a.ha or 0.5
			local fl, fr = best and best.l or 0, best and best.r or _screen.w
			if ha <= 0.01 then room = fr - t.ax
			elseif ha >= 0.99 then room = t.ax - fl
			else room = 2 * math.min(t.ax - fl, fr - t.ax) end
			local rec = UNBOUND[site]
			if not rec then rec = { room = room, width = 0, sample = "" }; UNBOUND[site] = rec; UNBOUND_ORDER[#UNBOUND_ORDER + 1] = site end
			rec.room = math.min(rec.room, room)
			if t.w > rec.width then rec.width = t.w; rec.sample = a.text:gsub("\n", " / "):sub(1, 60) end
		end
		local p = path_of(t.actor)
		local short = t.actor.text:gsub("\n", " / "):sub(1, 70)
		if best then
			local over = math.max(best.l - t.l, t.r - best.r)
			local overv = math.max(best.t - t.t, t.b - best.b)
			if over > TOL then
				note(screen_name .. "|" .. p .. "|h", ("%s  %s\n    sticks out %d px (field %dx%d)  \"%s\""):format(
					screen_name, p, math.floor(over / S + 0.5), math.floor(best.w / S), math.floor(best.h / S), short))
			end
			if overv > TOL then
				note(screen_name .. "|" .. p .. "|v", ("%s  %s\n    sticks out %d px vertically (%d lines, field %dx%d)  \"%s\""):format(
					screen_name, p, math.floor(overv / S + 0.5), select(3, Measure(t.actor)),
					math.floor(best.w / S), math.floor(best.h / S), short))
			end
		end
		if t.l < -TOL or t.r > _screen.w + TOL or t.t < -TOL or t.b > _screen.h + TOL then
			note(screen_name .. "|" .. p .. "|s", ("%s  %s\n    off the screen  \"%s\""):format(screen_name, p, short))
		end
	end
	-- text over text, in the same field
	for i = 1, #texts do
		for j = i + 1, #texts do
			local a, b = texts[i], texts[j]
			-- the same text twice in the same place is a drop shadow
			local shadow = a.actor.text == b.actor.text
			-- (also across fields: map labels each sit on their own patch
			-- of background, and a wide one runs into its neighbor's)
			if not shadow then
				local ox = math.min(a.r, b.r) - math.max(a.l, b.l)
				local oy = math.min(a.b, b.b) - math.max(a.t, b.t)
				if ox > 2 and oy > 2 then
					local pa, pb = path_of(a.actor), path_of(b.actor)
					note(screen_name .. "|" .. pa .. "|" .. pb, ("%s  overlap %d px:\n    %s \"%s\"\n    %s \"%s\""):format(
						screen_name, math.floor(ox / S + 0.5), pa, a.actor.text:gsub("\n", " / "):sub(1, 50),
						pb, b.actor.text:gsub("\n", " / "):sub(1, 50)))
				end
			end
		end
	end
end

UNBOUND, UNBOUND_ORDER = {}, {}
SQUISH, SQUISH_ORDER = {}, {}
AUDIT_REPORT = function()
	local S = math.min(_screen.w / 1280, _screen.h / 720)
	table.sort(UNBOUND_ORDER)
	table.sort(SQUISH_ORDER)
	print(("SQUEEZED TEXTS (under 83%% of natural width): %d"):format(#SQUISH_ORDER))
	for _, site in ipairs(SQUISH_ORDER) do
		local r = SQUISH[site]
		print(("  %-58s %3d%%  \"%s\""):format(site, r.pct, r.sample))
	end
	print(("UNBOUND DYNAMIC TEXTS: %d"):format(#UNBOUND_ORDER))
	for _, site in ipairs(UNBOUND_ORDER) do
		local r = UNBOUND[site]
		print(("  %-58s room %4d  widest %4d  \"%s\""):format(site, math.floor(r.room / S), math.floor(r.width / S), r.sample))
	end
	print(("LAYOUT AUDIT: %d issue(s)"):format(#ISSUE_ORDER))
	for _, k in ipairs(ISSUE_ORDER) do print(ISSUES[k]) end
end

-- -----------------------------------------------------------------------
-- Snapshots: with STANDIN_SNAP set to a folder, each screen's drawables
-- (quads, text and pixel icons, in draw order) are written there as
-- JSON, for tools/standin/render.js to draw as PNGs. Per screen, the
-- first few states and the last are kept.

local SNAP_DIR = os.getenv("STANDIN_SNAP")
local snap_count = {}
local json_str = function(s)
	return '"' .. s:gsub('[%c"\\]', function(c)
		if c == "\n" then return "\\n" end
		return string.format("\\u%04x", c:byte())
	end) .. '"'
end
local num = function(n) return string.format("%.2f", n or 0) end
local color_of = function(a)
	local c = a.tint or { 1, 1, 1, 1 }
	local alpha = 1
	local p = a
	while p do alpha = alpha * (p.alpha or 1); p = p.parent end
	return ("[%s,%s,%s,%s]"):format(num(c[1] or 1), num(c[2] or 1), num(c[3] or 1), num(alpha))
end

SNAPSHOT = function(root_actor, screen_name)
	if not SNAP_DIR then return end
	local n = (snap_count[screen_name] or 0) + 1
	snap_count[screen_name] = n
	local items = {}
	local function walk(a)
		if a.shown == false or (a.alpha or 1) <= 0.01 then return end
		local cls = a.def.Class
		if cls == "Quad" and a.w and a.h then
			local r = rect_of(a)
			items[#items + 1] = ('{"k":"q","l":%s,"t":%s,"w":%s,"h":%s,"c":%s}'):format(
				num(r.l), num(r.t), num(r.w), num(r.h), color_of(a))
		elseif cls == "BitmapText" and a.text and a.text:match("%S") then
			local lines, font = lay_out(a)
			local _, _, _, natural = Measure(a)
			local x, y, sx, sy = abs(a)
			local zx, zy = (a.zx or 1) * sx, (a.zy or 1) * sy
			local squeeze = (a.maxw and a.maxw > 0 and natural > a.maxw) and a.maxw / natural or 1
			local h = (#lines - 1) * (font.ls + (a.vspace or 0)) + (font.base - font.top)
			local squash = (a.maxh and a.maxh > 0 and h > a.maxh) and a.maxh / h or 1
			local ls = {}
			for i, l in ipairs(lines) do ls[i] = json_str(l) end
			items[#items + 1] = ('{"k":"t","font":%s,"lines":[%s],"x":%s,"y":%s,"ha":%s,"va":%s,"sx":%s,"sy":%s,"vs":%s,"c":%s}'):format(
				json_str(a.def.Font or ""), table.concat(ls, ","), num(x), num(y), num(a.ha or 0.5), num(a.va or 0.5),
				string.format("%.4f", zx * squeeze), string.format("%.4f", zy * squash), num(a.vspace or 0), color_of(a))
		elseif cls == "ActorMultiVertex" and a.verts then
			local x, y, sx, sy = abs(a)
			local vs = {}
			for i, v in ipairs(a.verts) do
				local c = v[2] or { 1, 1, 1, 1 }
				vs[i] = ("[%s,%s,%s,%s,%s,%s]"):format(num(v[1][1]), num(v[1][2]), num(c[1]), num(c[2]), num(c[3]), num(c[4] or 1))
			end
			items[#items + 1] = ('{"k":"v","x":%s,"y":%s,"sx":%s,"sy":%s,"rot":%s,"c":%s,"verts":[%s]}'):format(
				num(x), num(y), string.format("%.4f", sx * (a.zx or 1)), string.format("%.4f", sy * (a.zy or 1)),
				num(a.rot or 0), color_of(a), table.concat(vs, ","))
		end
		for _, c in ipairs(a.children or {}) do walk(c) end
	end
	walk(root_actor)
	local body = ('{"screen":%s,"w":%s,"h":%s,"items":[\n%s\n]}'):format(
		json_str(screen_name), num(_screen.w), num(_screen.h), table.concat(items, ",\n"))
	local safe = screen_name:gsub("[^%w]", "_")
	-- the first 3 states, then the latest one as "last"
	local file = n <= 3 and ("%s_%d.json"):format(safe, n) or (safe .. "_last.json")
	local f = io.open(SNAP_DIR .. "/" .. file, "wb")
	if f then f:write(body); f:close() end
end
