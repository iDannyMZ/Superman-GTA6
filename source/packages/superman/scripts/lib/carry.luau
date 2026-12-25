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
	hold = {"superman_hold2", "superman_hold2"}, held = {"superman_held", "superman_held"},
	lift = {"superman_holdup", "superman_holdup"}, throw = {"superman_throw2", "superman_throw2"},
	throw_foot = {"superman_throw_foot2", "superman_throw_foot2"},
	throw_car = {"superman_heave", "superman_heave"}, throw_car_foot = {"superman_heave_foot", "superman_heave_foot"},
}
Carry.CLIPS = CLIPS
for _, n in ipairs({"dragged", "tackled", "snap", "snapped", "jab1", "jabbed1", "jab2", "jabbed2", "limp",
	"carry", "carried", "flycarried", "grablasered",
	}) do CLIPS[n] = {"superman_" .. n, "superman_" .. n} end
local ACTS = {
	snap = {vic = "snapped", hit = 0.82, secs = 1.35},
	jab1 = {vic = "jabbed1", hit = 0.38, secs = 1.0}, jab2 = {vic = "jabbed2", hit = 0.37, secs = 1.0},
}
local LOOP = 0.96
local RELEASE, SWING = 0.50, 1.30
local GRIP, HOLD, UNDER = 0.09, {0.12, 0.67, 0.54}, {0, 1.05, 0.05}
local DRAG, DRAG_NECK, DRAG_TIP = {-0.04, 0.38, -0.69}, {-0.16, -0.25, 0.48}, 62 / 180
local ARMS, FLY_ARMS = {{0, 0.40, 0.06}, 0, 0.14}, {{-0.02, 0.67, -0.22}, -0.045, 0.016}
Carry.dragging = false
Carry.tackling = false
Carry.lasered = false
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
	if Carry.foot and exists(Carry.foot.owner) then stop(Carry.foot.owner, Carry.foot.clip) end
	Carry.foot = nil
end
local function flying(owner)
	if Carry.flying ~= nil then return Carry.flying end
	return (nat("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND", "h,b->f32", owner, true) or 0) > 1.6
end
Carry.size = nil
local function floor_depth(e) return Carry.size and -Carry.size(e)[1][3] or 0.75 end
Carry.cast = nil
local function clearance(e, depth)
	if not Carry.cast then return 0 end
	local least
	for _, x in ipairs({-0.34, 0.34}) do
		local a, b = v3(nat("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", e, x, 0, 0.03 - depth)), v3(nat("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", e, x, 0, 0.4))
		local p, _, who = nil, nil, nil
		if a and b then p, _, who = Carry.cast(a, b) end
		local l = p and who == e and to_local(e, p)
		if l then least = min(least or math.huge, l[3] + depth) end
	end
	return clamp(least or 0.2, 0, 3)
end
Carry.aim, Carry.view = nil, nil
Carry.leans = false
local SEEN, FADE = 70, 500
Carry.riders = nil
local function alpha(e, a) nat("ENTITY::SET_ENTITY_ALPHA", "h,i32,b->", e, a, false) end
local function see_through(H, dt)
	if H.age < 0.2 then return end
	H.seen = max(SEEN, (H.seen or 255) - FADE * dt)
	local a = math.floor(H.seen)
	local new = a ~= (H.alpha or 255)
	if new then H.alpha = a alpha(H.e, a) end
	if not new and clock < (H.look_t or 0) then return end
	H.look_t, H.inside = clock + 0.5, H.inside or {}
	local now = {}
	for _, p in ipairs(Carry.riders and Carry.riders(H.e) or {}) do now[p] = true if H.inside[p] ~= a then H.inside[p] = a alpha(p, a) end end
	for p in pairs(H.inside) do if not now[p] then H.inside[p] = nil if exists(p) then nat("ENTITY::RESET_ENTITY_ALPHA", "h->", p) end end end
end
local function solid(H)
	if H.alpha and exists(H.e) then nat("ENTITY::RESET_ENTITY_ALPHA", "h->", H.e) end
	for p in pairs(H.inside or {}) do if exists(p) then nat("ENTITY::RESET_ENTITY_ALPHA", "h->", p) end end
	H.alpha, H.inside = nil, nil
