local Nib = {}
local N = vh.native
local sin, cos, sqrt, abs, min, max, floor, exp, rand = math.sin, math.cos, math.sqrt, math.abs, math.min, math.max,
	math.floor, math.exp, math.random
local function V(x, y, z) return {x = x, y = y, z = z} end
local SHEETS = {
	smoke = {4, 16, 128, true},
	steam = {4, 16, 96, true}, bubble = {2, 4, 192},
	rock = {4, 16, 96}, wisp = {2, 4, 128}}
for name, s in pairs(SHEETS) do
	s.id = vh.texture("nib_" .. name .. ".png")
	if s.id then vh.draw.image_part(s.id, 0, 0, 1, 1, 0, 0, 0, 0, 0) end
end
local FX = {
	{name = "sonic_boom",
		{tex = "smoke", n = 26, life = {0.45, 0.55}, size = {1.4, 5}, shape = "ring", r0 = 1.5, speed = {21, 28}, a = 0.5},
		{tex = "steam", n = 18, delay = 0.09, life = {0.45, 0.6}, size = {1.2, 4}, shape = "ring", r0 = 1.2, speed = {17, 20}, a = 0.4}},
	{name = "shockwave",
		{tex = "bubble", frame = 1, n = 1, life = {0.5, 0.5}, size = {1, 29}, flat = true, a = 0.3},
		{tex = "smoke", n = 40, life = {0.5, 0.75}, size = {1.2, 5}, shape = "ring", r0 = 0.8, speed = {17, 28}, a = 0.45}},
	{name = "ground_break",
		{tex = "rock", n = 16, over = 0.05, life = {0.9, 1.3}, size = {0.5, 0.35}, shape = "up", spread = 0.8, speed = {5, 10}, grav = 13, a = 1}},
	{name = "rock_explode",
		{tex = "rock", n = 24, over = 0.15, life = {1.3, 2}, size = {0.45, 0.35}, shape = "up", spread = 0.7, r0 = 0.6, speed = {7, 14}, grav = 13, a = 1}},
	{name = "eyes_smoke", on = "eyes",
		{tex = "wisp", rate = 14, life = {0.45, 0.8}, size = {0.03, 0.13}, face = true, shape = "up", spread = 0.3, speed = {0.05, 0.11}, a = 0.4}},
}
Nib.NUMBER = {}
for i, f in ipairs(FX) do Nib.NUMBER[f.name] = i end
local MAX = 180
local parts, at, loops = {}, 0, {}
function Nib.clear() parts, at, loops = {}, 0, {} end
local function mix(q) return q[1] + (q[2] - q[1]) * rand() end
local function unit(x, y, z)
	local l = sqrt(x * x + y * y + z * z)
	if l < 1e-6 then return V(0, 0, 1) end
	return V(x / l, y / l, z / l)
end
local function scatter() return unit(rand() - 0.5, rand() - 0.5, rand() - 0.5) end
local function heading(l, dir, i, n)
	local s = l.shape
	if s == "ball" then return scatter() end
	if s == "up" or s == "cone" then
		local d, r, k = s == "cone" and dir or V(0, 0, 1), scatter(), l.spread
		return unit(d.x + r.x * k, d.y + r.y * k, d.z + r.z * k)
	end
	if s == "ground" or s == "ring" then
		local a = (s == "ring" and (i + rand() * 0.6) / n or rand()) * 6.2832
		if s == "ground" or not dir then return V(cos(a), sin(a), 0) end
		local u = abs(dir.z) > 0.95 and V(1, 0, 0) or unit(dir.y, -dir.x, 0)
		local w = V(u.y * dir.z - u.z * dir.y, u.z * dir.x - u.x * dir.z, u.x * dir.y - u.y * dir.x)
		return V(u.x * cos(a) + w.x * sin(a), u.y * cos(a) + w.y * sin(a), u.z * cos(a) + w.z * sin(a))
	end
	return V(0, 0, 0)
end
local function add(l, p, scale, dir, t0, i, n)
	local h, r = heading(l, dir, i, n), (l.r0 or 0) * scale
	local sheet, v = l.tex and SHEETS[l.tex], l.speed and mix(l.speed) * scale or 0
	at = at % MAX + 1
	parts[at] = {l = l, x = p.x + h.x * r, y = p.y + h.y * r, z = p.z + h.z * r, vx = h.x * v, vy = h.y * v,
		vz = h.z * v + (l.up or 0) * scale, h = h, t0 = t0, ms = mix(l.life) * 1000, k = scale * (0.85 + rand() * 0.3),
		frame = l.frame or sheet and floor(rand() * sheet[2]) or 0}
