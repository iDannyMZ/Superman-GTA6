local N = vh.native
local Menu = require("menu")
local Lang = require("lang")
local Nib = require("nibfx")
local Guard = require("guard")
local floor, sin, cos, sqrt, abs, min, max, rand = math.floor, math.sin, math.cos, math.sqrt, math.abs, math.min,
	math.max, math.random
local function h32(name) local v = vh.joaat(name) if v >= 2147483648 then v = v - 4294967296 end return v end
local KEY = {}
for _, n in ipairs({"sm_flags", "sm_tx", "sm_ty", "sm_tz", "sm_spd", "sm_val", "sm_ev", "sm_ex", "sm_ey", "sm_ez",
	"sm_er", "sm_ed", "sm_laser", "sm_ver", "sm_menu", "sm_mtop", "sm_mkey", "sm_pick", "sm_pad", "sm_ps", "sm_key", "sm_lng", "sm_dial", "sm_beam", "sm_tgt", "sm_hp", "sm_hpb", "sm_e1", "sm_e2", "sm_e3", "sm_e4", "sm_c1", "sm_c2", "sm_c3", "sm_c4"}) do KEY[n] = h32(n) end
for i = 1, 12 do KEY["sm_m" .. i] = h32("sm_m" .. i) end
KEY.sm_ok, KEY.sm_vw = h32("sm_ok"), h32("sm_vw")
local B = {POWERS = 1, FLYING = 2, HEAT = 4, EYES = 8, CHARGE = 64, HUD = 128, BIG = 256,
	AIM = 512, HAND = 1024, LOCK = 2048, HAIR = 65536, LOOK = 131072, FREE = 262144, CHEST = 524288, LEFT = 1048576, HELD = 134217728, FREELOOK = 268435456}
local away_t = -1e9
local function away(now, seen, open)
	local pad = vh.pad() or {}
	if vh.key_down("0x1B") or pad.start or not open and (vh.key_down("V") or pad.back or seen < 0) then away_t = now end
	return now - away_t < 2500
