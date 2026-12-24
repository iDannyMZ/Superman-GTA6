--!nocheck
local Trail = {lines = {}}
local GAP, CAR_GAP = 0.35, 0.8
local BURN = 14
local REACH, SIDE = 16.5, 1.0
local SOFT, HARD, ROOM = 50, 70, 100
local CATCH, DYING = 4, 6.5
local TIPS, TIP_T = 75, 2.5
local ON_CAR, ON_CARS = 8, 24
local PTS, WORK = 24, 24
local fresh, first, last, cur, prev, clock = {}, 1, nil, nil, nil, 0
local tips, leaving, dying = {}, {}, {}
local cars, on_cars = {}, 0
local eye, turn, join_t, full_t = nil, 0, -9, -9
local way, walked, pace = 0, 0, 0
local bodies, BODY = {}, 12
Trail.stats = {starts = 0, joins = 0, forced = 0, refused = 0}
local function dist(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2) end
local function vary(x) return x * (0.75 + 0.5 * math.random()) end
local function used() return #Trail.lines + #tips + #leaving + #dying + on_cars end
local function same(L, n, p)
	if not L.n or not n then return not L.n and not n end
	local m = L.n
	return m[1] * n[1] + m[2] * n[2] + m[3] * n[3] > 0.95
		and math.abs((p[1] - L.a[1]) * m[1] + (p[2] - L.a[2]) * m[2] + (p[3] - L.a[3]) * m[3]) < 0.4
end
local function stop(id, t) Trail.fx.stop(id) table.insert(dying, clock + t) end
local function off(a, b, p, wall)
	local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
	if wall then
		local l2 = dx * dx + dy * dy + dz * dz
		local k = l2 > 0.01 and math.clamp(((p[1] - a[1]) * dx + (p[2] - a[2]) * dy + (p[3] - a[3]) * dz) / l2, 0, 1) or 0
		return dist(p, {a[1] + dx * k, a[2] + dy * k, a[3] + dz * k}), 0
	end
	local l2 = dx * dx + dy * dy
	local x, y = p[1] - a[1], p[2] - a[2]
	local t = l2 > 0.01 and math.clamp((x * dx + y * dy) / l2, 0, 1) or 0
	return math.sqrt((x - dx * t) ^ 2 + (y - dy * t) ^ 2), math.abs(p[3] - a[3] - dz * t)
end
local function need(a, b, s, pts, more, wall)
	s = math.max(s, dist(a, b) / REACH)
	for _, list in ipairs({pts, more}) do
		for _, p in ipairs(list) do
			local side, up = off(a, b, p, wall)
			s = math.max(s, side / SIDE, (up - 0.4) / 0.4)
		end
	end
	return s
end
local function ends(a, b, c, d)
	local x, y, far = a, b, dist(a, b)
	for _, e in ipairs({{a, c}, {a, d}, {c, b}, {d, b}, {c, d}}) do
		local l = dist(e[1], e[2])
		if l > far + 0.01 then x, y, far = e[1], e[2], l end
	end
	return x, y