end
function Nib.play(number, p, scale, dir, now)
	for _, l in ipairs(FX[number] or {}) do
		local n = l.n or 3
		for i = 1, n do add(l, p, scale, dir, now + ((l.delay or 0) + (l.over or 0) * i / n) * 1000, i, n) end
	end
end
function Nib.loop(slot, number, p, scale, dir, now)
	if not FX[number] then loops[slot] = nil return end
	local o = loops[slot]
	if not o or o.number ~= number then o = {number = number, due = {}, trails = {}, last = now} loops[slot] = o end
	o.p, o.scale, o.dir, o.seen = p, scale, dir, now
end
local HAND, LIMBS = {22798}, {22798, 34606, 33646, 45454}
local focal = 1.07
local function run_loops(H, ped, now)
	for slot, o in pairs(loops) do
		local fx = FX[o.number]
		local dt = min(100, now - o.last)
		o.last = now
		if now - o.seen > 2500 then loops[slot] = nil
		else
			for i, l in ipairs(fx) do
				local due = (o.due[i] or 1) + (l.rate or 3) * dt / 1000
				while due >= 1 do
					due = due - 1
					local p, side = o.p, nil
					if fx.on == "hand" then p = H.bone(ped, 22798)
					elseif fx.on == "body" then p = H.bone(ped, 56200)
					elseif fx.on then
						local l_eye, r_eye = H.eyes(ped)
						side = rand() < 0.5 and 1 or 2
						p = side == 1 and l_eye or r_eye
						if fx.on == "mouth" and p then p = V(p.x, p.y, p.z - 0.08) end
					end
					if p then
						if l.face then p = V(0, 0, 0) end
						add(l, p, o.scale, o.dir, now, 1, 1)
						parts[at].side = side
					end
				end
				o.due[i] = due
			end
			if fx.ribbon then
				for _, tag in ipairs(fx.on == "hand" and HAND or LIMBS) do
					local list = o.trails[tag] or {}
					o.trails[tag] = list
					local p = H.bone(ped, tag)
					if p then table.insert(list, 1, {p = p, t = now}) end
					while #list > 0 and (now - list[#list].t > fx.ribbon[2] * 1000 or #list > 24) do list[#list] = nil end
				end
			end
		end
	end
end
local function rgba(c, a) return (c[1] << 24) | (c[2] << 16) | (c[3] << 8) | floor(max(0, min(255, a * 255))) end
local function length(x, y, z, b) return sqrt((x - b.x) ^ 2 + (y - b.y) ^ 2 + (z - b.z) ^ 2) end
local function spear(x0, y0, x1, y1, w, ar, c, a)
	local dx, dy = (x1 - x0) / ar, y1 - y0
	local l = sqrt(dx * dx + dy * dy)
	if l < 0.002 then return end
	local nx, ny, mx, my = -dy / l * w * ar, dx / l * w, x0 + (x1 - x0) * 0.3, y0 + (y1 - y0) * 0.3
	for _, q in ipairs({{1, 0.35}, {0.4, 1}}) do
		local ox, oy = nx * q[1], ny * q[1]
		vh.draw.poly({x0, y0, mx + ox, my + oy, x1, y1, mx - ox, my - oy}, rgba(c, a * q[2]))
	end