end
local function bit(f, b) return (f // b) % 2 == 1 end
local function get(p, name)
	local ok, v = pcall(N, "DECORATOR::DECOR_GET_INT", p, KEY[name])
	return ok and v or 0
end
local LASERS = {
	{{255, 88, 60}, {255, 253, 249}, {255, 226, 194}, {255, 218, 135}},
}
local EVENT_COLOURS = {[0] = {255, 255, 255}, {255, 190, 90}, {170, 225, 255}}
local function rgba(c, a) return (c[1] << 24) | (c[2] << 16) | (c[3] << 8) | floor(max(0, min(255, a))) end
local rec, late = nil, {}
local function poly(...) if rec then rec[#rec + 1] = {vh.draw.poly, ...} else vh.draw.poly(...) end end
local function image(...) if rec then rec[#rec + 1] = {vh.draw.image, ...} else vh.draw.image(...) end end
local size_w, size_h, size_t = nil, nil, -1e9
local function picture()
	local now = vh.ticks()
	if now - size_t > 1000 or now < size_t then size_w, size_h = vh.screen() size_t = now end
	return size_w, size_h
end
local TEX = {}
for _, n in ipairs({"glow", "flare", "vignette", "hair_red", "hair_yellow", "hair_blue", "hair_white", "target_red", "target_yellow", "target_blue"}) do TEX[n] = vh.texture(n .. ".png") end
local function sprite(name, x, y, size, opacity)
	local t = TEX[name]
	if not t then return end
	local w, h = picture()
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
	local l, w, h = sqrt(dx * dx + dy * dy), picture()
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
local HEAD = {{0.070, -0.040, 0, 0.102, 0.082, 0.095}, {0.085, -0.014, 0, 0.091, 0.106, 0.084}, {0.038, -0.004, 0, 0.137, 0.092, 0.078},
	{-0.102, -0.040, 0, 0.071, 0.061, 0.078}, {0.000, 0.067, 0, 0.073, 0.042, 0.041},
	{0.069, 0.063, 0, 0.017, 0.035, 0.065}, {0.022, -0.012, 0.082, 0.045, 0.030, 0.014}, {0.022, -0.012, -0.082, 0.045, 0.030, 0.014}}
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
	return {x = -sin(y) * cos(p), y = cos(y) * cos(p), z = sin(p), rx = cos(y), ry = sin(y), level = cos(p)}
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
	local function limb(a, b, r) if a and b then for i = 1, #r do ball(lerp(a, b, (i - 1) / (#r - 1)), r[i]) end end end
	local hips = bone(p, 56200)
	if hips then for i, r in ipairs({0.075, 0.115, 0.18, 0.17, 0.16, 0.16}) do ball(lerp(head, hips, 0.1 + i * 0.15), r) end end
	if arms then
		for _, q in ipairs({{37873, 53675, 34606}, {46065, 54187, 22798}}) do
			local up, fore, hand = bone(p, q[1]), bone(p, q[2]), bone(p, q[3])
			if up then ball(lerp(lerp(head, hips or head, 0.2), up, 0.6), 0.075) end
			limb(up, fore, {0.08, 0.07, 0.06, 0.053}) limb(fore, hand, {0.053, 0.053, 0.046, 0.037})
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
	local heads = s.heads or HEAD
	for i = 1, #heads do
		local e = heads[i]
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
local function slice(s, a, b)
	local c, h = s.cam, s.head
	local ax, ay, az, bx, by, bz = a.x - c.x, a.y - c.y, a.z - c.z, b.x - c.x, b.y - c.y, b.z - c.z
	local x, y, z = ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
	local l = sqrt(x * x + y * y + z * z)
	if l < 1e-3 then return s end
	x, y, z = x / l, y / l, z / l
	local out = {cam = c, head = h, heads = {}}
	local o, u, f, w = (h.o.x - c.x) * x + (h.o.y - c.y) * y + (h.o.z - c.z) * z, h.x.x * x + h.x.y * y + h.x.z * z, h.y.x * x + h.y.y * y + h.y.z * z, h.z.x * x + h.z.y * y + h.z.z * z
	for _, e in ipairs(HEAD) do
		if abs(o + u * e[1] + f * e[2] + w * e[3]) < 1.1 * max(e[4], e[5], e[6]) then out.heads[#out.heads + 1] = e end
	end
	for i = 1, #s do
		local q = s[i]
		if abs((q[1] - c.x) * x + (q[2] - c.y) * y + (q[3] - c.z) * z) < 1.1 * q[4] then out[#out + 1] = q end
	end
	return out
end
local function outline(s, wide)
	if s.out ~= nil then return s.out end
	s.out = false
	local v, cam, h = s.view, s.cam, s.head
	local x0, y0 = screen(h.o)
	if not (x0 and v) then return false end
	local rx, ry, hor = v.rx, v.ry, v.level
	if hor < 0.05 then
		local q = V(cam.x + v.x * 2, cam.y + v.y * 2, cam.z + v.z * 2)
		local ax, bx, ay, by = screen(V(q.x + 0.1, q.y, q.z)), screen(V(q.x - 0.1, q.y, q.z)), screen(V(q.x, q.y + 0.1, q.z)), screen(V(q.x, q.y - 0.1, q.z))
		local l = ax and bx and ay and by and sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) or 0
		if l == 0 then return false end
		rx, ry = (ax - bx) / l, (ay - by) / l
	end
	local ux, uy = ry * v.z, -rx * v.z
	local function across(x, y, z) return x * rx + y * ry, -(x * ux + y * uy + z * hor), x * v.x + y * v.y + z * v.z end
	local ox, oy, oz = across(h.o.x - cam.x, h.o.y - cam.y, h.o.z - cam.z)
	if oz < 0.1 then return false end
	local F = metre(h.o, cam) * oz
	x0, y0 = x0 * wide - F * ox / oz, y0 - F * oy / oz
	local ax, ay = across(h.x.x, h.x.y, h.x.z)
	local bx, by = across(h.y.x, h.y.y, h.y.z)
	local cx1, cy1 = across(h.z.x, h.z.y, h.z.z)
	local list = {F = F}
	local function add(x, y, z, k, a, b, c)
		local cx, cy, cz = across(x - cam.x, y - cam.y, z - cam.z)
		if cz < 0.1 then return end
		local f = k * F / cz
		local xx, xy, yy = f * f * a * a, 0, f * f * a * a
		if b then
			a, b, c = a * f, b * f, c * f
			xx, xy, yy = (ax * a) ^ 2 + (bx * b) ^ 2 + (cx1 * c) ^ 2, ax * ay * a * a + bx * by * b * b + cx1 * cy1 * c * c, (ay * a) ^ 2 + (by * b) ^ 2 + (cy1 * c) ^ 2
		end
		local det = xx * yy - xy * xy
		if det > 1e-14 then list[#list + 1] = {x0 + F * cx / cz, y0 + F * cy / cz, cz, yy / det, -xy / det, xx / det, sqrt(xx), sqrt(yy)} end
	end
	for _, e in ipairs(HEAD) do
		add(h.o.x + h.x.x * e[1] + h.y.x * e[2] + h.z.x * e[3], h.o.y + h.x.y * e[1] + h.y.y * e[2] + h.z.y * e[3],
			h.o.z + h.x.z * e[1] + h.y.z * e[2] + h.z.z * e[3], 1, e[4], e[5], e[6])
	end
	list.head = #list
	for _, b in ipairs(s) do add(b[1], b[2], b[3], 0.93, b[4]) end
	s.out = list
	return list
end
local function cross(e, x, y, dx, dy)
	x, y = x - e[1], y - e[2]
	local a, b, c = e[4] * dx * dx + 2 * e[5] * dx * dy + e[6] * dy * dy, e[4] * x * dx + e[5] * (x * dy + y * dx) + e[6] * y * dy,
		e[4] * x * x + 2 * e[5] * x * y + e[6] * y * y - 1
	local d = b * b - a * c
	if d <= 0 then return end
	d = sqrt(d)
	return (-b - d) / a, (-b + d) / a
end
local function rim(cut, a, dx, dy, w, wide)
	local list, near, out, soft = outline(cut[1], wide), {}, {}, 0
	if not list then return end
	for _, e in ipairs(list) do
		if e[3] < cut[3] and abs((e[2] - a[2]) * dx - (e[1] - a[1] * wide) * dy) < w + max(e[7], e[8]) then near[#near + 1] = e end
	end
	for i = -6, 6 do
		local o = w * i / 6
		local t, hidden, back = 0, false, -max(0, cut[2] - w * (1 - sqrt(1 - i * i / 36)))
		for _ = 1, 3 do
			for _, e in ipairs(near) do
				local from, to = cross(e, a[1] * wide - dy * o, a[2] + dx * o, dx, dy)
				if from and to <= 0 then back = max(back, to) elseif from and from <= t and to > t then t, hidden, soft = to, true, max(soft, 0.02 * list.F / e[3]) end
			end
		end
		out[i] = hidden and t or back
	end
	return out, soft
end
local LIGHT, DEEP = {}, {}
local function light(c, deep)
	local had = deep and DEEP or LIGHT
	if had[c] == nil then
		local px, r, g, b = {}, c[1], c[2], c[3]
		if deep then r, g, b = r * r / 255, g * g / 255, b * b / 255 end
		for i = 0, 64 * 64 - 1 do
			local x, y = (i % 64 - 31.5) / 32, (i // 64 - 31.5) / 32
			local d = min(1, x * x + y * y)
			local k = math.exp(-4.5 * d) * (1 - d ^ 4)
			px[i + 1] = string.char(floor(b * k + 0.5), floor(g * k + 0.5), floor(r * k + 0.5), floor((deep and 20 or 255) * k + 0.5))
		end
		had[c] = vh.pixels and vh.pixels(table.concat(px), 64, 64) or false
	end
	return had[c]
end
local function shine(pts, tex, wide, k, least, power, skip, heads, behind)
	local d = skip and max(least, pts[1][3] * k) * skip or 0
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		local len = sqrt(((b[1] - a[1]) * wide) ^ 2 + (b[2] - a[2]) ^ 2)
		while d < len do
			local s = d / len
			local w = min(0.13, max(least, (a[3] + (b[3] - a[3]) * s) * k))
			local x, y = a[1] + (b[1] - a[1]) * s, a[2] + (b[2] - a[2]) * s
			if heads then
				local gap = 1
				for j = 1, heads.head do
					local e = heads[j]
					local ex, ey = x * wide - e[1], y - e[2]
					local q = sqrt(e[4] * ex * ex + 2 * e[5] * ex * ey + e[6] * ey * ey)
					gap = min(gap, q > 1 and sqrt(ex * ex + ey * ey) * (1 - 1 / q) or 0)
				end
				w = w + (min(w, max(0.005, gap * 0.4)) - w) * behind
			end
			image(tex, x - 3 * w / wide, y - 3 * w, 6 * w / wide, 6 * w, power)
			d = d + 2 * w
		end
		d = d - len
	end
end
local LAYERS, had = {}, 0
for i = 0, 13 do
	local r = 1.75 * (1 - i / 14)
	local want = 0.99 * math.exp(-(r / 1.2) ^ 4)
	LAYERS[#LAYERS + 1] = {r, 1 - (1 - want) / (1 - had), 0.85 + 0.15 * max(0, min(1, (1.4 - r) / 0.7))}
	had = want
end
local HALO = {}
had = 0
for i = 0, 27 do
	local r = 1 - i / 28
	local want = 0.6 * (1 - r) ^ 2
	HALO[#HALO + 1] = {1, 1 - (1 - want) / (1 - had), 0, 2.6 * r}
	had = want
end
local function glow(runs, outer, wide, warm, near, k, s)
	if k <= 0 or not runs[1] or not light(outer) then return end
	local v = s and s.view
	local behind = v and max(0, min(1, (v.x * s.head.y.x + v.y * s.head.y.y + v.z * s.head.y.z) / 0.6)) or 0
	behind = behind * behind * (3 - 2 * behind)
	local heads = behind > 0 and outline(s, wide) or nil
	shine(runs[1], light(outer, true), wide, 12.8, 0.045, 0.7 * k, nil, heads, behind)
	shine(runs[1], light(near), wide, 7.5, 0.026, 0.28 * k, 0.8, heads, behind)
	for _, pts in ipairs(runs) do shine(pts, light(warm), wide, 2.8, 0.01, 0.52 * k, 0.6, heads, behind) end
end
local CAP = {{0.134, 0.5}, {0.5, 0.866}, {1, 1}}
local function strip(pts, outer, core, wide, halo)
	local layers = halo and HALO or LAYERS
	local most = pts[1][3] * (layers[1][1] + (layers[1][4] or 0))
	local n = #pts
	local a, b = pts[1], pts[n]
	local dx, dy = (b[1] - a[1]) * wide, b[2] - a[2]
	local len = sqrt(dx * dx + dy * dy)
	if len < 1e-5 then return end
	dx, dy = dx / len, dy / len
	local function along(p) return (p[1] - a[1]) * wide * dx + (p[2] - a[2]) * dy end
	local mid = {}
	for i = 2, n - 1, max(1, n // 8) do mid[#mid + 1] = {along(pts[i]), pts[i][3]} end
	local back, swell = pts.cut and max(0, pts.cut[2]) or 0, 5 * a[3]
	local function flare(at)
		if not pts.big then return 1 end
		local q = max(0, min(1, (at + back) / swell))
		return 0.42 + 0.58 * q * q * (3 - 2 * q)
	end
	if pts.big then
		mid = {}
		for i = 1, 12 do
			local at = (swell - back) * i / 12
			if at > 0 and at < len then mid[#mid + 1] = {at, (a[3] + (b[3] - a[3]) * at / len) * flare(at)} end
		end
	end
	local edge, soft = nil, 0
	if pts.cut then edge, soft = rim(pts.cut, a, dx, dy, most, wide) end
	local late = 0
	local function start(off)
		local q = max(-6, min(6, off / most * 6))
		local i = min(5, floor(q))
		local at = edge[i] + (edge[i + 1] - edge[i]) * (q - i)
		if pts.big and not halo then at = max(at, edge[0] - 1.2 * a[3]) end
		return min(len * 0.9, at + late)
	end
	local far, half = {}, {}
	for n, L in ipairs(layers) do
		late = soft and soft * ((n - 1) / (#layers - 1) - (pts.big and not halo and 1 or 0.5))
		local more = (L[4] or 0) * a[3]
		local ha, hb = (a[3] * L[1] + more) * flare(edge and edge[0] or 0), b[3] * L[1] + more
		local ca, cb = min(ha, len / 2), min(hb, len / 2)
		local m = 4
		far[1], half[1] = 0, 0
		for i = 1, 3 do far[i + 1], half[i + 1] = edge and 0 or ca * CAP[i][1], ha * (edge and i / 3 or CAP[i][2]) end
		for _, q in ipairs(mid) do
			if q[1] > far[m] + 1e-4 and q[1] < len - cb - 1e-4 then m = m + 1 far[m], half[m] = q[1], q[2] * L[1] + more * flare(q[1]) end
		end
		for i = 3, 1, -1 do m = m + 1 far[m], half[m] = len - cb * CAP[i][1], hb * CAP[i][2] end
		m = m + 1
		far[m], half[m] = len, 0
		local xy, j = {}, 0
		local one, two = edge and start(ha), edge and start(-ha)
		for i = 1, 2 * m - 2 do
			local r, side = i <= m and i or 2 * m - i, i <= m and 1 or -1
			local at, off = far[r], half[r] * side
			if edge and r <= 4 then at = start(off) elseif edge then at = max(at, side > 0 and one or two) end
			xy[j + 1] = a[1] + (dx * at - dy * off) / wide
			xy[j + 2] = a[2] + dy * at + dx * off
			j = j + 2
		end
		local k, c = L[3], {}
		for i = 1, 3 do c[i] = floor(outer[i] + (core[i] - outer[i]) * k) end
		poly(xy, rgba(c, 255 * L[2] * (halo or 1)))
	end
end
local function beam(a, b, r, outer, core, s, now, centre, cap, out)
	local cam = s and s.cam or nil
	local ax, ay = screen(a)
	local bx, by = 0.5, 0.5
	if not centre then bx, by = screen(b) end
	if (ax == nil) ~= (bx == nil) then
		local see, out = ax and a or b, ax and b or a
		for _ = 1, 16 do
			local m = lerp(see, out, 0.5)
			if screen(m) then see = m else out = m end
		end
		local x, y = screen(see)
		if ax then b, bx, by = see, x + (x - ax) * 0.03, y + (y - ay) * 0.03
		else a, ax, ay = see, x + (x - bx) * 0.03, y + (y - by) * 0.03 end
	end
	local len = dist(a, b)
	local v = ax and bx and s and s.view
	local function deep(q) return v and (q.x - cam.x) * v.x + (q.y - cam.y) * v.y + (q.z - cam.z) * v.z or 0 end
	local da, db = deep(a), deep(b)
	local function place(q, t)
		if da < 0.05 or db < 0.05 then return screen(q) end
		local k = db * t / (da + (db - da) * t)
		return ax + (bx - ax) * k, ay + (by - ay) * k
	end
	local function thick(q, d) return max(0.0012, min(cap or 0.02, r * min(1, 0.7 + d * 0.3) / max(0.5, cam and dist(cam, q) or 4))) end
	local w, h = picture()
	local wide = w and h and h > 0 and w / h or 1.778
	local px, py, pk, pt
	local d, last = 0, false
	local alive = 1 + 0.05 * sin(now * 0.021) + 0.03 * sin(now * 0.053)
	local part = s and slice(s, a, b)
	local run, cut = {}, nil
	local function done()
		if #run > 1 then
			if out then out[#out + 1] = run else glow({run}, outer, wide, outer, outer, 1, s) strip(run, outer, core, wide) end
		end
		run = {}
	end
	while not last do
		last = d >= len
		local t = len > 0 and min(1, d / len) or 1
		local q = lerp(a, b, t)
		local x, y = place(q, t)
		if x then
			local k = shown(part, q)
			local ex, ey = x, y
			if px and (k > 0) ~= (pk > 0) then
				local hid, see = k > 0 and pt or t, k > 0 and t or pt
				for _ = 1, 6 do
					local m = (hid + see) / 2
					if shown(part, lerp(a, b, m)) > 0 then see = m else hid = m end
				end
				local mx, my = place(lerp(a, b, see), see)
				cut = nil
				if mx and k > 0 and ax and outline(s, wide) then
					cut = {s, sqrt(((ax - mx) * wide) ^ 2 + (ay - my) ^ 2), max(da, deep(lerp(a, b, see)))}
				elseif mx and k > 0 and ax then
					local l = sqrt(((ax - mx) * wide) ^ 2 + (ay - my) ^ 2)
					local f = l > 0 and min(1, 1.2 * thick(lerp(a, b, see), see * len) / l) or 0
					mx, my = mx + (ax - mx) * f, my + (ay - my) * f
				end
				if mx and k > 0 then px, py, pk, pt = mx, my, k, see elseif mx then ex, ey = mx, my end
			end
			if not px or last or abs(x - px) + abs(y - py) > 0.004 or (k > 0) ~= (pk > 0) then
				if px and k + pk > 0 then
					if #run == 0 then run[1], run.cut, cut = {px, py, thick(lerp(a, b, pt), pt * len) * alive}, cut, nil end
					run[#run + 1] = {ex, ey, thick(q, d) * alive}
				end
				if k == 0 then
					local p, q = run[1], run[#run]
					if p and sqrt(((q[1] - p[1]) * wide) ^ 2 + (q[2] - p[2]) ^ 2) < 0.1 then run = {} else done() end
				end
				px, py, pk, pt = x, y, k, t
			end
		else px = nil done() end
		d = d < 0.05 and d + 0.025 or d * (d < 4 and 1.3 or 2)
	end
	done()
	return wide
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
local mark, mark_v, mark_raw, mark_t, mark_n = nil, nil, nil, 0, 0
local function follow(q, now)
	local dt = min(0.1, max(0.001, (now - mark_t) / 1000))
	if not mark or now - mark_t > 300 or dist(q, mark_raw) > 2.5 then mark, mark_v, mark_n = q, ZERO, now
	else
		mark = V(mark.x + mark_v.x * dt, mark.y + mark_v.y * dt, mark.z + mark_v.z * dt)
		if dist(q, mark_raw) > 0 or now - mark_n > 150 then
			local since, e = min(0.3, max(0.01, (now - mark_n) / 1000)), V(q.x - mark.x, q.y - mark.y, q.z - mark.z)
			mark = V(mark.x + e.x * 0.5, mark.y + e.y * 0.5, mark.z + e.z * 0.5)
			mark_v = V(mark_v.x + e.x * 0.25 / since, mark_v.y + e.y * 0.25 / since, mark_v.z + e.z * 0.25 / since)
			mark_n = now
		end
	end
	mark_raw, mark_t = q, now
	return mark
end
local function finder(name)
	local held, e, ped, id = vh.buffer(16), nil, nil, nil
	return function(p)
		local a, b, c, d = get(p, name .. 1), get(p, name .. 2), get(p, name .. 3), get(p, name .. 4)
		if a == 0 and b == 0 then id = nil return end
		local now = a .. "," .. b .. "," .. c .. "," .. d
		if now ~= id then
			id = now
			held:set_i32(0, a) held:set_i32(4, b) held:set_i32(8, c) held:set_i32(12, d)
			local ok, v = pcall(held.entity, held, 0)
			e, ped = ok and v or nil, nil
		end
		if not e or not N("ENTITY::DOES_ENTITY_EXIST", e) then return end
		if ped == nil then ped = N("ENTITY::IS_ENTITY_A_PED", e) and true or false end
		local v = ped and N("PED::GET_PED_BONE_COORDS", e, 21030, ZERO) or N("ENTITY::GET_ENTITY_COORDS", e, false)
		if v and (v.x ~= 0 or v.y ~= 0) then return V(v.x, v.y, v.z) end
	end
end
local live, caller = finder("sm_e"), finder("sm_c")
local function draw_caller(p, now)
	local at = caller(p)
	if not at then return end
	local x, y = screen(at)
	if not x then return end
	local w, h = picture()
	local e, beat = eyes(p), now % 640
	local tall = 0.052 + 0.03 * max(0, 1 - (e and dist(e, at) or 60) / 60)
	local half = tall * ((w and h and w > 0) and h / w or 0.5625) / 2
	for side = 0, 1 do
		local t = TEX[(side == 0) == (beat < 320) and "target_red" or "target_blue"]
		if t then rec[#rec + 1] = {vh.draw.image_part, t, side * 60, 0, 60, 120, x + (side - 1) * half, y - tall / 2, half, tall, beat % 160 < 105 and 1 or 0.3} end
	end
end
local function draw_lock(p, target, lock)
	local x, y = screen(target)
	if not x then return end
	local e = eyes(p)
	sprite(lock and "target_red" or "target_yellow", x, y, 0.055 * max(0.3, min(1, 1 - (e and dist(e, target) or 25) / 50)), 1)
end
local tgt_was
local function draw_mark(p, target, kind, now)
	local w, h = picture()
	local want = kind > 0 and kind + 4 * floor(((w and h and h > 0) and w / h or 1.7778) * 10000 + 0.5) or 0
	if want ~= tgt_was then pcall(N, "DECORATOR::DECOR_SET_INT", p, KEY.sm_tgt, want) tgt_was = want end
	if kind > 0 and get(p, "sm_beam") // 2 % 2 == 0 then draw_lock(p, live(p) or follow(target, now), kind == 1) end
end
local HAIR = {"hair_red", "hair_yellow", "hair_blue", "hair_white"}
local hair_a = 0.59
local function draw_hair(look, lock, chosen)
	hair_a = hair_a + ((look or lock) and 1 - hair_a or 0.59 - hair_a) * 0.15
	sprite(HAIR[chosen] or lock and "hair_red" or look and "hair_yellow" or "hair_blue", 0.5, 0.5, 0.024, hair_a)
end
local shot = {}
local function draw_beams(p, f, target, now)
	local on = bit(f, B.HEAT) and target
	if on then
		if not shot.since or shot.off then shot.since, shot.off = now, nil end
		shot.f = f
	elseif shot.since then
		shot.off = shot.off or now
		if now - shot.off > 50 then shot.since, shot.off = nil, nil end
	end
	if not (bit(f, B.HEAT) or bit(f, B.EYES) or shot.since) then return end
	local l, right = eyes(p)
	if not (l and right) then return end
	local colour = get(p, "sm_laser") % 100
	if not LASERS[colour] then colour = 1 end
	local las = LASERS[colour]
	local outer, core = las[1], las[2]
	local s = body(p, true)
	local free = target and s and s.view and bit(f, B.FREE)
	if free then
		local d, v = dist(s.cam, target), s.view
		target = V(s.cam.x + v.x * d, s.cam.y + v.y * d, s.cam.z + v.z * d)
	end
	if on then shot.target = target elseif shot.since then target = shot.target end
	if bit(f, B.HEAT) then Nib.loop(41, Nib.NUMBER.eyes_smoke, l, 1, nil, now) end
	local level = bit(shot.f or 0, B.BIG) and shot.since and shot.f // 8388608 % 2 or 0
	shot.grown = level > 0 and min(level, (shot.grown or 0) + min(0.1, (now - (shot.at or now)) / 1000)) or 0
	shot.at = now
	local grown = shot.grown * shot.grown * (3 - 2 * shot.grown)
	if get(p, "sm_beam") % 2 == 1 and grown == 0 then return end
	if shot.since and target then
		local big = bit(shot.f, B.BIG)
		local age = now - shot.since
		local k = shot.off and max(0, 1 - (now - shot.off) / 50) or 1
		local r, cap = (grown > 0 and 0.02 + 0.046 * grown or big and 0.066 or 0.031) * min(1, 0.45 + age / 160) * (0.4 + 0.6 * k), big and 0.045
		local reach = (age + 17) / 50
		local runs, wide = {}, nil
		for _, e in ipairs({l, right}) do
			wide = beam(e, reach < 1 and lerp(e, target, reach) or target, r, outer, core, s, now, free and reach >= 1, cap, runs)
		end
		glow(runs, outer, wide, las[3] or outer, las[4] or outer, min(1, age / 130, grown > 0 and grown or 1) * k * k, s)
		for _, run in ipairs(runs) do run.big = grown > 0 end
		if grown > 0 and runs[1] then strip(runs[1], outer, core, wide, grown * k) end
		for _, run in ipairs(runs) do strip(run, outer, core, wide) end
	end
end
local Def = require("menudef")
local DIAL = vh.texture("speed_dial2.png")
local FROM, SWEEP = math.rad(145), math.rad(250)
local FULL = {1200, 2400}
local BLUE, GOLD, RED = {0x4E, 0x8E, 0xE9}, {0xF0, 0xC6, 0x5C}, {0xE8, 0x4B, 0x50}
local dial_kmh, dial_t = 0, -1e9
local function draw_hud(f, kmh, val, unit, now, place)
	local w, h = picture()
	if place < 1 then place = 100098099 end
	local U = 0.17 / 210 * (place // 1000000 / 100)
	local Z = U * ((w and h and w > 0) and h / w or 0.5625)
	local x, y = (place - 1) % 1000 / 100 * (1 - 210 * Z) + 105 * Z, (place - 1) // 1000 % 1000 / 100 * (1 - 210 * U) + 105 * U
	local since = now - dial_t
	dial_t, dial_kmh = now, since > 500 and kmh or dial_kmh + (kmh - dial_kmh) * (1 - math.exp(-min(50, since) / 90))
	local xy
	local function at(r, a, side)
		xy[#xy + 1] = x + (r * math.cos(a) - (side or 0) * math.sin(a)) * Z
		xy[#xy + 1] = y + (r * math.sin(a) + (side or 0) * math.cos(a)) * U
	end
	local function part(sx, sy, sw, sh, px, py) vh.draw.image_part(DIAL, sx * 1.5, sy * 1.5, sw * 1.5, sh * 1.5, x + px * Z, y + py * U, sw * Z, sh * U, 1) end
	if DIAL then part(0, 0, 240, 240, -120, -120) end
	local v = dial_kmh / 3.6 * Def.SPEED[unit]
	local k = max(0, min(1, v / FULL[unit]))
	local to = FROM + SWEEP * k
	if k > 0.002 then
		local n = math.ceil(k * 45)
		local lo, hi = math.cos(FROM), math.cos(FROM)
		for i = 1, n do local c = math.cos(FROM + SWEEP * k * i / n) lo, hi = min(lo, c), max(hi, c) end
		local function shade(a)
			local s, c = (math.cos(a) - lo) / max(hi - lo, 1e-6), {}
			s = max(0, min(1, s))
			for i = 1, 3 do c[i] = floor(s < 0.55 and BLUE[i] + (GOLD[i] - BLUE[i]) * s / 0.55 or GOLD[i] + (RED[i] - GOLD[i]) * (s - 0.55) / 0.45) end
			return rgba(c, 255)
		end
		for e = -1, 1, 2 do
			local a = e < 0 and FROM or to
			xy = {} for i = 0, 8 do local b = i * math.pi / 8 at(92 + 2.5 * math.cos(b), a, 2.5 * math.sin(b) * e) end
			vh.draw.poly(xy, shade(a))
		end
		for i = 1, n do
			local a, b = FROM + SWEEP * k * (i - 1) / n, FROM + SWEEP * k * i / n + (i < n and 0.01 or 0)
			xy = {} at(94.5, a) at(94.5, b) at(89.5, b) at(89.5, a)
			vh.draw.poly(xy, shade((a + b) / 2))
		end
	end
	xy = {} at(0, to, 4) at(74, to) at(0, to, -4) vh.draw.poly(xy, 0xF0C65CFF)
	if DIAL then
		part(unit == 1 and 480 or 240, 0, 240, 240, -120, -120)
		local s = tostring(floor(v + 0.5))
		for i = 1, #s do part((s:byte(i) - 48) * 26, 240, 26, 40, (i - (#s + 1) / 2) * 22 - 13, -27) end
	end
	if bit(f, B.CHARGE) then
		vh.draw.rect(x - 105 * Z, y - 117 * U, 210 * Z, 0.004, 0xFFFFFF30)
		vh.draw.rect(x - 105 * Z, y - 117 * U, 210 * Z * val, 0.004, 0xFFA020FF)
	end
end
local HEALTH = vh.texture("hud_health.png")
local hp_now, hp_t = 0, -1e9
local function draw_hp(v, now, place)
	if v < 1 then return end
	local w, h = picture()
	local Z = (w and h and w > 0) and h / w or 0.5625
	local since, k = now - hp_t, max(0, min(1, (v - 1) / Def.SUPER))
	hp_t, hp_now = now, since > 500 and k or hp_now + (k - hp_now) * (1 - math.exp(-min(50, since) / 90))
	if place < 1 then place = 98023 end
	local wide, tall, rx, ry, lx, ly = 0.264 * Z, 0.019, 0.004 * Z, 0.004, 0.003 * Z, 0.003
	local x, y = (1 - wide) * ((place - 1) % 1000) / 100, 0.032 + 0.946 * ((place - 1) // 1000) / 100
	Menu.round(x, y, wide, tall, 0x3C0404D8, nil, rx, ry)
	if hp_now > 0.005 then
		vh.draw.rect(x + lx, y + ly, (wide - 2 * lx) * hp_now, tall - 2 * ly, 0x9E0808FF)
		vh.draw.rect(x + lx, y + ly, (wide - 2 * lx) * hp_now, (tall - 2 * ly) * 0.45, 0xF22A2AFF)
	end
	Menu.round(x, y, wide, tall, 0xE60A0AFF, nil, rx, ry, 0.0024 * Z, 0.0024)
	if Lang.now or not HEALTH then
		vh.draw.text(Lang.text("HEALTH"), x + 0.001, y - 0.0245, 0.0235, 200, 0, 2)
		vh.draw.text(Lang.text("HEALTH"), x, y - 0.0265, 0.0235, 0xD6DCE4FF, 0, 2)
	else vh.draw.image(HEALTH, x - 0.0035 * Z, y - 0.0325, 0.036 * 200 / 64 * Z, 0.036, 1) end
end
local NAMES = {vh.texture("lasermode_burn.png"), vh.texture("lasermode_slice.png"), vh.texture("lasermode_blast.png"), vh.texture("lasermode_headshot.png"), vh.texture("lasermode_burn_slice.png")}
local type_was, type_t = nil, -1e9
local function draw_name(kind, now, hidden)
	if kind ~= type_was then type_t = type_was and now or -1e9 type_was = kind end
	local t = now - type_t
	if hidden or t > 2200 or not NAMES[kind] then return false end
	local w, h = picture()
	local tall = 0.07 * (1 + 0.2 * max(0, 1 - t / 130))
	if Lang.now then
		local s, size, a = Lang.text("Laser type") .. ":  " .. Lang.text(Def.HEAT[kind]), tall * 0.42, min(1, t / 60, (2200 - t) / 400)
		vh.draw.text(s, 0.501, 0.932 - size / 2, size, floor(200 * a), 1, 2)
		vh.draw.text(s, 0.5, 0.93 - size / 2, size, 0xF5CD6400 | floor(255 * a), 1, 2)
		return true
	end
	local wide = tall * 640 / 96 * ((w and h and w > 0) and h / w or 0.5625)
	vh.draw.image(NAMES[kind], 0.5 - wide / 2, 0.93 - tall / 2, wide, tall, min(1, t / 60, (2200 - t) / 400))
	return true
end
local function draw_freelook(up)
	local s, size, y = Lang.text("Freelook: ON"), 0.07 * 0.42, up and 0.885 or 0.93
	if not Lang.now then s = s:upper() end
	vh.draw.text(s, 0.501, y + 0.002 - size / 2, size, 200, 1, 2)
	vh.draw.text(s, 0.5, y - size / 2, size, 0xF5CD64FF, 1, 2)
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
local LENT = {screen = screen, shown = shown, bone = bone, eyes = eyes, body = body, picture = picture}
local next_pose, ver_was, ver_at = 0, nil, 0
vh.on_frame(function()
	local p = N("PLAYER::PLAYER_PED_ID")
	if p == nil then return end
	local now = vh.ticks()
	if p ~= ped_now then ped_now, turned, posed, last_ev, tgt_was = p, {}, nil, nil, nil end
	local f = get(p, "sm_flags")
	local ver = get(p, "sm_ver")
	if ver ~= 0 then pcall(N, "DECORATOR::DECOR_SET_INT", p, KEY.sm_vw, floor(now) // 250 % 1000000 + 1) end
	if ver ~= ver_was then ver_was, ver_at = ver, now end
	local stopped = ver >= 100 and now - ver_at > 1500
	if stopped then f = 0 end
	if not Guard(get(p, "sm_ok"), now) then f = 0 end
	Lang.use(get(p, "sm_menu") // 524288 % 32 + 1, get(p, "sm_lng"))
	local open = Menu.draw(function(name) return stopped and name == "sm_menu" and 0 or get(p, name) end, now, function(name, v)
		pcall(N, "DECORATOR::DECOR_SET_INT", p, KEY[name], v)
	end)
	if not bit(f, B.POWERS) then
		if posed then show_pose(p, nil) posed = nil end
		columns, flash, late, body_at, type_was = {}, nil, {}, nil, nil
		Nib.clear()
		return
	end
	local mode = f // 4096 % 16
	pair(p, bit(f, B.FLYING))
	read_event(p, now)
	local target = (bit(f, B.AIM) or bit(f, B.LOCK) or bit(f, B.LOOK)) and V(get(p, "sm_tx") / 100, get(p, "sm_ty") / 100, get(p, "sm_tz") / 100) or nil
	if target and bit(f, B.HELD) then
		local l, r = eyes(p)
		target = l and r and V((l.x + r.x) / 2 + target.x, (l.y + r.y) / 2 + target.y, (l.z + r.z) / 2 + target.z)
	end
	local val = bit(f, B.CHARGE) and get(p, "sm_val") / 1000 or 0
	if flash then
		local k = (now - flash.t0) / flash.ms
		if k >= 1 then flash = nil else vh.draw.rect(0, 0, 1, 1, rgba(flash.c, flash.a * (1 - k))) end
	end
	if bit(f, B.CHARGE) and val > 0 then vh.draw.rect(0, 0, 1, 1, rgba({255, 160, 40}, 45 * val)) end
	if not bit(f, B.HEAT) then Nib.loop(41, 0) end
	Nib.draw(LENT, p, now)
	rec = {}
	draw_beams(p, f, target, now)
	local gone = away(now, get(p, "sm_pad"), open)
	local lock, look = bit(f, B.LOCK) and not gone, bit(f, B.LOOK) and not gone
	draw_mark(p, target, target and (lock and 1 or look and not bit(f, B.AIM) and 2) or 0, now)
	if not gone then draw_caller(p, now) end
	late[#late + 1], rec = rec, nil
	while #late > max(0, min(3, get(p, "sm_laser") // 100 % 100)) + 1 do table.remove(late, 1) end
	for _, d in ipairs(late[1]) do d[1](table.unpack(d, 2)) end
	if bit(f, B.HAIR) and not open and not gone then draw_hair(look, lock, get(p, "sm_hpb") // 1000000) end
	local named = draw_name(get(p, "sm_laser") // 10000, now, gone)
	if bit(f, B.FREELOOK) and not gone then draw_freelook(named) end
	if bit(f, B.HUD) and not gone and (not open or Def.PAGES[get(p, "sm_menu") // 2 % 32].id == "p_screen") then draw_hud(f, get(p, "sm_spd"), val, get(p, "sm_menu") // 262144 % 2 + 1, now, get(p, "sm_dial")) end
	if not gone and (not open or Def.PAGES[get(p, "sm_menu") // 2 % 32].id == "p_abil") then draw_hp(get(p, "sm_hp"), now, get(p, "sm_hpb") % 1000000) end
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
