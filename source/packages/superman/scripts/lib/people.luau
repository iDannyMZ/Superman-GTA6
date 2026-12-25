--!nocheck
local People = {list = {}, fn = nil, n = 0}
local STEP, SIDE, PER_TICK = 11, 9, 8
local CLOSE, FAR = 110, 1300
local NEAR = {{3.5, 0}, {-3.5, 0}, {0, 3.5}, {0, -3.5}}
local ALONG = {60, 80, 105, 135, 170, 210, 255, 300, 380, 480, 650, 850, 1100}
local n, m, bodies = 0, 0, false
local function dist(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2) end
local function keep(e, at, now, car, dead) People.list[e] = {at = at, check = now + 0.4, seen = now, car = car, dead = dead} end
local function along(v, p)
	local a = v.long
	if not a then return v.at end
	local k = ((p[1] - v.at[1]) * a[1] + (p[2] - v.at[2]) * a[2] + (p[3] - v.at[3]) * a[3]) / (a[1] ^ 2 + a[2] ^ 2 + a[3] ^ 2)
	k = math.clamp(k, -1, 1)
	return {v.at[1] + a[1] * k, v.at[2] + a[2] * k, v.at[3] + a[3] * k}
end
local function passed(v, cp, dir)
	local best, off = v.at, nil
	for k = -1, v.long and 1 or -1, 0.25 do
		local a = v.long
		if not a then break end
		local at = {v.at[1] + a[1] * k, v.at[2] + a[2] * k, v.at[3] + a[3] * k}
		local x, y, z = at[1] - cp[1], at[2] - cp[2], at[3] - cp[3]
		local t = math.max(x * dir[1] + y * dir[2] + z * dir[3], 0.1)
		local o = math.sqrt(math.max(0, x * x + y * y + z * z - t * t)) / t
		if not off or o < off then best, off = at, o end
	end
	return best
end
local function add_car(c, now)
	local v = c and People.list[c]
	if v then v.seen = now return end
	local at = c and People.fn.coords(c)
	if at then keep(c, at, now, true, not People.fn.alive(c, true)) end
end
function People.add(e, now, p)
	local f = People.fn
	local v = e and People.list[e]
	if v then v.seen = now return end
	if not e then return end
	p = f.coords(e) or p
	if not p then return end
	local alive = f.alive(e)
	if alive or (f.dead and f.dead(e)) then keep(e, p, now, nil, not alive)
	elseif f.ride then
		local c = f.ride(e)
		add_car(c, now)
		if c and f.killed and People.list[c] then People.board(People.list[c], {e}) end
	end
