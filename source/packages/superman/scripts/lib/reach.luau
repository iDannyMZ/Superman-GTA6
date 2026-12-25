--!nocheck
local function lib(name) local ok, m = pcall(require, "@/" .. name) return ok and m or require("superman_" .. name) end
local Solid = lib("solid")
local Reach = {dims = nil, cast = nil, ground = nil}
local CLOSE, LAST = 15, 6
local SLOW = 38
local WIDE = 5.5
local FIST = 0.2
local CAR = {{-1, -2.4, -0.7}, {1, 2.4, 0.7}}
local clamp, abs, max, min, sqrt = math.clamp, math.abs, math.max, math.min, math.sqrt
local function nat(name, sig, ...)
	local ok, a, b, c = pcall(vise.native.call, name, sig, ...)
	if ok then return a, b, c end
end
local function coords(e) local x, y, z = nat("ENTITY::GET_ENTITY_COORDS", "h,b->v3", e, true) return x and {x, y, z} end
function Reach.velocity(e)
	local x, y, z = nat("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", e, -1)
	return {x or 0, y or 0, z or 0}
end
local sizes, lo, hi = {}, buffer.create(16), buffer.create(16)
local function size(e)
	local m = Reach.dims and nat("ENTITY::GET_ENTITY_MODEL", "h->u64", e)
	if not m then return CAR end
	local s = sizes[m]
	if s then return s end
	buffer.fill(lo, 0, 0) buffer.fill(hi, 0, 0)
	Reach.dims(m, lo, hi)
	s = {{}, {}}
	for i = 1, 3 do
		local a, b = buffer.readf32(lo, i * 4 - 4), buffer.readf32(hi, i * 4 - 4)
		local ok = a > -90 and b < 90 and (i < 3 and a < -0.1 and b > 0.1 or i == 3 and b - a > 0.2)
		if not ok then return CAR end
		s[1][i], s[2][i] = a, b
	end
	sizes[m] = s
	return s
end
Reach.size = size
local turns, known = {}, 0
function Reach.spins(e)
	local x, y, z = nat("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", e)
	local t = nat("MISC::GET_GAME_TIMER", "->i32")
	if not (x and t) then return false end
	local w = turns[e]
	if not w then
		if known > 30 then turns, known = {}, 0 end
		turns[e], known = {f = {x, y, z}, t = t, loose = -1e9}, known + 1
		return false
	end
	local dt = (t - w.t) / 1000
	if dt >= 0.1 then
		local a = math.acos(clamp(x * w.f[1] + y * w.f[2] + z * w.f[3], -1, 1))
		if dt < 1 and a / dt > 1.2 then w.loose = t end
		w.f, w.t = {x, y, z}, t
	end
	return t - w.loose < 1500
