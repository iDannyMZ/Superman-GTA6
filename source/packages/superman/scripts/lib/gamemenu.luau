--!nocheck
local okD, Def = pcall(require, "@/menudef")
if not okD then Def = require("superman_menudef") end
local G = {open = false, page = 1, cur = 1, top = 0, hooks = nil}
local back = {}
local function rows()
	return Def.PAGES[G.page].rows
end
local function scroll()
	if G.cur <= G.top then G.top = G.cur - 1 elseif G.cur > G.top + Def.ROWS then G.top = G.cur - Def.ROWS end
	G.top = math.max(0, math.min(G.top, #rows() - Def.ROWS))
end
local function show(page, cur) G.page, G.cur, G.top = page, cur or 1, 0 scroll() end
function G.toggle()
	G.open = not G.open
	if G.open then back = {} show(1) end
end
local function change(row, dir)
	local id, kind, v = row[1], row[3], G.hooks.get(row[1])
	if kind == "toggle" then G.hooks.set(id, not v)
	elseif kind == "num" then
		G.hooks.set(id, math.clamp(v + dir * row.step, row.min, row.max))
	elseif kind == "choice" then
		G.hooks.set(id, (v - 1 + dir) % #row.options + 1)
	end
end
function G.nav(what)
	local list = rows()
	local row = list[G.cur]
	if what == "up" then G.cur = (G.cur - 2) % #list + 1 scroll()
	elseif what == "down" then G.cur = G.cur % #list + 1 scroll()
	elseif what == "back" then
		local b = table.remove(back)
		if b then show(b[1], b[2]) else G.open = false end
	elseif what == "left" then change(row, -1)
	elseif what == "right" or what == "ok" then
		if row[3] == "page" then table.insert(back, {G.page, G.cur}) show(row.page)
		elseif what == "ok" and (row[3] == "key" or row[3] == "pad") then G.hooks.capture(row.key)
		elseif what == "ok" and row[3] == "act" then G.hooks.act(row[1])
		else change(row, 1) end
	end
end
local KEYS = {[0x57] = "up", [0x26] = "up", [0x53] = "down", [0x28] = "down", [0x41] = "left", [0x25] = "left",
	[0x44] = "right", [0x27] = "right", [0x0D] = "ok", [0x20] = "ok", [0x08] = "back"}
local last
function G.tick(sent)
	if not G.open then last = nil return end
	local new = last ~= nil and sent ~= last
	last = sent
	if not new then return end
	local vk, cap = sent % Def.KEY_RANGE, G.hooks.capturing()
	local esc = vk == Def.ESC_PAD or vk == 0x1B and not (cap and string.match(cap, "^pad_"))
	if cap then G.hooks.captured(vk == Def.ESC_PAD and 0 or vk) end
	if esc then G.open = false
	elseif cap then return
	elseif KEYS[vk] then G.nav(KEYS[vk])
	elseif vk == G.hooks.get("key_menu") then G.open = false end
end
function G.state()
	local vals = {}
	local list = rows()
	for i = 1, Def.ROWS do
		local r = list[G.top + i]
		local v = 0
		if r and r[3] ~= "page" and r[3] ~= "act" then
			v = G.hooks.get(r[1])
			if v == true then v = 1 elseif not v then v = 0 end
		end
		vals[i] = v
	end
	local head = (G.open and 1 or 0) + G.page * 2 + G.cur * 64 + (G.hooks.capturing() and 1 or 0) * 65536
	if G.hooks.get("units") == 2 then head += 262144 end
	head += ((G.hooks.get("language") or 1) - 1) * 524288
	return {head = head, top = G.top, vals = vals}
end
return G
