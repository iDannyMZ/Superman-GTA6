local N = vh.native
local Menu = require("menu")
local Nib = require("nibfx")
local Guard = require("guard")
local floor, sin, cos, sqrt, abs, min, max, rand = math.floor, math.sin, math.cos, math.sqrt, math.abs, math.min,
	math.max, math.random
local function h32(name) local v = vh.joaat(name) if v >= 2147483648 then v = v - 4294967296 end return v end
local KEY = {}
for _, n in ipairs({"sm_flags", "sm_tx", "sm_ty", "sm_tz", "sm_spd", "sm_val", "sm_ev", "sm_ex", "sm_ey", "sm_ez",
	"sm_er", "sm_ed", "sm_laser", "sm_ver", "sm_menu", "sm_mtop", "sm_mkey", "sm_pick", "sm_key"}) do KEY[n] = h32(n) end
for i = 1, 12 do KEY["sm_m" .. i] = h32("sm_m" .. i) end
KEY.sm_ok, KEY.sm_vw = h32("sm_ok"), h32("sm_vw")
local B = {POWERS = 1, FLYING = 2, HEAT = 4, EYES = 8, CHARGE = 64, HUD = 128, BIG = 256,
	AIM = 512, HAND = 1024, LOCK = 2048, HAIR = 65536, LOOK = 131072, FREE = 262144, CHEST = 524288, LEFT = 1048576}