end
local function set(L)
	local a, b, s = L.a, L.b, L.s
	local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
	local l = math.sqrt(dx * dx + dy * dy + dz * dz)
	if l < 0.1 then dx, dy, dz, l = 1, 0, 0, 1 if L.n then dx, dy = -L.n[2], L.n[1] end end
	local spread = math.clamp((dist(a, b) + 0.4 * s) / (17 * s), 0.12, 1)
	local back = (0.2 + 1.5 * spread) * s / l
	local p = {a[1] - dx * back, a[2] - dy * back, a[3] - dz * back}
	local ry, rz = -math.atan2(dz, math.sqrt(dx * dx + dy * dy)), math.atan2(dy, dx)
	if L.id then Trail.fx.line_set(L.id, p, ry, rz, s, spread)
	elseif clock - full_t > 0.3 and clock >= (L.wait or 0) and used() <= ROOM + 10 then
		L.id = Trail.fx.line_at(p, ry, rz, s, spread)
		if L.id then Trail.stats.starts += 1 else
			if used() > 40 then full_t = clock else L.wait = clock + 0.3 end
			Trail.stats.refused += 1
			if Trail.stats.refused == 1 then vise.log("superman: no line of fire at " .. used() .. " effects, " .. #Trail.lines .. " lines") end
		end
	end
	L.moved = false
end
local function thin(L)
	local pts = L.pts
	if #pts <= PTS then return end
	local out = {}
	for i, p in ipairs(pts) do
		local side = off(L.a, L.b, p, L.n)
		local edge = side > 0.5 * L.s or dist(p, L.a) < L.s or dist(p, L.b) < L.s
		if i % 2 == 1 or edge and #pts <= 3 * PTS then table.insert(out, p) end
	end
	L.pts = out
end
local function drop(i)
	local n = #Trail.lines
	Trail.lines[i] = Trail.lines[n]
	Trail.lines[n] = nil
end
local function join(A, B)
	local a, b = ends(A.a, A.b, B.a, B.b)
	local keep = {A.a, A.b, B.a, B.b}
	A.s = math.max(need(a, b, math.max(A.s, B.s), A.pts, B.pts, A.n), need(a, b, 0, keep, {}, A.n))
	A.a, A.b, A.dies, A.moved = a, b, math.max(A.dies, B.dies), true
	for _, p in ipairs(B.pts) do table.insert(A.pts, p) end
	for _, p in ipairs(keep) do table.insert(A.pts, p) end
	thin(A)
	if B.id then table.insert(leaving, {id = B.id, t = clock + CATCH}) end
	if cur == B then cur = A end
	for i, L in ipairs(Trail.lines) do if L == B then drop(i) break end end
	A.mate, A.cost = nil, nil
	for _, L in ipairs(Trail.lines) do if L.mate == A or L.mate == B then L.mate, L.cost = nil, nil end end
	Trail.stats.joins += 1
end
local function price(A, B)
	if not same(A, B.n, B.a) then return math.huge end
	local a, b = ends(A.a, A.b, B.a, B.b)
	local s = math.max(A.s, B.s, dist(a, b) / REACH)
	for _, p in ipairs({A.a, A.b, B.a, B.b}) do
		local side, up = off(a, b, p, A.n)
		s = math.max(s, side / SIDE, (up - 0.4) / 0.4)
	end
	local extra = (dist(a, b) + 2 * s) * s - (dist(A.a, A.b) + 2 * A.s) * A.s - (dist(B.a, B.b) + 2 * B.s) * B.s
	local d = eye and math.min(dist(eye, A.a), dist(eye, A.b), dist(eye, B.a), dist(eye, B.b)) or 0
	return (math.max(0, extra) + 5 * (s - math.max(A.s, B.s)) + 20 * math.max(0, s - 1.5 - d / 50) ^ 2 + math.abs(A.dies - B.dies) * 0.2) / (15 + d)
end
local function tip(p, size, n, walk, dies)
	way += walk
	local room = math.clamp(90 - #Trail.lines - #leaving - on_cars, 10, TIPS)
	local load = (#tips + #dying) / room
	local wide = math.max(1, pace * math.min(3.2 / math.max(1, room - #tips - #dying), 2.8 * (TIP_T + 3) / room) / (GAP * size))
	if way < GAP * size * wide * (0.65 + 0.3 * math.random()) then return end
	for _, f in ipairs(tips) do if dist(f.p, p) < 0.6 * GAP * size then way = 0 return end end
	for _ = 1, 2 do if load > 0.5 and tips[1] and clock - tips[1].born > TIP_T then stop(tips[1].id, 3) table.remove(tips, 1) end end
	if load >= 1.05 or used() >= ROOM then return end
	local at = n and p or {p[1] + (math.random() - 0.5) * 0.15 * size, p[2] + (math.random() - 0.5) * 0.15 * size, p[3]}
	local s = math.min(1.5, size * (0.65 + 0.25 * math.random()) * math.min(1.2, wide))
	local id = Trail.fx.loop_at("ent_core_amb", "ent_amb_fire_bonfire", at, s, nil, n and Trail.fx.stand(n))
	if id then way = 0 table.insert(tips, {id = id, p = p, born = clock, t = dies}) end
end
local function spot(q)
	local p, size = q.p, q.size
	if q.new then cur, prev, way = nil, nil, math.huge end
	local n = q.n
	if not n then
		local z = Trail.ground({p[1], p[2], p[3] + 1})
		if z and math.abs(z - p[3]) < 2 then p = {p[1], p[2], z}
		elseif z and q.mid then cur, prev = nil, nil return end
	end
	local lines, dies, s0 = Trail.lines, clock + vary(BURN), 0.5 * math.clamp(size, 1, 4)
	local from = prev or p
	prev = p
	tip(p, size, n, dist(from, p), dies)
	if cur and same(cur, n, p) then
		local L = cur
		local a, b = ends(L.a, L.b, p, p)
		local s = need(a, b, math.max(L.s, s0), L.pts, {p}, n)
		if s <= math.max(L.s, s0 * (1 + 2 * math.max(0, #lines - 15) / (SOFT - 15))) then
			L.a, L.b, L.s, L.dies, L.moved = a, b, s, math.max(L.dies, dies), true
			table.insert(L.pts, p) thin(L)
			return
		end
	end
	for _, L in ipairs(lines) do
		local side, up = off(L.a, L.b, p, n)
		if same(L, n, p) and side <= SIDE * L.s and up < 0.4 + 0.4 * L.s then
			L.dies, cur = math.max(L.dies, dies), L
			if side > 0.4 * L.s or up > 0.4 then table.insert(L.pts, p) thin(L) end
			return
		end
	end
	local N = {a = from, b = p, s = need(from, p, s0, {}, {}, n), pts = {from, p}, dies = dies, moved = true, n = n}
	if #lines >= HARD or used() >= ROOM or clock - full_t < 0.3 then
		local best, at = nil, math.huge
		for _, L in ipairs(lines) do
			local k = price(L, N)
			if k < at then best, at = L, k end
		end
		if best then join(best, N) cur = best Trail.stats.forced += 1 return end
	end
	table.insert(lines, N)
	cur = N
end
local function on_car(e, p, n)
	local o = Trail.offset(e, p)
	if not o then return end
	local list = cars[e] or {}
	cars[e] = list
	local near, d = nil, math.huge
	for _, f in ipairs(list) do
		local l = dist(f.off, o)
		if l < d then near, d = f, l end
	end
	if d > CAR_GAP and #list < ON_CAR and on_cars < ON_CARS and used() < ROOM then
		local m = n and Trail.offset(e, {p[1] + n[1], p[2] + n[2], p[3] + n[3]})
		m = m and {m[1] - o[1], m[2] - o[2], m[3] - o[3]} or {0, 0, 1}
		local id = Trail.fx.loop_on("ent_core_amb", "ent_amb_fire_bonfire", e, {o[1] + m[1] * 0.06, o[2] + m[2] * 0.06, o[3] + m[3] * 0.06}, 0.5, Trail.fx.stand(m))
		if id then on_cars += 1 table.insert(list, {id = id, off = o, dies = clock + vary(BURN)}) return end
	end
	if near then near.dies = math.max(near.dies, clock + BURN) end
end
local function cars_tick()
	for e, list in pairs(cars) do
		local gone = not Trail.exists(e)
		for i = #list, 1, -1 do
			if gone or clock >= list[i].dies then stop(list[i].id, 3) table.remove(list, i) on_cars -= 1 end
		end
		if #list == 0 then cars[e] = nil end
	end
end
function Trail.lift() last = nil end
function Trail.to(p, size, n, car)
	if car then last = nil return on_car(car, p, n) end
	n = n and n[3] < 0.7 and n or nil
	if n then p = {p[1] + n[1] * 0.1, p[2] + n[2] * 0.1, p[3] + n[3] * 0.1} end
	local gap = last and dist(p, last.p) or 0
	local on = last and gap < (n and 6 or 30 * size) and same({n = last.n, a = last.p}, n, p)
		and (n or math.abs(p[3] - last.p[3]) < 1 + 0.6 * math.sqrt((p[1] - last.p[1]) ^ 2 + (p[2] - last.p[2]) ^ 2))
	if on and gap < GAP * size then
		if cur then cur.dies = math.max(cur.dies, clock + BURN) end
		return
	end
	local k = on and math.min(50, math.ceil(gap / (GAP * size))) or 1
	local a = last and last.p
	for i = 1, k do
		local m = i / k
		local q = k == 1 and p or {a[1] + (p[1] - a[1]) * m, a[2] + (p[2] - a[2]) * m, a[3] + (p[3] - a[3]) * m}
		table.insert(fresh, {p = q, size = size, n = n, mid = i < k, new = i == 1 and not on})
	end
	last = {p = p, n = n}
	if on then walked += gap end
end
function Trail.body(e)
	if bodies[e] then bodies[e].till = clock + BODY return end
	bodies[e] = {t = clock, till = clock + BODY, check = clock + 0.4}
	Trail.ignite(e)
end
local function bodies_tick()
	for e, b in pairs(bodies) do
		if clock > b.till or not Trail.exists(e) then Trail.fx.stop(b.id) bodies[e] = nil
		elseif not b.id and clock >= b.check and clock - b.t < 4 then
			b.check = clock + 0.7
			if not Trail.on_fire(e) then
				Trail.ignite(e)
				b.id = Trail.fx.loop_on("fire_core", "fire_ped_body", e, nil, 1.0)
			end
		end
	end
end
function Trail.tick(now)
	local dt = now - clock
	if dt > 0 then pace += (walked / dt - pace) * math.min(1, dt * 4) walked = 0 end
	clock = now
	bodies_tick()
	cars_tick()
	if Trail.view then eye = Trail.view() end
	local lines = Trail.lines
	while dying[1] and dying[1] <= now do table.remove(dying, 1) end
	table.sort(dying)
	for i = #tips, 1, -1 do if now >= tips[i].t then stop(tips[i].id, 3) table.remove(tips, i) end end
	for i = #leaving, 1, -1 do if now >= leaving[i].t then stop(leaving[i].id, DYING) table.remove(leaving, i) end end
	for _ = 1, WORK do
		local q = fresh[first]
		if not q then fresh, first = {}, 1 break end
		first += 1
		spot(q)
	end
	for i = #lines, 1, -1 do
		local L = lines[i]
		if now >= L.dies then
			if L.id then stop(L.id, DYING) end
			if cur == L then cur = nil end
			for _, o in ipairs(lines) do if o.mate == L then o.mate, o.cost = nil, nil end end
			drop(i)
		elseif L.moved or not L.id then set(L) end
	end
	if #lines > SOFT / 2 then
		for _ = 1, 2 do
			turn = turn % #lines + 1
			local L = lines[turn]
			L.mate, L.cost = nil, math.huge
			for _, o in ipairs(lines) do
				if o ~= L then
					local k = price(L, o)
					if k < L.cost then L.mate, L.cost = o, k end
				end
			end
		end
	end
	if #lines > SOFT and now - join_t > 0.4 and #leaving < 10 then
		local best
		for _, L in ipairs(lines) do if L.mate and (not best or L.cost < best.cost) then best = L end end
		local k = best and price(best, best.mate)
		if best and k > best.cost * 1.2 + 0.05 then best.cost = k
		elseif best then
			join_t = now
			local A, B = best, best.mate
			if dist(A.a, A.b) < dist(B.a, B.b) then A, B = B, A end
			join(A, B)
		end
	end
	for i = 1, math.min(8, #lines * 3) do
		local n = #lines
		local L = lines[n >= 8 and 1 + (i - 1) * n // 8 or 1 + (i - 1) % n]
		local k = n >= 8 and 0.5 or ((i - 1) // n + 0.5) / math.ceil(math.min(8, n * 3) / n)
		local a, b = L.a, L.b
		Trail.light({a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k + 0.6}, 0.85 + 0.15 * math.sin(now * 17 + i))
	end
end
function Trail.clear()
	for _, l in ipairs({Trail.lines, tips, leaving}) do for _, e in ipairs(l) do Trail.fx.stop(e.id) end end
	for _, b in pairs(bodies) do Trail.fx.stop(b.id) end
	for _, l in pairs(cars) do for _, f in ipairs(l) do Trail.fx.stop(f.id) end end
	Trail.lines, fresh, first, last, cur, prev, tips, leaving, bodies, cars, on_cars = {}, {}, 1, nil, nil, nil, {}, {}, {}, {}, 0
end
function Trail.used() return used() end
return Trail
