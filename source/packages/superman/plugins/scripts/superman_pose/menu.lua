local Def = require("menudef")
local Lang = require("lang")
local T = Lang.text
Def.T = T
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
	"key", "play", "speaker", "aim", "gauge", "back", "pad"}
local ICON = {language = "globe", p_abil = "star", p_flight = "plane", p_combat = "shield", p_screen = "camera", p_keys = "keyboard", p_pad = "pad", p_heat = "eye",
	invincible = "shield", super_hp = "shield", hp_bar = "shield", army = "star", six_now = "star", chatter = "speaker", destruction = "fist", speed = "plane", flight = "plane", fast_speed = "gauge", hyper_speed = "gauge", up_speed = "plane", super_speed = "gauge", run_speed = "gauge", solid = "shield",
	fov = "camera", crosshair = "aim", hair_color = "aim", hud = "gauge", units = "gauge", volume = "speaker", heat_mode = "eye", target_who = "aim", target_by = "aim", auto_lock = "aim", punch_force = "fist", car_force = "fist", throw_speed = "gauge",
	toggle = "powers", num = "slider", choice = "list", key = "key", pad = "pad", act = "play", page = "star"}
local AT = {}
for i, n in ipairs(ICONS) do AT[n] = i - 1 end
local closed_at, opened_at, last_key, bar_y = -1000, nil, nil, nil
local unit = 1
local pad_waits = false
local function name(vk) return string.format("0x%02X", vk) end
local KEYS = {[0x57] = true, [0x26] = true, [0x53] = true, [0x28] = true, [0x41] = true, [0x25] = true, [0x44] = true,
	[0x27] = true, [0x0D] = false, [0x20] = false, [0x08] = false, [0x1B] = false}
local PAD = {up = 0x26, down = 0x28, left = 0x25, right = 0x27, a = 0x0D, b = 0x08}
local again, pad_was, mouse_was = {}, {}, {}
local by_pad = false
local MOUSE = {left = 1, right = 2, middle = 4}
local ps, quiet = false, {}
local function read(seen, now, sony)
	ps = seen // Def.PAD_PS % 2 == 1 or seen >= Def.PAD_OTHER and sony == 1
	if seen < Def.PAD_ON or not ps and seen < Def.PAD_OTHER and vh.pad() then return vh.pad() or {} end
	local pad = {}
	for i, b in ipairs(Def.PAD) do
		for _, vk in ipairs(b.keys) do if vk > 4 and vh.key_down(name(vk)) then quiet[i] = now + 200 end end
		local down = seen // 2 ^ (i - 1) % 2 == 1 and now >= (quiet[i] or 0)
		if b.axis then pad[b[2]] = down and 1 or 0 else pad[b[2]] = down end
	end
	return pad
end
local function read_key(waiting, mkey, now, pad)
	local hit
	if waiting then
		for vk = 5, 254 do if (vk < 0xC3 or vk > 0xDA) and vh.key_pressed(name(vk)) then hit = vk break end end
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
	if hit then by_pad = false end
	for b, vk in pairs(PAD) do
		local still = pad[b] and pad_was[b] and KEYS[vk] and again[b] and now >= again[b] and not vh.key_down(name(vk))
		if pad[b] and (still or not pad_was[b]) and (not waiting or b == "b") then
			again[b] = now + (still and 70 or 400)
			if not hit and not vh.key_down(name(vk)) then by_pad = true end
			hit = waiting and 255 or vk
		end
		pad_was[b] = pad[b]
	end
	return hit
end
local first, old, sent, since = nil, {}, false, 0
local function read_pad(fresh, now, pad)
	if fresh then first, sent, since = nil, false, now end
	local mouse = vh.mouse() or {}
	for b in pairs(PAD) do pad_was[b], again[b] = pad[b], nil end
	if sent and now - sent < 1000 then return end
	if sent then sent, since = false, now end
	if first then since = now end
	if vh.key_pressed(name(0x1B)) then sent = now return Def.ESC_PAD end
	if now - since > 6000 then sent = now return 0 end
	local typing = fresh or mouse.left or mouse.right or mouse.middle
	for vk = 5, 254 do if (vk < 0xC3 or vk > 0xDA) and vh.key_down(name(vk)) then typing = true break end end
	local hit
	for i, b in ipairs(Def.PAD) do
		local d = pad[b[2]]
		if b.axis then d = (d or 0) > 0.5 end
		if not d then
			old[i] = nil
			if first == i then hit, first = Def.pad_code(i, 0), nil end
		elseif typing then old[i] = true if first == i then first = nil end
		elseif not old[i] and first ~= i then
			if first then hit = Def.pad_code(i, first) break end
			first = i
		end
	end
	if hit then sent = now end
	return hit