local MODES = {[0] = "GROUND", "HOVER", "FLY", "FAST", "HYPER", "DIVE"}
local function bit(f, b) return (f // b) % 2 == 1 end
local function get(p, name)
	local ok, v = pcall(N, "DECORATOR::DECOR_GET_INT", p, KEY[name])
	return ok and v or 0
end
local LASERS = {
	{{255, 40, 20}, {255, 230, 200}},
}
local EVENT_COLOURS = {[0] = {255, 255, 255}, {255, 190, 90}, {170, 225, 255}}
local function rgba(c, a) return (c[1] << 24) | (c[2] << 16) | (c[3] << 8) | floor(max(0, min(255, a))) end
local rec, late = nil, {}
local function poly(...) if rec then rec[#rec + 1] = {vh.draw.poly, ...} else vh.draw.poly(...) end end
local function image(...) if rec then rec[#rec + 1] = {vh.draw.image, ...} else vh.draw.image(...) end end
local TEX = {}
for _, n in ipairs({"glow", "flare", "vignette", "crosshair", "target_red", "target_yellow"}) do TEX[n] = vh.texture(n .. ".png") end
for i = 1, 5 do for _, n in ipairs({"eye_glow", "eye_flare"}) do TEX[n .. i] = vh.texture(n .. i .. ".png") end end
local function sprite(name, x, y, size, opacity)
	local t = TEX[name]
	if not t then return end
	local w, h = vh.screen()
	local ar = (w and h and w > 0) and h / w or 0.5625
	image(t, x - size * ar / 2, y - size / 2, size * ar, size, max(0, min(1, opacity)))
end
local sx, sy = vh.buffer(8), vh.buffer(8)
local function screen(p)
	local ok, on = pcall(N, "GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD", p, sx, sy)
	if ok and on then
		local x, y = sx:f32(0), sy:f32(0)
		if x == x and y == y then return x, y end
	end
end
local ZERO = {x = 0, y = 0, z = 0}
local carry = ZERO
local function bone(p, tag, offset)
	local ok, v = pcall(N, "PED::GET_PED_BONE_COORDS", p, tag, offset or ZERO)
	if ok and v and (v.x ~= 0 or v.y ~= 0) then return {x = v.x + carry.x, y = v.y + carry.y, z = v.z + carry.z} end
end
local function V(x, y, z) return {x = x, y = y, z = z} end
local function lerp(a, b, t) return V(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t) end
local function dist(a, b) return sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end
local VOTES, WIN = 30, 10
local counts, body_at, tried, picked = {[true] = {[-1] = 0, [1] = 0}, [false] = {[-1] = 0, [1] = 0}}, nil, {}, {}
local function pair(p, flying)
	local ok, at = pcall(N, "ENTITY::GET_ENTITY_COORDS", p, true)
	local was, c = body_at, counts[flying]
	body_at, carry = ok and at or nil, ZERO
	local step = was and body_at and V(at.x - was.x, at.y - was.y, at.z - was.z)
	local l = step and dist(step, ZERO) or 0
	if l == 0 or l > 15 then tried = {} return end
	if tried.flying ~= flying then tried = {flying = flying} end
	local h = l > 0.05 and l < 2 and abs(c[1]) + abs(c[-1]) < 2 * VOTES and bone(p, 21030)
	local now = h and {}
	for m = -1, h and 1 or -2 do
		local x, y = screen(V(h.x + step.x * m, h.y + step.y * m, h.z + step.z * m))
		if not x then now = nil break end
		now[m] = {x, y}
	end
	local a, b = tried[1], tried[2]
	if now and a and b then
		local function jerk(m, i) return now[m][i] - 2 * b[m][i] + a[m][i] end
		local x, y = jerk(0, 1), jerk(0, 2)
		for m = -1, 1, 2 do
			local mx, my = jerk(m, 1), jerk(m, 2)
			local apart = (mx - x) ^ 2 + (my - y) ^ 2
			if apart > 1e-6 then
				local vote = max(-1, min(1, (x * x + y * y - mx * mx - my * my) / apart)) - 0.5
				c[m] = max(-VOTES, min(VOTES, c[m] + vote))
			end
		end
	end
	tried = now and {b, now, flying = flying} or {}
	local m, had = 0, picked[flying] or 0
	if had ~= 0 and c[had] > 0 then m = had
	elseif c[-1] > WIN and c[-1] > c[1] then m = -1
	elseif c[1] > WIN then m = 1 end
	if m ~= had then vh.log("superman_view: his bones are carried by " .. m .. " frame " .. (flying and "in flight" or "on foot")) end
	picked[flying] = m
	carry = V(step.x * m, step.y * m, step.z * m)
end
local PUPIL = 0.016
local function eyes(p)
	local l, r = bone(p, 6354, V(0, 0, PUPIL)), bone(p, 7890, V(0, 0, PUPIL))
	if not (l and r) then l, r = bone(p, 21030, V(0.0544, 0.0682 + PUPIL, 0.0322)), bone(p, 21030, V(0.0548, 0.0694 + PUPIL, -0.0317)) end
	return l, r
end
local function metre(q, cam)
	local dx, dy = q.x - cam.x, q.y - cam.y
	local l, w, h = sqrt(dx * dx + dy * dy), vh.screen()
	local x, y = screen(q)
	if x and l > 0.01 then
		local x2, y2 = screen(V(q.x - dy / l * 0.1, q.y + dx / l * 0.1, q.z))
		if x2 then
			local k = sqrt(((x2 - x) * (w and h and h > 0 and w / h or 1.778)) ^ 2 + (y2 - y) ^ 2) * 10
			if k > 0.001 then return k end
		end
	end
	return 1 / max(0.5, dist(q, cam))
end
local HEAD = {{0.085, -0.014, 0, 0.091, 0.106, 0.084}, {0.038, -0.004, 0, 0.137, 0.092, 0.078},
	{-0.102, -0.040, 0, 0.071, 0.061, 0.078}, {0.000, 0.067, 0, 0.073, 0.042, 0.041},
	{0.069, 0.063, 0, 0.017, 0.035, 0.065}, {0.022, -0.012, 0.084, 0.038, 0.024, 0.014}, {0.022, -0.012, -0.084, 0.038, 0.024, 0.014}}
local function in_head(h, q)
	local x, y, z = q.x - h.o.x, q.y - h.o.y, q.z - h.o.z
	return x * h.x.x + y * h.x.y + z * h.x.z, x * h.y.x + y * h.y.y + z * h.y.z, x * h.z.x + y * h.z.y + z * h.z.z
end
local cam_deg = false
local function view()
	local ok, r = pcall(N, "CAM::GET_GAMEPLAY_CAM_ROT", 2)
	if not (ok and r) then return nil end
	local p, y = r.x, r.z
	if abs(y) > 3.2 or abs(p) > 1.6 then cam_deg = true end
	if cam_deg then p, y = math.rad(p), math.rad(y) end
	return V(-sin(y) * cos(p), cos(y) * cos(p), sin(p))
end
local function body(p, arms)
	local ok, cam = pcall(N, "CAM::GET_GAMEPLAY_CAM_COORD")
	local o, up, front, left = bone(p, 21030), bone(p, 21030, V(1, 0, 0)), bone(p, 21030, V(0, 1, 0)), bone(p, 21030, V(0, 0, 1))
	if not (ok and cam and o and up and front and left) then return nil end
	local function axis(q) return V(q.x - o.x, q.y - o.y, q.z - o.z) end
	local h = {o = o, x = axis(up), y = axis(front), z = axis(left)}
	h.cx, h.cy, h.cz = in_head(h, cam)
	local head = lerp(o, up, 0.055)
	local s = {cam = cam, view = view(), head = h, near = dist(head, cam)}
	local function ball(c, r) if c and dist(c, cam) > r + 0.05 then s[#s + 1] = {c.x, c.y, c.z, r} end end
	local function limb(a, b, r) if a and b then for i = 0, 2 do ball(lerp(a, b, i / 2), r) end end end
	local hips = bone(p, 56200)
	if hips then for i, r in ipairs({0.075, 0.16, 0.18, 0.17, 0.16, 0.16}) do ball(lerp(head, hips, 0.1 + i * 0.15), r) end end
	if arms then
		for _, q in ipairs({{37873, 53675, 34606}, {46065, 54187, 22798}}) do
			local up, fore, hand = bone(p, q[1]), bone(p, q[2]), bone(p, q[3])
			limb(up, fore, 0.065) limb(fore, hand, 0.05)
		end
	end
	return s
end
local function shown(s, q)
	if not s then return 1 end
	local c = s.cam
	local dx, dy, dz = q.x - c.x, q.y - c.y, q.z - c.z
	local l = sqrt(dx * dx + dy * dy + dz * dz)
	if l < 0.01 then return 1 end
	dx, dy, dz = dx / l, dy / l, dz / l
	local k, h = 1, s.head
	local hx, hy, hz = in_head(h, q)
	for i = 1, #HEAD do
		local e = HEAD[i]
		local ax, ay, az = (h.cx - e[1]) / e[4], (h.cy - e[2]) / e[5], (h.cz - e[3]) / e[6]
		if ax * ax + ay * ay + az * az > 1.1 then
			local bx, by, bz = (hx - e[1]) / e[4] - ax, (hy - e[2]) / e[5] - ay, (hz - e[3]) / e[6] - az
			local t = max(0, min(1, -(ax * bx + ay * by + az * bz) / (bx * bx + by * by + bz * bz)))
			k = min(k, max(0, min(1, (sqrt((ax + bx * t) ^ 2 + (ay + by * t) ^ 2 + (az + bz * t) ^ 2) - 0.95) / 0.07)))
			if k == 0 then return 0 end
		end
	end
	for i = 1, #s do
		local b = s[i]
		local x, y, z = b[1] - c.x, b[2] - c.y, b[3] - c.z
		local t = x * dx + y * dy + z * dz
		if t > 0 and t < l then
			local off = sqrt(max(0, x * x + y * y + z * z - t * t)) / b[4]
			k = min(k, max(0, min(1, (off - 0.92) / 0.16)))
			if k == 0 then return 0 end
		end
	end
	return k
end
local LAYERS, had = {}, 0
for i = 0, 21 do
	local r = 4 * (1 - i / 22) ^ 1.6
	local want = 0.34 * math.exp(-(r / 1.9) ^ 2) + 0.65 * math.exp(-(r / 0.95) ^ 4)
	LAYERS[#LAYERS + 1] = {r, 1 - (1 - want) / (1 - had), max(0, min(1, (0.8 - r) / 0.5))}
	had = want
end
local CAP = {{0.134, 0.5}, {0.5, 0.866}, {1, 1}}
local function strip(pts, outer, core, wide)
	local n = #pts
	local a, b = pts[1], pts[n]
	local dx, dy = (b[1] - a[1]) * wide, b[2] - a[2]
	local len = sqrt(dx * dx + dy * dy)
	if len < 1e-5 then return end
	dx, dy = dx / len, dy / len
	local function along(p) return (p[1] - a[1]) * wide * dx + (p[2] - a[2]) * dy end
	for _, L in ipairs(LAYERS) do
		local ha, hb = a[3] * L[1], b[3] * L[1]
		local ca, cb = min(ha, len / 2), min(hb, len / 2)
		local rows = {{0, 0}}
		for _, c in ipairs(CAP) do rows[#rows + 1] = {ca * c[1], ha * c[2]} end
		for i = 2, n - 1, max(1, math.ceil(n / 22)) do
			local s = along(pts[i])
			if s > rows[#rows][1] + 1e-4 and s < len - cb - 1e-4 then rows[#rows + 1] = {s, pts[i][3] * L[1]} end
		end
		for i = 3, 1, -1 do rows[#rows + 1] = {len - cb * CAP[i][1], hb * CAP[i][2]} end
		rows[#rows + 1] = {len, 0}
		local xy, m = {}, #rows
		local function put(r, side)
			xy[#xy + 1] = a[1] + (dx * r[1] - dy * r[2] * side) / wide
			xy[#xy + 1] = a[2] + dy * r[1] + dx * r[2] * side
		end
		for i = 1, m do put(rows[i], 1) end
		for i = m - 1, 2, -1 do put(rows[i], -1) end
		local k, c = L[3], {}
		for i = 1, 3 do c[i] = floor(outer[i] + (core[i] - outer[i]) * k) end
		poly(xy, rgba(c, 255 * L[2]))
	end
end
local function beam(a, b, r, outer, core, s, now, centre, cap)
	local len, cam = dist(a, b), s and s.cam or nil
	local ax, ay = screen(a)
	local bx, by = 0.5, 0.5
	if not centre then bx, by = screen(b) end
	local v = ax and bx and s and s.view
	local function deep(q) return v and (q.x - cam.x) * v.x + (q.y - cam.y) * v.y + (q.z - cam.z) * v.z or 0 end
	local da, db = deep(a), deep(b)
	local function place(q, t)
		if da < 0.05 or db < 0.05 then return screen(q) end
		local k = db * t / (da + (db - da) * t)
		return ax + (bx - ax) * k, ay + (by - ay) * k
	end
	local function thick(q, d) return max(0.0012, min(cap or 0.02, r * min(1, 0.35 + d * 0.65) / max(0.5, cam and dist(cam, q) or 4))) end
	local w, h = vh.screen()
	local wide = w and h and h > 0 and w / h or 1.778
	local px, py, pk, pt
	local d, last = 0, false
	local alive = 1 + 0.05 * sin(now * 0.021) + 0.03 * sin(now * 0.053)
	local run = {}
	local function done() if #run > 1 then strip(run, outer, core, wide) end run = {} end
	while not last do
		last = d >= len
		local t = len > 0 and min(1, d / len) or 1
		local q = lerp(a, b, t)
		local x, y = place(q, t)
		if x then
			local k = shown(s, q)
			local ex, ey = x, y
			if px and (k > 0) ~= (pk > 0) then
				local hid, see = k > 0 and pt or t, k > 0 and t or pt
				for _ = 1, 6 do
					local m = (hid + see) / 2
					if shown(s, lerp(a, b, m)) > 0 then see = m else hid = m end
				end
				local mx, my = place(lerp(a, b, see), see)
				if mx and k > 0 and ax then
					local l = sqrt(((ax - mx) * wide) ^ 2 + (ay - my) ^ 2)
					local f = l > 0 and min(1, 1.2 * thick(lerp(a, b, see), see * len) / l) or 0
					mx, my = mx + (ax - mx) * f, my + (ay - my) * f
				end
				if mx and k > 0 then px, py, pk, pt = mx, my, k, see elseif mx then ex, ey = mx, my end
			end
			if not px or last or abs(x - px) + abs(y - py) > 0.004 or (k > 0) ~= (pk > 0) then
				if px and k + pk > 0 then
					if #run == 0 then run[1] = {px, py, thick(lerp(a, b, pt), pt * len) * alive} end
					run[#run + 1] = {ex, ey, thick(q, d) * alive}
				end
				if k == 0 then done() end
				px, py, pk, pt = x, y, k, t
			end
		else px = nil done() end
		d = d < 0.05 and d + 0.025 or d * (d < 4 and 1.3 or 2)
	end
	done()
end
local columns, flash = {}, nil
local last_ev = nil
local function read_event(p, now)
	local ev = get(p, "sm_ev")
	if last_ev == nil then last_ev = ev return end
	if ev == last_ev then return end
	last_ev = ev
	local kind = ev % 256
	local at = V(get(p, "sm_ex") / 100, get(p, "sm_ey") / 100, get(p, "sm_ez") / 100)
	local er = get(p, "sm_er")
	local c = EVENT_COLOURS[er // 1000000] or EVENT_COLOURS[0]
	local size = (er % 1000000) / 100
	if kind == 1 or kind == 3 then
		Nib.play(Nib.NUMBER.shockwave, at, max(size, 2) / 15, nil, now)
	elseif kind == 5 or kind == 6 then
		local what, way, dir = er // 1000000, get(p, "sm_ed"), nil
		if way > 0 then
			local turn, pitch = math.rad((way - 1) % 1000), math.rad((way - 1) // 1000 - 90)
			dir = V(cos(turn) * cos(pitch), sin(turn) * cos(pitch), sin(pitch))
		end
		if kind == 5 then Nib.play(what % 64, at, size, dir, now) else Nib.loop(what // 64, what % 64, at, size, dir, now) end
	elseif kind == 2 then
		flash = {t0 = now, ms = 120 + size * 40, c = c, a = min(220, 60 + size * 25)}
	end
end
local function draw_lock(p, target, lock)
	local x, y = screen(target)
	if not x then return end
	local e = eyes(p)
	sprite(lock and "target_red" or "target_yellow", x, y, 0.087 * max(0.3, min(1, 1 - (e and dist(e, target) or 25) / 50)), 1)
end
local hair_a = 0.59
local function draw_hair(on)
	hair_a = hair_a + ((on and 1 or 0.59) - hair_a) * 0.15
	sprite("crosshair", 0.5, 0.5, 0.0348, hair_a)
end
local function draw_beams(p, f, target, now)
	local l, r = eyes(p)
	if not (l and r) then return end
	local colour = get(p, "sm_laser") % 100
	if not LASERS[colour] then colour = 1 end
	local las = LASERS[colour]
	local outer, core = las[1], las[2]
	local flick = 0.93 + rand() * 0.14
	if not (bit(f, B.HEAT) or bit(f, B.EYES)) then return end
	local s = body(p, true)
	local free = target and s and s.view and bit(f, B.FREE)
	if free then
		local d, v = dist(s.cam, target), s.view
		target = V(s.cam.x + v.x * d, s.cam.y + v.y * d, s.cam.z + v.z * d)
	end
	if bit(f, B.HEAT) then Nib.loop(41, Nib.NUMBER.eyes_smoke, l, 1, nil, now) end
	if bit(f, B.HEAT) and target then
		local big = bit(f, B.BIG)
		for _, e in ipairs({l, r}) do beam(e, target, big and 0.05 or 0.022, outer, core, s, now, free, big and 0.045) end
	end
	if bit(f, B.HEAT) or bit(f, B.EYES) then
		local m = s and metre(l, s.cam) or 0.35
		for _, e in ipairs({l, r}) do
			local x, y = screen(e)
			local k = x and shown(s, e) or 0
			if k > 0 then
				sprite("eye_glow" .. colour, x, y, max(0.007, min(0.09, (bit(f, B.HEAT) and 0.075 or 0.05) * m)) * flick, 0.8 * k)
				sprite("eye_flare" .. colour, x, y, max(0.009, min(0.12, (bit(f, B.HEAT) and 0.1 or 0.065) * m)) * flick, 0.75 * k)
			end
		end
	end
end
local function draw_hud(f, mode, kmh, val)
	local x, y = 0.012, 0.075
	vh.draw.rect(x, y, 0.135, 0.064, 0x00000088)
	vh.draw.rect(x, y, 0.003, 0.064, 0xD81E1EFF)
	vh.draw.text("SUPERMAN", x + 0.009, y + 0.004, 0.022, 0xFFD23CFF, 0, 1)
	vh.draw.text(string.format("%s   %d km/h", MODES[mode] or "", floor(kmh)), x + 0.009, y + 0.033, 0.018,
		0xFFFFFFE0, 0)
	if bit(f, B.CHARGE) then
		vh.draw.rect(x, y + 0.066, 0.135, 0.006, 0xFFFFFF30)
		vh.draw.rect(x, y + 0.066, 0.135 * val, 0.006, 0xFFA020FF)
	end
end
local SKY = "gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@"
local POSES = {}
local turned, posed, ped_now = {}, nil, nil
local function show_pose(p, pose)
	for b in pairs(turned) do pcall(vh.bone_rotation_clear, p, b) end
	turned = {}
	if not pose then return end
	for b, r in pairs(pose.bones) do
		local ok, set = pcall(vh.bone_rotation, p, b, r[1], r[2], r[3])
		if ok and set then turned[b] = true end
	end
end
local LENT = {screen = screen, shown = shown, bone = bone, eyes = eyes, body = body}
local next_pose, ver_was, ver_at = 0, nil, 0
vh.on_frame(function()
	local p = N("PLAYER::PLAYER_PED_ID")
	if p == nil then return end
	local now = vh.ticks()
	if p ~= ped_now then ped_now, turned, posed, last_ev = p, {}, nil, nil end
	local f = get(p, "sm_flags")
	pcall(N, "DECORATOR::DECOR_SET_INT", p, KEY.sm_vw, floor(now) // 250 % 1000000 + 1)
	local ver = get(p, "sm_ver")
	if ver ~= ver_was then ver_was, ver_at = ver, now end
	if ver >= 100 and now - ver_at > 1500 then f = 0 end
	if not Guard(get(p, "sm_ok"), now) then f = 0 end
	local open = Menu.draw(function(name) return get(p, name) end, now, function(name, v)
		pcall(N, "DECORATOR::DECOR_SET_INT", p, KEY[name], v)
	end)
	if not bit(f, B.POWERS) then
		if posed then show_pose(p, nil) posed = nil end
		columns, flash, late, body_at = {}, nil, {}, nil
		Nib.clear()
		return
	end
	local mode = f // 4096 % 16
	pair(p, bit(f, B.FLYING))
	read_event(p, now)
	local target = (bit(f, B.AIM) or bit(f, B.LOCK) or bit(f, B.LOOK)) and V(get(p, "sm_tx") / 100, get(p, "sm_ty") / 100, get(p, "sm_tz") / 100) or nil
	local kmh, val = get(p, "sm_spd"), get(p, "sm_val") / 1000
	if flash then
		local k = (now - flash.t0) / flash.ms
		if k >= 1 then flash = nil else vh.draw.rect(0, 0, 1, 1, rgba(flash.c, flash.a * (1 - k))) end
	end
	if bit(f, B.CHARGE) and val > 0 then vh.draw.rect(0, 0, 1, 1, rgba({255, 160, 40}, 45 * val)) end
	if not bit(f, B.HEAT) then Nib.loop(41, 0) end
	Nib.draw(LENT, p, now)
	rec = {}
	draw_beams(p, f, target, now)
	local lock, look = bit(f, B.LOCK), bit(f, B.LOOK)
	if target and lock then draw_lock(p, target, true)
	elseif target and look and not bit(f, B.AIM) then draw_lock(p, target, false) end
	late[#late + 1], rec = rec, nil
	while #late > max(0, min(3, get(p, "sm_laser") // 100)) + 1 do table.remove(late, 1) end
	for _, d in ipairs(late[1]) do d[1](table.unpack(d, 2)) end
	if bit(f, B.HAIR) and not open then draw_hair(look or lock) end
	if bit(f, B.HUD) and not open then draw_hud(f, mode, kmh, val) end
	if now >= next_pose then
		next_pose = now + 50
		local want
		for _, pose in ipairs(POSES) do
			if vh.anim.playing(p, pose.dict, pose.clip) then want = pose break end
		end
		if want ~= posed then show_pose(p, want) posed = want end
	end
end)
vh.on_unload(function()
	local p = N("PLAYER::PLAYER_PED_ID")
	if p then show_pose(p, nil) end
end)
vh.log("superman_view: loaded")