end
local function lift_target(H)
	local o = H.owner
	local r, l = tag_at(o, R_HAND), tag_at(o, L_HAND)
	local mid
	local hd = tag_at(o, HEAD)
	if r and l and (H.swing or flying(o) or not hd or min(r[3], l[3]) > hd[3]) then mid = mul(add(r, l), 0.5)
	else mid = hd and add(hd, {0, 0, 0.3}) end
	if not mid then return nil end
	local lm, lu = to_local(o, mid), to_local(o, add(mid, UP))
	if not lm then return nil end
	if Carry.leans then return add(lm, {0, 0, H.depth}), {0, 0, 0} end
	local up = UP
	if lu then
		local d = sub(lu, lm)
		if len(d) > 0.5 then up = norm(d) end
	end
	local off = add(lm, mul(up, H.depth))
	local p, r = nat("ENTITY::GET_ENTITY_ROTATION", "h,i32->v3", o, 2)
	return off, {-(p or 0), -(r or 0), 0}
end
local function hold_car(H, dt)
	local off, rot = lift_target(H)
	if not off then return end
	local k = H.swing and 1 or min(1, dt * (H.age < 0.4 and 6 or 14))
	H.off = lerp(H.off, off, k)
	see_through(H, dt)
	H.rot = rot
	if not H.sent or len(sub(H.off, H.sent)) > 0.01 or len(sub(H.rot, H.sent_rot)) > 0.005 then
		attach(H.e, H.owner, H.off, H.rot)
		H.sent, H.sent_rot = H.off, H.rot
	end
end
local FACES = {[true] = {"face@face_human@gen_male@moods@base", "gm_panic_base_01", "gm_struggle_base_01", "gm_scared_base_01"},
	[false] = {"face@face_human@gen_female@moods@base", "gf_scared_base_01"}}
