--!nocheck
local function lib(name) local ok, m = pcall(require, "@/" .. name) return ok and m or require("superman_" .. name) end
local Data = lib("moves_data")
local Carry = lib("carry")
local Anchor = lib("anchor")
local Poses = lib("poses")
local Reach = lib("reach")
local Moves = {now = nil, fx = nil, reach = Reach}
local QUICK = 2.0
local APPROACH, OUT = 0.15, 0.2
local WAIT = 1.5
local function nat(name, sig, ...)
	local ok, a, b, c = pcall(vise.native.call, name, sig, ...)
	if ok then return a, b, c end
end
local function exists(h) return h ~= nil and vise.native.handle_valid(h) and nat("ENTITY::DOES_ENTITY_EXIST", "h->b", h) == true end
local function coords(h) local x, y, z = nat("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true) return x and {x, y, z} end
local function turned(yaw, p)
	local c, s = math.cos(yaw), math.sin(yaw)
	return {p[1] * c - p[2] * s, p[1] * s + p[2] * c, p[3]}
end
local function plus(a, b) return {a[1] + b[1], a[2] + b[2], a[3] + b[3]} end
local function mix(a, b, k) return {a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k} end
local function along(path, t)
	local x = math.clamp(t / Data.STEP, 0, #path - 1)
	local i = math.floor(x)
	return mix(path[i + 1], path[math.min(i + 2, #path)], x - i)
end
Moves.along = along
local function F() return Moves.fx end
local function snd(name, vol) return function(M) F().snd(name, vol or 1, M.at) end end
local function head(M) return M.e and F().head(M.e) or M.at end
local function shake(k) return function() F().shake(k) end end
local function drop(throw)
	return function(M)
		local e = M.e
		M.e = nil
		if not exists(e) then return end
		Carry.give(e, true)
		F().kill(e)
		if throw then vise.timer.after(40, function()
			if exists(e) then nat("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", e, M.dir[1] * throw[1], M.dir[2] * throw[1], throw[2]) end
		end) end
	end
end
local function crater(size) return function(M)
	local at = plus(M.pos, turned(M.yaw, {0, 0.8, 0}))
	F().ground(at, size) F().shake(1.0)
end end
local STILL = {him = {{0, 0, 0}, {0, 0, 0}}}
local function punch(name, file, from, at, secs, arm, power, up)
	return {clip = name, file = file, from = from, path = STILL, secs = secs, lands = at, arm = arm, marks = {
		{at, function(M) F().blow(M.target, {M.dir[1], M.dir[2], up}, power) end}}}
end
Moves.PUNCHES = {
	punch("p_right", "s_heavyright", 0.92, 0.26, 0.68, 0.95, 1.6, 0), punch("p_cross", "s_jumppunch", 0.56, 0.22, 0.62, 0.85, 1.6, 0),
	punch("s_elbowspin", nil, nil, 0.35, Data.elbowspin.secs, 0.55, 1.6, 0),
	punch("p_uppercut", "s_uppercut", 0, 0.19, 0.90, 0.55, 1.6, 1.0),
}
Moves.PUNCHES[3].path = Data.elbowspin
Moves.CHARGE = {clip = "s_charge", path = {him = {{0, 0, 0}, {0, 0, -0.1}, {0, 0, -0.22}, {0, 0, -0.31}, {0, 0, -0.34}, {0, 0, -0.34}}}, secs = 99, marks = {}, tick = function(M, dt)
	if M.t < 0.1 then return end
	local feet = {}
	for i, side in ipairs({"L", "R"}) do
		for _, b in ipairs({{"_Toe0", 0.03}, {"_Foot", 0.09}}) do
			local x, y, z = nat("PED::GET_PED_BONE_COORDS", "h,i32,v3->v3", M.ped, Carry.bone_tag("SKEL_" .. side .. b[1]), 0, 0, 0)
			local g = x and (F().under or F().floor)({x, y, z}, M.ped)
			local up = g and z - g - b[2]
			if up and math.abs(up) < 1 and (not feet[i] or up < feet[i][3]) then feet[i] = {x, y, up} end
		end
	end
	local l, r = feet[1], feet[2]
	if not (l and r) then return end
	local k = math.min(1, dt * 8)
	M.lift = math.clamp((M.lift or 0) - math.min(l[3], r[3]) * k, -0.6, 0.6)
	local x, y = l[1] - r[1], l[2] - r[2]
	local side, ahead, d = x * math.cos(M.yaw) + y * math.sin(M.yaw), y * math.cos(M.yaw) - x * math.sin(M.yaw), x * x + y * y
	if d > 0.02 then
		local off = (l[3] - r[3]) / d * k
		local lean = M.lean or {0, 0}
		M.lean = {math.clamp(lean[1] - off * ahead, -0.3, 0.3), math.clamp(lean[2] + off * side, -0.3, 0.3)}
	end
end}
local HANDS = {"SKEL_L_Hand", "SKEL_R_Hand"}
for _, s in ipairs(Moves.PUNCHES) do s.limbs, s.quick = HANDS, true end
Moves.PUNCHES[3].limbs = {"SKEL_L_Forearm", "SKEL_R_Forearm", "SKEL_L_Hand", "SKEL_R_Hand"}
Moves.SLAM = {clip = "slam", vic = "slammed", stay = true, tilt = -1 / 6, secs = 1.6, path = {vic = {{0, 0.86, -0.46}},
	him = {{0, 0, 0}, {0, 0, -0.1}, {0, 0, -0.2}, {0, 0, -0.3}, {0, 0, -0.36}, {0, 0, -0.38}, {0, 0, -0.38}, {0, 0, -0.38}, {0, 0, -0.38}, {0, 0, -0.38},
		{0, 0, -0.35}, {0, 0, -0.28}, {0, 0, -0.2}, {0, 0, -0.1}, {0, 0, 0}}},
	marks = {{0.05, snd("head_ground_smash")}, {0.06, crater(2)}, {0.60, drop()}}}
local late = {}
function Moves.more()
	local out = {}
	for c in pairs(late) do table.insert(out, c) end
	table.sort(out)
	return out
end
function Moves.load(spec)
	local all = true
	for _, c in ipairs({spec and spec.clip or false, spec and spec.vic or false}) do
		if late[c] ~= nil then
			if not Poses.STATES[c] then Poses.add(c, late[c]) end
			local ok, there = pcall(vise.anim.has_dict_loaded, "superman_" .. c)
			if ok and there == false then all = false pcall(vise.anim.request_dict, "superman_" .. c) end
		end
	end
	return all
end
function Moves.clips()
	local out, seen = {}, {}
	local function one(c) if c and not seen[c] and c ~= "held" and late[c] == nil then seen[c] = true table.insert(out, c) end end
	for _, list in ipairs({{Moves.SLAM, Moves.CHARGE}}) do
		for _, s in ipairs(list) do if s then one(s.clip) one(s.vic) end end
	end
	return out
end
local function finish()
	local M = Moves.now
	if not M then return end
	Moves.now = nil
	if M.wait then if M.done then M.done(M) end return end
	if M.e then Carry.give(M.e, true) end
	F().pose(nil)
	if not M.flying then
		Anchor.park(M.ped)
		nat("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", M.ped, true, true, false)
		nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", M.ped, false)
		local g = M.ground and M.spec.limbs and F().stand(M.pos)
		local z = g and g + M.from[3] - M.ground
		if z and M.pos[3] < z - 0.1 then nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", M.ped, M.pos[1], M.pos[2], z, false, false, false, 0.0) end
	end
	if M.done then M.done(M) end
end
Moves.cancel = finish
local TIP = {p_right = {0.03, 0.12}, p_cross = {-0.20, 0.33}, s_elbowspin = {0, 0.40}, p_uppercut = {0.32, 0.45}}
local function body(e) if exists(e) and F().body then return F().body(e) end end
local DOWN = math.rad(65)
local function lies(e)
	local at = exists(e) and F() and F().under and nat("ENTITY::IS_ENTITY_A_VEHICLE", "h->b", e) ~= true and coords(e)
	local g = at and F().under(at, e)
	if not g then return end
	local a, b = body(e)
	if a then return math.max(a[3], b[3]) - g < 0.9 and mix(a, b, 0.5) or nil end
	return at[3] - g < 0.55 and at or nil
end
local function downward(spec)
	local tip, travel = TIP[spec.clip] or {0, 0.2}, along(spec.path.him, spec.lands)
	local arm, up = (spec.arm or tip[3] or 1) - 0.1 + travel[2], tip[2] + travel[3]
	return arm * math.cos(DOWN) + up * math.sin(DOWN), up * math.cos(DOWN) - arm * math.sin(DOWN)
end
function Moves.over(spec, e, place)
	if spec.limbs and lies(e) then return select(2, downward(spec)) > -0.5 end
	if not exists(e) or nat("ENTITY::IS_ENTITY_A_VEHICLE", "h->b", e) ~= true then return false end
	local up = (TIP[spec.clip] or {0, 0.2})[2] + along(spec.path.him, spec.lands)[3]
	Reach.again()
	local to, _, touch = Reach.place(e, place.pos, 1, up, place.flying)
	return to ~= nil and (place.flying and to[3] or place.pos[3]) + up > touch[3] + 0.6
end
local STEP, REACH, LATE = 1.0, 1.5, 0.3
local function meet(M, to, t, dt)
	local f, me
	if M.spec.limbs and exists(M.target) and F().fist then f, me = F().fist(M) end
	if not f then return to, true end
	local out = turned(-M.yaw, {f[1] - me[1], f[2] - me[2], 0})[2]
	if not M.low and out < 0.15 and (M.held or 0) < 0.3 then
		M.held, M.t = (M.held or 0) + dt, M.spec.lands
		return to, false
	end
	local car = nat("ENTITY::IS_ENTITY_A_VEHICLE", "h->b", M.target) == true
	local aim
	if car then
		aim = {M.side[1] - M.dir[1] * 0.1, M.side[2] - M.dir[2] * 0.1, math.clamp(f[3], M.side[3] - 0.35, M.side[3] + 0.35)}
	else
		local a, b = body(M.target)
		if not a then local at = coords(M.target) or M.at a, b = {at[1], at[2], at[3] - 0.1}, {at[1], at[2], at[3] + 0.6} end
		local tall = b[3] - a[3]
		aim = mix(a, b, tall > 0.2 and not M.low and math.clamp((f[3] - a[3]) / tall, 0, 1) or 0.5)
		aim = M.low and plus(aim, {0, 0, 0.12}) or plus(aim, {M.dir[1] * -0.12, M.dir[2] * -0.12, 0})
	end
	local d = {aim[1] - f[1], aim[2] - f[2], aim[3] - f[3]}
	local up = d[3]
	if not M.flying and not M.low then d[3] = math.clamp(up, -0.4, 0.4) end
	local l = math.sqrt(d[1] ^ 2 + d[2] ^ 2 + d[3] ^ 2)
	local k, v = math.min(1, STEP / math.max(l, 1e-6)), M.vel or {0, 0, 0}
	local want = {me[1] + d[1] * k + v[1] * dt, me[2] + d[2] * k + v[2] * dt, me[3] + d[3] * k + v[3] * dt}
	local fix, was = {want[1] - to[1], want[2] - to[2], want[3] - to[3]}, M.fix or {0, 0, 0}
	fix = plus(was, fix)
	local far = math.sqrt(fix[1] ^ 2 + fix[2] ^ 2 + fix[3] ^ 2)
	local got = F().walls and F().walls(M.pos, want) or want
	if not M.low then got = Reach.clear(got, M.dir, {v[1] * dt, v[2] * dt, v[3] * dt}) end
	local short = math.sqrt((got[1] - want[1]) ^ 2 + (got[2] - want[2]) ^ 2 + (got[3] - want[3]) ^ 2)
	local free = short < 0.5 and not (F().between and F().between(me, aim, M.target))
	want = got
	fix = plus(was, {want[1] - to[1], want[2] - to[2], want[3] - to[3]})
	if far <= REACH and free then
		M.fix, to = fix, want
		if k == 1 and math.abs(up - d[3]) < 0.25 then
			M.hit = true
			return to, true
		end
	end
	if t < M.spec.lands + LATE then return to, false end
	vise.log(string.format("superman: missed, %.2f m from them%s, his own place %.2f m off", l, free and "" or ", something between", far))
	M.mark = #M.spec.marks + 1
	return to, true
end
local function step_in(M, dt)
	if not exists(M.target) then return end
	M.vel = dt and Reach.velocity(M.target) or M.vel or {0, 0, 0}
	local on = {M.vel[1] * (dt or 0), M.vel[2] * (dt or 0), M.vel[3] * (dt or 0)}
	local travel, tip = along(M.spec.path.him, M.spec.lands), TIP[M.spec.clip] or {0, 0.2}
	local car = nat("ENTITY::IS_ENTITY_A_VEHICLE", "h->b", M.target) == true
	M.arm = (M.spec.arm or tip[3] or 1.0) - (M.spec.limbs and not car and 0.1 or 0)
	local to, yaw, touch = Reach.place(M.target, M.from, M.arm + travel[2], tip[2] + travel[3], M.flying)
	if not to then return end
	M.from = plus(M.from, on)
	M.yaw, M.dir, M.touch, M.side = yaw, turned(yaw, {0, 1, 0}), plus(touch, on), touch
	to = plus(plus(to, on), turned(yaw, {-tip[1], 0, 0}))
	local z = M.from[3]
	if not M.flying and F().stand then
		if M.ground == nil then M.ground = F().stand(M.from) or false end
		local g = M.ground and F().stand({to[1], to[2], z})
		if g and math.abs(g - M.ground) < 1.5 then z += g - M.ground end
	end
	M.base = {to[1], to[2], not car and M.level or M.flying and to[3] or z}
	local a, b
	if M.spec.limbs and not car then a, b = body(M.target) end
	if a then
		local h = math.clamp((b[3] - a[3] > 0.2 and (M.base[3] + tip[2] + travel[3] - a[3]) / (b[3] - a[3]) or 0.5), 0, 1)
		local mid, at = mix(a, b, h), turned(yaw, {-tip[1], -(M.arm + travel[2]), 0})
		M.base = {mid[1] + on[1] + at[1], mid[2] + on[2] + at[2], M.base[3]}
	end
	M.low = M.spec.limbs and lies(M.target) or nil
	if M.low then
		local ahead, up = downward(M.spec)
		local d = turned(yaw, {-tip[1], -ahead, 0})
		M.base = {M.low[1] + on[1] + d[1], M.low[2] + on[2] + d[2], M.low[3] + on[3] - up}
	end
	M.at = car and M.touch or coords(M.target) or M.at
end
local function begin(ped, spec, target, place, done)
	if spec.vic and not (exists(target) and Carry.posable(target)) then return false end
	local M = {ped = ped, spec = spec, target = target, t = spec.vic and not spec.stay and -APPROACH or 0, mark = 1, yaw = place.yaw, flying = place.flying, from = place.pos, pos = place.pos, done = done}
	local at = exists(target) and coords(target)
	if at then
		local dx, dy = at[1] - place.pos[1], at[2] - place.pos[2]
		if dx * dx + dy * dy > 0.04 then M.yaw = math.atan2(-dx, dy) end
	end
	M.base = place.pos
	if spec.vic then
		local v = spec.path.vic[1]
		if spec.reach then M.far = turned(-M.yaw, {at[1] - place.pos[1], at[2] - place.pos[2], at[3] - place.pos[3]})
		elseif not spec.stay then
			local r = turned(M.yaw, {v[1], v[2], 0})
			M.base = {at[1] - r[1], at[2] - r[2], place.flying and at[3] - v[3] or place.pos[3]}
		end
		M.e = target
	end
	M.dir = turned(M.yaw, {0, 1, 0})
	M.at = at or place.pos
	if spec.lands then step_in(M) Reach.again() end
	if spec.begin and spec.begin(M) == false then return false end
	Moves.now = M
	if not M.flying then
		nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ped, true)
		Anchor.start(ped, place.pos, {0, M.yaw, 0})
	end
	local st = Poses.STATES[spec.clip]
	if st and st.once then st.rate = spec.quick and QUICK or nil end
	F().pose(spec.clip)
	if M.e then Carry.take(M.e, true) end
	return true
end
function Moves.start(ped, spec, target, place, done)
	if Moves.now or not spec or not exists(ped) then return false end
	if spec.vic and not (exists(target) and Carry.posable(target)) then return false end
	if Moves.load(spec) then return begin(ped, spec, target, place, done) end
	Moves.now = {ped = ped, spec = spec, target = target, wait = 0, pos = place.pos, yaw = place.yaw, flying = place.flying, done = done}
	return true
end
function Moves.tick(dt)
	local M = Moves.now
	if not M then return end
	if M.wait then
		M.wait += dt
		if not exists(M.ped) then return finish() end
		if not Moves.load(M.spec) then
			if M.wait < WAIT then return end
			vise.log("superman: the clips of " .. M.spec.clip .. " did not load")
			return finish()
		end
		Moves.now = nil
		local pos = not M.flying and coords(M.ped) or M.pos
		if not begin(M.ped, M.spec, M.target, {pos = pos, yaw = M.yaw, flying = M.flying}, M.done) and M.done then M.done(M) end
		return
	end
	if not exists(M.ped) or (M.e and not exists(M.e)) then M.e = nil return finish() end
	local spec = M.spec
	local step = spec.quick and dt * QUICK or dt
	local clock = M.t + step
	local real = spec.quick and spec.lands and Poses.at(M.ped, spec.clip)
	if real and real > 0 and real < clock + 0.1 then M.real = real clock = math.min(clock, real - step * 0.5)
	elseif real and not M.real then M.late = (M.late or 0) + dt if M.late < 0.2 then clock = M.t end end
	M.t = math.max(M.t, clock)
	local t = math.max(0, M.t)
	local left = spec.secs - t
	local fade = math.clamp(left / OUT, 0, 1)
	local p = spec.path and along(spec.path.him, t) or {0, 0, 0}
	local on
	if spec.lands and (not M.landed or (M.ride and exists(M.target))) then
		step_in(M, dt)
		on = M.vel and {M.vel[1] * dt, M.vel[2] * dt, M.vel[3] * dt}
	elseif M.vel and M.flying then
		local k = math.exp(-8 * dt)
		M.vel = {M.vel[1] * k, M.vel[2] * k, M.vel[3] * k}
		M.base, M.from = plus(M.base, {M.vel[1] * dt, M.vel[2] * dt, M.vel[3] * dt}), plus(M.from, {M.vel[1] * dt, M.vel[2] * dt, M.vel[3] * dt})
	end
	if spec.limbs then
		local want, now, most = M.low and left > 0.3 and -DOWN or 0, M.lean and M.lean[1] or 0, dt * 11
		if want ~= now then M.lean = {now + math.clamp(want - now, -most, most), 0} end
	end
	if M.lift then p = plus(p, {0, 0, M.lift}) end
	local base = mix(M.from, M.base, math.clamp(spec.vic and 1 + M.t / APPROACH or M.t / ((spec.lands or 1) < 0.2 and spec.lands - 0.1 or 0.2), 0, 1))
	local to = plus(base, turned(M.yaw, {p[1], p[2], p[3] * fade}))
	if M.fix then to = plus(to, M.fix) end
	if spec.lands and not M.landed and t >= spec.lands then to, M.landed = meet(M, to, t, dt) end
	M.pos = F().walls and F().walls(M.pos, to) or to
	if spec.lands and not M.low then M.pos = Reach.clear(M.pos, M.dir, on) end
	if spec.turn then M.spin = (M.spin or 0) + spec.turn * dt end
	if Anchor.holding() then
		if not M.flying and not M.pinned then nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", M.ped, false) end
		M.pinned = true
		Anchor.move(M.pos, M.lean and M.lean[1] or 0, M.yaw + (M.spin or 0), M.lean and M.lean[2] or 0)
	end
	if M.e then
		if not M.vic_clip then
			M.vic_clip = "superman_" .. spec.vic
			pcall(vise.anim.play, M.e, M.vic_clip, M.vic_clip, {blend_in = 0.12, hold_last_frame = true, loop = spec.reach ~= nil, auto_request = true})
		end
		local off = along(spec.path.vic, t)
		if M.far then off = mix(M.far, off, math.clamp(t / 0.7, 0, 1)) end
		if M.t >= 0 or M.far then Carry.attach(M.e, M.ped, off, {(type(spec.tilt) == "function" and spec.tilt(t) or spec.tilt or 0) * Carry.half_turn, 0, Carry.half_turn}) end
		M.at = plus(M.pos, turned(M.yaw, off))
	end
	while spec.marks[M.mark] and t >= spec.marks[M.mark][1] and (not spec.lands or M.landed or spec.marks[M.mark][1] < spec.lands) do
		local f = spec.marks[M.mark][2]
		M.mark += 1
		f(M)
		if Moves.now ~= M then return end
	end
	if M.landed and M.ride == nil then
		M.ride = F().flies ~= nil and F().flies(M.target) == true
		if not M.ride then Reach.forget() end
	end
	if spec.tick then spec.tick(M, dt) end
	if left <= OUT and not M.out then M.out = true F().pose(nil) end
	if left <= 0 then finish() end
end
return Moves