end
function Nib.draw(H, ped, now)
	run_loops(H, ped, now)
	local s, cam, near, ar, hand, face
	local function look()
		s, hand = H.body(ped), H.bone(ped, 22798)
		cam = s and s.cam
		if not cam then local ok, c = pcall(N, "CAM::GET_GAMEPLAY_CAM_COORD") cam = ok and c or V(0, 0, 0) end
		near = s and s.near or 0
		local w, h = H.picture()
		ar = (w and h and w > 0) and h / w or 0.5625
	end
	local function kept(q, d, size)
		local k = max(0, min(1, (400 - d) / 150)) * min(1, 0.55 / size)
		if k > 0 and s and d > near - 0.3 then
			local v = H.shown(s, q)
			if v < 1 then k = k * max(v, size * near > 1.8 * focal and 0.3 or 0) end
		end
		return k
	end
	local function look_face()
		local l_eye, r_eye = H.eyes(ped)
		local h = s and s.head
		if not (l_eye and r_eye and h) then return {seen = 0} end
		local f, c = unit(h.y.x, h.y.y, h.y.z), unit(cam.x - l_eye.x, cam.y - l_eye.y, cam.z - l_eye.z)
		return {l_eye, r_eye, f = f, seen = max(0, min(1, (f.x * c.x + f.y * c.y + f.z * c.z + 0.45) / 0.35))}
	end
	local measured, cover = false, 0
	for i = 1, MAX do
		local o = parts[i]
		local age = o and now - o.t0 or -1
		if age >= 0 then
			local k = age / o.ms
			if k >= 1 then parts[i] = false
			else
				if not cam then look() end
				local l, t = o.l, age / 1000
				local go = l.drag and (1 - exp(-l.drag * t)) / l.drag or t
				local q = V(o.x + o.vx * go, o.y + o.vy * go, o.z + o.vz * go - (l.grav or 0) * o.k * t * t / 2)
				if l.held then q = hand or q end
				local clear = 1
				if l.face then
					face = face or look_face()
					local e, ahead = face[o.side], 0.06 + 0.3 * t
					clear = e and face.seen or 0
					if e then q = V(e.x + face.f.x * ahead + q.x, e.y + face.f.y * ahead + q.y, e.z + face.f.z * ahead + max(0, q.z)) end
				end
				local x, y
				if clear > 0 and (cover < 3 or l.line) then x, y = H.screen(q) end
				local d = max(0.1, length(q.x, q.y, q.z, cam))
				if x and d > 0.6 then
					if not measured then
						measured = true
						local side = unit(q.y - cam.y, cam.x - q.x, 0)
						local x2, y2 = H.screen(V(q.x + side.x * d * 0.1, q.y + side.y * d * 0.1, q.z))
						local f = x2 and sqrt(((x2 - x) / ar) ^ 2 + (y2 - y) ^ 2) / 0.1 or 0
						if f > 0.3 and f < 6 then focal = f end
					end
					local m = (l.size[1] + (l.size[2] - l.size[1]) * (1 - (1 - k) ^ 2)) * o.k
					local size = m * focal / d
					local a = size > 0.0015 and size < 3 and l.a * clear * min(1, k / 0.08) * min(1, (1 - k) / 0.55) * kept(q, d, size) or 0
					if l.face and a > 0.01 then
						local c, r = unit(q.y - cam.y, cam.x - q.x, 0), m * 0.4
						for _, w in ipairs({{r, 0}, {-r, 0}, {0, r}, {0, -r}}) do a = min(a, l.a * H.shown(s, V(q.x + c.x * w[1], q.y + c.y * w[1], q.z + w[2]))) end
					end
					if a > 0.01 then
						if l.line then
							local x1, y1 = H.screen(V(q.x + o.h.x * m, q.y + o.h.y * m, q.z + o.h.z * m))
							if x1 then spear(x, y, x1, y1, min(0.02, m * 0.035 * focal / d), ar, l.line, a) end
						else
							local sh = SHEETS[l.tex]
							local w, h = size * ar, l.flat and size * max(0.12, min(1, abs(cam.z - q.z) / d)) or size
							cover = cover + min(1, w) * min(1, h)
							if sh.id and cover < 3 then
								local f, px = sh[4] and min(sh[2] - 1, floor(k * sh[2] * 0.7 + o.frame * 0.3)) or o.frame, sh[3]
								vh.draw.image_part(sh.id, f % sh[1] * px, f // sh[1] * px, px, px, x - w / 2, y - h / 2, w, h, min(1, a))
							end
						end
					end
				end
			end
		end
	end
	for _, o in pairs(loops) do
		local r = FX[o.number].ribbon
		for _, list in pairs(r and o.trails or {}) do
			if not cam then look() end
			local px, py
			for _, e in ipairs(list) do
				local x, y = H.screen(e.p)
				if x and px then
					local age = (now - e.t) / (r[2] * 1000)
					local d = max(0.1, length(e.p.x, e.p.y, e.p.z, cam))
					local size = max(0.001, min(0.05, r[3] * o.scale * focal / d) * (1 - 0.6 * age))
					local a = r[4] * (1 - age) * max(0, min(1, (d - 1.5) / 4)) * kept(e.p, d, size)
					if a > 0.004 then
						vh.draw.line(px, py, x, y, size, rgba(r[1], a * 0.6))
						vh.draw.line(px, py, x, y, size * 0.4, rgba(r[1], a))
					end
				end
				px, py = x, y
			end
		end
	end
end
return Nib