local function fear(H)
	if H.gentle or H.body or not H.ped then return end
	if H.male == nil then
		H.male = nat("PED::IS_PED_MALE", "h->b", H.e) ~= false
		pcall(vise.anim.request_dict, FACES[H.male][1])
	end
	local set = FACES[H.male]
	local ok, there = pcall(vise.anim.has_dict_loaded, set[1])
	if clock >= (H.face_t or 0) and ok and there == true then
		H.face_t, H.face = clock + 3.5, (H.face or 0) % (#set - 1) + 1
		nat("PED::PLAY_FACIAL_ANIM", "h,u32,u32->", H.e, vise.joaat(set[H.face + 1]), vise.joaat(set[1]))
	end
	if clock >= (H.scream_t or 0) then
		nat("AUDIO::PLAY_PAIN", "h,i32,f32,b,b->", H.e, H.scream_t and pick({3, 5, 7}) or 7, 0, false, false)
		H.scream_t = clock + 1.6 + math.random() * 1.2
	end
end
local function arms(H) return H.gentle and CLIPS.carry or H.ped and CLIPS.hold or CLIPS.lift end
local function keep_clips(H)
	if clock < (H.next_check or 0) then return end
	H.next_check = clock + 0.2
	if H.ped and not H.body and not H.act and not H.swing and nat("PED::IS_PED_DEAD_OR_DYING", "h,b->b", H.e, true) == true then
		if H.gentle and not flying(H.owner) then stop(H.owner, CLIPS.carry) end
		H.body, H.gentle = true, nil
		if Carry.dragging or Carry.tackling then H.pinned = true else Carry.let_loose(H) end
	end
	if H.ped and not H.act and (H.posed or H.pinned or not H.body) then
		local vic = H.body and not H.pinned and CLIPS.limp or H.gentle and (Carry.tackling and CLIPS.flycarried or CLIPS.carried) or Carry.dragging and CLIPS.dragged or Carry.tackling and not H.swing and (Carry.lasered and CLIPS.grablasered or CLIPS.tackled) or CLIPS.held
		if H.vic ~= vic then H.tries = 0 end
		if (H.tries or 0) < (H.body and not H.stiff and 3 or math.huge) and (H.vic ~= vic or not playing(H.e, vic)) then
			H.tries = (H.tries or 0) + 1
			play(H.e, vic, {loop = true, blend_in = 0.15, rate = vic == CLIPS.held and 1.35 or LOOP})
			H.vic = vic
		end
	end
	fear(H)
	local mine = arms(H)
	if H.gentle and not flying(H.owner) and not H.swing and not H.act and not playing(H.owner, mine) then
		play(H.owner, mine, {loop = true, blend_in = 0.2, rate = LOOP, upper_body = true, secondary = true, movable = true})
	end
end
local REACH, LIFT = {[4] = {0.13, 0.58, 0.52}}, {[3] = {-0.3, 0.12, 1.05}, [4] = {0.3, 0.12, 1.05}}
local function reach_out(H)
	if H.gentle or H.swing or H.act or flying(H.owner) then return end
	for arm, p in pairs(H.ped and REACH or LIFT) do
		nat("PED::SET_IK_TARGET", "h,i32,h,i32,v3,i32,i32,i32->", H.owner, arm, H.owner, -1, p[1], p[2], p[3], 0, 150, 200)
	end
	return true
end
Carry.reach_out = reach_out
local function stop_clips(H)
	if not flying(H.owner) then stop(H.owner, arms(H)) end
	if H.vic and exists(H.e) then stop(H.e, H.vic) end
end
local function grip(o, hand, out)
	local h, i, p = tag_at(o, hand), tag_at(o, KNUCKLES[hand][1]), tag_at(o, KNUCKLES[hand][2])
	if not (h and i and p) then return nil end
	local a, b = sub(i, h), sub(p, h)
	if min(len(a), len(b)) < 0.04 or max(len(a), len(b)) > 0.2 then return nil end
	local n = mul(norm(cross(a, b)), hand == R_HAND and out or -out)
	if out > 0 and not flying(o) and not (Carry.held and Carry.held.swing) then
		local side, on = {n[1], n[2], 0}, norm(add(a, b))
		if len(side) < out * 0.5 then side = mul({on[1], on[2], 0}, 0.6) end
		n = mul(norm(side), len(side) < out * 0.7 and out * 0.6 or out)
	end
	return add(add(h, mul(add(a, b), 0.467)), n)
end
local function palm(o, hand, out)
	local p = grip(o, hand, out)
	return p and to_local(o, p)
end
local function hang(e, bone, at, pitch, known)
	local guess = {0, -0.04, bone == HEAD and 0.64 or 0.55}
	if pitch ~= 0 then guess = known or {0, -0.41, 0.27} end
	local p = tag_at(e, bone)
	local l = p and to_local(e, p)
	if not l or len(sub(l, guess)) > 0.3 then l = guess end
	local a = pitch * math.pi / Carry.half_turn
	local c, s = math.cos(a), math.sin(a)
	return {at[1] + l[1], at[2] + c * l[2] - s * l[3], at[3] - s * l[2] - c * l[3]}
end
local function hold_ped(H)
	nat("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", H.e, H.owner, true)
	if clock >= (H.next_off or 0) then H.next_off = clock + 0.2 collide(H.e, false) end
	local off, turn, pitch = nil, Carry.half_turn, 0
	if H.gentle then
		local a = Carry.tackling and FLY_ARMS or ARMS
		off, pitch, turn = a[1], a[2] * Carry.half_turn, a[3] * Carry.half_turn
	elseif H.act and H.act.name == "snap" then
		local r, l = palm(H.owner, R_HAND, 0), palm(H.owner, L_HAND, 0)
		off = r and l and len(sub(r, l)) < 0.3 and hang(H.e, HEAD, lerp(r, l, 0.5), 0) or H.sent
	elseif Carry.dragging and not H.act then
		pitch = Carry.half_turn * DRAG_TIP
		local p = palm(H.owner, R_HAND, GRIP)
		off = hang(H.e, NECK, p and len(sub(p, DRAG)) < 0.35 and p or DRAG, pitch, DRAG_NECK)
	elseif Carry.tackling and not H.swing or H.act then
		pitch = -Carry.half_turn / 6
		local p = palm(H.owner, L_HAND, GRIP)
		off = hang(H.e, NECK, p and len(sub(p, UNDER)) < 0.4 and p or UNDER, pitch)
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
local SPINE, R_ARM, L_ARM = Carry.bone_tag("SKEL_Spine2"), Carry.bone_tag("SKEL_R_UpperArm"), Carry.bone_tag("SKEL_L_UpperArm")
function Carry.lies(neck, hips, right, left)
	local up = norm(sub(neck, hips))
	local side = right and left and sub(right, left) or {1, 0, 0}
	side = norm(sub(side, mul(up, side[1] * up[1] + side[2] * up[2] + side[3] * up[3])))
	if len(up) < 0.5 or len(side) < 0.5 then return {{1, 0, 0}, {0, 1, 0}, {0, 0, 1}} end
	return {side, cross(up, side), up}
end
function Carry.upright(lies, neck, pitch)
	local c, s = math.cos(pitch), math.sin(pitch)
	local goal = {{-1, 0, 0}, {0, -c, s}, {0, s, c}}
	local m, at = {}, {}
	for i = 1, 3 do
		m[i] = {}
		for j = 1, 3 do m[i][j] = goal[i][1] * lies[1][j] + goal[i][2] * lies[2][j] + goal[i][3] * lies[3][j] end
		at[i] = m[i][1] * neck[1] + m[i][2] * neck[2] + m[i][3] * neck[3]
	end
	return {math.asin(clamp(m[3][2], -1, 1)), math.atan2(-m[3][1], m[3][3]), math.atan2(-m[1][2], m[2][2])}, at
end
local function hang_body(H)
	local e, o, under = H.e, H.owner, Carry.tackling and not H.swing
	nat("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", e, o, true)
	if clock >= (H.next_off or 0) then H.next_off = clock + 0.2 collide(e, false) end
	if H.age < 1 or (nat("ENTITY::GET_ENTITY_SPEED", "h->f32", o) or 0) < 1 then
		local function part(tag) local p = tag_at(e, tag) return p and to_local(e, p) end
		local neck, hips = part(NECK), part(PELVIS)
		if neck and not (hips and len(sub(neck, hips)) > 0.25 and len(sub(neck, hips)) < 0.9) then hips = part(SPINE) end
		if neck and hips and len(neck) < 1.5 then H.neck, H.lies = neck, Carry.lies(neck, hips, part(R_ARM), part(L_ARM)) end
	end
	local want = under and math.pi * (Carry.dragging and 0.4 or 0.22) or 0
	H.lean = H.lean and H.lean + (want - H.lean) * 0.35 or want
	local place, reach = under and UNDER or HOLD, under and 0.4 or 0.35
	local p = (under or H.age > 0.3) and palm(o, under and L_HAND or R_HAND, GRIP)
	if p and (H.swing or len(sub(p, place)) < reach) then place = p end
	local rot, neck = Carry.upright(H.lies or Carry.lies({0, 0, 1}, {0, 0, 0}), H.neck or {0, -0.04, 0.55}, H.lean)
	if H.swing then
		local lead = H.hand and sub(place, H.hand) or {0, 0, 0}
		H.hand = place
		place = add(place, mul(lead, min(1, 0.25 / max(len(lead), 0.01))))
	end
	if H.under ~= nil and H.under ~= under then H.slip = sub(H.place, place) end
	H.under, H.slip = under, mul(H.slip or {0, 0, 0}, 0.65)
	H.place = add(place, H.slip)
	attach(e, o, sub(H.place, neck), mul(rot, Carry.half_turn / math.pi))
end
local function check_body(H)
	if H.said or H.age < 0.3 or H.swing then return end
	local limp = nat("PED::IS_PED_RAGDOLL", "h->b", H.e) == true
	local shown, on = playing(H.e, CLIPS.limp), nat("ENTITY::IS_ENTITY_ATTACHED", "h->b", H.e) ~= false
	local neck, hand = tag_at(H.e, NECK), grip(H.owner, R_HAND, GRIP)
	local text = string.format("ragdoll %s, attached %s, limp pose %s, neck %.2f m from the hand", tostring(limp), tostring(on), tostring(shown), neck and hand and len(sub(neck, hand)) or -1)
	if not limp and on then
		if H.age < 0.6 then return end
		H.said = true
		return vise.log("superman: the body hangs in the hand: " .. text)
	end
	vise.log("superman: the body stays a ragdoll, it is pulled along: " .. text)
	Carry.let_loose(H)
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
function Carry.limp(e) end
function Carry.headless(e) end
local function ghost(H, on)
	if H.ghost == on then return end
	H.ghost = on
	nat("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", H.e, not on, true, false)
end
local function let_loose(H)
	H.posed, H.vic = nil, nil
	stop(H.e, CLIPS.limp)
	nat("ENTITY::DETACH_ENTITY", "h,b,b->", H.e, true, true)
	H.ghost = nil
	ghost(H, flying(H.owner) and not (Carry.dragging or H.swing))
	nat("PED::SET_PED_CAN_RAGDOLL", "h,b->", H.e, true)
	H.asked, H.loose_t, H.lift_t, H.hung = 0, H.age, H.age, nil
	if H.stiff then H.stiff, H.stiff_t = nil, nil kill(H.e, H.owner) Carry.headless(H.e) end
end
local NECK_PART, CHEST_PART, HIPS_PART, NECK_KG, BODY_KG = 16, 15, 0, 16, 75
local function part_push(e, part, f, off)
	nat("ENTITY::APPLY_FORCE_TO_ENTITY", "h,i32,v3,v3,i32,b,b,b,b,b->", e, 1, f[1], f[2], f[3], off[1], off[2], off[3], part, false, false, false, false, false)
end
local function facing(H, at)
	local r, l, me = tag_at(H.e, R_ARM), tag_at(H.e, L_ARM), coords(H.owner)
	if not (r and l and me) then return end
	local ax, ay, wx, wy = -(r[2] - l[2]), r[1] - l[1], me[1] - at[1], me[2] - at[2]
	if ax * ax + ay * ay < 0.01 or wx * wx + wy * wy < 0.01 then return end
	return math.atan2(ax * wy - ay * wx, ax * wx + ay * wy), r, l
end
local function hold_body(H, dt)
	if not H.swing and nat("PED::IS_PED_RAGDOLL", "h->b", H.e) ~= true and H.age >= (H.ask_t or 0) and not (H.died and H.age - H.died < 0.6) then
		if H.asked >= 4 then
			H.posed = true
			nat("PED::SET_PED_CAN_RAGDOLL", "h,b->", H.e, false)
			collide(H.e, false)
			return vise.log("superman: the body stays stiff, it is hung by the neck")
		end
		H.asked, H.ask_t = H.asked + 1, H.age + 0.12
		Carry.limp(H.e, H.asked > 1)
		H.solid_t = H.age + 0.4
	end
	if H.age < (H.solid_t or 0) then H.ghost = nil end
	ghost(H, flying(H.owner) and not (Carry.dragging or H.swing))
	local hand = Carry.tackling and not Carry.dragging and not H.swing and L_HAND or R_HAND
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
	local off, r, l = facing(H, at)
	local own = H.at and mul(sub(at, H.at), 1 / dt) or way
	local spin = off and H.off and clamp(off - H.off, -0.5, 0.5) / dt or 0
	local swing = hips and H.hips and sub(mul(sub(hips, H.hips), 1 / dt), way) or {0, 0, 0}
	H.at, H.off, H.hips = at, off, hips
	local fast = len(way) > (H.hung and 12 or 9)
	local flat = up and len(up) > 0.5 and up[3] < 0.2
	if H.hung and (H.swing or fast or far > 0.45 or flat or nat("PED::IS_PED_RAGDOLL", "h->b", H.e) ~= true) then H.hung, H.lift_t = nil, H.age end
	local t = H.age - (H.lift_t or 0)
	if not H.hung and not H.swing and not fast and far < 0.2 and (t > 0.2 and up and up[3] > 0.8 and abs(off or 0) < 0.45 or t > 1 and not flat) then H.hung = true end
	if H.hung then
		local want = sub(add(way, mul(d, 8)), own)
		local f = add(mul(want, NECK_KG), {0, 0, BODY_KG * 9.8 * dt})
		if len(f) > 260 then f = mul(f, 260 / len(f)) end
		part_push(H.e, NECK_PART, f, {0, 0, 0})
		local calm = {-swing[1] * 1.5, -swing[2] * 1.5, swing[3] > 0 and -swing[3] * 1.5 or 0}
		if len(calm) > 25 then calm = mul(calm, 25 / len(calm)) end
		part_push(H.e, HIPS_PART, calm, {0, 0, 0})
		if off and abs(off) > 0.15 then
			local across = sub(r, l)
			local ahead = norm({-across[2], across[1], 0})
			local j = clamp((off * 3 + spin) * 0.6, -4, 4)
			local me = coords(H.e) or at
			part_push(H.e, CHEST_PART, mul(ahead, j), sub(r, me))
			part_push(H.e, CHEST_PART, mul(ahead, -j), sub(l, me))
		end
	else
		if up and len(up) > 0.5 and not H.pinned then
			local turn = cross(up, UP)
			if up[3] < 0 then turn = len(turn) > 0.05 and norm(turn) or {1, 0, 0} end
			turn = add(turn, {0, 0, up[3] > 0.3 and off and clamp(off, -1.5, 1.5) or 0})
			nat("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", "h,v3->", H.e, turn[1] * 7, turn[2] * 7, turn[3] * 7)
		end
		velocity(H.e, add(way, mul(d, min(12, 0.8 / dt, 30 / max(far, 0.01)))))
	end
	if far > 0.5 and Carry.wake and H.age > (H.woken or -1) + 0.25 then H.woken = H.age Carry.wake(H.e) end
	if not H.said and H.age - (H.loose_t or 0) > 1 then
		H.said = true
		vise.log(string.format("superman: the body hangs %.2f m from his hand, upright %.2f, by the neck alone %s, faces him within %.0f degrees, ragdoll %s", far, up and up[3] or 0, tostring(H.hung == true), math.deg(abs(off or 0)), tostring(nat("PED::IS_PED_RAGDOLL", "h->b", H.e))))
	end
end
Carry.let_loose = let_loose
local function drag_body(H, dt)
	if not H.pinned or H.pin_t == nil then
		H.pinned, H.pin_t, H.posed, H.hung = true, H.age, nil, nil
		nat("PED::SET_PED_CAN_RAGDOLL", "h,b->", H.e, false)
	end
	local limp = nat("PED::IS_PED_RAGDOLL", "h->b", H.e) == true
	if not H.pin_said and H.age - H.pin_t > 0.5 then
		H.pin_said = true
		vise.log((Carry.dragging and "superman: drags a body along the ground, " or "superman: flies on with the body, ") .. (limp and "limp, by the neck" or "fixed in the hand"))
	end
	if (limp or nat("PED::IS_PED_DEAD_OR_DYING", "h,b->b", H.e, true) == true) and Carry.tackling and not Carry.dragging and Carry.stiffen and (H.stiff or 0) < 12 and H.age >= (H.stiff_t or 0) then
		local fresh = H.stiff ~= nil or H.died ~= nil and H.age - H.died < 0.5
		H.stiff, H.stiff_t, H.vic, H.next_check, limp = (H.stiff or 0) + 1, H.age + (fresh and 0 or 0.15), nil, 0, false
		Carry.stiffen(H.e, fresh)
	end
	if H.stiff_t and H.age < H.stiff_t + 0.5 then H.next_off = 0 end
	if limp then return hold_body(H, dt) end
	H.sent = nil
	hold_ped(H)
end
function Carry.take(target, is_ped)
	nat("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", target, true, true)
	Carry.loose(target)
	nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", target, false)
	if is_ped then
		nat("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", target, true, true)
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
		nat("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", target, true, true)
		Carry.loose(target)
		nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", target, false)
		let_loose(H)
	elseif is_ped then Carry.take(target, true) end
	if is_ped then
		(body and hold_body or hold_ped)(H, 0.016)
		snd("pickup_ped_weapon1", 1)
	else
		H.depth = floor_depth(target)
		H.depth -= clearance(target, H.depth)
		Carry.take(target, false)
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
	if not H.ped then Carry.car_off = clock end
	solid(H)
	stop_clips(H)
	if not exists(H.e) then return nil end
	if H.stiff then let_loose(H) end
	if H.posed then drop_body(H.e) end
	if H.body then
		if H.ghost then ghost(H, false) end
		nat("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", buffer.fromstring(H.e))
	else Carry.give(H.e, H.ped) end
	return H
end
function Carry.under_car()
	local H = Carry.held
	return H ~= nil and not H.ped and H.swing ~= nil or clock - (Carry.car_off or -9) < 1
end
function Carry.shove_off(e, dir, speed, him)
	local v = add(mul(dir, speed), {0, 0, 2})
	Carry.limp(e)
	local function off()
		if not exists(e) then return end
		nat("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", e, him, true)
		velocity(e, v)
	end
	off()
	for _, ms in ipairs({40, 90}) do vise.timer.after(ms, off) end
end
function Carry.toss(dir, speed)
	local H = Carry.release()
	if H then Carry.shove_off(H.e, dir, speed, H.owner) end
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
	if not flying(H.owner) then play(H.owner, CLIPS[name], {blend_in = 0.12, blend_out = 0.25, upper_body = true, secondary = true, movable = true}) end
	show(name, a.secs)
	return true
end
local send
function Carry.throw(dir, base_vel)
	local H = Carry.held
	if not H or H.swing or H.act or not exists(H.e) then return false end
	if H.gentle then return Carry.set_down() end
	H.swing = {at = clock + RELEASE, t0 = clock, dir = dir, vel = base_vel}
	Carry.toward = dir
	show(H.ped and "throw" or "throw_car", SWING)
	if not flying(H.owner) then
		local still = not H.ped or (nat("ENTITY::GET_ENTITY_SPEED", "h->f32", H.owner) or 0) < 1
		if still then stop(H.owner, CLIPS.hold) end
		H.swing.turn = (still or not H.ped) and abs(dir[1]) + abs(dir[2]) > 0.1
		local clip = H.ped and CLIPS.throw_foot or CLIPS.throw_car_foot
		play(H.owner, clip, {blend_in = 0.1, blend_out = 0.25, upper_body = not still, secondary = not still, movable = not still})
		Carry.foot = {owner = H.owner, over = clock + SWING, clip = clip}
	end
	return true
end
function Carry.facing() return Carry.move() == "throw_car" and Carry.toward or nil end
local function follow_aim(H)
	local to, me = Carry.aim and Carry.aim(), coords(H.owner)
	if not (to and me) or len(sub(to, me)) < 1 then return end
	H.swing.to, H.swing.dir = to, norm(sub(to, me))
	Carry.toward = H.swing.dir
end
local function lob(from, to, speed)
	local way = sub(to, from)
	return add(mul(norm(way), speed), {0, 0, 4.9 * min(len(way) / speed, 2.5)})
end
local function face(H, dir, dt)
	local _, _, z = nat("ENTITY::GET_ENTITY_ROTATION", "h,i32->v3", H.owner, 2)
	if not z then return end
	local half = Carry.half_turn
	local by = (math.atan2(-dir[1], dir[2]) / math.pi * half - z + half) % (2 * half) - half
	if abs(by) < half / 360 then return end
	nat("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", H.owner, 0, 0, z + by * min(1, dt * 12), 2, true)
end
local function fling(e, v, dir, lift)
	velocity(e, v)
	local across = norm(cross(dir, UP))
	if len(across) < 0.5 then across = {1, 0, 0} end
	local spin = lift and mul(across, -0.4 - 0.3 * lift) or add(mul(across, -(4 + math.random() * 3)), mul(dir, (math.random() - 0.5) * 4))
	nat("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", "h,v3->", e, spin[1], spin[2], spin[3])
end
function Carry.launch(e, owner, dir, speed, landed, quiet, lift, exact)
	local x, y, z = nat("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", e, -1)
	if type(exact) == "table" then x, y, z = exact[1], exact[2], exact[3] end
	for i, t in ipairs(Carry.thrown) do
		if t.e == e then
			if not t.landed then t.quiet = t.quiet or quiet return end
			table.remove(Carry.thrown, i)
			x = nil
			break
		end
	end
	local v = add(lift and {dir[1] * speed, dir[2] * speed, lift} or add(mul(dir, speed), {0, 0, 3 + speed * 0.08}), x and {x, y, z} or {0, 0, 0})
	Carry.loose(e)
	nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, false)
	fling(e, v, dir, lift)
	if not lift and not exact then push(e, mul(dir, Carry.cfg.car_force)) end
	table.insert(Carry.thrown, {e = e, ped = false, owner = owner, t0 = clock, v = v, dir = dir, peak = 0, fuse = not landed and clock + 1.2 or nil, landed = landed, quiet = quiet})
