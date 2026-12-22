--!nocheck
local function lib(name) local ok, m = pcall(require, "@/" .. name) return ok and m or require("superman_" .. name) end
local Data = lib("moves_data")
local Carry = lib("carry")
local Anchor = lib("anchor")
local Poses = lib("poses")
local Reach = lib("reach")
local Moves = {now = nil, fx = nil, reach = Reach}
local QUICK = 1.5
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
	punch("p_left", "s_heavy", 0.80, 0.38, 0.80, 0.95, 1.6, 0.1), punch("p_uppercut", "s_uppercut", 0.05, 0.22, 0.85, 0.50, 1.6, 1.0),
	punch("p_cross", "s_jumppunch", 0.48, 0.30, 0.70, 0.85, 1.6, 0.1), punch("p_backfist", "s_backspin", 0.52, 0.39, 0.75, 0.70, 1.7, 0.15),
}
Moves.CHARGE = {clip = "s_charge", path = Data.charge, secs = 99, marks = {}}
for _, s in ipairs(Moves.PUNCHES) do s.quick = true end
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
	end
	if M.done then M.done(M) end
end
Moves.cancel = finish
local TIP = {p_left = {-0.03, 0.12}, p_uppercut = {0.17, 0.84}, p_cross = {-0.20, 0.33}, p_backfist = {-0.43, 0.41},
}
function Moves.over(spec, e, place)
	if not exists(e) or nat("ENTITY::IS_ENTITY_A_VEHICLE", "h->b", e) ~= true then return false end
	local up = (TIP[spec.clip] or {0, 0.2})[2] + along(spec.path.him, spec.lands)[3]
	Reach.again()
	local to, _, touch = Reach.place(e, place.pos, 1, up, place.flying)
	return to ~= nil and (place.flying and to[3] or place.pos[3]) + up > touch[3] + 0.25
end
local function step_in(M, dt)
	if not exists(M.target) then return end
	M.vel = dt and Reach.velocity(M.target) or M.vel or {0, 0, 0}
	local on = {M.vel[1] * (dt or 0), M.vel[2] * (dt or 0), M.vel[3] * (dt or 0)}
	local travel, tip = along(M.spec.path.him, M.spec.lands), TIP[M.spec.clip] or {0, 0.2}
	M.arm = M.spec.arm or tip[3] or 1.0
	local to, yaw, touch = Reach.place(M.target, M.from, M.arm + travel[2], tip[2] + travel[3], M.flying)
	if not to then return end
	M.from = plus(M.from, on)
	M.yaw, M.dir, M.touch = yaw, turned(yaw, {0, 1, 0}), plus(touch, on)
	to = plus(plus(to, on), turned(yaw, {-tip[1], 0, 0}))
	local car = nat("ENTITY::IS_ENTITY_A_VEHICLE", "h->b", M.target) == true
	M.base = {to[1], to[2], not car and M.level or M.flying and to[3] or M.from[3]}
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
	local i = table.find(Moves.PUNCHES, spec)
	if i then
		Moves.load(Moves.PUNCHES[i % #Moves.PUNCHES + 1])
		if not Moves.load(spec) then spec = Moves.PUNCHES[1] end
	end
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
	M.t += spec.quick and dt * QUICK or dt
	local t = math.max(0, M.t)
	local left = spec.secs - t
	local fade = math.clamp(left / OUT, 0, 1)
	local p = spec.path and along(spec.path.him, t) or {0, 0, 0}
	if spec.lands and (not M.landed or (M.ride and exists(M.target))) then
		step_in(M, dt)
		M.landed = M.landed or t >= spec.lands
	elseif M.vel and M.flying then
		local k = math.exp(-8 * dt)
		M.vel = {M.vel[1] * k, M.vel[2] * k, M.vel[3] * k}
		M.base, M.from = plus(M.base, {M.vel[1] * dt, M.vel[2] * dt, M.vel[3] * dt}), plus(M.from, {M.vel[1] * dt, M.vel[2] * dt, M.vel[3] * dt})
	end
	local base = mix(M.from, M.base, math.clamp(spec.vic and 1 + M.t / APPROACH or M.t / 0.2, 0, 1))
	local to = plus(base, turned(M.yaw, {p[1], p[2], p[3] * fade}))
	M.pos = F().walls and F().walls(M.pos, to) or to
	if spec.turn then M.spin = (M.spin or 0) + spec.turn * dt end
	if Anchor.holding() then
		if not M.flying and not M.pinned then nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", M.ped, false) end
		M.pinned = true
		Anchor.move(M.pos, 0, M.yaw + (M.spin or 0), 0)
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
	while spec.marks[M.mark] and t >= spec.marks[M.mark][1] do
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
