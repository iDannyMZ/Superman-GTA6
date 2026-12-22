local Def = require("menudef")
local M = {}
local floor, min, max = math.floor, math.min, math.max
local OX, OY, W = 37, 26, 390
local HEAD, LIST, FOOT = 140, 188, 105
local ROW, ROOM = 48, 508
local LEFT, RIGHT = 24, 361
local U, Z = 1 / 860, 1 / 860 * 0.5625
local GOLD, CREAM, WHITE, GREY, DIM = 0xFFCD54FF, 0xFFF0C4FF, 0xFFFFFFFF, 0xC9D3E8FF, 0x8E9BB8FF
local BACK, EDGE, CAP, DARK = 0x0B1322F6, 0x44516EFF, 0x1D2940FF, 0x131B2DFF
local PIC = {head = vh.texture("menu_head.png"), icons = vh.texture("menu_icons.png")}
local ICONS = {"powers", "star", "plane", "shield", "camera", "keyboard", "globe", "eye", "person", "fist", "slider", "list",
	"key", "play", "speaker", "aim", "gauge", "back"}
local ICON = {p_abil = "star", p_flight = "plane", p_combat = "shield", p_screen = "camera", p_keys = "keyboard", p_heat = "eye",
	invincible = "shield", destruction = "fist", speed = "plane", fast_speed = "gauge", hyper_speed = "gauge", up_speed = "plane", solid = "shield",
	fov = "camera", crosshair = "aim", hud = "gauge", volume = "speaker", heat_mode = "eye", punch_force = "fist", car_force = "fist", throw_speed = "gauge",
	toggle = "powers", num = "slider", choice = "list", key = "key", act = "play", page = "star"}
local AT = {}
for i, n in ipairs(ICONS) do AT[n] = i - 1 end
local closed_at, opened_at, last_key, bar_y = -1000, nil, nil, nil
local function name(vk) return string.format("0x%02X", vk) end
local KEYS = {[0x57] = true, [0x26] = true, [0x53] = true, [0x28] = true, [0x41] = true, [0x25] = true, [0x44] = true,
	[0x27] = true, [0x0D] = false, [0x20] = false, [0x08] = false, [0x1B] = false}
local PAD = {up = 0x26, down = 0x28, left = 0x25, right = 0x27, a = 0x0D, b = 0x08}
local again, pad_was, mouse_was = {}, {}, {}
local MOUSE = {left = 1, right = 2, middle = 4}
local function read_key(waiting, mkey, now)
	local hit
	if waiting then
		for vk = 5, 254 do if vh.key_pressed(name(vk)) then hit = vk break end end
	else
		for vk, repeats in pairs(KEYS) do
			if vh.key_pressed(name(vk)) then hit, again[vk] = vk, now + 400
			elseif repeats and again[vk] and vh.key_down(name(vk)) then
				if now >= again[vk] then hit, again[vk] = vk, now + 70 end
			else again[vk] = nil end
		end
		if mkey > 4 and mkey < 255 and vh.key_pressed(name(mkey)) then hit = mkey end
	end
	local mouse = vh.mouse() or {}
	for b, vk in pairs(MOUSE) do
		if mouse[b] and mouse_was[b] == false and (waiting or vk == mkey) then hit = vk end
		mouse_was[b] = mouse[b] or false
	end
	local pad = vh.pad() or {}
	for b, vk in pairs(PAD) do
		if pad[b] and not pad_was[b] and (not waiting or b == "b") then hit = waiting and 0x1B or vk end
		pad_was[b] = pad[b]
	end
	return hit
end
local function box(x, y, w, h, from, to, r, line)
	vh.draw.gradient((OX + x) * Z, (OY + y) * U, w * Z, h * U, from, to or from, true, (r or 0) * U, (line or 0) * U)
