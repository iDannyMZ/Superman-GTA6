--!nocheck
local Carry = {}
Carry.cfg = {throw_speed = 70, destruction = true, explosion = 0, volume = 0.85, invincible = true, car_force = 600,
	punch_force = 150}
Carry.fx = nil
Carry.sound = nil
Carry.flying = nil
Carry.held = nil
Carry.thrown = {}
function Carry.loose(e) end
function Carry.bone_tag(name)
	local h = 0
	local s = string.upper(name)
	for i = 1, #s do
		h = bit32.band(bit32.lshift(h, 4) + string.byte(s, i), 0xFFFFFFFF)
		local g = bit32.band(h, 0xF0000000)
		if g ~= 0 then h = bit32.bxor(h, bit32.rshift(g, 24)) end
		h = bit32.band(h, bit32.bnot(g))
	end
	return h % 0xFE8F + 0x170
end
local R_HAND, L_HAND, HEAD = Carry.bone_tag("SKEL_R_Hand"), Carry.bone_tag("SKEL_L_Hand"), Carry.bone_tag("SKEL_Head")
local NECK, PELVIS = Carry.bone_tag("SKEL_Neck1"), Carry.bone_tag("SKEL_Pelvis")
local KNUCKLES = {
	[R_HAND] = {Carry.bone_tag("SKEL_R_Finger11"), Carry.bone_tag("SKEL_R_Finger41")},
	[L_HAND] = {Carry.bone_tag("SKEL_L_Finger11"), Carry.bone_tag("SKEL_L_Finger41")},
}
local CLIPS = {
	hold = {"superman_hold", "superman_hold"}, held = {"superman_held", "superman_held"},
	lift = {"superman_lift", "superman_lift"}, throw = {"superman_throw", "superman_throw"},
	throw_foot = {"superman_throw_foot", "superman_throw_foot"},
}
Carry.CLIPS = CLIPS
for _, n in ipairs({"dragged", "tackled", "snap", "snapped", "jab1", "jabbed1", "jab2", "jabbed2", "limp",
	}) do CLIPS[n] = {"superman_" .. n, "superman_" .. n} end
local ACTS = {
	snap = {vic = "snapped", hit = 0.82, secs = 1.35},
	jab1 = {vic = "jabbed1", hit = 0.38, secs = 1.0}, jab2 = {vic = "jabbed2", hit = 0.37, secs = 1.0},
}
local LOOP = 0.96
local RELEASE, SWING = 0.50, 1.30
local GRIP, HOLD, UNDER = 0.09, {0.12, 0.67, 0.54}, {0, 1.05, 0.05}
local DRAG = {0.15, 0.55, -0.75}
local ARMS, FLY_ARMS = {{0, 0.40, 0.06}, 0, 0.14}, {{-0.02, 0.67, -0.22}, -0.045, 0.016}
Carry.dragging = false
Carry.tackling = false
Carry.on_strike = nil
Carry.half_turn = math.pi
local function nat(name, sig, ...)
	local r = table.pack(pcall(vise.native.call, name, sig, ...))
	if r[1] then return r[2], r[3], r[4] end