end
function Carry.watch(e, owner, v, sweeps)
	for i = #Carry.thrown, 1, -1 do if Carry.thrown[i].e == e then table.remove(Carry.thrown, i) end end
	table.insert(Carry.thrown, {e = e, ped = true, owner = owner, t0 = clock, v = v, dir = norm(v), peak = 0, again = 0, at = coords(e), way = v, met = sweeps and {} or nil, punched = true})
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
		local to, from = H.swing and H.swing.to, coords(H.e)
		if to and from then
			dir = norm(sub(to, from))
			local b = base_vel or {0, 0, 0}
			v = lob(from, to, cfg.throw_speed + max(0, b[1] * dir[1] + b[2] * dir[2] + b[3] * dir[3]))
		end
		fling(H.e, v, dir)
	end
	table.insert(Carry.thrown, {e = H.e, ped = H.ped, owner = H.owner, t0 = clock, v = v, dir = dir, peak = 0, again = H.posed and 0.35 or 0.1, at = coords(H.e), way = v, met = {}})
	return true
end
function Carry.fling(dir, speed) return Carry.held ~= nil and send(dir, nil, speed) end
local function impact(t)
	local at = coords(t.e)
	if not at then return end
	local cfg = Carry.cfg
	if t.punched then return end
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
			nat("FIRE::ADD_EXPLOSION", "v3,i32,f32,b,b,f32->", at[1], at[2], at[3], cfg.explosion,
				t.quiet and me and len(sub(at, me)) < 9 and 0.05 or 1.0, true, false, t.quiet and 0 or 1.0)
		end
		nat("VEHICLE::EXPLODE_VEHICLE", "h,b,b,h->", t.e, true, false, t.owner)
	end