end
local function ask(p, r, now) People.add(People.fn.find(p, r, bodies), now, p) end
function People.tick(me, dir, now, cp)
	local f = People.fn
	for _ = 1, PER_TICK do
		n = n % (SIDE * SIDE + #NEAR) + 1
		if n == 1 then bodies = not bodies end
		local near = NEAR[n - SIDE * SIDE]
		local x, y
		if near then x, y = me[1] + near[1], me[2] + near[2]
		else
			local half = (SIDE - 1) / 2
			x = me[1] + dir[1] * 25 + ((n - 1) % SIDE - half) * STEP
			y = me[2] + dir[2] * 25 + ((n - 1) // SIDE - half) * STEP
		end
		local z = (f.ground({x, y, me[3]}) or f.ground({x, y, me[3] + 12}) or me[3] - 1) + 1
		ask({x, y, z}, near and 2.7 or STEP * 0.75, now)
	end
	local from = cp or me
	for _ = 1, 2 do
		m = m % #ALONG + 1
		local d = ALONG[m]
		ask({from[1] + dir[1] * d, from[2] + dir[2] * d, from[3] + dir[3] * d}, d * 0.1, now)
	end
	for _, c in ipairs(f.cars and f.cars(now) or {}) do add_car(c, now) end
	for _, e in ipairs(f.peds and f.peds(now) or {}) do People.add(e, now) end
	local full = People.n > 150
	People.n = 0
	for e, v in pairs(People.list) do
		People.n += 1
		if now >= (v.move or 0) then
			v.at = f.coords(e)
			if v.car and v.long ~= false and f.long then v.long = f.long(e) or false end
			local d = v.at and dist(v.at, me)
			v.move = d and (d > CLOSE and now + 0.25 or d > 40 and not v.car and now + 0.1) or 0
			if not d or d < 0.45 and not v.car and e ~= People.held or d > FAR or (d > CLOSE and (full or now - v.seen > 5)) then People.list[e] = nil
			elseif now >= v.check then
				v.check = now + (d > CLOSE and 1.2 or 0.4)
				v.dead = not f.alive(e, v.car)
				if v.car and not v.dead and d < CLOSE + 10 and f.riders then People.board(v, f.riders(e)) end
				if v.dead and not v.car and not (f.dead and f.dead(e)) then People.list[e] = nil end
			end
		end
	end
end
function People.scare(me, r, told, on, most)
	for e, v in pairs(People.list) do
		if most <= 0 then return end
		if not told[e] and not v.dead and v.at and dist(v.at, me) < r then
			most -= 1
			local who = e
			if v.car then who = People.fn.driver(e) end
			local done
			if who then done = v.car and on.drive(who, e) or not v.car and on.walk(e) else done = true end
			if done then told[e] = true end
		end
	end
end
function People.board(v, who)
	v.riders = v.riders or {}
	for _, p in ipairs(who) do if People.fn.killed(p) == false then v.riders[p] = true end end
end
function People.died(me, r)
	local n = 0
	for _, v in pairs(People.list) do
		if not v.car or not v.riders then continue end
		for p in pairs(v.riders) do
			local out, dead = People.list[p], People.fn.killed(p)
			if out and out.lived ~= nil then v.riders[p] = nil
			elseif dead or dead == nil and v.dead then
				v.riders[p] = nil
				if out then out.lived = false end
				if v.at and dist(v.at, me) < r then n += 1 end
			end
		end
	end
	for _, v in pairs(People.list) do
		if v.car then continue end
		if v.dead and v.lived and v.at and dist(v.at, me) < r then n += 1 end
		v.lived = not v.dead
	end
	return n > 0, n
end
local due
function People.heard(now, loud, stars)
	if stars >= 2 then due = nil return false end
	if loud and not due then due = now + 2 end
	if not due or now < due then return false end
	due = nil
	return true
end
local kills = 0
local NEED = {2, 3, 10, 25, 50}
function People.star(stars, dead, most)
	kills = stars > 0 and kills + dead or 0
	if stars < 1 or stars >= most or kills < (NEED[stars] or 50) then return false end
	kills = 0
	return true
end
function People.witness(me, r, ok)
	local best, far
	for e, v in pairs(People.list) do
		local d = not v.car and not v.dead and v.at and dist(v.at, me)
		if d and d < r and d > (far or 0) and ok(e) then best, far = e, d end
	end
	return best
end
local kept
function People.look(cp, dir, me, cone, range, except, cars, seen, how)
	local best, score
	local who, by, alive, on = nil, nil, nil, nil
	if how then who, by, alive, on = how.who, how.by, how.alive, how.on end
	if on == nil then on = kept end
	local past = dist(cp, me) * 0.5
	for e, v in pairs(People.list) do
		local at = passed(v, cp, dir)
		local p = {at[1] - cp[1], at[2] - cp[2], at[3] + 0.3 - cp[3]}
		local t = p[1] * dir[1] + p[2] * dir[2] + p[3] * dir[3]
		local d = dist(at, me)
		if e ~= except and e ~= People.held and (cars or not (v.car or v.dead)) and t > past and d <= range
			and not (who == 2 and v.car or who == 3 and not v.car or alive and v.dead) then
			local off = math.sqrt(math.max(0, p[1] ^ 2 + p[2] ^ 2 + p[3] ^ 2 - t * t))
			local s = by == 3 and math.log(math.max(d, 1)) * 0.2 or math.max(0, off - (v.car and 1.5 or 0.45)) / t + off / t * 0.3 + (by == 2 and 0 or math.log(math.max(d, 2)) * 0.03)
			s += (v.car and 0.03 or 0) + (v.dead and 0.02 or 0)
			local stay = e == on and how
			if e == on then s -= how and 0.035 or 0.02 end
			if (off < (v.car and 2.2 or 0.9) or off / t < (stay and math.max(cone, 0.1) or cone) * math.min(1, 100 / t)) and (not best or s < score) and (not seen or seen(e)) then best, score = e, s end
		end
	end
	if not how or how.on == nil then kept = best end
	return best
end
local BODY, LYING, CAR = {-0.7, -0.25, 0.2, 0.7}, {0}, {0.3}
function People.hit(cp, dir, me, range)
	local best, at
	local past = dist(cp, me) - 0.5
	for e, v in pairs(People.list) do
		for _, up in ipairs(v.car and CAR or v.dead and LYING or BODY) do
			local x, y, z = v.at[1] - cp[1], v.at[2] - cp[2], v.at[3] + up - cp[3]
			local t = x * dir[1] + y * dir[2] + z * dir[3]
			if e ~= People.held and t > past and t <= range and (not at or t < at)
				and math.sqrt(math.max(0, x * x + y * y + z * z - t * t)) < math.max(v.car and 2.2 or v.dead and 0.9 or 0.45, t * 0.005) then
				best, at = e, t
			end
		end
	end
	return best, at
end
function People.car(p, r)
	local best, d
	for e, v in pairs(People.list) do
		local l = v.car and dist(along(v, p), p)
		if l and l <= r and (not best or l < d) then best, d = e, l end
	end
	return best
end
function People.body(me, range)
	local best, d
	for e, v in pairs(People.list) do
		local l = v.dead and not v.car and math.abs(v.at[3] - me[3]) < 2.5 and math.sqrt((v.at[1] - me[1]) ^ 2 + (v.at[2] - me[2]) ^ 2)
		if l and l <= range and (not best or l < d) then best, d = e, l end
	end
	return best
end
function People.nearest(me, range)
	local best, d
	for e, v in pairs(People.list) do
		local l = dist(v.at, me)
		if not (v.car or v.dead) and l <= range and (not best or l < d) then best, d = e, l end
	end
	return best
end
function People.around(p, r, n)
	local l = {}
	for e, v in pairs(People.list) do
		local d = v.at and e ~= People.held and math.sqrt((v.at[1] - p[1]) ^ 2 + (v.at[2] - p[2]) ^ 2 + (v.at[3] - p[3]) ^ 2)
		if d and d <= r then table.insert(l, {e = e, at = v.at, car = v.car, d = d}) end
	end
	table.sort(l, function(a, b) return a.d < b.d end)
	for i = #l, n + 1, -1 do l[i] = nil end
	return l
end
return People