end
local sqrt, abs, min, max = math.sqrt, math.abs, math.min, math.max
local function add(a, b) return {a[1] + b[1], a[2] + b[2], a[3] + b[3]} end
local function sub(a, b) return {a[1] - b[1], a[2] - b[2], a[3] - b[3]} end
local function mul(a, s) return {a[1] * s, a[2] * s, a[3] * s} end
local function len(a) return sqrt(a[1] * a[1] + a[2] * a[2] + a[3] * a[3]) end
local function norm(a) local l = len(a) if l < 1e-6 then return {0, 0, 0} end return mul(a, 1 / l) end
local function cross(a, b) return {a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1]} end
local function lerp(a, b, t) return add(a, mul(sub(b, a), t)) end
local function clamp(x, lo, hi) return x < lo and lo or (x > hi and hi or x) end
local UP = {0, 0, 1}
local clock = 0
local function exists(h) return h ~= nil and vise.native.handle_valid(h) and nat("ENTITY::DOES_ENTITY_EXIST", "h->b", h) == true end
local function v3(x, y, z) if x == nil or (x == 0 and y == 0 and z == 0) then return nil end return {x, y, z} end
local function coords(h) return v3(nat("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true)) end
local function tag_at(h, tag) return v3(nat("PED::GET_PED_BONE_COORDS", "h,i32,v3->v3", h, tag, 0, 0, 0)) end
local function to_local(h, p)
	local x, y, z = nat("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS", "h,v3->v3", h, p[1], p[2], p[3])
	if x ~= nil then return {x, y, z} end
end
local function collide(h, on) nat("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", h, on, on, false) end
local function attach(e, owner, off, rot)
	nat("ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", e, owner, -1, off[1], off[2], off[3],
		rot[1], rot[2], rot[3], false, false, false, false, 2)
end
local function velocity(h, v) nat("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", h, v[1], v[2], v[3]) end
local function push(h, f)
	nat("ENTITY::APPLY_FORCE_TO_ENTITY_CENTER_OF_MASS", "h,i32,v3,u64,b,b,b->", h, 1, f[1], f[2], f[3], 0, false, true, false)
end
local function kill(h, by) nat("ENTITY::SET_ENTITY_HEALTH", "h,i32,h,b,b->", h, 0, by or h, false, false) end
local function snd(name, vol, at) if Carry.sound then pcall(Carry.sound, name, vol, at) end end
local function fx(asset, effect, p, scale) if Carry.fx then pcall(Carry.fx.once, asset, effect, p, scale) end end
local function pick(t) return t[math.random(#t)] end
local function play(ent, clip, opts)
	opts.auto_request = true
	pcall(vise.anim.play, ent, clip[1], clip[2], opts)
end
local function playing(ent, clip)
	local ok, r = pcall(vise.anim.is_playing, ent, clip[1], clip[2])
	return ok and r == true
end
local function stop(ent, clip) pcall(vise.anim.stop, ent, clip[1], clip[2], 0.2) end
local function foot_over()
	if Carry.foot and exists(Carry.foot.owner) then stop(Carry.foot.owner, CLIPS.throw_foot) end
	Carry.foot = nil
end
local function flying(owner)
	if Carry.flying ~= nil then return Carry.flying end
	return (nat("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND", "h,b->f32", owner, true) or 0) > 1.6
end
local dmin, dmax = buffer.create(32), buffer.create(32)
local function floor_depth(e)
	local m = nat("ENTITY::GET_ENTITY_MODEL", "h->u32", e)
	if m then
		buffer.fill(dmin, 0, 0) buffer.fill(dmax, 0, 0)
		nat("MISC::GET_MODEL_DIMENSIONS", "u32,buf,buf->", m, dmin, dmax)
		for _, st in ipairs({8, 4}) do
			local lo, hi = buffer.readf32(dmin, 2 * st), buffer.readf32(dmax, 2 * st)
			local w = buffer.readf32(dmax, 0) - buffer.readf32(dmin, 0)
			if lo < -0.2 and lo > -3 and hi > 0.2 and hi < 6 and w > 0.8 and w < 6 then return -lo end
		end
	end
	return 0.75
end
local function lift_target(H)
	local o = H.owner
	local r, l = tag_at(o, R_HAND), tag_at(o, L_HAND)
	local mid
	if r and l then mid = mul(add(r, l), 0.5)
	else
		local hd = tag_at(o, HEAD)
		mid = hd and add(hd, {0, 0, 0.3})
	end
	if not mid then return nil end
	local lm, lu = to_local(o, mid), to_local(o, add(mid, UP))
	if not lm then return nil end
	local up = UP
	if lu then
		local d = sub(lu, lm)
		if len(d) > 0.5 then up = norm(d) end
	end
	local off = add(lm, mul(up, H.depth + 0.08))
	local p, r = nat("ENTITY::GET_ENTITY_ROTATION", "h,i32->v3", o, 2)
	return off, {-(p or 0), -(r or 0), 0}
end
local function hold_car(H, dt)
	local off, rot = lift_target(H)
	if not off then return end
	local k = min(1, dt * (H.age < 0.4 and 6 or 14))
	H.off = lerp(H.off, off, k)
	H.rot = rot
	if not H.sent or len(sub(H.off, H.sent)) > 0.01 or len(sub(H.rot, H.sent_rot)) > 0.005 then
		attach(H.e, H.owner, H.off, H.rot)
		H.sent, H.sent_rot = H.off, H.rot
	end
end
local function arms(H) return H.gentle and CLIPS.carry or H.ped and CLIPS.hold or CLIPS.lift end
local function keep_clips(H)
	if clock < (H.next_check or 0) then return end
	H.next_check = clock + 0.2
	if H.ped and not H.act and (H.posed or not H.body) then
		local vic = H.body and CLIPS.limp or H.gentle and (Carry.tackling and CLIPS.flycarried or CLIPS.carried) or Carry.dragging and CLIPS.dragged or Carry.tackling and not H.swing and CLIPS.tackled or CLIPS.held
		if H.vic ~= vic or not playing(H.e, vic) then
			play(H.e, vic, {loop = true, blend_in = 0.15, rate = LOOP})
			H.vic = vic
		end
	end
	local mine = arms(H)
	if not flying(H.owner) and not H.swing and not H.act and not playing(H.owner, mine) then
		play(H.owner, mine, {loop = true, blend_in = 0.2, rate = LOOP, upper_body = true, secondary = true})
	end
end
local function stop_clips(H)
	if not flying(H.owner) then stop(H.owner, arms(H)) end
	if H.vic and exists(H.e) then stop(H.e, H.vic) end
end
local function grip(o, hand, out)
	local h, i, p = tag_at(o, hand), tag_at(o, KNUCKLES[hand][1]), tag_at(o, KNUCKLES[hand][2])
	if not (h and i and p) then return nil end
	local a, b = sub(i, h), sub(p, h)
	if min(len(a), len(b)) < 0.04 or max(len(a), len(b)) > 0.2 then return nil end
	return add(add(h, mul(add(a, b), 0.467)), mul(norm(cross(a, b)), hand == R_HAND and out or -out))
end
local function palm(o, hand, out)
	local p = grip(o, hand, out)
	return p and to_local(o, p)
end
local function hang(e, bone, at, pitch, body)
	local guess = {0, -0.04, bone == HEAD and 0.64 or 0.55}
	if pitch ~= 0 and not body then guess = {0, -0.41, 0.27} end
	local p = tag_at(e, bone)
	local l = p and to_local(e, p)
	if not l or len(sub(l, guess)) > 0.3 then l = guess end
	local a = pitch * math.pi / Carry.half_turn
	local c, s = math.cos(a), math.sin(a)
	return {at[1] + l[1], at[2] + c * l[2] - s * l[3], at[3] - s * l[2] - c * l[3]}
end
local function hold_ped(H)
	local off, turn, pitch = nil, Carry.half_turn, 0
	if H.gentle then
		local a = Carry.tackling and FLY_ARMS or ARMS
		off, pitch, turn = a[1], a[2] * Carry.half_turn, a[3] * Carry.half_turn
	elseif H.act and H.act.name == "snap" then
		local r, l = palm(H.owner, R_HAND, 0), palm(H.owner, L_HAND, 0)
		off = r and l and len(sub(r, l)) < 0.3 and hang(H.e, HEAD, lerp(r, l, 0.5), 0) or H.sent
	elseif Carry.dragging and not H.act and not H.body then
		off, pitch = DRAG, Carry.half_turn / 4
	elseif Carry.tackling and not H.swing or H.act then
		pitch = H.body and Carry.half_turn * (Carry.dragging and 0.4 or 0.22) or -Carry.half_turn / 6
		local p = palm(H.owner, L_HAND, GRIP)
		off = hang(H.e, NECK, p and len(sub(p, UNDER)) < 0.4 and p or UNDER, pitch, H.body)
	else
		off = hang(H.e, NECK, H.age > 0.3 and palm(H.owner, R_HAND, GRIP) or HOLD, 0)
	end
	if H.swing then
		local lead = H.hand and sub(off, H.hand) or {0, 0, 0}
		H.hand = off
		off = add(off, mul(lead, min(1, 0.25 / max(len(lead), 0.01))))
	end
	if not H.sent or H.age < 0.3 or H.turn ~= turn or len(sub(off, H.sent)) > 0.004 or abs(pitch - H.pitch) > Carry.half_turn / 180 then
		local same = H.sent and H.turn == turn
		local slip = same and H.slip or {0, 0, 0}
		if same and not (H.swing and clock > H.swing.t0 + 0.05) and len(sub(off, sub(H.sent, slip))) > 0.1 then slip = sub(H.sent, off) end
		H.slip = mul(slip, 0.65)
		local at = add(off, H.slip)
		H.pitch = same and H.pitch + (pitch - H.pitch) * 0.35 or pitch
		attach(H.e, H.owner, at, {H.pitch, 0, turn})
		H.sent, H.turn = at, turn
	end
end
local FEET = {Carry.bone_tag("SKEL_L_Foot"), Carry.bone_tag("SKEL_R_Foot")}
local function check_body(H)
	if H.said or H.age < (H.cleared or 0) + 0.6 or H.swing then return end
	local limp = nat("PED::IS_PED_RAGDOLL", "h->b", H.e) == true
	local shown, on = playing(H.e, CLIPS.limp), nat("ENTITY::IS_ENTITY_ATTACHED", "h->b", H.e) ~= false
	local neck, foot = tag_at(H.e, NECK), tag_at(H.e, FEET[1]) or tag_at(H.e, FEET[2])
	local text = string.format("ragdoll %s, attached %s, limp pose %s, feet %.2f m below his neck", tostring(limp), tostring(on), tostring(shown), neck and foot and neck[3] - foot[3] or 0)
	if not limp and on and shown then
		H.said = true
		return vise.log("superman: the body hangs in the hand: " .. text)
	end
	if not limp and not H.cleared then
		H.cleared = H.age
		return nat("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", H.e, false, true)
	end
	vise.log("superman: the body can't be posed, it is pulled along: " .. text)
	H.posed, H.vic = nil, nil
	stop(H.e, CLIPS.limp)
	nat("ENTITY::DETACH_ENTITY", "h,b,b->", H.e, true, true)
	collide(H.e, true)
	nat("PED::SET_PED_CAN_RAGDOLL", "h,b->", H.e, true)
end
local function drop_body(e)
	nat("ENTITY::DETACH_ENTITY", "h,b,b->", e, true, true)
	collide(e, true)
	nat("PED::SET_PED_CAN_RAGDOLL", "h,b->", e, true)
	local function look(left)
		if not exists(e) or (Carry.held and Carry.held.e == e) then return end
		if nat("PED::IS_PED_RAGDOLL", "h->b", e) == true then return end
		if left == 0 then return vise.log("superman: the body he let go is no ragdoll") end
		if left == 2 then kill(e) else push(e, {0, 0, -1}) end
		vise.timer.after(150, function() look(left - 1) end)
	end
	vise.timer.after(80, function() look(3) end)
end
local function hold_body(H, dt)
	local hand = Carry.tackling and not H.swing and L_HAND or R_HAND
	local to, at = grip(H.owner, hand, GRIP) or tag_at(H.owner, hand), tag_at(H.e, NECK) or coords(H.e)
	if not to then
		local me, x, y = coords(H.owner), nat("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", H.owner)
		to = me and add(me, {(x or 0) * 0.6, (y or 0) * 0.6, 0.4})
	end
	if not (to and at) then return end
	nat("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", H.e, H.owner, true)
	local way = H.to and mul(sub(to, H.to), 1 / dt) or {0, 0, 0}
	if len(way) > 600 then way = {0, 0, 0} end
	H.to = to
	local d = sub(to, at)
	local far = len(d)
	H.lost = far > 25 and (H.lost or 0) + dt or 0
	if H.lost > 1.5 then vise.log(string.format("superman: the body stays behind, %.0f m", far)) return Carry.release() end
	local hips = tag_at(H.e, PELVIS)
	local up = hips and norm(sub(at, hips))
	if up and len(up) > 0.5 then
		local turn = cross(up, UP)
		if up[3] < 0 then turn = len(turn) > 0.05 and norm(turn) or {1, 0, 0} end
		nat("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", "h,v3->", H.e, turn[1] * 7, turn[2] * 7, turn[3] * 7)
	end
	if far > 0.5 and Carry.wake and H.age > (H.woken or -1) + 0.25 then H.woken = H.age Carry.wake(H.e) end
	velocity(H.e, add(way, mul(d, min(12, 0.8 / dt, 30 / max(far, 0.01)))))
	if not H.said and H.age > 1 then
		H.said = true
		vise.log(string.format("superman: the body hangs %.2f m from his hand, upright %.2f, ragdoll %s", far, up and up[3] or 0, tostring(nat("PED::IS_PED_RAGDOLL", "h->b", H.e))))
	end
end
function Carry.take(target, is_ped)
	nat("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", target, true, true)
	Carry.loose(target)
	nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", target, false)
	if is_ped then
		nat("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", target, false, true)
		nat("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", target, true)
		nat("PED::SET_PED_CAN_RAGDOLL", "h,b->", target, false)
	end
	collide(target, false)
end
function Carry.give(target, is_ped)
	if not exists(target) then return end
	nat("ENTITY::DETACH_ENTITY", "h,b,b->", target, true, true)
	nat("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", buffer.fromstring(target))
	collide(target, true)
	if is_ped then
		nat("PED::SET_PED_CAN_RAGDOLL", "h,b->", target, true)
		nat("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", target, false)
		nat("TASK::CLEAR_PED_TASKS", "h->", target)
	end
end
Carry.attach = attach
function Carry.posable(target)
	return nat("PED::IS_PED_DEAD_OR_DYING", "h,b->b", target, true) ~= true and nat("PED::IS_PED_HUMAN", "h->b", target) ~= false
end
function Carry.grab(ped, target, gentle)
	if Carry.held or not exists(ped) or not exists(target) or target == ped then return false end
	local is_ped = nat("ENTITY::IS_ENTITY_A_PED", "h->b", target) == true
	if not is_ped and nat("ENTITY::IS_ENTITY_A_VEHICLE", "h->b", target) ~= true then return false end
	local body = is_ped and nat("PED::IS_PED_DEAD_OR_DYING", "h,b->b", target, true) == true or nil
	if is_ped and nat("PED::IS_PED_HUMAN", "h->b", target) == false then return false end
	local H = {body = body, e = target, ped = is_ped, gentle = is_ped and not body and gentle or nil, owner = ped, t0 = clock, age = 0}
	for i = #Carry.thrown, 1, -1 do if Carry.thrown[i].e == target then table.remove(Carry.thrown, i) end end
	if body then
		H.posed = true
		nat("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", target, true, true)
		Carry.loose(target)
		nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", target, false)
		nat("PED::SET_PED_CAN_RAGDOLL", "h,b->", target, false)
		collide(target, false)
	else Carry.take(target, is_ped) end
	if is_ped then
		hold_ped(H)
		snd("pickup_ped_weapon1", 1)
	else
		H.depth = floor_depth(target)
		local at = coords(target)
		H.off = (at and to_local(ped, at)) or {0, 0.5, 0}
		H.rot = {0, 0, 0}
		attach(target, ped, H.off, H.rot)
		H.sent, H.sent_rot = H.off, H.rot
		snd(pick({"pickup_ped_weapon1", "basic_move_sound_short_1"}), 1)
	end
	Carry.held = H
	keep_clips(H)
	return true
end
function Carry.release()
	local H = Carry.held
	if not (H and H.swing and clock >= H.swing.at) then foot_over() end
	if not H then return nil end
	Carry.held = nil
	stop_clips(H)
	if not exists(H.e) then return nil end
	if H.posed then drop_body(H.e) end
	if H.body then nat("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", buffer.fromstring(H.e))
	else Carry.give(H.e, H.ped) end
	return H
end
function Carry.toss(dir, speed)
	local H = Carry.release()
	if not H then return end
	local v = add(mul(dir, speed), {0, 0, 2})
	velocity(H.e, v)
	vise.timer.after(40, function() if exists(H.e) then velocity(H.e, v) end end)
end
function Carry.set_down()
	local H = Carry.held
	if not (H and H.gentle) then return false end
	local up = nat("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND", "h,b->f32", H.owner, true) or 0
	if up > 3 then return false end
	local at = coords(H.owner)
	local fx, fy = nat("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", H.owner)
	local _, _, yaw = nat("ENTITY::GET_ENTITY_ROTATION", "h,i32->v3", H.owner, 2)
	Carry.release()
	if at and exists(H.e) then
		nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", H.e, at[1] + (fx or 0) * 0.6, at[2] + (fy or 0) * 0.6, at[3] - up + 1.0, false, false, false, 0.0)
		nat("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", H.e, 0, 0, yaw or 0, 2, true)
	end
	return true
end
function Carry.move() return clock < (Carry.move_until or 0) and Carry.move_name or nil end
local function show(name, secs) Carry.move_name, Carry.move_until = name, clock + secs end
function Carry.strike(dir, base_vel)
	local H = Carry.held
	if not (H and H.ped and exists(H.e)) then return false end
	if H.act or H.swing then return true end
	if H.body then return Carry.throw(dir, base_vel) end
	if H.gentle then
		stop_clips(H)
		H.gentle = nil
		return Carry.throw(dir, base_vel)
	end
	local name = "snap"
	if Carry.tackling then
		H.jabs = (H.jabs or 0) + 1
		name = H.jabs % 2 == 1 and "jab1" or "jab2"
	end
	local a = ACTS[name]
	H.act = {name = name, t0 = clock, hit = clock + a.hit, over = clock + a.secs, dir = dir, vel = base_vel}
	H.vic = CLIPS[a.vic]
	play(H.e, H.vic, {blend_in = 0.1, hold_last_frame = true})
	if not flying(H.owner) then play(H.owner, CLIPS[name], {blend_in = 0.12, blend_out = 0.25, upper_body = true, secondary = true}) end
	show(name, a.secs)
	return true
end
local send
function Carry.throw(dir, base_vel)
	local H = Carry.held
	if not H or H.swing or H.act or not exists(H.e) then return false end
	if H.gentle then return Carry.set_down() end
	if not H.ped then return send(dir, base_vel) end
	H.swing = {at = clock + RELEASE, t0 = clock, dir = dir, vel = base_vel}
	show("throw", SWING)
	if not flying(H.owner) then
		local still = (nat("ENTITY::GET_ENTITY_SPEED", "h->f32", H.owner) or 0) < 1
		if still then stop(H.owner, CLIPS.hold) end
		H.swing.turn = still and abs(dir[1]) + abs(dir[2]) > 0.1
		play(H.owner, CLIPS.throw_foot, {blend_in = 0.1, blend_out = 0.25, upper_body = not still, secondary = not still})
		Carry.foot = {owner = H.owner, over = clock + SWING}
	end
	return true
end
local function face(H, dt)
	local _, _, z = nat("ENTITY::GET_ENTITY_ROTATION", "h,i32->v3", H.owner, 2)
	if not z then return end
	local half = Carry.half_turn
	local by = (math.atan2(-H.swing.dir[1], H.swing.dir[2]) / math.pi * half - z + half) % (2 * half) - half
	nat("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", H.owner, 0, 0, z + by * min(1, dt * 12), 2, true)
end
local function fling(e, v, dir, lift)
	velocity(e, v)
	local across = norm(cross(dir, UP))
	if len(across) < 0.5 then across = {1, 0, 0} end
	local spin = lift and mul(across, -0.4 - 0.3 * lift) or add(mul(across, -(4 + math.random() * 3)), mul(dir, (math.random() - 0.5) * 4))
	nat("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", "h,v3->", e, spin[1], spin[2], spin[3])
	if not lift then push(e, mul(dir, Carry.cfg.car_force)) end
end
function Carry.launch(e, owner, dir, speed, landed, quiet, lift)
	local x, y, z = nat("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", e, -1)
	for i, t in ipairs(Carry.thrown) do
		if t.e == e then
			if not t.landed then return end
			table.remove(Carry.thrown, i)
			x = nil
			break
		end
	end
	local v = add(lift and {dir[1] * speed, dir[2] * speed, lift} or add(mul(dir, speed), {0, 0, 5 + speed * 0.12}), x and {x, y, z} or {0, 0, 0})
	Carry.loose(e)
	nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, false)
	fling(e, v, dir, lift)
	table.insert(Carry.thrown, {e = e, ped = false, owner = owner, t0 = clock, v = v, dir = dir, peak = 0, fuse = not landed and clock + 1.2 or nil, landed = landed, quiet = quiet})
end
send = function(dir, base_vel, speed)
	local H = Carry.release()
	if not H or not exists(H.e) then return false end
	local cfg = Carry.cfg
	dir = norm(dir)
	if len(dir) < 0.5 then dir = {0, 1, 0} end
	local v = add(add(mul(dir, speed or cfg.throw_speed), {0, 0, 3}), base_vel or {0, 0, 0})
	if H.ped then
		if not H.body then kill(H.e, H.owner) end
		velocity(H.e, v)
		push(H.e, mul(dir, cfg.punch_force))
	else
		fling(H.e, v, dir)
	end
	table.insert(Carry.thrown, {e = H.e, ped = H.ped, owner = H.owner, t0 = clock, v = v, dir = dir, peak = 0, again = H.posed and 0.35 or 0.1})
	return true
end
function Carry.fling(dir, speed) return Carry.held ~= nil and send(dir, nil, speed) end
local function impact(t)
	local at = coords(t.e)
	if not at then return end
	local cfg = Carry.cfg
	if t.ped then
		kill(t.e, t.owner)
		push(t.e, mul(t.dir, cfg.punch_force * 0.5))
		fx("core", "debris_dust", at, 0.8)
		snd(pick({"bPunch_1", "bPunch_2", "hPunch_1"}), 1, at)
		return
	end
	if t.landed then
		fx("core", "col_bang_metal", at, 1.4)
		fx("core", "debris_dust", at, 1.2)
		snd(pick({"bPunch_1", "bPunch_2"}), 1, at)
		return t.landed()
	end
	snd("pickup_smash_explode", 1, at)
	fx("exp_core", "mtl_exp_concrete", at, 1.6)
	fx("core", "debris_dust", at, 1.8)
	fx("exp_core", "sp_interaction_ground_dust_med", at, 1.5)
	if cfg.destruction then
		local me = coords(t.owner)
		if cfg.invincible or not me or len(sub(at, me)) > 7 then
			nat("FIRE::ADD_EXPLOSION", "v3,i32,f32,b,b,f32->", at[1], at[2], at[3], cfg.explosion, 1.0, true, false, t.quiet and 0 or 1.0)
		end
		nat("VEHICLE::EXPLODE_VEHICLE", "h,b,b,h->", t.e, true, false, t.owner)
	end
end
function Carry.tick(dt)
	dt = clamp(dt or 0.016, 0.001, 0.1)
	clock += dt
	if Carry.foot and clock >= Carry.foot.over then foot_over() end
	local H = Carry.held
	if H then
		if not exists(H.e) or not exists(H.owner) then
			Carry.held = nil
			vise.log(string.format("superman: the one he held is gone after %.2f s", clock - H.t0))
			if exists(H.owner) then stop_clips(H) end
		else
			H.age = clock - H.t0
			if H.swing and H.swing.turn and not flying(H.owner) then face(H, dt) end
			if H.posed then check_body(H) end
			if H.body and not H.posed then hold_body(H, dt) elseif H.ped then hold_ped(H) else hold_car(H, dt) end
			if not Carry.held then return end
			keep_clips(H)
			if H.swing and clock >= H.swing.at then send(H.swing.dir, H.swing.vel) end
			local a = H.act
			if a and not a.landed and clock >= a.hit then
				a.landed = true
				local at = tag_at(H.e, HEAD) or coords(H.e)
				local finish = a.name == "snap" or H.jabs >= 3
				snd(a.name == "snap" and "necksnap2" or pick({"hPunch_1", "hPunch_2"}), 1, at)
				if Carry.on_strike then pcall(Carry.on_strike, at, finish) end
				if a.name == "snap" then
					Carry.release()
					kill(H.e, H.owner)
				elseif finish then
					send(a.dir, a.vel)
				end
			elseif a and clock >= a.over then
				H.act = nil
			end
		end
	end
	for i = #Carry.thrown, 1, -1 do
		local t = Carry.thrown[i]
		local age = clock - t.t0
		if not exists(t.e) or age > 6 then
			table.remove(Carry.thrown, i)
		else
			if age < (t.again or 0.1) then velocity(t.e, t.v) end
			if age < 0.4 and exists(t.owner) then nat("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", t.e, t.owner, true) end
			local spd = nat("ENTITY::GET_ENTITY_SPEED", "h->f32", t.e) or 0
			t.peak = max(t.peak, spd)
			if (age > 0.15 and t.peak > 8 and spd < t.peak * 0.45) or (t.fuse and clock >= t.fuse) then
				table.remove(Carry.thrown, i)
				impact(t)
			end
		end
	end
end
return Carry