end
local function sweep(t, from, to)
	local spd, dir = len(t.way), norm(t.way)
	if spd < 8 then return end
	local long = len(sub(to, from)) + 0.6
	for e, k in pairs(Carry.around) do
		if e ~= t.e and e ~= t.owner and not t.met[e] and k.at and len(sub(k.at, to)) < 25 and exists(e) then
			local at = coords(e)
			local box = at and k.car and Carry.size and Carry.size(e)
			for i = 0, math.ceil(long / 0.6) do
				local p = add(from, mul(dir, math.min(i * 0.6, long)))
				local touch = at and len(sub(at, p)) < 1
				if box and len(sub(at, p)) < 14 then
					local x, y, z = nat("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS", "h,v3->v3", e, p[1], p[2], p[3])
					local lo, hi = box[1], box[2]
					touch = x and x > lo[1] - 0.6 and x < hi[1] + 0.6 and y > lo[2] - 0.6 and y < hi[2] + 0.6 and z > lo[3] - 0.6 and z < hi[3] + 0.6
				end
				if touch then
					t.met[e] = true
					Carry.met(e, k.car, dir, spd)
					break
				end
			end
		end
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
			solid(H)
			vise.log(string.format("superman: the one he held is gone after %.2f s", clock - H.t0))
			if exists(H.owner) then stop_clips(H) end
		else
			H.age = clock - H.t0
			if H.swing and not H.ped then follow_aim(H) end
			if H.swing and H.swing.turn and not flying(H.owner) then face(H, H.swing.dir, dt)
			elseif not (H.swing or H.ped) and Carry.view and not flying(H.owner) and (nat("ENTITY::GET_ENTITY_SPEED", "h->f32", H.owner) or 0) < 1 then
				face(H, select(2, Carry.view()), dt)
			end
			if H.posed then check_body(H) end
			if H.pinned and not ((Carry.dragging or Carry.tackling) and not H.swing) then H.pinned, H.pin_t, H.sent = nil, nil, nil let_loose(H) end
			if H.body and not H.swing and (Carry.dragging or Carry.tackling) then drag_body(H, dt)
			elseif H.body then (H.posed and hang_body or hold_body)(H, dt) elseif H.ped then hold_ped(H) else hold_car(H, dt) end
			if not Carry.held then return end
			keep_clips(H)
			reach_out(H)
			if H.swing and clock >= H.swing.at then send(H.swing.dir, H.swing.vel) end
			local a = H.act
			if a and not a.landed and clock >= a.hit then
				a.landed = true
				local at = tag_at(H.e, HEAD) or coords(H.e)
				local finish = a.name == "snap" or H.jabs >= 3
				snd(a.name == "snap" and "necksnap2" or pick({"hPunch_1", "hPunch_2"}), 1, at)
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
		if not exists(t.e) or age > (not t.ped and not t.landed and t.peak > 8 and 25 or t.ped and 12 or 6) then
			table.remove(Carry.thrown, i)
		else
			if age < (t.again or 0.1) then velocity(t.e, t.v) end
			if age < 0.4 and not t.punched and exists(t.owner) then nat("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", t.e, t.owner, true) end
			local at = t.ped and t.way and coords(t.e)
			if at then
				if Carry.struck and (t.breaks or 0) < 3 and clock >= (t.broke or 0) and len(t.way) >= 8 and Carry.struck(t.e, at, t.way, len(t.way) * dt + 0.8) then
					t.breaks, t.broke, t.again = (t.breaks or 0) + 1, clock + 0.3, 0
				end
				if t.met and Carry.met and Carry.around and t.at then sweep(t, t.at, at) end
				local x, y, z = nat("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", t.e, -1)
				t.at, t.way = at, x and {x, y, z} or t.way
			end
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