end
local ARC = {}
for i = 0, 4 do ARC[i + 1] = {1 - math.cos(i * math.pi / 8), 1 - math.sin(i * math.pi / 8)} end
local function ring(x, y, w, h, rx, ry)
	rx, ry = min(rx, w / 2), min(ry, h / 2)
	local xy = {}
	for c = 1, 4 do
		for i = 1, 5 do
			local a = ARC[c % 2 == 1 and i or 6 - i]
			local px, py = a[1] * rx, a[2] * ry
			xy[#xy + 1] = (c == 1 or c == 4) and x + px or x + w - px
			xy[#xy + 1] = c < 3 and y + py or y + h - py
		end
	end
	return xy
end
function M.round(x, y, w, h, from, to, rx, ry, lx, ly)
	if w <= 0 or h <= 0 then return end
	local xy = ring(x, y, w, h, rx, ry)
	if lx then
		local q = ring(x + lx, y + ly, w - 2 * lx, h - 2 * ly, max(0, rx - lx), max(0, ry - ly))
		for i = 1, #xy, 2 do
			local j = (i + 1) % #xy + 1
			vh.draw.poly({xy[i], xy[i + 1], xy[j], xy[j + 1], q[j], q[j + 1], q[i], q[i + 1]}, from)
		end
		return
	end
	vh.draw.poly(xy, from)
	if not to or to == from then return end
	for n = 1, 12 do
		local part = {}
		for i = 1, #xy, 2 do part[i], part[i + 1] = max(xy[i], x + w * n / 13), xy[i + 1] end
		vh.draw.poly(part, to & 0xFFFFFF00 | floor((to & 255) / (13 - n)))
	end
end
local function box(x, y, w, h, from, to, r, line)
	r = r or 0
	M.round((OX + x) * Z, (OY + y) * U, w * Z, h * U, from, to, r * Z, r * U, line and line * Z, line and line * U)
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
local function lines(s, x, y, size, col, most)
	local a, b
	if wide(s, size) > most then
		for at in s:gmatch(s:find("[\xE3-\xE9]") and Lang.LETTER or "() ") do
			local head = type(at) == "number" and s:sub(1, at - 1) or (a or "") .. at
			if a and wide(head, size) > most then break end
			a, b = head, s:sub(type(at) == "number" and at + 1 or #head + 1)
		end
	end
	if not b or b == "" then return text(s, x, y, size, col, 0, most) end
	text(a, x, y - 10, size, col, 0, most) text(b, x, y + 10, size, col, 0, most)
end
local function spaced(s, x, y, size, col, gap)
	for c in s:gmatch(Lang.LETTER) do text(c, x, y, size, col) x = x + wide(c, size) + gap end
end
local function icon(n, x, y, size, gold)
	if PIC.icons then
		vh.draw.image_part(PIC.icons, AT[n] * 64, gold and 64 or 0, 64, 64, (OX + x - size / 2) * Z, (OY + y - size / 2) * U, size * Z, size * U, 1)
	end
end
local function cap(s, x, y)
	local w = s and wide(s, 13) + 12 or 22
	box(x, y - 10, w, 20, CAP, nil, 4) box(x, y - 10, w, 20, EDGE, nil, 4, 1)
	if s then text(s, x + w / 2, y, 13, WHITE, 1) else icon("back", x + w / 2, y, 14) end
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
		text(tostring(floor(row.speed and v * Def.SPEED[unit] + 0.5 or v)), RIGHT, y, 19, col, 2, 32)
	elseif kind == "choice" then
		local s = T(row.options[v] or "?")
		if on then text("\u{203A}", RIGHT, y - 1, 24, GOLD, 2) end
		text(s, RIGHT - 12, y, 19, col, 2, 134)
		if on then text("\u{2039}", RIGHT - 18 - min(134, wide(s, 19)), y - 1, 24, GOLD, 2) end
	elseif kind == "key" then
		local s = on and waiting and T("press a key...") or Def.key_name(v)
		local w = max(24, wide(s, 17) + 14)
		box(RIGHT - w, y - 12, w, 24, on and 0x6B5426FF or CAP, nil, 5) box(RIGHT - w, y - 12, w, 24, on and GOLD or EDGE, nil, 5, 1)
		text(s, RIGHT - w / 2, y, 17, col, 1)
	elseif kind == "pad" then
		local s = on and waiting and T("press...") or Def.pad_name(v, ps)
		local w = max(24, min(130, wide(s, 16)) + 14)
		box(RIGHT - w, y - 12, w, 24, on and 0x6B5426FF or CAP, nil, 5) box(RIGHT - w, y - 12, w, 24, on and GOLD or EDGE, nil, 5, 1)
		text(s, RIGHT - w / 2, y, 16, v == 0 and not (on and waiting) and DIM or col, 1, 130)
	elseif kind == "page" then text("\u{203A}", RIGHT, y - 1, 26, on and GOLD or DIM, 2) end
end
local ROOM_FOR = {num = 176, choice = 138, key = 190, pad = 156}
function M.draw(get, now, put)
	local head = get("sm_menu")
	if head % 2 == 0 then
		opened_at, bar_y = nil, nil
		if get("sm_pad") < 0 or last_key == 0x1B or vh.key_down("0x1B") then closed_at, last_key = -1e9, nil end
		local held = last_key and vh.key_down(name(last_key))
		if last_key and not held then
			local pad = read(get("sm_pad"), now, get("sm_ps"))
			for b, vk in pairs(PAD) do if pad[b] and vk == last_key then held = true end end
		end
		if now - closed_at < 250 or held then vh.block_input("keyboard") vh.block_input("pad") else last_key = nil end
		return false
	end
	closed_at = now
	vh.block_input("keyboard") vh.block_input("pad")
	unit = head // 262144 % 2 + 1
	local page, cur, waiting = head // 2 % 32, head // 64 % 1024, head // 65536 % 2 == 1
	if waiting then vh.block_input("mouse") end
	opened_at = opened_at or now
	local top, def = get("sm_mtop"), Def.PAGES[page]
	if not def then return true end
	local rows = def.rows
	local for_pad = waiting and rows[cur] and rows[cur][3] == "pad"
	local k
	local pad = read(get("sm_pad"), now, get("sm_ps"))
	if for_pad then k = read_pad(not pad_waits, now, pad) else k = read_key(waiting, get("sm_mkey"), now, pad) end
	pad_waits = for_pad
	if k and now - opened_at > 100 then
		last_key = not for_pad and k or nil
		put("sm_key", (get("sm_key") // Def.KEY_RANGE + 1) % 1048576 * Def.KEY_RANGE + k)
	elseif k then again = {} end
	local sw, sh = vh.screen()
	Z = U * (sw and sh and sw > 0 and sh > 0 and sh / sw or 0.5625)
	local shown = min(Def.ROWS, #rows - top)
	local high = min(ROW, ROOM / shown)
	local foot = LIST + shown * high
	local tall = foot + FOOT
	box(0, 0, W, tall, BACK, nil, 14)
	if PIC.head then vh.draw.image(PIC.head, OX * Z, OY * U, W * Z, HEAD * U, 1) end
	box(0, 0, W, tall, EDGE, nil, 14, 1)
	spaced(T("POWER CONTROL"), 81, 32, 14.5, 0xE8C878FF, 1.9)
	text(Def.NAME, 80, 57, 43, CREAM, 0, nil, 1)
	text(T("by %s"):format(Def.AUTHOR), LEFT, 108, 17, 0xE6EAF4FF)
	box(322, 95, 43, 26, 0xFFFFFF14, nil, 13) box(322, 95, 43, 26, 0xE8A0A0A0, nil, 13, 1)
	text("v" .. vh.mod.version, 343.5, 108, 15, CREAM, 1, 39)
	for i, c in ipairs({GOLD, 0xC8283AFF, 0x2A4FA8FF}) do rect((i - 1) * 130, HEAD, 130, 3, c) end
	local title = T(def.title)
	spaced(title, LEFT, 169, 14.5, DIM, utf8.len(title) > 20 and 0.8 or 1.9)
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
		text(T(row[2]), 58, y, 20, on and WHITE or GREY, 0, ROOM_FOR[row[3]] or 255)
		value(row, get("sm_m" .. i), y, on, waiting)
	end
	if #rows > Def.ROWS then
		local h = shown * high
		box(381, LIST, 3, h, 0xFFFFFF1C, nil, 1.5)
		box(381, LIST + h * top / #rows, 3, h * shown / #rows, GOLD, nil, 1.5)
	end
	local row = rows[cur]
	rect(LEFT, foot + 12, 340, 1, 0x44516EB0)
	if for_pad then text(T("The same one again: none. Wait: it stays as it was."), LEFT, foot + 58, 14, DIM, 0, 340) end
	lines(for_pad and T("Press a button, or hold one and press another.") or waiting and T("Press the new key or mouse button.") or row and (row.speed and T("%s, in %s"):format(T(row.about), Def.UNITS[unit]) or row.about and T(row.about) or row[3] == "key" and T("Enter, then the new key. A key in use is swapped.") or row[3] == "pad" and T("Enter or A, then the button. One in use is swapped.")) or "",
		LEFT, foot + (for_pad and 34 or 40), 16, GREY, 340)
	local x, y = LEFT, foot + 81
	local out = page == 1 and T("Close") or T("Back", "Back (to the page before)")
	local hints = waiting and {{"Esc", T("Cancel")}} or by_pad and {{T("D-pad"), T("Move, change")}, {ps and "Cross" or "A", T("Select")}, {ps and "Circle" or "B", out}} or {{"W S", T("Move")}, {"A D", T("Change")}, {"Enter", T("Select")}, {false, out}}
	local size, room = 14, 340 + 12
	for _, k in ipairs(hints) do room = room - (k[1] and wide(k[1], 13) + 12 or 22) - 17 end
	local all = 0
	for _, k in ipairs(hints) do all = all + wide(k[2], 14) end
	if all > room then size = 14 * room / all end
	for _, k in ipairs(hints) do
		x = cap(k[1], x, y) + 5
		text(k[2], x, y, size, GREY)
		x = x + wide(k[2], 14) * size / 14 + 12
	end
	return true
end
return M