end
local function rect(x, y, w, h, col) vh.draw.rect((OX + x) * Z, (OY + y) * U, w * Z, h * U, col) end
local widths, widths_z = {}, nil
local function wide(s, size)
	if widths_z ~= Z then widths, widths_z = {}, Z end
	local of = widths[size]
	if not of then of = {} widths[size] = of end
	local w = of[s]
	if not w then
		w = vh.text_width(s, size * U) / Z
		if w > 0 then of[s] = w end
	end
	return w
end
local function text(s, x, y, size, col, align, most, font)
	local w = most and wide(s, size) or 0
	if most and w > most then size = size * most / w end
	vh.draw.text(s, (OX + x) * Z, (OY + y - size / 2) * U, size * U, col, align or 0, font or 0)
end
local function spaced(s, x, y, size, col, gap)
	for c in s:gmatch(".") do text(c, x, y, size, col) x = x + wide(c, size) + gap end
end
local function icon(n, x, y, size, gold)
	if PIC.icons then
		vh.draw.image_part(PIC.icons, AT[n] * 64, gold and 64 or 0, 64, 64, (OX + x - size / 2) * Z, (OY + y - size / 2) * U, size * Z, size * U, 1)
	end
end
local function cap(s, x, y)
	local w = s and wide(s, 15) + 12 or 22
	box(x, y - 10, w, 20, CAP, nil, 4) box(x, y - 10, w, 20, EDGE, nil, 4, 1)
	if s then text(s, x + w / 2, y, 15, WHITE, 1) else icon("back", x + w / 2, y, 14) end
	return x + w
end
local function value(row, v, y, on, waiting)
	local kind, col = row[3], on and WHITE or GREY
	if kind == "toggle" then
		box(RIGHT - 34, y - 9.5, 34, 19, v ~= 0 and 0xDCA63AFF or 0x36435EFF, nil, 9.5)
		box(v ~= 0 and RIGHT - 16.5 or RIGHT - 31.5, y - 7, 14, 14, v ~= 0 and DARK or 0x9AA6C0FF, nil, 7)
	elseif kind == "num" then
		local k = max(0, min(1, (v - row.min) / (row.max - row.min)))
		box(RIGHT - 118, y - 2, 80, 4, 0x36435EFF, nil, 2)
		if k > 0.05 then box(RIGHT - 118, y - 2, 80 * k, 4, 0xC8303CFF, GOLD, 2) end
		box(RIGHT - 118 + 80 * k - 5, y - 5, 10, 10, on and GOLD or GREY, nil, 5)
		text(tostring(floor(v)), RIGHT, y, 19, col, 2)
	elseif kind == "choice" then
		local s = row.options[v] or "?"
		if on then text("\u{203A}", RIGHT, y - 1, 24, GOLD, 2) end
		text(s, RIGHT - 12, y, 19, col, 2, 134)
		if on then text("\u{2039}", RIGHT - 18 - min(134, wide(s, 19)), y - 1, 24, GOLD, 2) end
	elseif kind == "key" then
		local s = on and waiting and "press a key..." or Def.key_name(v)
		local w = max(24, wide(s, 17) + 14)
		box(RIGHT - w, y - 12, w, 24, on and 0x6B5426FF or CAP, nil, 5) box(RIGHT - w, y - 12, w, 24, on and GOLD or EDGE, nil, 5, 1)
		text(s, RIGHT - w / 2, y, 17, col, 1)
	elseif kind == "page" then text("\u{203A}", RIGHT, y - 1, 26, on and GOLD or DIM, 2) end
