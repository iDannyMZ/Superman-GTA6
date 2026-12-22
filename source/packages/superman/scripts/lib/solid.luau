--!nocheck
local Solid = {}
local STEP, MOST = 0.7, 16
local function add(a, b, k) return {a[1] + b[1] * k, a[2] + b[2] * k, a[3] + b[3] * k} end
local function dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
local function len(a) return math.sqrt(dot(a, a)) end
local AROUND = {}
for x = -1, 1 do for y = -1, 1 do for z = -1, 1 do
	local l = math.sqrt(x * x + y * y + z * z)
	if l == 1 or l > 1.7 then table.insert(AROUND, {x / l, y / l, z / l}) end
end end end
local function reach(a, d, taken)
	local n = math.clamp(math.ceil(len(d) / STEP), 1, MOST)
	local lo = 0
	for i = 1, n do
		if taken(add(a, d, i / n)) then
			local hi = i / n
			for _ = 1, 4 do
				local mid = (lo + hi) / 2
				if taken(add(a, d, mid)) then hi = mid else lo = mid end
			end
			return add(a, d, lo), false
		end
		lo = i / n
	end
	return add(a, d, 1), true
end
function Solid.move(a, b, taken)
	local d = {b[1] - a[1], b[2] - a[2], b[3] - a[3]}
	local l = len(d)
	if l < 0.001 or taken(a) then return b end
	local p, free = reach(a, d, taken)
	if free then return b end
	local n = {0, 0, 0}
	for _, s in ipairs(AROUND) do if taken(add(p, s, 0.3)) then n = add(n, s, -1) end end
	local nl = len(n)
	if nl < 0.01 then return p, {-d[1] / l, -d[2] / l, -d[3] / l} end
	n = {n[1] / nl, n[2] / nl, n[3] / nl}
	local rest = {b[1] - p[1], b[2] - p[2], b[3] - p[3]}
	rest = add(rest, n, 0.02 - math.min(0, dot(rest, n)))
	return (reach(p, rest, taken)), n
end
local FLOOR = 0.6
function Solid.block(a, b, room, cast)
	local walls, to0 = {}, b
	local fast = room > 0.5
	for _ = 1, 4 do
		local d = {b[1] - a[1], b[2] - a[2], b[3] - a[3]}
		local l = len(d)
		if l < 0.001 then return b, walls end
		local h = math.sqrt(d[1] * d[1] + d[2] * d[2])
		local sx, sy = 0.4, 0
		if h > 0.001 then sx, sy = d[2] / h * 0.4, -d[1] / h * 0.4 end
		local far, push, way = math.huge, 0, nil
		for i, o in ipairs({{0, 0, 0}, {0, 0, 0.7}, {0, 0, fast and -0.3 or -0.6}, {sx, sy, 0}, {-sx, -sy, 0},
			{0, 0, 0.35}, {0, 0, fast and -0.15 or -0.3}, {sx / 2, sy / 2, 0}, {-sx / 2, -sy / 2, 0}}) do
			local from, to = add(a, o, 1), add(add(b, o, 1), d, math.max(room, 1) / l)
			local p, n, _, back = cast(from, to)
			for _ = 1, 3 do
				if not back then break end
				from = add(p, d, 0.01 / l)
				p, n, _, back = cast(from, to)
			end
			local floor = n and n[3] > FLOOR
			if p and not back and not (floor and i > 1) then
				local off = add(p, from, -1)
				local mine = {0, 0, o[3]}
				local keep = floor and n[3] or math.min(room, math.max(dot(add(add(a, mine, 1), p, -1), n), i == 2 and 0.1 or 0.45))
				local short = keep - dot(add(add(b, mine, 1), p, -1), n)
				if short > 0.001 and dot(off, off) < far then far, push, way = dot(off, off), short, n end
			end
		end
		if not way then return b, walls end
		b = add(b, way, push)
		if way[3] <= FLOOR then table.insert(walls, way) end
	end
	if a[1] ~= to0[1] or a[2] ~= to0[2] then
		return (Solid.block(a, {a[1], a[2], to0[3]}, room, cast)), walls
	end
	return a, walls
end
function Solid.ram(a, b, way, cast)
	local h = math.max(math.sqrt(way[1] * way[1] + way[2] * way[2]), 0.001)
	local x, y = way[2] / h * 0.5, -way[1] / h * 0.5
	for _, o in ipairs({{0, 0, 0}, {0, 0, -0.4}, {x, y, 0}, {-x, -y, 0}}) do
		local _, _, who = cast(add(a, o, 1), add(add(b, o, 1), way, 1.2))
		if who then return who end
	end
end
return Solid