end
local C = nil
function Reach.forget() C = nil end
function Reach.again() if C then C.sure = false end end
local function hull(e, at, from, up, floor)
	local fx, fy, fz = nat("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", e)
	fx, fy, fz = fx or 0, fy or 1, fz or 0
	local l = sqrt(fx * fx + fy * fy)
	if l < 0.2 then fx, fy, fz, l = 0, 1, 0, 1 end
	fx, fy = fx / l, fy / l
	local slope = clamp(fz / l, -1.5, 1.5)
	local function world(s, w, h) return {at[1] + fx * s + fy * w, at[2] + fy * s - fx * w, at[3] + h + s * slope} end
	if not C.sure then
		local a, b = table.unpack(size(e))
		local dx, dy = from[1] - at[1], from[2] - at[2]
		local s, w = dx * fx + dy * fy, dx * fy - dy * fx
		if not C.side or abs(w) > 1 then C.side = w < 0 and -1 or 1 end
		C.wide = b[1] - a[1] > WIDE
		local mid, reach = 0, 0
		if C.wide then
			C.s, C.w, C.h, C.ns, C.nw = b[2] * 0.5, C.side * clamp(b[1] * 0.12, 0.8, 2.5), 0, 0, C.side
		else
			local half = min(b[1], b[2])
			mid = a[2] + half < b[2] - half and clamp(s, a[2] + half, b[2] - half) or 0
			local ns, nw = s - mid, w
			local n = sqrt(ns * ns + nw * nw)
			if n < 0.3 then ns, nw, n = 0, C.side, 1 end
			ns, nw = ns / n, nw / n
			reach = min((ns > 0 and b[2] - mid or mid - a[2]) / max(abs(ns), 0.01), b[1] / max(abs(nw), 0.01))
			local g = floor and Reach.ground and Reach.ground(at)
			local h = clamp(from[3] + up - at[3], a[3] + 0.3, max(b[3] - 0.25, a[3] + 0.3))
			if g then h = max(h, min(g + 1 + up - at[3], b[3] - 0.1)) end
			C.s, C.w, C.h, C.ns, C.nw = mid + ns * reach, nw * reach, h, ns, nw
		end
		local p = world(C.s, C.w, C.h)
		if Reach.cast and (from[1] - p[1]) ^ 2 + (from[2] - p[2]) ^ 2 + (from[3] - p[3]) ^ 2 < 81 then
			C.sure = true
			local best, most
			for _, k in ipairs(C.wide and {0.5, 0.35, 0.2, 0.05} or {1}) do
				for _, z in ipairs(C.wide and {0, 0.6, -0.6} or {0, -0.15, -0.3, -0.45, -0.6}) do
					local s0, w0, s1, w1 = b[2] * k, C.side * min(b[1], 7), b[2] * k, 0
					if not C.wide then s0, w0, s1 = mid + C.ns * (reach + 1.5), C.nw * (reach + 1.5), mid end
					local q, _, who = Reach.cast(world(s0, w0, C.h + z), world(s1, w1, C.h + z))
					if q and who == e then
						local x, y = q[1] - at[1], q[2] - at[2]
						local qs, qw = x * fx + y * fy, x * fy - y * fx
						if not C.wide then
							local out = (qs - mid) * C.ns + qw * C.nw
							if not most or out > most + 0.3 then best, most = {qs, qw, C.h + z}, out end
						elseif abs(qw) < max(1.6, b[1] * 0.3) then
							C.s, C.w, C.h = qs, qw, C.h + z
							return world(C.s, C.w, C.h), {fx * C.ns + fy * C.nw, fy * C.ns - fx * C.nw}
						end
					end
				end
			end
			if best then C.s, C.w, C.h = best[1], best[2], best[3] end
		end
	end
	return world(C.s, C.w, C.h), {fx * C.ns + fy * C.nw, fy * C.ns - fx * C.nw}
end
local BODY, BACK = 0.33, 1.2
function Reach.clear(p, dir, on)
	on = on or {0, 0, 0}
	if not Reach.cast or C and (C.loose or C.wide) then return p end
	local near = BACK + BODY
	for _, z in ipairs({-0.6, -0.1, 0.35}) do
		local a = {p[1] - on[1] - dir[1] * BACK, p[2] - on[2] - dir[2] * BACK, p[3] - on[3] + z}
		local q, n = Reach.cast(a, {p[1] - on[1] + dir[1] * BODY, p[2] - on[2] + dir[2] * BODY, a[3]})
		if q and n and n[1] * dir[1] + n[2] * dir[2] < 0 then near = min(near, (q[1] - a[1]) * dir[1] + (q[2] - a[2]) * dir[2]) end
	end
	local k = max(near, 0) - BACK - BODY
	return k < -0.01 and {p[1] + dir[1] * k, p[2] + dir[2] * k, p[3]} or p
end
local function ball(e, at, from)
	local x, y = from[1] - at[1], from[2] - at[2]
	local l = sqrt(x * x + y * y)
	if l > 0.2 then C.n = {x / l, y / l} end
	local n, b = C.n or {0, -1}, size(e)[2]
	local r = min(b[1], b[2])
	local q, _, who
	if Reach.cast then q, _, who = Reach.cast({at[1] + n[1] * 9, at[2] + n[2] * 9, at[3]}, at) end
	if q and who == e then r = sqrt((q[1] - at[1]) ^ 2 + (q[2] - at[2]) ^ 2) end
	r = clamp(r, 0.5, 3)
	C.r, C.wide, C.sure = C.r and C.r + (r - C.r) * 0.04 or r, nil, false
	return {at[1] + n[1] * C.r, at[2] + n[2] * C.r, at[3]}, n