end
local ROOM_FOR = {num = 176, choice = 138, key = 190}
function M.draw(get, now, put)
	local head = get("sm_menu")
	if head % 2 == 0 then
		opened_at, bar_y = nil, nil
		if now - closed_at < 250 or last_key and vh.key_down(name(last_key)) then vh.block_input("keyboard") else last_key = nil end
		return false
	end
	closed_at = now
	vh.block_input("keyboard") vh.block_input("pad")
	local page, cur, waiting = head // 2 % 32, head // 64 % 1024, head // 65536 % 2 == 1
	if waiting then vh.block_input("mouse") end
	opened_at = opened_at or now
	local k = read_key(waiting, get("sm_mkey"), now)
	if k and now - opened_at > 100 then
		last_key = k
		put("sm_key", (get("sm_key") // 256 + 1) % 4194304 * 256 + k)
	end
	local top, def = get("sm_mtop"), Def.PAGES[page]
	if not def then return true end
	local rows = def.rows
	local sw, sh = vh.screen()
	Z = U * (sw and sh and sw > 0 and sh > 0 and sh / sw or 0.5625)
	local shown = min(Def.ROWS, #rows - top)
	local high = min(ROW, ROOM / shown)
	local foot = LIST + shown * high
	local tall = foot + FOOT
	box(0, 0, W, tall, BACK, nil, 14)
	if PIC.head then vh.draw.image(PIC.head, OX * Z, OY * U, W * Z, HEAD * U, 1) end
	box(0, 0, W, tall, EDGE, nil, 14, 1)
	spaced("POWER CONTROL", 81, 32, 14.5, 0xE8C878FF, 1.9)
	text(Def.NAME, 80, 57, 43, CREAM, 0, nil, 1)
	text("by " .. Def.AUTHOR, LEFT, 108, 17, 0xE6EAF4FF)
	box(322, 95, 43, 26, 0xFFFFFF14, nil, 13) box(322, 95, 43, 26, 0xE8A0A0A0, nil, 13, 1)
	text(Def.VERSION .. ".0", 343.5, 108, 16, CREAM, 1)
	for i, c in ipairs({GOLD, 0xC8283AFF, 0x2A4FA8FF}) do rect((i - 1) * 130, HEAD, 130, 3, c) end
	spaced(def.title, LEFT, 169, 14.5, DIM, #def.title > 20 and 0.8 or 1.9)
	text(cur .. " / " .. #rows, RIGHT + 3, 169, 15, GREY, 2)
	local want = LIST + max(0, min(shown - 1, cur - top - 1)) * high
	bar_y = bar_y and bar_y + (want - bar_y) * 0.4 or want
	box(14, bar_y, 360, high, 0x5E1F2CF0, 0x33202FF0, 8)
	box(14, bar_y, 360, high, 0xB8414EFF, nil, 8, 1)
	box(14, bar_y + high * 0.23, 3.5, high * 0.54, GOLD, nil, 1.5)
	for i = 1, shown do
		local row, y = rows[top + i], LIST + (i - 0.5) * high
		local on = top + i == cur
		icon(ICON[row[1]] or ICON[row[3]], 36, y, 20, on)
		text(row[2], 58, y, 20, on and WHITE or GREY, 0, ROOM_FOR[row[3]] or 255)
		value(row, get("sm_m" .. i), y, on, waiting)
	end
	if #rows > Def.ROWS then
		local h = shown * high
		box(381, LIST, 3, h, 0xFFFFFF1C, nil, 1.5)
		box(381, LIST + h * top / #rows, 3, h * shown / #rows, GOLD, nil, 1.5)
	end
	local row = rows[cur]
	rect(LEFT, foot + 12, 340, 1, 0x44516EB0)
	text(waiting and "Press the new key or mouse button." or row and (row.about or row[3] == "key" and "Enter, then the new key. A key in use is swapped.") or "",
		LEFT, foot + 37, 17, DIM, 0, 340)
	local x, y = LEFT, foot + 81
	for _, k in ipairs(waiting and {{"Esc", "Cancel"}} or {{"W S", "Move"}, {"A D", "Change"}, {"Enter", "Select"}, {false, "Back"}}) do
		x = cap(k[1], x, y) + 5
		text(k[2], x, y, 16, GREY)
		x = x + wide(k[2], 16) + 12
	end
	return true
end
return M
