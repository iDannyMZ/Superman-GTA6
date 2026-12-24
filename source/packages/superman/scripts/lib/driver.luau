--!nocheck
local function lib(name) local ok, m = pcall(require, "@/" .. name) return ok and m or require("superman_" .. name) end
local Moves = lib("moves")
local Carry = lib("carry")
local Driver = {}
local WINDOW, REACH, DOOR, PULL, OUT, SECS = 0.38, 0.60, 0.80, 0.95, 1.30, 1.55
local SWEEP = 0.70
local YANKED, SEATED = 1.45, 1.9
local CRUISE = 70
local STEP = 0.1
local NO_DOOR = {"BIKE", "BICYCLE", "QUADBIKE", "BOAT"}
local fx, land, J
local seat, seat_ok, smash, break_door, into, into_ok, enter, enter_ok, engine, warp, wake, fly, bone, bone_at, h32, seats, no_drive, plane
local gone
local halt
local no_door = {}
local function nat(name, sig, ...)
	local ok, a, b, c = pcall(vise.native.call, name, sig, ...)
	if ok then return a, b, c end
end
local function exists(h) return h ~= nil and vise.native.handle_valid(h) and nat("ENTITY::DOES_ENTITY_EXIST", "h->b", h) == true end
local function coords(h) local x, y, z = nat("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true) return x and {x, y, z} end
local function dist(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2) end
local function wreck(car) return nat("ENTITY::IS_ENTITY_DEAD", "h->b", car) == true end
local function riding(ped) return nat("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", ped, false, false, false) == true end
local function freeze(h, on) nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", h, on) end
local function left_of(car)
	local x, y = nat("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", car)
	x, y = x or 0, y or 1
	local l = math.max(math.sqrt(x * x + y * y), 1e-6)
	return {-y / l, x / l, 0}
end
function Driver.setup(o)
	fx, land, fly, bone_at, h32 = o.fx, o.land, o.fly, o.bone_at, o.h32
	seat, seat_ok = o.careful("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h")
	smash = o.careful("VEHICLE::SMASH_VEHICLE_WINDOW", "h,i32->")
	break_door = o.careful("VEHICLE::SET_VEHICLE_DOOR_BROKEN", "h,i32,b->")
	into, into_ok = o.careful("PED::SET_PED_INTO_VEHICLE", "h,h,i32->")
	enter, enter_ok = o.careful("TASK::TASK_ENTER_VEHICLE", "h,h,i32,i32,f32,i32->")
	wake = o.careful("PHYSICS::ACTIVATE_PHYSICS", "h->")
	warp = o.careful("TASK::TASK_WARP_PED_INTO_VEHICLE", "h,h,i32->")
	bone = o.careful("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,i32->i32")
	engine = o.careful("VEHICLE::SET_VEHICLE_ENGINE_ON", "h,b,b,b->")
	seats = o.careful("VEHICLE::GET_VEHICLE_MODEL_NUMBER_OF_SEATS", "u64->i32")
	no_drive = o.careful("VEHICLE::SET_VEHICLE_UNDRIVEABLE", "h,b->")
	plane = o.careful("VEHICLE::IS_THIS_MODEL_A_PLANE", "u64->b")
	for i, kind in ipairs(NO_DOOR) do no_door[i] = o.careful("VEHICLE::IS_THIS_MODEL_A_" .. kind, "u64->b") end
end
local function driver_of(car)
	local e = seat(car, -1)
	if not seat_ok() then
		local at = coords(car)
		e = at and fx.near(at, 2.5)
		if not e or nat("ENTITY::IS_ENTITY_A_PED", "h->b", e) ~= true or nat("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", e, false) ~= car then e = nil end
	end
	if e == gone and exists(e) and not riding(e) then return nil end
	return exists(e) and e or nil
end
local function has_door(car)
	local model = nat("ENTITY::GET_ENTITY_MODEL", "h->u64", car)
	for _, is in ipairs(no_door) do if model and is(model) == true then return false end end
	return true
end
local function aloft(car)
	if fx.flies(car) == true then return true end
	local at = coords(car)
	local floor = at and nat("ENTITY::IS_ENTITY_IN_WATER", "h->b", car) ~= true and fx.floor(at)
	return floor and at[3] + Moves.reach.size(car)[1][3] - floor > 1.5 or false
end
local function go_on(ped, car)
	if car and halt and halt.car ~= car then go_on() end
	local h = halt
	halt = nil
	if ped and exists(car) then
		nat("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", car, true, true)
		freeze(car, false)
		wake(car)
		no_drive(car, false)
		engine(car, true, true, false)
		local v, model = h and h.v or Moves.reach.velocity(car), nat("ENTITY::GET_ENTITY_MODEL", "h->u64", car)
		if model and plane(model) == true and aloft(car) and v[1] ^ 2 + v[2] ^ 2 + v[3] ^ 2 < CRUISE ^ 2 then
			local x, y = nat("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", car)
			if x then return nat("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", car, x * CRUISE, y * CRUISE, 0) end
		end
	end
	if not h or not exists(h.car) then return end
	freeze(h.car, false)
	wake(h.car)
	local e = driver_of(h.car)
	if (h.air or not ped and e and riding(e)) and h.v[1] ^ 2 + h.v[2] ^ 2 + h.v[3] ^ 2 > 4 then nat("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", h.car, h.v[1], h.v[2], h.v[3]) end
end
function Driver.halt(car)
	if halt and halt.car == car then return false end
	go_on()
	local v = Moves.reach.velocity(car)
	if v[1] ^ 2 + v[2] ^ 2 + v[3] ^ 2 < 9 then return false end
	halt = {car = car, v = v, t = 3, air = aloft(car)}
	freeze(car, true)
	return true
end
function Carry.loose(e) if halt and halt.car == e then halt = nil end end
function Driver.fits(ped, car, mode)
	if J or Moves.now or Carry.held or not exists(ped) or not exists(car) then return false end
	if nat("ENTITY::IS_ENTITY_A_VEHICLE", "h->b", car) ~= true or wreck(car) or riding(ped) then return false end
	local e = driver_of(car)
	if e then return mode == 5 or Carry.posable(e) end
	return mode >= 4
end
function Driver.farther(off, dir, taken)
	local seen = off[1] * dir[1] + off[2] * dir[2] > 0.5 * math.sqrt((off[1] ^ 2 + off[2] ^ 2) * (dir[1] ^ 2 + dir[2] ^ 2))
	return (seen and 0 or 7) + (taken and 0 or 5)
end
function Driver.door(car)
	local at = coords(car)
	if not at then return nil end
	local l = left_of(car)
	local e = driver_of(car)
	local s = e and coords(e)
	local b = Moves.reach.size(car)[2]
	if not s or dist(s, at) > math.max(3, b[2]) then
		local i = h32 and bone(car, h32("door_dside_f"))
		local d = i and i > 0 and bone_at(car, i)
		if d and dist(d, at) > 0.3 then
			s = {d[1] - l[1] * 0.4 - l[2] * 0.5, d[2] - l[2] * 0.4 + l[1] * 0.5, at[3]}
		else
			local ahead = b[1] > 2.75 and b[2] * 0.6 or 0
			s = {at[1] + l[1] * 0.4 + l[2] * ahead, at[2] + l[2] * 0.4 - l[1] * ahead, at[3]}
		end
	end
	local p = {s[1] + l[1] * 1.2, s[2] + l[2] * 1.2, s[3] + 0.15}
	return {p[1], p[2], math.max(p[3], (fx.floor(p) or -1e9) + 1)}
end
function Driver.over(g, from)
	local at, l, b = coords(g.e), left_of(g.e), Moves.reach.size(g.e)[2]
	if not at then return false end
	local side, top = (from[1] - at[1]) * l[1] + (from[2] - at[2]) * l[2], at[3] + b[3] + 1.1
	if side >= (g.over and b[1] or 0) then return false end
	g.to = from[3] < top - 0.4 and {from[1], from[2], top} or {g.to[1], g.to[2], top}
	return true
end
function Driver.under(g, from)
	local at, l, b = coords(g.e), left_of(g.e), Moves.reach.size(g.e)[2]
	if not at then return false end
	g.low = true
	local x, y, z = from[1] - at[1], from[2] - at[2], g.to[3]
	local side, ahead = x * l[1] + y * l[2], x * l[2] - y * l[1]
	if from[3] > z + 0.7 then
		local d, r = math.sqrt(x * x + y * y), b[1] + 1.5
		if d < 0.5 then x, y, d = l[1], l[2], 1 end
		g.to = {at[1] + x / d * r, at[2] + y / d * r, d < r - 1 and from[3] or z}
	elseif side < 0 and ahead < b[2] then
		g.to = {at[1] + l[2] * (b[2] + 1) + l[1] * 0.5, at[2] - l[1] * (b[2] + 1) + l[2] * 0.5, z}
	else
		return false
	end
	return true
end
local function window(j)
	if j.bare then return end
	smash(j.car, 0)
	fx.once("ent_core", "ent_dst_glass_gen", j.glass, 1.2, j.left)
	fx.snd("hPunch_1", 1, j.glass)
end
local function door(j)
	if j.bare then return end
	break_door(j.car, 0, false)
	fx.once("core", "col_bang_metal", j.glass, 1.5, j.left)
	fx.snd("weaponBreak", 1, j.glass) fx.shake(0.4)
end
local function hold(j) if Carry.held then fx.pose(j.mode == 3 and "gentle" or "carry") end end
local function pull(j)
	local e = j.driver
	if not e then return end
	local at = exists(e) and coords(e)
	if not at or not Carry.grab(j.ped, e, j.mode == 3) then return Driver.cancel() end
	gone = e
	if dist(at, j.glass) > 4 then at = j.glass end
	local me = coords(j.ped) or j.door
	local c, s, dx, dy = math.cos(j.yaw), math.sin(j.yaw), at[1] - me[1], at[2] - me[2]
	Carry.held.sent = {dx * c + dy * s, dy * c - dx * s, at[3] - me[3]}
	nat("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", e, j.car, true)
	hold(j)
end
local function yank(j, e, l, at)
	Carry.take(e, true)
	local function off(left)
		if not exists(e) then return end
		if riding(e) and left > 0 then
			nat("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", e, true, true)
			return vise.timer.after(30, function() off(left - 1) end)
		end
		Carry.give(e, true)
		if riding(e) then return vise.log("superman: the driver stays in the seat") end
		nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", e, at[1], at[2], at[3] + 0.4, false, false, false, 0)
		nat("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", e, j.car, true)
		Carry.shove_off(e, {l[1] * 0.5 - j.left[2] * 0.87, l[2] * 0.5 + j.left[1] * 0.87, 0.3}, 20, j.ped)
		fx.snd("hPunch_2", 1, at)
	end
	off(12)
end
local function empty(j)
	local e, l, car = j.driver, j.left, j.car
	if exists(e) then
		gone = e
		yank(j, e, l, j.door)
		if j.mode == 2 and aloft(car) then engine(car, false, true, true) end
	end
	local model, at = nat("ENTITY::GET_ENTITY_MODEL", "h->u64", car), coords(car)
	local n, far = model and seats(model) or 0, math.max(3, Moves.reach.size(car)[2][2])
	for i = 0, math.min(n - 2, 9) do
		local p = seat(car, i)
		if exists(p) and p ~= e and p ~= j.ped and riding(p) and Carry.posable(p) then
			local s, k = coords(p), i % 2 == 0 and -1 or 1
			if not s or dist(s, at) > far then s = at end
			if i < 3 and has_door(car) then break_door(car, i + 1, false) end
			yank(j, p, {l[1] * k, l[2] * k, 0}, {s[1] + l[1] * k * 1.2, s[2] + l[2] * k * 1.2, s[3] + 0.15})
		end
	end
end
local function over(j)
	J = nil
	if not j.done or j.mode ~= 4 then go_on() end
	if not j.done then
		if Carry.held and Carry.held.e == j.driver then Carry.release() end
	elseif j.mode == 4 then
		J = {ped = j.ped, car = j.car, mode = 4, t = 0, driver = j.driver, getting_in = true}
	end
end
function Driver.start(ped, car, mode, place)
	if not Driver.fits(ped, car, mode) then return false end
	if mode == 5 then
		local at, l = coords(car), left_of(car)
		J = {ped = ped, car = car, mode = 5, t = 0, getting_in = true, driver = driver_of(car), left = l, door = Driver.door(car) or at}
		empty(J)
		return true
	end
	local at, p = Driver.door(car), place.pos
	if not at or dist(at, p) > 3 then return false end
	local l = left_of(car)
	local yaw = math.atan2(l[1], -l[2])
	local j = {ped = ped, car = car, mode = mode, t = 0, yaw = yaw, left = l, door = at, at = coords(car), driver = driver_of(car), bare = not has_door(car),
		glass = {at[1] - l[1] * 0.75, at[2] - l[2] * 0.75, at[3] + 0.3}}
	local c, s, dx, dy = math.cos(yaw), math.sin(yaw), at[1] - p[1], at[2] - p[2]
	local way = {dx * c + dy * s, dy * c - dx * s, place.flying and at[3] - p[3] or 0}
	local bare = j.bare
	local yanks = mode == 2 or mode == 4
	local secs = mode == 4 and SEATED or yanks and YANKED or SECS
	local cut = bare and REACH or 0
	local path = {}
	for i = 0, math.ceil((secs - cut) / STEP) do
		local t = i * STEP + cut
		local k, inside = math.min(i / 2, 1), i > 0 and t >= REACH and t < PULL
		path[i + 1] = {way[1] * k, way[2] * k + (inside and 0.25 or 0), way[3] * k}
	end
	local arm = yanks and "s_slap" or mode == 3 and "gentle" or "carry"
	local marks = bare and {} or {
		{WINDOW, function() window(j) end},
		{yanks and SWEEP or REACH, function() fx.pose(arm) end},
		{DOOR, function() door(j) end}}
	table.insert(marks, {PULL - cut, function() if yanks then empty(j) else pull(j) end end})
	table.insert(marks, {(yanks and PULL + 0.05 or OUT) - cut, function() j.done = true end})
	table.insert(marks, {secs - 0.15 - cut, function() hold(j) end})
	local spec = {clip = bare and arm or "p_left", secs = secs - cut, path = {him = path}, marks = marks}
	if not Moves.start(ped, spec, nil, {pos = p, yaw = yaw, flying = place.flying}, function() over(j) end) then return false end
	J = j
	if not Driver.halt(car) and not halt then halt = {car = car, v = {0, 0, 0}, t = 3, air = aloft(car)} freeze(car, true) end
	return true
end
function Driver.busy() return J ~= nil end
function Driver.side(car) if car then return exists(car) and left_of(car) or nil end return J and J.left end
function Driver.cancel()
	if J and not J.getting_in then return Moves.cancel() end
	J, gone = nil, nil
	go_on()
end
local function free(j)
	local e = driver_of(j.car)
	return not e or e == j.driver or not riding(e)
end
local function get_in(j)
	local empty = free(j)
	enter(j.ped, j.car, 10000, -1, 2.0, 1)
	if not enter_ok() and empty then into(j.ped, j.car, -1) end
end
function Driver.tick(dt)
	local j = J
	if halt and not j then
		halt.t -= dt
		if halt.t <= 0 then go_on() end
	end
	if not j then return end
	j.t += dt
	local at = exists(j.ped) and exists(j.car) and not wreck(j.car) and coords(j.car)
	if not at then return Driver.cancel() end
	if j.getting_in then
		if not j.landed then j.landed, j.t, j.air = true, 0, halt and halt.air or aloft(j.car) land() return end
		if j.t < 0.1 then return end
		local inside, e = riding(j.ped), driver_of(j.car)
		if not inside and into_ok() and j.t < 1.5 then
			if not j.n then
				j.n, j.again = 0, 0
				nat("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", j.ped, false, false)
			elseif j.t >= j.again then
				j.n, j.again = j.n + 1, j.t + 0.15
				if not free(j) then nat("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", e, true, true)
				elseif j.n % 2 == 1 then into(j.ped, j.car, -1) else warp(j.ped, j.car, -1) end
			end
			return
		end
		J = nil
		vise.log("superman: " .. (inside and "in the seat" or string.format("not in the seat after %d tries, seat free %s", j.n or 0, tostring(free(j)))))
		if inside then go_on(j.ped, j.car) else go_on() end
		if not inside then if j.air then fly() else get_in(j) end end
		return
	end
	if dist(at, j.at) > 1.5 then return Driver.cancel() end
end
return Driver