end
function Reach.place(e, from, off, up, floor)
	local at = coords(e)
	if not at then return nil end
	if not C or C.e ~= e then C = {e = e} end
	up = up or FIST
	local hit, n
	if nat("ENTITY::IS_ENTITY_A_VEHICLE", "h->b", e) == true then
		if Reach.spins(e) then C.loose = true end
		if C.loose then hit, n = ball(e, at, from) else hit, n = hull(e, at, from, up, floor) end
	else
		local x, y = from[1] - at[1], from[2] - at[2]
		local l = sqrt(x * x + y * y)
		if l > 0.2 then C.n = {x / l, y / l} end
		n = C.n or {0, -1}
		hit = {at[1] + n[1] * 0.15, at[2] + n[2] * 0.15, at[3] + up}
		return {at[1] + n[1] * off, at[2] + n[2] * off, floor and max(at[3], (Reach.ground and Reach.ground(at) or -1e9) + 1) or at[3]}, math.atan2(n[1], -n[2]), hit
	end
	local z = hit[3] - up
	if floor then z = max(z, (Reach.ground and Reach.ground(at) or -1e9) + 1) end
	return {hit[1] + n[1] * off, hit[2] + n[2] * off, z}, math.atan2(n[1], -n[2]), hit
end
function Reach.steer(G, pos, vel, dt, top)
	local v = Reach.velocity(G.e)
	local to, yaw = G.to, nil
	if to then
		local at = coords(G.e) or to
		yaw = math.atan2(-(at[1] - to[1]), at[2] - to[2])
	else to, yaw = Reach.place(G.e, pos, 1.0, nil, true) end
	if not to then G.v = v return vel, 1e9 end
	local d = {to[1] - pos[1], to[2] - pos[2], to[3] - pos[3]}
	local l, flat = sqrt(d[1] ^ 2 + d[2] ^ 2 + d[3] ^ 2), sqrt(d[1] ^ 2 + d[2] ^ 2)
	if G.near == nil then G.near = l < CLOSE elseif G.near then G.near = l < CLOSE + 10 else G.near = l < LAST end
	local wide = not G.to and C and C.wide
	d[3] += G.low and 0 or G.near and not wide and clamp((flat - 3) * 0.3, 0, 2) or clamp((flat - (wide and 1.5 or 3)) * 0.45, 0, 4)
	local speed = G.near and min(SLOW, l * 10) or min(top, 45 + l * 0.8, max(12, l * 4))
	local n = sqrt(d[1] ^ 2 + d[2] ^ 2 + d[3] ^ 2)
	local was, out = G.v or v, {}
	local behind = (vel[1] - was[1]) ^ 2 + (vel[2] - was[2]) ^ 2 + (vel[3] - was[3]) ^ 2 > 900
	local k = 1 - math.exp(-(G.near and (behind and 30 or 22) or 10) * dt)
	for i = 1, 3 do
		local own = vel[i] - was[i]
		out[i] = v[i] + own + ((n > 1e-6 and d[i] / n * speed or 0) - own) * k
	end
	G.v = v
	G.yaw = (G.near or out[1] ^ 2 + out[2] ^ 2 < 25) and yaw or math.atan2(-out[1], out[2])
	G.slow = G.near and (G.slow or 0) + dt or 0
	if l < 1.7 and G.slow > 2 and not G.to then l = 0 end
	return out, l
end
local yaws = setmetatable({}, {__mode = "k"})
function Reach.shove(e, a, b, vel, dt)
	local at, v = coords(e), Reach.velocity(e)
	local fx, fy = nat("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", e)
	if not (at and fx and Reach.cast) then return b, vel end
	local yaw, now, was = math.atan2(fy, fx), nat("MISC::GET_GAME_TIMER", "->i32") or 0, yaws[e]
	local w = was and now - was.t < 300 and clamp(((yaw - was.yaw + math.pi) % (2 * math.pi) - math.pi) / dt, -2, 2) or 0
	yaws[e] = {yaw = yaw, t = now}
	v = {v[1] - w * (a[2] - at[2]), v[2] + w * (a[1] - at[1]), v[3]}
	local to = {b[1] - v[1] * dt, b[2] - v[2] * dt, b[3] - v[3] * dt}
	local p, walls = Solid.block(a, to, 0.5, function(from, till)
		local q, n, who, back = Reach.cast(from, till)
		if who == e then return q, n, who, back end
	end)
	if p == to then return b, vel end
	vel = {vel[1], vel[2], p[3] > to[3] + 0.001 and max(vel[3], v[3]) or vel[3]}
	for _, n in ipairs(walls) do
		local into = (vel[1] - v[1]) * n[1] + (vel[2] - v[2]) * n[2] + (vel[3] - v[3]) * n[3]
		if into < 0 then for i = 1, 3 do vel[i] -= n[i] * into end end
	end
	return {p[1] + v[1] * dt, p[2] + v[2] * dt, p[3] + v[3] * dt}, vel
end
return Reach
