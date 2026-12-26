--!nocheck
local Poses = require("@/poses")
local Fx = require("@/fx")
local Anchor = require("@/anchor")
local Combat = require("@/combat")
local Carry = require("@/carry")
local People = require("@/people")
local Solid = require("@/solid")
local Trail = require("@/firetrail")
local Cars = require("@/cars")
local FlightFx = require("@/flightfx")
local NibFx = require("@/nibfx")
local Bridge = require("@/bridge")
local Def = require("@/menudef")
local GameMenu = require("@/gamemenu")
local Moves = require("@/moves")
local Driver = require("@/driver")
local function colour_index(c) if c[3] > c[1] + 30 then return 2 elseif c[2] < 235 then return 1 end return 0 end
local FX_ASSETS = {"anm_csc_ysr"}
local function ground_fx(at, size, wet)
	local g = {at[1], at[2], at[3] - 0.95}
	if wet then
		Fx.once("veh_core", "veh_splash_in_large", g, 0.8 * size)
		Fx.once("core", "ped_splash_in_huge", g, 1.0 * size)
		return
	end
	NibFx.play("ground_break", g, 0.4 * size)
	Fx.once("core", "debris_dust", g, 1.2 * size)
	Fx.once("exp_core", "sp_interaction_ground_dust_med", g, 1.2 * size)
	if size >= 2 then NibFx.play("rock_explode", g, 1) end
end
local DEFAULTS = {
	powers = false, invincible = true, super_hp = false, hp_bar = true, army = true, chatter = true, destruction = true, hud = true, crosshair = true, pose = true,
	speed = 25, fast_speed = 85, hyper_speed = 220, up_speed = 18, volume = 0.85, laser = 1, fov = 60,
	punch_force = 150, car_force = 600, throw_speed = 70, explosion = 0, big_explosion = 0,
	solid = true, fly_pose = 3, super_speed = true, run_speed = 25, units = 1, dial_x = 98, dial_y = 98, dial_size = 100, hp_x = 22, hp_y = 98, hair_color = 2, calls = true, cfg_ver = 8,
	auto_menu = false,
	laser_range = 10000, vehicle = 1,
	heat_mode = 1, target_who = 1, target_by = 1, auto_lock = 1, language = 1,
}
DEFAULTS.hud = false
local RESET = {[1] = {"explosion", "big_explosion"}}
RESET[4] = {"dial_x", "dial_y"}
RESET[7] = {"hp_x", "hp_y", "dial_x", "dial_y"}
local C = {}
do
	local saved = vise.storage.get("cfg")
	for k, v in pairs(DEFAULTS) do C[k] = v end
	if type(saved) == "table" then
		local ver = type(saved.cfg_ver) == "number" and saved.cfg_ver or 1
		for v = ver, DEFAULTS.cfg_ver - 1 do for _, k in ipairs(RESET[v] or {}) do saved[k] = nil end end
		saved.cfg_ver = nil
		for k, v in pairs(saved) do if DEFAULTS[k] ~= nil and type(v) == type(DEFAULTS[k]) then C[k] = v end end
	end
end
local function save() vise.storage.set("cfg", C) end
local MOVES = {"coords", "velocity", "deferred"}
local K = {
	powers = 0x50, fly = 0x20, up = 0x20, down = 0x11, fast = 0x10, heat = 0x31, heat_next = 0x33,
	eyes = 0x32,
	punch = 0x01, grab = 0x02,
	vehicle = 0x35,
	w = 0x57, a = 0x41, s = 0x53, d = 0x44, freelook = 0x5A,
	menu = 0x4D, lock = 0x04,
}
local KDEF = table.clone(K)
do
	local b = vise.storage.get("binds")
	if type(b) == "table" then
		for k, v in pairs(b) do if KDEF[k] and type(v) == "number" and v >= 1 and v ~= 3 and v <= 254 then K[k] = v end end
	end
end
local BINDS, key_name = Def.BINDS, Def.key_name
local function save_binds()
	local out = {}
	for k, v in pairs(K) do if v ~= KDEF[k] then out[k] = v end end
	vise.storage.set("binds", out)
end
local LASERS = {
	{"Superman", {255, 40, 20}, {255, 230, 200}},
}
local failed = {}
local NCALLS = 0
local now_ms = vise.perf and vise.perf.now_ms or function() return 0 end
local function nat(name, sig, ...)
	local n = failed[name]
	if n and n >= 5 then return nil end
	NCALLS += 1
	local ok, a, b, c = pcall(vise.native.call, name, sig, ...)
	if not ok then
		failed[name] = string.find(tostring(a), "internal", 1, true) and 5 or (n or 0) + 1
		if not n then vise.log("superman: " .. name .. " failed: " .. tostring(a)) end
		return nil
	end
	if n then failed[name] = nil end
	return a, b, c
end
local function careful(name, sig)
	local state = vise.storage.get("probe " .. name)
	local ok = state ~= "trying"
	if not ok then vise.log("superman: " .. name .. " stopped the game last time, so it stays off") end
	return function(...)
		if not ok then return nil end
		if state ~= "ok" then vise.storage.set("probe " .. name, "trying") end
		local r = nat(name, sig, ...)
		if failed[name] then
			ok = false
			vise.storage.set("probe " .. name, failed[name] >= 5 and "trying" or "failed")
			return nil
		end
		if state ~= "ok" then
			state = "ok"
			vise.storage.set("probe " .. name, "ok")
			vise.log("superman: " .. name .. " works, first answer " .. (type(r) == "string" and "an entity" or tostring(r)))
		end
		return r
	end, function() return ok end
end
local function valid(h) return h ~= nil and vise.native.handle_valid(h) end
local function exists(h) return valid(h) and nat("ENTITY::DOES_ENTITY_EXIST", "h->b", h) == true end
local function coords(h)
	local x, y, z = nat("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true)
	if x == nil then return nil end
	return {x, y, z}
end
local function is_ped(h) return nat("ENTITY::IS_ENTITY_A_PED", "h->b", h) == true end
local function is_veh(h) return nat("ENTITY::IS_ENTITY_A_VEHICLE", "h->b", h) == true end
local function pose_id(h)
	local b = buffer.fromstring(h)
	return string.format("0x%08x%08x", buffer.readu32(b, 4), buffer.readu32(b, 0))
end
local sqrt, sin, cos, abs, min, max, floor, rand = math.sqrt, math.sin, math.cos, math.abs, math.min, math.max,
	math.floor, math.random
local RAD = math.pi / 180
local function add(a, b) return {a[1] + b[1], a[2] + b[2], a[3] + b[3]} end
local function sub(a, b) return {a[1] - b[1], a[2] - b[2], a[3] - b[3]} end
local function mul(a, s) return {a[1] * s, a[2] * s, a[3] * s} end
local function len(a) return sqrt(a[1] * a[1] + a[2] * a[2] + a[3] * a[3]) end
local function norm(a) local l = len(a) if l < 1e-6 then return {0, 0, 0} end return mul(a, 1 / l) end
local function dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
local function cross(a, b) return {a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1]} end
local function lerp(a, b, t) return add(a, mul(sub(b, a), t)) end
local function clamp(x, lo, hi) return x < lo and lo or (x > hi and hi or x) end
local UP = {0, 0, 1}
local rot_deg, cam_deg = false, false
local cam_cache = {t = -1}
local clock = 0
local function cam()
	local c = cam_cache
	if c.t ~= clock then
		local p, _, y = nat("CAMERA::GET_GAMEPLAY_CAM_ROT", "i32->v3", 2)
		p, y = p or 0, y or 0
		if not cam_deg and (abs(y) > 3.2 or abs(p) > 1.6) then
			cam_deg = true
			vise.log("superman: the camera's rotation is in degrees")
		end
		if cam_deg then p, y = p * RAD, y * RAD end
		local cp = cos(p)
		local cx, cy, cz = nat("CAMERA::GET_GAMEPLAY_CAM_COORD", "->v3")
		c.t, c.dir, c.p, c.y, c.at = clock, {-sin(y) * cp, cos(y) * cp, sin(p)}, p, y, {cx or 0, cy or 0, cz or 0}
	end
	return c.dir, c.p, c.y, c.at
end
local function watch_units(h)
	local _, _, z = nat("ENTITY::GET_ENTITY_ROTATION", "h,i32->v3", h, 2)
	if z and abs(z) > 3.3 and not rot_deg then rot_deg = true vise.log("superman: entity rotation is in degrees") end
end
local function set_rot(h, pitch, yaw, roll, walks)
	local f = rot_deg and (1 / RAD) or 1
	nat("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", h, pitch * f, (roll or 0) * f, yaw * f, 2, not walks)
end
local CONTROLS = {}
local function block(...)
	for _, name in ipairs({...}) do
		local hsh = CONTROLS[name]
		if not hsh then hsh = vise.joaat(name) CONTROLS[name] = hsh end
		nat("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, hsh, true)
	end
end
local listener = {0, 0, 0}
local follow = {}
local live = {}
local played_t, queue = -1, {}
local function play(name, vol, at)
	played_t = clock
	local t0 = now_ms()
	local l = live[name] or {}
	live[name] = l
	for i = #l, 1, -1 do if not vise.audio.playing(l[i]) then table.remove(l, i) end end
	if #l >= 3 then return nil end
	local p = at or listener
	local id = vise.audio.play_at("@/assets/sounds/" .. name .. ".wav", p[1], p[2], p[3],
		{volume = min(4, (vol or 1) * C.volume * 2), near = 12, far = 120})
	if id then
		l[#l + 1] = id
		if not at then follow[#follow + 1] = id end
	end
	local ms = now_ms() - t0
	return id
end
local function snd(name, vol, at)
	if played_t ~= clock then return play(name, vol, at) end
	if #queue < 8 then table.insert(queue, {name, vol, at, clock}) end
end
local function sound_tick()
	while queue[1] and clock - queue[1][4] > 0.3 do table.remove(queue, 1) end
	local q = table.remove(queue, 1)
	if q then play(q[1], q[2], q[3]) end
end
local function pick(t) return t[rand(#t)] end
local LOOP_LEN = {fastFlight_loop = 27.47, fasterFlight_loop = 18.05, laserLoop1 = 7.83,
	drag1 = 5.07}
local loops, loop_retry = {}, {}
local function loop(key, on, vol, at, file)
	local l = loops[key]
	if on then
		at = at or listener
		file = file or key
		if l and (l.vol ~= vol or l.file ~= file) then if l.id then vise.audio.stop(l.id) end l = nil end
		if not l or not l.id or not vise.audio.playing(l.id) or clock - l.t0 > (LOOP_LEN[file] or 1e9) - 0.15 then
			if played_t == clock or (loop_retry[key] or 0) > clock then return end
			local id = play(file, vol, at)
			if not id then loop_retry[key] = clock + 1 return end
			loops[key] = {id = id, vol = vol, file = file, t0 = clock}
		else vise.audio.move(l.id, at[1], at[2], at[3]) end
	elseif l then
		if l.id then vise.audio.stop(l.id) end
		loops[key] = nil
	end
end
local function stop_loops() for k in pairs(loops) do loop(k, false) end end
local PUNCHES = {"punch_1", "punch_2", "punch_3"}
local S = {
	blast_t = 0, blast_lv = 0,
	ped = nil, flying = false, pos = nil, vel = {0, 0, 0}, pitch = 0, mode = "ground", diving = false, hyper = false,
	gear = 0, gear_wait = 0, heat = false, eyes = false, flare = nil, held = nil,
	thrown = nil, dash = nil, dents = {}, hot = {}, cool = {}, taps = {}, peak_hp = 0, eyes_idx = nil, eye_try = 0,
	draw = {}, flash = nil, aim = nil, aim_ent = nil, aim_t = 0, pose_state = nil, time = 0,
}
S.first = vise.storage.get("cfg") == nil
local function now() return S.time end
local function ready(name, sec)
	if (S.cool[name] or 0) > S.time then return false end
	S.cool[name] = S.time + sec
	return true
end
local function dtap(name, pressed)
	if not pressed then return false end
	local last = S.taps[name]
	S.taps[name] = S.time
	if last and S.time - last < 0.5 then S.taps[name] = nil return true end
	return false
end
local function flash(c, sec, a)
	S.flash = {c = c, t0 = S.time, sec = sec, a = a or 0.7}
	Bridge.event(Bridge.FLASH, listener, (a or 0.7) * sec * 10, colour_index(c))
end
local function boom(p, kind, scale, invisible, shake)
	if not C.invincible and S.me_at and len(sub(p, S.me_at)) < 7 then return end
	nat("FIRE::ADD_EXPLOSION", "v3,i32,f32,b,b,f32->", p[1], p[2], p[3], kind, scale, not invisible, invisible, shake)
end
local function light(p, c, range, power)
	nat("GRAPHICS::DRAW_LIGHT_WITH_RANGE", "v3,i32,i32,i32,f32,f32->", p[1], p[2], p[3], c[1], c[2], c[3], range, power)
end
local function kill(h) nat("ENTITY::SET_ENTITY_HEALTH", "h,i32,h,b,b->", h, 0, S.ped, false, false) end
local function push(h, f)
	nat("ENTITY::APPLY_FORCE_TO_ENTITY_CENTER_OF_MASS", "h,i32,v3,u64,b,b,b->", h, 1, f[1], f[2], f[3], 0, false, true, false)
end
local function fire_on(h) nat("FIRE::START_ENTITY_FIRE", "h,f32,i32,i32->", h, 100.0, -1, 0) end
local function explode_car(h) S.loud = S.time nat("VEHICLE::EXPLODE_VEHICLE", "h,b,b,h->", h, true, false, S.ped) end
local function freeze(h, on) nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", h, on) end
local pedB = buffer.create(16)
local function closest_ped(p, r, bodies)
	buffer.fill(pedB, 0, 0)
	if nat("PED::GET_CLOSEST_PED", "v3,f32,b,b,buf,b,b,b,b->b", p[1], p[2], p[3], r, true, true, pedB, false, true,
		bodies == true, false) ~= true then return nil end
	local h = buffer.readstring(pedB, 0, 16)
	if not valid(h) or h == S.ped or (Carry.held and h == Carry.held.e) then return nil end
	local at = coords(h)
	if not at or (S.me_at and len(sub(at, S.me_at)) < 0.8) then return nil end
	return h
end
local function closest_car(p, r)
	local h = People.car(p, r)
	if not exists(h) or (Carry.held and h == Carry.held.e) then return nil end
	return h
end
local gz, gn = buffer.create(16), buffer.create(16)
local function ground_z(p)
	if nat("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD", "v3,buf,buf->b", p[1], p[2], p[3] + 1.0, gz, gn) == true then
		return buffer.readf32(gz, 0)
	end
end
local wz = buffer.create(16)
local function water_z(p)
	if nat("WATER::GET_WATER_HEIGHT", "v3,buf->b", p[1], p[2], p[3] + 2.0, wz) == true then return buffer.readf32(wz, 0) end
end
do
	local cast = require("@/ray")(careful, valid, function(e) return exists(e) and not S.real(e) end)
	S.cast = function(a, b, me, skip, hits)
		if S.ray_ok == nil then
			local at = S.me_at
			local g = at and ground_z(at)
			if not g or at[3] - g > 250 then return nil end
			local t0 = now_ms()
			local p, n = cast({at[1], at[2], at[3] + 0.5}, {at[1], at[2], at[3] - 300}, me)
			S.ray_ok = p ~= nil
			vise.log(p and string.format("superman: line test works: ground at %.2f (%.2f), facing %.2f %.2f %.2f, %.2f ms", p[3], g, n[1], n[2], n[3], now_ms() - t0)
				or "superman: the line test finds nothing under him, so the beam goes by the ground alone")
		end
		if S.ray_ok then return cast(a, b, me, skip, hits) end
	end
end
S.wet = function(p) return S.flying and S.under and p[3] < S.sea end
S.map_low = careful("PATH::GET_APPROX_FLOOR_FOR_POINT", "f32,f32->f32")
S.map_high = careful("PATH::GET_APPROX_HEIGHT_FOR_POINT", "f32,f32->f32")
function S.far_surface(p, w)
	local lo, hi = S.map_low(p[1], p[2]), S.map_high(p[1], p[2])
	if not lo or w and lo < w + 4 then return w end
	return hi and hi - lo > 25 and hi or lo
end
local function aim(range, free)
	if S.aim and S.aim_t == S.time and S.aim_range == range and S.aim_free == free then return S.aim, S.aim_ent, S.aim_hit, S.aim_n end
	S.aim_free, S.aim_n = free, nil
	if S.lock and not S.gun then
		local at = S.lock_at
		if at and len(sub(at, S.me_at or at)) <= range then
			if free and is_veh(S.lock) then
				local dir, _, _, cp = cam()
				local p, n, e = S.cast(add(cp, mul(dir, max(0, dot(sub(S.me_at or cp, cp), dir)) + 0.8)), add(cp, mul(dir, range)), S.ped, {Anchor.object(), Carry.held and Carry.held.e})
				if p and e == S.lock then at, S.aim_n = p, n end
			end
			S.aim, S.aim_ent, S.aim_t, S.aim_range, S.aim_hit = at, S.lock, S.time, range, true
			return at, S.lock, true, S.aim_n
		end
	end
	local dir, _, _, cp = cam()
	local me = S.me_at or cp
	local hit, ent, landed = add(cp, mul(dir, range)), nil, false
	local under = S.flying and S.under
	if free then
		local e, t = People.hit(cp, dir, me, range)
		local p, face, x = S.cast(add(cp, mul(dir, max(0, dot(sub(me, cp), dir)) + 0.8)), add(cp, mul(dir, range)), S.ped, {Anchor.object(), Carry.held and Carry.held.e})
		if p then
			local far, w = dot(sub(p, cp), dir), not under and water_z(p)
			local tw = w and w > p[3] + 0.2 and dir[3] < -0.01 and (w - cp[3]) / dir[3]
			if tw and tw > 0 and tw < far then p, face, x, far = add(cp, mul(dir, tw)), nil, nil, tw end
			if x and is_ped(x) or x and is_veh(x) then People.add(x, S.time) else x = nil end
			if not (e and not People.list[e].car and t < far + 0.3) then
				S.aim, S.aim_ent, S.aim_t, S.aim_range, S.aim_hit, S.aim_n = p, x, S.time, range, true, face
				return p, x, true, face
			end
		end
		if e then
			S.aim, S.aim_ent, S.aim_t, S.aim_range, S.aim_hit = add(cp, mul(dir, max(1, t - (People.list[e].car and 1.0 or 0.2)))), e, S.time, range, true
			return S.aim, e, true
		end
	else ent = People.look(cp, dir, me, 0.03, range, nil, true, S.sees) end
	if ent then
		local at = People.list[ent].at
		if People.list[ent].car then at = add(cp, mul(dir, max(1, dot(sub(at, cp), dir) - 1.0))) end
		S.aim, S.aim_ent, S.aim_t, S.aim_range, S.aim_hit = at, ent, S.time, range, true
		return S.aim, ent, true
	end
	local d, above, n = len(sub(me, cp)) + 1.5, nil, 0
	local prev = cp[3]
	local function surface(p, z)
		p = {p[1], p[2], max(p[3], z)}
		local g, w = ground_z(p), not under and water_z(p)
		if g and w then return max(g, w) end
		if not g and free and len(sub(p, cp)) > 150 then return S.far_surface(p, w) end
		return g or w
	end
	while d <= range do
		local p = add(cp, mul(dir, d))
		if p[3] > 500 and dir[3] > 0 then break end
		local g = surface(p, prev)
		if g and g > p[3] then
			local lo, hi = above or d, d
			for _ = 1, above and (d > 150 and 7 or 3) or 0 do
				local mid = (lo + hi) / 2
				local q = add(cp, mul(dir, mid))
				local gq = surface(q, prev)
				if gq and gq > q[3] then hi, p, g = mid, q, gq else lo = mid end
			end
			hit, landed = {p[1], p[2], d > 150 and g - p[3] > 5 and p[3] or g}, true
			break
		end
		above, prev = d, p[3]
		n += 1
		if n % 2 == 0 and d <= 120 then
			local h = S.whole(closest_ped(p, max(1.6, d * 0.03))) or closest_car(p, max(2.5, d * 0.04))
			if h and free then People.add(h, S.time)
			elseif h and S.sees(h) then
				local c = coords(h)
				if c then hit, ent, landed = c, h, true break end
			end
		end
		d += max(3, d * 0.12)
	end
	S.aim, S.aim_ent, S.aim_t, S.aim_range, S.aim_hit = hit, ent, S.time, range, landed
	return hit, ent, landed
end
local HEAD_TAG, EYE_TAGS = 21030, {6354, 7890}
local EYE_NAMES = {{"fb_l_eyeball", "fb_r_eyeball"}, {"fb_l_eye_000", "fb_r_eye_000"}, {"facial_l_eye", "facial_r_eye"}}
local EYE_LOCAL = {{0.0553, 0.0692, 0.0320}, {0.0551, 0.0703, -0.0314}}
local function bone_at(h, i)
	local x, y, z = nat("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", h, i)
	if x == nil or (x == 0 and y == 0 and z == 0) then return nil end
	return {x, y, z}
end
local function tag_at(h, tag, ox, oy, oz)
	local x, y, z = nat("PED::GET_PED_BONE_COORDS", "h,i32,v3->v3", h, tag, ox or 0, oy or 0, oz or 0)
	if x == nil or (x == 0 and y == 0 and z == 0) then return nil end
	return {x, y, z}
end
local function head_at(h) return tag_at(h, HEAD_TAG) end
local function mark_at(e) return is_ped(e) and head_at(e) or coords(e) end
local function facing(h)
	local x, y, z = nat("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", h)
	return {x or 0, y or 1, z or 0}
end
local function near_head(p, head) local d = p and len(sub(p, head)) return d and d > 0.02 and d < 0.2 end
local function find_eyes(h, quick)
	local head = head_at(h)
	if not head then return nil end
	local l, r = tag_at(h, EYE_TAGS[1]), tag_at(h, EYE_TAGS[2])
	if near_head(l, head) and near_head(r, head) and len(sub(l, r)) > 0.03 then
		vise.log("superman: eyes are FB_L_Eyeball and FB_R_Eyeball")
		return {tag = true, EYE_TAGS[1], EYE_TAGS[2]}
	end
	local function signed(x) return x >= 2147483648 and x - 4294967296 or x end
	for _, pair in ipairs(EYE_NAMES) do
		local li = nat("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,i32->i32", h, signed(vise.joaat(pair[1])))
		local ri = nat("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,i32->i32", h, signed(vise.joaat(pair[2])))
		if li and ri and li >= 0 and ri >= 0 and li ~= ri and near_head(bone_at(h, li), head)
			and near_head(bone_at(h, ri), head) then
			vise.log(string.format("superman: eyes are bones %s and %s (%d, %d)", pair[1], pair[2], li, ri))
			return {li, ri}
		end
	end
	if not quick then vise.log("superman: no eye bones found; heat vision uses the head bone's eye offsets") end
	return false
end
local eyes_tick = {t = -1}
local function eyes(h)
	local e = eyes_tick
	if e.t == clock and e.h == h then return e[1], e[2], e[3], e[4] end
	local idx = S.eyes_idx
	local l, r
	if idx and idx.tag then
		l, r = tag_at(h, idx[1]), tag_at(h, idx[2])
	elseif idx then
		l, r = bone_at(h, idx[1]), bone_at(h, idx[2])
	end
	if not (l and r) then
		local a, b = EYE_LOCAL[1], EYE_LOCAL[2]
		l, r = tag_at(h, HEAD_TAG, a[1], a[2], a[3]), tag_at(h, HEAD_TAG, b[1], b[2], b[3])
	end
	if not (l and r) then
		local head = head_at(h) or add(coords(h) or {0, 0, 0}, {0, 0, 0.65})
		local f = facing(h)
		local rt = norm(cross(f, UP))
		local c = add(add(head, mul(f, 0.07)), {0, 0, 0.055})
		l, r = add(c, mul(rt, -0.032)), add(c, mul(rt, 0.032))
	end
	local f = facing(h)
	local side = norm(sub(r, l))
	local up = norm(cross(side, f))
	if up[3] < 0 then up = mul(up, -1) end
	local fwd = norm(cross(up, side))
	if dot(fwd, f) < 0 then fwd = mul(fwd, -1) end
	l, r = add(l, mul(fwd, 0.013)), add(r, mul(fwd, 0.013))
	e.t, e.h, e[1], e[2], e[3], e[4], e.fwd = clock, h, l, r, mul(add(l, r), 0.5), up, fwd
	return e[1], e[2], e[3], e[4]
end
local bx, by = buffer.create(8), buffer.create(8)
local function screen(p)
	if not C.vise_hud then return nil end
	if nat("GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD", "v3,buf,buf->b", p[1], p[2], p[3], bx, by) == true then
		local x, y = buffer.readf32(bx, 0), buffer.readf32(by, 0)
		if x == x and y == y then return x, y end
	end
end
local function project_line(a, b, n)
	local pts = {}
	for i = 0, n do
		local x, y = screen(lerp(a, b, i / n))
		pts[#pts + 1] = x and {x, y} or false
	end
	return pts
end
S.shielded = {}
function S.limp(h, on)
	nat("PED::SET_PED_CAN_RAGDOLL", "h,b->", h, on)
	nat("PED::SET_PED_CAN_RAGDOLL_FROM_PLAYER_IMPACT", "h,b->", h, on)
end
local function protect(h, on)
	if not on and not S.shielded[h] then return end
	S.shielded[h] = on or nil
	nat("ENTITY::SET_ENTITY_INVINCIBLE", "h,b->", h, on)
	local proof = on and not S.tumble
	nat("ENTITY::SET_ENTITY_PROOFS", "h,i32,b->", h, proof and 0xFF or 0, proof)
	S.limp(h, not proof)
end
S.SHELL = 500
S.SUPER, S.HEAL, S.max_hp = Def.SUPER, 200, careful("PED::GET_PED_MAX_HEALTH", "h->i32")
function S.toughen(h, on, dt)
	local p = S.reserve
	if not on then
		if p and p.h == h then
			S.reserve = nil
			if not S.shielded[h] then nat("ENTITY::SET_ENTITY_PROOFS", "h,i32,b->", h, 0, false) end
		end
		return
	end
	local hp, full = nat("ENTITY::GET_ENTITY_HEALTH", "h->i32", h) or 0, S.max_hp(h) or 0
	if hp <= 0 or full <= 0 then return end
	if not p or p.h ~= h then
		p = {h = h, left = S.SUPER, hp = hp, t = -99}
		S.reserve = p
		vise.log(string.format("superman: super HP on: %d in reserve, his own %d of %d", p.left, hp, full))
	end
	local shells = nat("DECORATOR::DECOR_GET_INT", "h,i32->i32", h, Bridge.h32("sm_shell")) or 0
	local more = shells - (p.shells or shells)
	p.shells = shells
	if more > 0 and more < 4 then
		p.left, p.t = max(0, p.left - S.SHELL * more), S.time
		vise.log(string.format("superman: super HP: a shell, %d left in reserve", p.left))
	end
	if not S.shielded[h] and ready("blasts", 0.5) then nat("ENTITY::SET_ENTITY_PROOFS", "h,i32,b->", h, 4, true) end
	if hp < p.hp then
		p.left, p.t = max(0, p.left - (p.hp - hp)), S.time
		if ready("hp_log", 2) then vise.log(string.format("superman: super HP: a hit of %d, %d left in reserve", p.hp - hp, p.left)) end
	elseif S.time - p.t > 30 then p.left = min(S.SUPER, p.left + S.HEAL * dt) end
	local want = p.left > 0 and floor(full * (0.5 + 0.5 * p.left / S.SUPER) + 0.5) or 0
	if hp < want then
		nat("ENTITY::SET_ENTITY_HEALTH", "h,i32,h,b,b->", h, want, h, false, false)
		hp = nat("ENTITY::GET_ENTITY_HEALTH", "h->i32", h) or hp
	end
	p.hp = hp
end
function S.guarded() return C.invincible or (S.tumble or S.coast or Carry.under_car()) and true or false end
function S.hurt(h, v, t)
	if C.invincible then return end
	local k = min(0.3 * clamp((v - 10) / 70, 0, 1), 0.3 - (t.hurt or 0))
	if k <= 0 then return end
	t.hurt = (t.hurt or 0) + k
	local R = C.super_hp and S.reserve
	if R then R.t = S.time end
	if R and R.left > 0 then R.left = max(1, R.left - k * S.SUPER)
	else
		local hp, full = nat("ENTITY::GET_ENTITY_HEALTH", "h->i32", h) or 0, S.max_hp(h) or 0
		local to = floor(max(hp - k * full, full * 0.1))
		if hp > 0 and to < hp then nat("ENTITY::SET_ENTITY_HEALTH", "h,i32,h,b,b->", h, to, h, false, false) end
	end
	vise.log(string.format("superman: the landing at %.0f m/s takes %.0f%% of his health", v, k * 100))
end
function S.either(id, on)
	if on and id == "invincible" then C.super_hp = false elseif on and id == "super_hp" then C.invincible = false end
end
Carry.wake = careful("PHYSICS::ACTIVATE_PHYSICS", "h->")
S.pulled, S.puller = careful("PED::IS_PED_BEING_JACKED", "h->b"), careful("PED::GET_PEDS_JACKER", "h->h")
function S.shake_off(h)
	local e = S.pulled(h) == true and S.puller(h)
	if not e or e == h or not exists(e) or S.time < (S.shook or 0) then return end
	local a, b = coords(h), coords(e)
	S.shook = S.time + 0.5
	nat("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", e, false, true)
	Carry.shove_off(e, norm({b[1] - a[1], b[2] - a[2], 0}), 9, h)
	vise.log("superman: shook off who pulled at him")
end
S.is_thing = careful("ENTITY::IS_ENTITY_AN_OBJECT", "h->b")
S.is_door, S.door_of = careful("OBJECT::_IS_PROP_A_DOOR", "h->b"), careful("OBJECT::_GET_DOOR_FROM_ENTITY", "h->u64")
S.door_flag = careful("OBJECT::_SET_DOOR_FLAG_ENABLED", "u64,u64,b->")
S.door_swing = careful("OBJECT::_START_DOOR_SWING_AWAY_FROM_POSITION", "u64,f32,b,v3->")
S.break_up = careful("OBJECT::BREAK_ALL_OBJECT_FRAGMENT_BONES", "h->")
function S.burst(e, spd)
	if S.is_door(e) ~= true then return false end
	if ready(e, 1) then
		local d = S.door_of(e)
		if d and d ~= 0 then
			S.door_flag(d, 1, false)
			S.door_swing(d, 1, true, S.pos[1], S.pos[2], S.pos[3])
		end
		if spd > 8 then S.break_up(e) end
		snd("bPunch_2", clamp(spd / 40, 0.3, 0.9), S.pos)
		vise.log(string.format("superman: through a door at %.0f m/s", spd))
	end
	return true
end
S.swims = careful("PED::IS_PED_SWIMMING", "h->b")
S.in_water, S.breathe = careful("ENTITY::IS_ENTITY_IN_WATER", "h->b"), careful("PED::SET_PED_MAX_TIME_UNDERWATER", "h,f32->")
local function set_pose(state, blend)
	if S.pose_state == state then return end
	S.pose_state = state
	Poses.apply(S.ped, pose_id(S.ped), C.pose and state or nil, blend)
end
function S.smash(p, n, v)
	local s = clamp(v / 10, 1, 3)
	if n[3] > 0.7 then FlightFx.land(p, s)
	else
		NibFx.play("ground_break", p, clamp(s / 2.5, 0.4, 1.6), n)
		if s >= 2.5 then NibFx.play("rock_explode", p, 1, n) end
		Fx.once("core", "debris_dust", p, 1.2 * s, n)
	end
	snd("explode_ground1", 1, p) snd("head_ground_smash", 0.8, p)
	if C.destruction then boom(p, C.explosion, 0.6, true, 1.2) end
	light(add(p, mul(n, 0.8)), {255, 220, 180}, 12, 6)
end
function S.crack(p, n, v)
	local s = clamp(v / 12, 1, 2.5)
	NibFx.play("ground_break", p, clamp(s / 2.5, 0.5, 1), n)
	if s >= 2 then NibFx.play("rock_explode", p, 0.8, n) end
	Fx.once("exp_core", "mtl_exp_concrete", p, 0.5 * s, n)
	Fx.once("core", "debris_dust", p, 1.2 * s, n)
	snd("explode_ground1", clamp(v / 30, 0.5, 1), p) snd("head_ground_smash", 0.8, p)
end
function S.breaks(e, at, v, reach)
	local p, n = S.cast(at, add(at, mul(norm(v), reach)), e, {}, 81)
	if (not p or -dot(v, n) < 6) and v[3] < -6 then p, n = S.cast(at, add(at, {0, 0, -1 - reach * -v[3] / len(v)}), e, {}, 81) end
	if not p or -dot(v, n) < 6 then return false end
	S.crack(p, n, len(v))
	vise.log(string.format("superman: a body hits %s at %.0f m/s", n[3] > 0.7 and "the ground" or "a wall", len(v)))
	return true
end
function S.furrow(p, v)
	local a = S.ploughs or p
	local way = sub(p, a)
	local step = clamp(v * 0.025, 0.7, 2)
	local k = math.floor(len(way) / step)
	if S.ploughs and k == 0 then return end
	S.ploughs = p
	k = clamp(k, 1, 12)
	for i = 1, k do Fx.once("exp_core", "mtl_exp_concrete", add(a, mul(way, i / k)), clamp(step * 0.6, 0.5, 1)) end
end
S.RAG_SPEED = 25
S.CALM_SPEED = 35
S.LOOSEN = 0.3
S.LIMP_MAX = 80
S.rising = careful("TASK::IS_PED_GETTING_UP", "h->b")
S.wake_up = careful("TASK::CLEAR_PED_TASKS", "h,b,b->")
S.ask_limp = careful("PED::_REQUEST_RAGDOLL_FOR_PED", "h,buf->b")
function S.relax(h)
	local how = buffer.create(256)
	buffer.writeu32(how, 0, 0x4349E22B) buffer.writei32(how, 4, 1500) buffer.writei32(how, 8, 20000)
	return S.ask_limp(h, how)
end
S.knocked, S.unknock = careful("PED::WAS_PED_KNOCKED_OUT", "h->b"), careful("PED::_REMOVE_KNOCKED_OUT_STATE", "h->")
S.run_out = careful("TASK::_TASK_KNOCKED_OUT_SET_DURATION", "h,i32->")
S.may_wake = careful("PED::_SET_PED_KNOCKOUT_THRESHOLD", "h,i32->")
S.may_rise, S.rise = careful("PED::_UNBLOCK_PED_GETUP", "h->"), careful("TASK::_GIVE_PED_GETUP_OVERRIDE", "h,i32,i32,i32,f32->")
function S.go_limp(h)
	S.tumble = {t = S.time, v = S.coast and S.coast.v or S.vel, asked = true}
	if Carry.held then Carry.release() end
	if S.shielded[h] then protect(h, true) end
	S.relax(h)
end
S.reel, S.sober_up = careful("PED::_SET_PED_DRUNKNESS", "h,b,f32->"), careful("PED::_RESET_PED_DRUNKNESS", "h->")
S.no_blur = careful("GRAPHICS::ANIMPOSTFX_STOP_ALL", "->")
function S.woozy(h, secs)
	if not S.woozy_t then S.reel(h, true, 1.0) end
	S.woozy_t = S.time + secs
	S.clear_t = S.woozy_t + 2.5
end
function S.steady(h)
	if not S.woozy_t then return end
	S.woozy_t, S.clear_t = nil, S.time + 2.5
	S.sober_up(h)
	vise.log("superman: steady again")
end
S.recovers, S.move_as = careful("PED::_IN_DOWNED_MOTION_STATE", "h->b"), careful("PED::FORCE_PED_MOTION_STATE", "h,u32,b,i32,b->b")
S.wake_hard = careful("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->")
function S.undaze(h, again)
	if not S.dazed then return end
	if S.knocked(h) == true then S.unknock(h) end
	S.sober = S.sober or S.time
	local still, since = S.recovers(h) == true, S.time - S.sober
	if still then S.move_as(h, len(Moves.reach.velocity(h)) > 0.5 and 0xD827C3DB or 0x9072A713, false, 0, false) end
	if still and since > 0.6 then S.wake_hard(h, false, false) elseif still or since == 0 then S.wake_up(h, false, false) end
	S.dazed = again and still and since < 2 and S.time + 0.15 or nil
	if S.dazed then return end
	S.sober = nil
	vise.log(string.format("superman: no longer dazed, after %.1f s%s", since, still and ", still recovering" or ""))
end
function S.tall(h)
	local function z(name) local _, _, v = nat("PED::GET_PED_BONE_COORDS", "h,i32,v3->v3", h, Carry.bone_tag(name), 0, 0, 0) return v or 0 end
	return z("SKEL_Head") - min(z("SKEL_L_Foot"), z("SKEL_R_Foot"))
end
function S.tumble_off(h)
	local s = S.tumble
	if not s then return end
	S.tumble, S.ploughs = nil, nil
	loop("drag1", false)
	if s.asked then S.wake_up(h, false, false) end
	if S.shielded[h] then protect(h, true) end
end
function S.tumble_tick(h, v)
	local s = S.tumble
	if not s then
		if (S.arc and -v[3] or len(v)) < S.RAG_SPEED or S.coast and S.coast.held or not S.coast and nat("ENTITY::IS_ENTITY_IN_AIR", "h->b", h) ~= true or S.in_water(h) == true
			or nat("PED::IS_PED_IN_ANY_VEHICLE", "h,b->b", h, true) == true then return end
		S.tumble = {t = S.time, v = v}
		if Carry.held then Carry.release() end
		if S.shielded[h] then protect(h, true) end
		return
	end
	local limp = nat("PED::IS_PED_RAGDOLL", "h->b", h) == true
	if limp and not s.limp then
		s.limp = true
		if S.arc then S.arc = nil set_pose(nil) end
		vise.log(string.format("superman: falls as a ragdoll after %.2f s%s", S.time - s.t, s.asked and ", asked" or ""))
	elseif not s.limp and not s.asked and S.time - s.t > 0.05 then
		s.asked = true
		S.relax(h)
	end
	if limp and s.keep and S.time < s.keep and len(v) > len(s.after) + 3 then
		v = s.after
		nat("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", h, v[1], v[2], v[3])
	end
	local turn, at = sub(v, s.v), coords(h)
	local power, along = len(turn), len({v[1], v[2], 0})
	s.free = s.limp and not limp and (s.free or S.time) or nil
	if at and not s.free and (s.limp or S.coast and not S.coast.held) then
		local skip = {Anchor.object() or false}
		local low, up = S.cast(add(at, {0, 0, 0.3}), add(at, {0, 0, -1.2}), h, skip, 81)
		if low then s.touch, s.since = S.time, s.since or S.time elseif S.time - (s.touch or -9) > 0.2 then s.since = nil end
		local landing = not s.since or S.time - s.since < 0.12
		local p, n
		if power > 5 then
			local out = mul(turn, 1 / power)
			p, n = S.cast(add(at, mul(out, 0.3)), add(at, mul(out, -2.5)), h, skip, 81)
			if not p and s.at then p, n = S.cast(s.at, add(s.at, mul(s.v, 0.05 + 2 / max(len(s.v), 1))), h, skip, 81) end
			if not p then p, n = S.cast(add(at, {0, 0, 0.3}), add(at, {0, 0, -2}), h, skip, 81) end
		elseif landing and along > 8 then p, n = low, up end
		if p and S.time > (s.hit or -9) + 0.25 and (landing or n[3] < 0.7) then
			local hard = s.hit and max(power, len(s.v) * 0.6) or max(power, len(s.v))
			local wall, first = n[3] < 0.7, not s.ground
			if wall then first, s.wall = S.time - (s.wall or -9) > 1, S.time else s.ground = true end
			s.hit, S.coast = S.time, nil
			if first then
				vise.log(string.format("superman: ragdoll hits %s at %.1f m/s", wall and "a wall" or "the ground", hard))
				s.keep, s.after = S.time + 0.25, v
				S.smash(p, n, hard) S.hurt(h, hard, s)
			elseif not wall then S.furrow(p, len(s.v)) end
		end
		local under = s.hit and along > 1.5 and (low or S.cast(add(at, {0, 0, 0.3}), add(at, {0, 0, -2}), h, skip, 81))
		if under then
			if not S.ploughs then vise.log("superman: ploughs along the ground") end
			s.slid = S.time
			S.furrow(under, along)
		end
		local slides = s.slid ~= nil and S.time - s.slid < 0.4
		if not slides then S.ploughs = nil end
		loop("drag1", slides, 0.6)
	end
	local before = s.v
	s.v, s.at = v, at
	s.still = len(v) < 2 and S.time - (s.touch or -9) < 0.2 and (s.still or S.time) or nil
	local wet = S.in_water(h) == true
	if wet then S.falls_in(h, max(len(v), len(before))) end
	if wet or S.time - s.t > 25 and not limp then return S.tumble_off(h) end
	if not (s.still or s.free) then s.ran_t, s.down = nil, nil return end
	local lies = S.time - (s.still or s.free)
	local tall, rising = S.tall(h), S.rising(h) == true
	if lies > 0.3 and S.time - (s.ran_t or -9) > 0.25 and S.knocked(h) == true then
		s.ran, s.ran_t = true, S.time
		S.may_wake(h, 1)
		S.run_out(h, 0)
	end
	s.down = not rising and tall < 1.3 and (s.down or S.time) or nil
	if s.down and S.time - s.down > 0.5 and lies > 1.1 and S.time - (s.rise_t or -9) > 1 then
		s.rise_t = S.time
		vise.log(string.format("superman: told to get up after %.1f s", lies))
		S.may_rise(h) S.rise(h, 0, 0, 0, 0.125)
	end
	if rising then S.woozy(h, 3) end
	s.stood = not limp and not rising and tall > 1.3 and (s.stood or S.time) or nil
	if s.stood and S.time - s.stood > 0.25 then
		vise.log(string.format("superman: the game got him up, %.1f s after he lay still", lies))
		s.asked = nil
		S.tumble_off(h) S.woozy(h, 4.25)
		if s.ran then S.dazed = S.time + 1 end
	end
end
function S.floor(p, h, deep)
	local q = S.cast({p[1], p[2], p[3] + 0.5}, {p[1], p[2], p[3] - deep}, h, {Anchor.object() or false}, 81)
	return q and q[3] or ground_z(p)
end
local function kneel(h, at)
	freeze(h, true)
	at = at or coords(h)
	local g = at and S.floor(at, h, 2)
	if g and abs(at[3] - g) < 1.5 then
		nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", h, at[1], at[2], g + 1.12, false, false, false, 0.0)
	end
	set_pose("land")
	local landed = S.time
	S.land_t = landed
	vise.timer.after(850, function() if S.land_t == landed and S.pose_state == "land" then set_pose(nil) end end)
	if g and abs(at[3] - g) < 1.5 then
		for i = 1, 5 do vise.timer.after(850 + 50 * i, function()
			if S.land_t ~= landed or S.flying then return end
			nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", h, at[1], at[2], g + 1.12 - 0.024 * i, false, false, false, 0.0)
		end) end
	end
	vise.timer.after(1100, function() if S.land_t == landed and not S.flying then freeze(h, false) end end)
end
S.DRAG_H = 0.81
S.bleed = {start = careful("GRAPHICS::_START_BLOOD_DECALS", "f32->"), to = careful("GRAPHICS::_ADD_TRAIL_DECAL_INFO", "v3,f32->"), stop = careful("GRAPHICS::END_PETROL_TRAIL_DECALS", "->")}
function S.blood_trail(p)
	local b = S.blood
	if b and (not p or b.n >= 60) then S.bleed.stop() S.blood = nil end
	if not p or b and len(sub(p, b.at)) < 0.5 then return end
	if not S.blood then
		S.bleed.start(0.35)
		if b and b.n >= 60 then S.bleed.to(b.at[1], b.at[2], b.at[3], 1.0) end
		b = {n = 0}
		S.blood = b
	end
	b.at, b.n = p, b.n + 1
	S.bleed.to(p[1], p[2], p[3], 1.0)
end
local function land(h, hard, impact, fall)
	local was = S.pose_state
	local yaw = S.freelook and S.yaw or select(3, cam())
	S.flying, S.dash, S.hyper, S.gear, S.freelook = false, nil, false, 0, false
	S.beside, S.off_t = nil, S.time
	Carry.dragging, Carry.tackling = false, false S.blood_trail()
	local off = fall
	fall = fall and S.in_water(h) ~= true and len(S.vel) >= S.CALM_SPEED
	S.arc = off and not fall and not impact or nil
	local coast = not impact and (fall or S.arc or len(S.vel) > 3) and {v = S.vel, t = S.time} or nil
	if (fall or S.arc) and S.ray_ok == nil and S.pos then S.cast(S.pos, add(S.pos, {0, 0, -1}), h, {}, 81) end
	if (fall or S.arc) and S.ray_ok and S.turned and not Anchor.failed() and Anchor.holding() then coast.held, coast.pos, coast.turn = true, S.pos, S.turned
	else Anchor.stop(h) end
	S.anchored = false
	local under = hard and Carry.held and Carry.held.ped and not Carry.held.gentle and Carry.held.e or nil
	if under then Carry.release() end
	if impact and S.pos then FlightFx.land({S.pos[1], S.pos[2], S.pos[3] - 1.0}, impact / 10) else FlightFx.stop_all() end
	freeze(h, false)
	nat("ENTITY::SET_ENTITY_HAS_GRAVITY", "h,b->", h, true)
	nat("PED::SET_PED_GRAVITY", "h,b->", h, true)
	if not (coast and coast.held) then nat("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", h, true, true, false) end
	if not (coast and coast.held) then set_rot(h, 0, yaw) end
	if hard then S.vel = {0, 0, 0} end
	nat("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", h, S.vel[1], S.vel[2], S.vel[3])
	S.coast = coast
	if S.coast then nat("ENTITY::SET_ENTITY_MAX_SPEED", "h,f32->", h, 1000.0) end
	if S.mode == "fast" and impact then snd("fastFlight_fadeoff", 0.8) end
	if S.mode == "hyper" then snd("fasterFlight_fadeoff", 2) snd("supersonicEnd", 1) end
	loop("fastFlight_loop", false) loop("fasterFlight_loop", false)
	S.mode = "ground"
	if coast and coast.held and S.arc then set_pose("fall") elseif not (coast and coast.held) then set_pose(nil) end
	if coast and coast.held and Poses.flat(was) then coast.flat = true set_pose("hover", S.LOOSEN) end
	if fall and not (coast.held and (coast.flat or len(S.vel) > S.LIMP_MAX * 1.4)) then S.go_limp(h) end
	if hard then
		local at = impact and S.pos or coords(h) or listener
		snd("explode_ground1", 1, at) snd("head_ground_smash", 0.8, at)
		if C.destruction and not S.over_water then boom(sub(at, {0, 0, 0.95}), C.explosion, 0.6, true, 1.2) end
		light(at, {255, 220, 180}, 12, 6)
		if not (under and Moves.start(h, Moves.SLAM, under, {pos = at, yaw = S.yaw or yaw})) then
			if under then kill(under) end
			kneel(h, at)
		end
	end
	if not S.rip_foot then Carry.set_down() end
end
function S.touch_down(h, speed) land(h, true, speed) return true end
function S.run_off(vel)
	local s, h = S.sprint, S.ped
	S.sprint = nil
	if not s or not exists(h) then return end
	Anchor.park(h)
	if not s.on then return end
	nat("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", h, true, true, false)
	set_rot(h, 0, s.yaw)
	vel = vel or {0, 0, 0}
	nat("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", h, vel[1], vel[2], vel[3])
	if S.pose_state == "run" then set_pose(nil) end
end
function S.can_run(h, e, way)
	return C.super_speed and not S.flying and abs(way[3]) < 3 and len(way) < 150 and not S.flies(e)
		and len(Moves.reach.velocity(e)) < 15 and nat("ENTITY::IS_ENTITY_IN_AIR", "h->b", h) ~= true and S.swims(h) ~= true
end
local LAUNCH_S, BRAKE_S = 0.58, 1.1
S.TOP, S.GEARS = 536.4, 5
S.CHARGE_S = 3.2
S.new_cam = careful("CAMERA::CREATE_CAMERA", "u32,b->i32")
S.cam_fov = careful("CAMERA::GET_GAMEPLAY_CAM_FOV", "->f32")
function S.view_look(h, dt)
	local at = (S.view or S.woozy_t) and coords(h)
	if not at then S.seen = nil return end
	local d, _, y, cp = cam()
	S.ahead = {0, 0, 0}
	if not S.flying then
		local vx, vy, vz = nat("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", h, -1)
		if vz then S.ahead = {vx * dt, vy * dt, vz * dt} end
	end
	local o, r = add(sub(cp, at), S.ahead), {cos(y), sin(y)}
	S.seen = {o[1] * r[1] + o[2] * r[2], o[1] * d[1] + o[2] * d[2] + o[3] * d[3],
		o[1] * r[2] * d[3] - o[2] * r[1] * d[3] + o[3] * (r[1] * d[2] - r[2] * d[1]), S.cam_fov() or 60}
end
function S.view_off()
	if not S.view then return end
	nat("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", false, false, 0, true, false, 0)
	nat("CAMERA::DESTROY_CAM", "i32,b->", S.view.cam, false)
	S.view = nil
end
S.BLEND_MS = 150
function S.view_on()
	if not S.seen or S.no_view then return end
	local c = S.new_cam(0x019286A9, true)
	if not c or c == 0 then S.no_view = true vise.log("superman: no camera of its own") return end
	S.view = {cam = c, o = S.seen, fresh = true}
	nat("CAMERA::SET_CAM_MOTION_BLUR_STRENGTH", "i32,f32->", c, 0)
end
function S.unblur() if S.clear_t then S.no_blur() if S.time > S.clear_t then S.clear_t = nil end end end
function S.view_tick(h, dt)
	S.unblur()
	local away = S.flying or S.coast or S.tumble and S.tumble.limp
	if S.woozy_t and not S.view and not away then S.view_on() end
	local v, seen, at = S.view, S.seen, coords(h)
	if not v then return end
	if not (at and seen) then return S.view_off() end
	at = add(at, S.ahead)
	if not v.free and not S.woozy_t and not S.clear_t then v.free = S.time end
	local w = away and 1 or v.free and clamp((S.time - v.free) / 0.7, 0, 1) or 0
	if w >= 1 and not v.out then
		v.out = S.time
		nat("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", false, true, S.BLEND_MS, true, false, 0)
	end
	if v.out and S.time - v.out > S.BLEND_MS / 1000 + 0.1 then return S.view_off() end
	w = w * w * (3 - 2 * w)
	local o = {}
	for i = 1, 4 do
		if i < 4 then v.o[i] = v.o[i] + (seen[i] - v.o[i]) * min(1, dt * 1.5) end
		o[i] = v.o[i] + (seen[i] - v.o[i]) * w
	end
	local d, p, y = cam()
	local r = {cos(y), sin(y)}
	local out = {r[1] * o[1] + d[1] * o[2] + r[2] * d[3] * o[3], r[2] * o[1] + d[2] * o[2] - r[1] * d[3] * o[3], d[3] * o[2] + (r[1] * d[2] - r[2] * d[1]) * o[3]}
	local far, wall = max(len(out), 0.1), nil
	if w < 1 then wall = S.cast(at, add(at, mul(out, 1 + 0.3 / far)), h, {Anchor.object() or false}, 17) end
	local room = wall and clamp((len(sub(wall, at)) - 0.3) / far, 0.15, 1) or 1
	v.room = min(room, (v.room or 1) + dt * 1.5)
	local c = add(at, mul(out, v.room))
	nat("CAMERA::SET_CAM_COORD", "i32,v3,b->", v.cam, c[1], c[2], c[3], false)
	nat("CAMERA::SET_CAM_ROT", "i32,v3,i32,b->", v.cam, p, 0, y, 2, false)
	nat("CAMERA::SET_CAM_FOV", "i32,f32->", v.cam, o[4])
	if v.fresh then
		v.fresh = nil
		nat("CAMERA::SET_CAM_ACTIVE", "i32,b->", v.cam, true)
		nat("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, true, S.BLEND_MS, true, false, 0)
	end
end
S.RIGHT_S = 0.6
function S.quat(p, y, r)
	local a, b, c, d, e, f = cos(y / 2), sin(y / 2), cos(p / 2), sin(p / 2), cos(r / 2), sin(r / 2)
	return {a * c * e - b * d * f, a * d * e - b * c * f, a * c * f + b * d * e, b * c * e + a * d * f}
end
function S.unquat(q)
	local w, x, y, z = q[1], q[2], q[3], q[4]
	return math.asin(clamp(2 * (y * z + w * x), -1, 1)), math.atan2(2 * (w * z - x * y), 1 - 2 * (x * x + z * z)), math.atan2(2 * (w * y - x * z), 1 - 2 * (x * x + y * y))
end
function S.bone_at(h, name)
	local x, y, z = nat("PED::GET_PED_BONE_COORDS", "h,i32,v3->v3", h, Carry.bone_tag(name), 0, 0, 0)
	return x and {x, y or 0, z or 0}
end
function S.hangs(h)
	local head, hips, l, r = S.bone_at(h, "SKEL_Head"), S.bone_at(h, "SKEL_Pelvis"), S.bone_at(h, "SKEL_L_Thigh"), S.bone_at(h, "SKEL_R_Thigh")
	if not (head and hips and l and r) then return end
	local u, x = sub(head, hips), sub(r, l)
	if len(u) < 0.2 or len(x) < 0.05 then return end
	u = mul(u, 1 / len(u))
	x = add(x, mul(u, -(x[1] * u[1] + x[2] * u[2] + x[3] * u[3])))
	if len(x) < 0.02 then return end
	x = mul(x, 1 / len(x))
	local f = {u[2] * x[3] - u[3] * x[2], u[3] * x[1] - u[1] * x[3], u[1] * x[2] - u[2] * x[1]}
	return S.quat(math.asin(clamp(f[3], -1, 1)), math.atan2(-f[1], f[2]), math.atan2(-x[3], u[3])), hips
end
function S.righted(p, y, r)
	local from = S.righting
	local k = from and (S.time - from.t) / S.RIGHT_S or 1
	if k >= 1 then S.righting = nil return p, y, r end
	k = max(k, 0) k = k * k * (3 - 2 * k)
	local a, b, d = from.q, S.quat(p, y, r), 0
	for i = 1, 4 do d = d + a[i] * b[i] end
	local s = d < 0 and -1 or 1
	local w = math.acos(clamp(abs(d), 0, 1))
	local m, n = 1 - k, k
	if w > 0.01 then m, n = sin((1 - k) * w) / sin(w), sin(k * w) / sin(w) end
	local q = {}
	for i = 1, 4 do q[i] = a[i] * m + b[i] * n * s end
	return S.unquat(q)
end
local LIFT_S = 1.5
S.EASE = 4.5
S.LIFT = 1.3
local function take_off(h, from_ground, charged, pose)
	S.pos = coords(h)
	if not S.pos then return end
	if nat("PED::IS_PED_GETTING_INTO_A_VEHICLE", "h->b", h) == true then S.wake_hard(h, false, false) end
	S.run_off()
	local loose = S.coast ~= nil or S.tumble ~= nil and S.tumble.limp
	S.righting = nil
	if S.tumble and S.tumble.limp and S.hangs(h) then
		local q, hips = S.hangs(h)
		S.righting, S.pos = {q = q, t = S.time}, hips
	end
	S.arc = nil
	S.tumble_off(h) S.undaze(h) S.steady(h)
	S.super_run, S.coast = nil, nil
	S.flying, S.mode, S.takeoff_t, S.land_t = true, "hover", S.time, nil
	S.pitch, S.roll, S.last_yaw, S.hyper, S.gear = 0, 0, nil, false, 0
	S.rush_t, S.rushed, S.brake_t, S.boost = nil, false, nil, nil
	S.under, S.sea = false, nil
	if S.in_water(h) == true then
		for _, up in ipairs({2, 10, 40, 150}) do
			S.sea = FlightFx.water_z({S.pos[1], S.pos[2], S.pos[3] + up})
			if S.sea then S.under = S.pos[3] < S.sea break end
		end
	end
	local _, _, rz = nat("ENTITY::GET_ENTITY_ROTATION", "h,i32->v3", h, 2)
	S.yaw = not loose and rz and (rot_deg and rz * RAD or rz) or select(3, cam())
	if MOVES[S.move_i or 1] == "velocity" then
		freeze(h, false)
		nat("ENTITY::SET_ENTITY_MAX_SPEED", "h,f32->", h, 1000.0)
		nat("ENTITY::SET_ENTITY_HAS_GRAVITY", "h,b->", h, false)
		nat("PED::SET_PED_GRAVITY", "h,b->", h, false)
	else
		freeze(h, true)
		nat("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", h, false, false, false)
		S.anchored = false
		if MOVES[S.move_i or 1] == "coords" then
			local p, y, r = S.righted(0, S.yaw, 0)
			Anchor.start(h, S.pos, {p, y, r})
		end
	end
	if from_ground then
		S.vel, S.lift_t, S.lift_by = {0, 0, 0}, (not charged) and S.time or nil, S.LIFT
		if not charged then snd("superSonic_launch_1", 1) snd("basic_move_sound_short_1", 0.7) end
		if not (S.under and S.sea - S.pos[3] > 1) then FlightFx.takeoff({S.pos[1], S.pos[2], S.pos[3] - 1.0}, 1.0) end
	else
		S.vel = {0, 0, 0}
	end
	set_pose(pose or "hover", 0.75)
end
local function powers(on)
	local h = S.ped
	if on and not S.guard.ok then return end
	C.powers = on
	save()
	if on then
		S.peak_hp = nat("ENTITY::GET_ENTITY_HEALTH", "h->i32", h) or 0
		if S.guarded() then protect(h, true) end
		snd("glowingEyes_on", 2)
		S.eyes_idx, S.eye_try = nil, 0
		Poses.preload()
		Fx.preload(FX_ASSETS)
		Anchor.prepare(coords(h))
	else
		S.uncharge() Moves.cancel() S.run_off()
		Driver.cancel()
		S.lock, S.flare, S.call = nil, nil, nil
		S.caller.clear()
		if S.flying then land(h, false) end
		S.coast_off(h) S.tumble_off(h) S.undaze(h) S.steady(h) S.view_off()
		Carry.release() table.clear(Carry.thrown)
			stop_loops()
		S.wreck.clear()
		Fx.stop_all() NibFx.stop_all() Trail.clear()
		S.heat, S.eyes = false, false
		protect(h, false) S.toughen(h, false)
		if S.breath then S.breath = nil S.breathe(h, 30.0) end
		set_pose(nil)
	end
	vise.log("superman: powers " .. (on and "ON" or "OFF"))
end
S.gore = require("@/gore")
S.guard = require("@/guard")
S.gore.setup({careful = careful, failed = failed, nat = nat, now = now, exists = exists, is_ped = is_ped, kill = kill, tag_at = tag_at, head_at = head_at,
	bone_tag = Carry.bone_tag, h32 = Bridge.h32, me = function() return S.ped end})
S.sever, S.part_at = S.gore.sever, S.gore.part_at
local CAR_HITS = 4
S.wreck = require("@/wreck")
S.wreck.setup({careful = careful, nat = nat, exists = exists, now = now, me = function() return S.ped end, offset = function(e, p) return Trail.offset(e, p) end,
	bone_at = bone_at, size = Moves.reach.size, h32 = Bridge.h32, snd = snd, fx = Fx, explode = explode_car})
function S.is_heli(e, v)
	if v.heli == nil then v.heli = S.wreck.is_heli(e) end
	return v.heli
end
function S.flies(e)
	if not is_veh(e) or nat("ENTITY::IS_ENTITY_IN_AIR", "h->b", e) ~= true or (nat("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND", "h,b->f32", e, true) or 0) < 4 then return false end
	for _, t in ipairs(Carry.thrown) do if t.e == e then return false end end
	if Moves.reach.spins(e) or Moves.reach.velocity(e)[3] < -15 then return false end
	return nat("ENTITY::IS_ENTITY_DEAD", "h->b", e) ~= true
end
function S.touch(e) local M = Moves.now return M and M.target == e and M.touch or nil end
local function batter(e, dir, strength, ram)
	local soft = ram and strength < 2
	local lift = soft and 0.5 + strength or not ram and (nat("ENTITY::IS_ENTITY_IN_AIR", "h->b", e) ~= true or (nat("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND", "h,b->f32", e, true) or 0) < 4) and 0.8 + 4 * clamp(dir[3] - 0.3, 0, 1.3) or nil
	local speed = ram and min(8 + 8 * strength, 10 * strength) or lift and (4 + 2 * strength) * C.car_force / 600 or 8 + 8 * strength
	if nat("ENTITY::IS_ENTITY_DEAD", "h->b", e) == true then return Carry.launch(e, S.ped, dir, speed, function() end, nil, lift) end
	local n = min((S.dents[e] or 0) + 1, (ram or S.wreck.is_air(e)) and CAR_HITS or CAR_HITS - 1)
	S.dents[e] = n < CAR_HITS and n or nil
	if n >= CAR_HITS then S.wreck.calm(e, false) return Carry.launch(e, S.ped, dir, 14 + 14 * strength, nil, true) end
	local flies = not ram and S.flies(e)
	local go
	local pressed = S.wreck.strike(e, S.touch(e), n, S.me_at, norm(dir), flies, function(v) go(v) end)
	if flies then
		local v = add(Moves.reach.velocity(e), mul(dir, 3))
		nat("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", e, v[1], v[2], v[3])
		return
	end
	local function wear(left)
		if not exists(e) or S.dents[e] ~= n then return end
		S.wreck.hold(e)
		if left > 0 then vise.timer.after(700, function() wear(left - 1) end) end
	end
	if not ram and n >= 2 then speed, lift = (14 + 14 * strength) * C.car_force / 600, nil end
	function go(v) Carry.launch(e, S.ped, dir, speed, function() wear(4) end, nil, lift, v or not ram) end
	if not pressed then go() end
end
function S.loosen(e)
	if nat("PED::IS_PED_DEAD_OR_DYING", "h,b->b", e, true) ~= true then return end
	nat("PED::RESURRECT_PED", "h->", e)
	S.relax(e) S.gore.again(e) kill(e)
	return true
end
function Carry.stiffen(e, fresh)
	nat("PED::RESURRECT_PED", "h->", e)
	nat("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", e, false, false, false)
	nat("PED::SET_PED_CAN_RAGDOLL", "h,b->", e, false)
	nat("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", e, true, true)
	if not fresh then S.gore.again(e, true) end
end
Carry.limp = function(e, stiff) if stiff then S.loosen(e) else S.relax(e) end end
Carry.headless = function(e) S.gore.again(e) end
function S.drop(e)
	local n = 0
	local function pull()
		n += 1
		if not exists(e) or Carry.held and Carry.held.e == e then return end
		local v = Moves.reach.velocity(e)
		if len(v) < 5 or (nat("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND", "h,b->f32", e, true) or 0) < 0.9 then return end
		nat("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", e, v[1], v[2], v[3] - 1.6)
		if n < 14 then vise.timer.after(120, pull) end
	end
	vise.timer.after(100, pull)
end
function S.knock(e, dir, strength, bowled)
	local k = 12 * strength * C.punch_force / 150
	local lies = Moves.now and Moves.now.target == e and Moves.now.low
	local v = {dir[1] * k, dir[2] * k, min(dir[3] * k, 9) + (lies and 3 or 1)}
	local flew, held = 0, ""
	local function off(left)
		if not exists(e) then return end
		local limp = nat("PED::IS_PED_RAGDOLL", "h->b", e) == true
		if len(Moves.reach.velocity(e)) >= 0.5 * len(v) then flew += 1
		else
			flew = 0
			if not limp then
				S.relax(e)
				if left == (lies and 12 or 6) and S.loosen(e) then held = ", was at rest"
				elseif left == 10 then
					nat("ENTITY::DETACH_ENTITY", "h,b,b->", e, true, true)
					S.wake_up(e, true, false)
				end
			end
			if lies then Carry.wake(e) end
			nat("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", e, v[1], v[2], v[3])
		end
		if flew < 3 and left > 0 then vise.timer.after(20, function() off(left - 1) end) return end
		Carry.watch(e, S.ped, Moves.reach.velocity(e), not bowled)
		S.drop(e)
	end
	off(16)
end
local function hit(e, dir, strength, combat, blow, ram, calm)
	if not exists(e) then return end
	local struck = combat or blow or calm
	S.crime_t, S.crime_e = S.time, e
	local at = S.touch(e) or coords(e)
	if is_ped(e) then
		S.panic_t = S.time
		if not (strength >= 2.4 and S.sever(e, "head", dir)) then kill(e) end
		if blow then S.relax(e) S.knock(e, dir, strength)
		elseif not combat then vise.timer.after(40, function() if exists(e) then push(e, add(mul(dir, C.punch_force * strength), {0, 0, C.punch_force * 0.3 * strength})) end end) end
	elseif is_veh(e) then
		blow = ram or (blow or combat) and strength < 2.4
		if blow then batter(e, dir, strength, ram) else S.dents[e] = nil Carry.launch(e, S.ped, dir, 14 + 14 * strength, nil, struck) end
	end
	snd(strength >= 1.3 and pick({"hPunch_1", "hPunch_2"}) or pick(PUNCHES), 1, at)
	if strength >= 2.4 then snd("head_ground_smash", 0.9, at) end
	if at and not combat and not is_ped(e) then Fx.once("core", is_veh(e) and "col_bang_metal" or "col_bang_concrete", at, 1.5) end
	if at and C.destruction and not (struck and is_ped(e)) and not (blow and is_veh(e)) then boom(at, C.explosion, 0.05, true, struck and 0 or 0.7) end
end
function S.bowled(e, car, dir, spd)
	if car then
		if C.destruction then hit(e, dir, clamp(spd / 15, 1, 3), false, false, true, true) end
	elseif nat("PED::IS_PED_IN_ANY_VEHICLE", "h,b->b", e, true) ~= true then
		kill(e) S.relax(e)
		S.knock(e, dir, spd * 0.9 * 150 / (12 * max(C.punch_force, 1)), true)
		local at = coords(e)
		local p, n
		if at and spd >= 10 then p, n = S.cast(at, add(at, {0, 0, -1.8}), e, {}, 81) end
		if p then S.crack(p, n, spd) end
		snd(pick({"hPunch_1", "hPunch_2"}), 1, coords(e))
	end
	vise.log(string.format("superman: a thrown body hits %s at %.0f m/s", car and "a vehicle" or "somebody", spd))
end
S.PANIC, S.shock = 6, careful("EVENT::ADD_SHOCKING_EVENT_AT_POSITION", "i32,v3,f32,f32,f32,f32,f32,f32,f32,v3,f32,i32,i32->i32")
S.unpose = careful("PED::SET_PED_SHOULD_PLAY_IMMEDIATE_SCENARIO_EXIT", "h->")
S.flee_from = careful("TASK::TASK_FLEE_COORD", "h,v3,i32,i64->")
S.drive_off = careful("TASK::TASK_VEHICLE_MISSION_PED_TARGET", "h,h,h,i32,f32,u32,f32,f32,b->")
S.told, S.BRAVE = {}, {[0xA49E591C] = true, [0xE3D976F3] = true, [0xF50B51B7] = true, [0xAD7B8C13] = true}
function S.brave(e)
	return S.BRAVE[nat("PED::GET_PED_RELATIONSHIP_GROUP_HASH", "h->u32", e) or 0] or nat("PED::IS_PED_IN_COMBAT", "h,h->b", e, S.ped) == true
		or nat("ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b", e) == true
end
S.scare = {
	walk = function(e)
		if Carry.held and Carry.held.e == e or nat("PED::IS_PED_RAGDOLL", "h->b", e) == true then return nil end
		if S.caller.who == e then return true end
		local at = coords(S.ped)
		if not at then return nil end
		if not S.brave(e) then
			S.unpose(e)
			S.flee_from(e, at[1], at[2], at[3], 4, 0)
		end
		return true
	end,
	drive = function(e, car)
		if Carry.held and Carry.held.e == car then return nil end
		if e ~= S.ped and not S.brave(e) then S.drive_off(e, car, S.ped, 8, 40, 786468, 300, 10, true) end
		return true
	end,
}
S.CALL_S, S.set_stars, S.stars = 9, careful("PLAYER::SET_PLAYER_WANTED_LEVEL", "h,i32->"), careful("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32")
S.caller = require("@/caller")
S.send_police, S.spotted = careful("LAW::_SET_WANTED_CUSTOM_DISPATCH_RESPONSE", "h,u32,i32->"), careful("PLAYER::REPORT_POLICE_SPOTTED_PLAYER", "h,i32->")
S.most_stars, S.allow_stars = careful("PLAYER::GET_MAX_WANTED_LEVEL", "->i32"), careful("PLAYER::_SET_MAX_WANTED_SCORE", "i32->")
S.hunt, S.unhunt = careful("PLAYER::SET_WANTED_LEVEL_DIFFICULTY", "h,f32->"), careful("PLAYER::RESET_WANTED_LEVEL_DIFFICULTY", "h->")
function S.six_now() S.allow_stars(20000) S.set_stars(S.ped, 6) vise.log("superman: six stars, from the menu") end
S.reports, S.no_reports = careful("AUDIO::_SET_IS_POLICE_REPORTING_ENABLED", "b->"), careful("AUDIO::CANCEL_ALL_POLICE_REPORTS", "->")
S.report_at = careful("AUDIO::_QUEUE_LAW_REPORT_LOCATION", "v3->b")
S.give = careful("VISE::_GIVE_ITEM_TO_PED", "h,u32,i32->i32")
function S.chatter()
	if not S.ped then return end
	if C.powers and C.chatter and not S.scanner then
		S.scanner = true
		vise.log("superman: police scanner given: " .. tostring(S.give(S.ped, 0xCBBC1170, 1)))
	end
	local on = not C.powers or C.chatter
	if on == S.radio then return end
	if S.radio == nil and not C.powers then return end
	S.radio = on
	S.reports(on)
	if not on then S.no_reports() end
	vise.log("superman: police chatter: " .. tostring(on))
end
S.caller.setup({careful = careful, nat = nat, exists = exists, coords = coords, h32 = Bridge.h32})
function S.law(e, car)
	local who = car and People.fn.driver(e) or not car and e
	return who and nat("PED::GET_PED_RELATIONSHIP_GROUP_HASH", "h->u32", who) == 0xA49E591C and who or nil
end
function S.law_near(at, e)
	if e and exists(e) then
		local car = is_veh(e)
		if (car or is_ped(e)) and S.law(e, car) then return true end
	end
	for x, v in pairs(People.list) do
		if v.at and not v.dead and v.law ~= false and len(sub(v.at, at)) < 60 then
			local who = S.law(x, v.car)
			if who and People.fn.killed(who) == false then return true end
			if not v.car then v.law = who ~= nil end
		end
	end
	return false
end
function S.police(at)
	S.caller.tick(S.time)
	local c = S.call
	if c and c.who and (not exists(c.who) or not People.fn.alive(c.who) or Carry.held and Carry.held.e == c.who or nat("PED::IS_PED_RAGDOLL", "h->b", c.who) == true) then
		vise.log("superman: the caller was stopped")
		S.caller.stop()
		c.not_again[c.who], c.who, c.t = true, nil, S.time + 2
	end
	if not ready("police", 0.25) then return end
	local n = S.stars(S.ped) or 0
	if S.heat then S.crime_t, S.crime_e = S.time, S.aim_ent or false end
	if n < 2 and S.time - (S.crime_t or -9) < 1 and S.law_near(at, S.crime_e) then
		S.set_stars(S.ped, 2)
		S.spotted(S.ped, 0)
		vise.log("superman: the police saw it, stars before: " .. n)
		n = 2
	end
	if c and (n >= 2 or not C.calls) then
		if c.who then S.caller.stop(S.time) end
		S.call, c = nil, nil
	end
	if (n >= 6) ~= (S.six or false) then S.six, S.six_t = n >= 6, S.time end
	local who = not S.six and 0 or C.army and (S.time - S.six_t) % 45 < 25 and 0x4734BDFF or 0x18B7D4A4
	if who ~= (S.sent or 0) then
		S.sent = who
		S.send_police(S.ped, who, 0)
		if S.six then S.spotted(S.ped, 0) end
		vise.log("superman: sent after him: " .. (who == 0 and "the place's own" or who == 0x18B7D4A4 and "the city police" or "the military base"))
	end
	local any, dead = People.died(at, 120)
	if S.flying or S.heat or any or n > (S.wanted or 0) then S.shown = S.time end
	if (n > 0) ~= ((S.wanted or 0) > 0) then if n > 0 then S.hunt(S.ped, 1) else S.unhunt(S.ped) end end
	S.wanted = n
	if n >= 5 and S.time - (S.shown or -99) < 60 then
		if ready("dispatch", 2) then S.spotted(S.ped, 0) end
		if C.chatter and ready("radio", 20) then S.report_at(at[1], at[2], at[3]) end
	end
	local most = S.most_stars() or 5
	if People.star(n, S.panic_t and dead or 0, most == 5 and 6 or most) then
		if n == 5 then S.allow_stars(20000) end
		S.set_stars(S.ped, n + 1)
		vise.log("superman: more killed, stars now: " .. n + 1)
	end
	local loud = any and S.panic_t and S.time - (S.loud or -9) < 4
	if People.heard(S.time, loud, n) then
		S.set_stars(S.ped, 2)
		vise.log("superman: killed with a blast, 2 stars without a call")
	end
	if C.calls and any and S.panic_t and not c and not loud then
		c = {not_again = {}, t = S.time + 1.5}
		S.call = c
	end
	if not c or S.time < c.t then return end
	if not c.who then
		local seen = function(e) return not c.not_again[e] and People.fn.alive(e) and not S.brave(e) and nat("PED::IS_PED_RAGDOLL", "h->b", e) ~= true end
		c.who, c.t = n < 2 and (People.witness(at, 25, seen) or People.witness(at, 45, seen) or People.witness(at, 90, seen)) or nil, S.time + S.CALL_S
		if c.who then S.caller.start(c.who, S.time) vise.log("superman: somebody who saw it calls the police") else S.call = nil end
		return
	end
	S.call = nil
	S.caller.stop(S.time)
	vise.log("superman: the call got through, stars before: " .. n)
	if n < 2 then S.set_stars(S.ped, 2) end
end
function S.panic()
	local held = Carry.held
	if S.heat or held and held.ped and not held.gentle then S.panic_t = S.time end
	local me = coords(S.ped)
	if me then S.police(me) end
	if not S.panic_t then return end
	if S.time - S.panic_t > S.PANIC then S.panic_t, S.told = nil, {} return end
	local at = me
	if not at then return end
	if ready("panic", 1.5) then S.shock(200, at[1], at[2], at[3], -1, 60, 60, -1, -1, -1, -1, 0, 0, 0, -1, -1, -1) end
	People.scare(at, 60, S.told, S.scare, 5)
end
local function in_front(h, dir, reach, bodies)
	local at = coords(h)
	if not at then return nil end
	for _, d in ipairs({1.6, reach}) do
		local p = add(at, mul(dir, d))
		local b = bodies and closest_ped(p, 1.5, true)
		local e = S.whole(closest_ped(p, 1.5)) or b and People.fn.dead(b) and b or closest_car(p, 2.5)
		if e then return e end
	end
end
local function here(h)
	return {pos = S.flying and S.pos or coords(h) or listener, yaw = S.flying and S.yaw or select(3, cam()), flying = S.flying}
end
local function calm()
	S.run_off()
	S.vel, S.gear, S.hyper, S.dash, S.rush_t, S.brake_t = {0, 0, 0}, 0, false, nil, nil, nil
	S.beside = nil
	S.mode = S.flying and "hover" or "ground"
	loop("fastFlight_loop", false) loop("fasterFlight_loop", false)
	FlightFx.stop_all()
end
function S.strike(h, e, list, i)
	i = (i or 0) % #list + 1
	for _ = 2, #list do
		if not Moves.over(list[i], e, here(h)) then break end
		i = i % #list + 1
	end
	return i
end
local function feel(o)
	o.knock, o.car_force = S.knock, C.car_force
	o.on_hit = function(t, d, s)
		if S.flies(t) or is_veh(t) and s < 2.4 then o.car_force = 0 end
		hit(t, d, s, true)
	end
	return o
end
local function blow(h, e, smash)
	calm()
	local spec
	if not spec then
		S.punch_i = S.strike(h, e, Moves.PUNCHES, S.punch_i)
		spec = Moves.PUNCHES[S.punch_i]
	end
	Poses.right()
	local ok = Moves.start(h, spec, e, here(h))
	if ok and is_veh(e) then S.wreck.ready(coords(e)) end
	vise.log("superman: " .. (ok and Moves.now.spec.clip or "no strike") .. " on a " .. (is_veh(e) and "car" or "person"))
end
function S.in_body(p, was, but)
	for e, v in pairs(People.list) do
		local o = v.car and e ~= but and len(sub(v.at, p)) < 12 and exists(e) and not S.wreck.is_air(e) and Trail.offset(e, p)
		if o then
			local a, b = table.unpack(Moves.reach.size(e))
			local m, k = e == was and 0.5 or -0.3, e == was and 1 or 0.7
			if o[1] > a[1] - m and o[1] < b[1] + m and o[2] > a[2] * k - m and o[2] < b[2] * k + m
				and o[3] > a[3] - 1 and o[3] < b[3] + (e == was and 1 or 0) then return e end
		end
	end
end
function S.hull_near(p, r, farther)
	local best, d
	for e, v in pairs(People.list) do
		local o = v.car and not v.dead and len(sub(v.at, p)) < 45 and exists(e) and Trail.offset(e, p)
		if o then
			local a, b = table.unpack(Moves.reach.size(e))
			local l = len({max(a[1] - o[1], 0, o[1] - b[1]), max(a[2] - o[2], 0, o[2] - b[2]), max(a[3] - o[3], 0, o[3] - b[3])}) + farther(e, v.at)
			if l <= r and (not best or l < d) then best, d = e, l end
		end
	end
	return best
end
S.cam_turned = careful("CAMERA::GET_GAMEPLAY_CAM_RELATIVE_HEADING", "->f32")
S.cam_tilted = careful("CAMERA::GET_GAMEPLAY_CAM_RELATIVE_PITCH", "->f32")
S.cam_turn = careful("CAMERA::_CUT_GAMEPLAY_CAM_TO_RELATIVE_HEADING_AND_PITCH", "f32,f32->")
function S.see_door(out, dt)
	local d = out and cam()
	if not d then return end
	local over = (d[1] * out[1] + d[2] * out[2]) / max(sqrt(d[1] * d[1] + d[2] * d[2]), 0.1) + 0.5
	local turned, tilted = S.cam_turned(), S.cam_tilted()
	if over <= 0 or not (turned and tilted) then return end
	local way = d[1] * out[2] - d[2] * out[1] > 0 and -1 or 1
	S.cam_turn((turned + way * min(3.5, 0.8 + over * 5) * dt + math.pi) % (2 * math.pi) - math.pi, tilted)
end
local function vehicle(h, e, there, foot)
	if not there then foot = not S.flying end
	local me, mode = coords(h) or listener, C.vehicle
	e = e or S.lock and is_veh(S.lock) and S.lock or S.look
	if not (e and is_veh(e)) then
		local dir = cam()
		e = S.hull_near(me, S.flying and 35 or 12, function(car, at) return Driver.farther(sub(at, me), dir, Driver.fits(h, car, 1)) end) or closest_car(me, 7)
	end
	if e and not Driver.fits(h, e, mode) then mode = 5 end
	if e and mode == 5 and Driver.fits(h, e, 1) then mode = 4 end
	if not e or not Driver.fits(h, e, mode) then vise.log("superman: no car for this") return end
	local door = Driver.door(e)
	if there and mode ~= 5 and Driver.halt(e) then
		S.vel = {0, 0, 0}
		S.dash = {e = e, until_t = S.time + 2.5, door = true, foot = foot}
		return
	end
	if door and len(sub(door, here(h).pos)) > (mode == 5 and 35 or 2) then
		S.dash = {e = e, until_t = S.time + 9, door = true, foot = foot}
		snd("basic_move_sound_short_2", 0.8)
		if not S.flying then take_off(h, false) end
		return
	end
	calm()
	local by, l = door and mode < 5 and S.in_body(door, nil, e), Driver.side(e)
	if by and l then nat("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", by, l[1] * 6, l[2] * 6, 1) end
	local ok = Driver.start(h, e, mode, here(h))
	S.at_door = ok and e or nil
	S.rip_foot = ok and foot and mode < 4 and not S.flies(e) or nil
	vise.log(string.format("superman: car option %d %s", mode, ok and "starts" or "can't start"))
end
local function arrive(h, dash)
	if dash.run and dash.t then vise.log(string.format("superman: ran %.0f m in %.1f s", dash.d, S.time - dash.t)) end
	if dash.door then return vehicle(h, dash.e, true, dash.foot) end
	if dash.grab then
		if S.sprint then S.run_off() end
		S.grab(h, dash.e)
		local g = dash.foot and S.flying and S.floor(S.pos, h, 4)
		if g and S.pos[3] - g < 4 then land(h, false, nil, true) end
	else
		S.back_down = dash.foot and S.flying or nil
		blow(h, dash.e, dash.smash)
	end
end
function S.throwing() return Carry.move() ~= nil or Carry.foot ~= nil end
S.STEP_IN = 3
local armed = careful("WEAPON::IS_PED_ARMED", "h,i32->b")
S.fists = careful("WEAPON::_GET_DEFAULT_UNARMED_WEAPON_HASH", "h->u32")
S.wield = careful("WEAPON::SET_CURRENT_PED_WEAPON", "h,u32,b,i32,b,b,i32->")
function S.gun_tick(h, in_car)
	S.gun = not in_car and armed(h, 6) == true
	if in_car or not (S.flying or Carry.held) then return end
	block("INPUT_OPEN_WHEEL_MENU", "INPUT_NEXT_WEAPON", "INPUT_PREV_WEAPON", "INPUT_SELECT_NEXT_WEAPON", "INPUT_SELECT_PREV_WEAPON", "INPUT_TOGGLE_HOLSTER")
	if S.gun and S.time >= (S.wield_t or 0) then
		S.wield_t = S.time + 0.5
		local fists = S.fists(h)
		if fists and fists ~= 0 then S.wield(h, fists, true, 0, false, false, 0) end
	end
	S.gun = false
end
local function punch(h)
	local dir = cam()
	S.again = nil
	if S.throwing() then return end
	local M = Moves.now
	if M then
		if not (M.spec.lands and not M.ride) then return end
		if not M.landed then S.again = S.time return end
		Moves.cancel()
	end
	local H = Carry.held
	if H then return ((H.gentle or Carry.tackling and not H.body and not H.popped) and Carry.strike or Carry.throw)(dir, S.flying and S.vel or nil) end
	local to = S.lock or S.beside and S.beside.e or S.look
	if not (to and coords(to)) then
		local flat = S.flying and dir or norm({dir[1], dir[2], 0})
		to = not Poses.flat(S.pose_state) and not Carry.held and in_front(h, flat, 3) or select(2, aim(80)) or select(2, aim(300, true))
		if not to then return end
	end
	to = S.whole(to)
	if not (S.beside and S.beside.e == to) then Moves.reach.forget() end
	local me = S.me_at or here(h).pos
	local spot, yaw = Moves.reach.place(to, me, 1.0, nil, S.flying)
	local way = sub(spot or me, me)
	local fwd = {-sin(yaw or 0), cos(yaw or 0), 0}
	way = sub(way, mul(fwd, min(0, dot(way, fwd))))
	if len(way) > S.STEP_IN then
		S.dash = {e = to, until_t = S.time + 9, foot = S.back_down or not S.flying, run = S.can_run(h, to, way)}
		if not S.flying and not S.dash.run then take_off(h, false) end
	elseif is_ped(to) and Moves.fx.between(me, coords(to), to) then vise.log("superman: no punch, a wall is between")
	else blow(h, to) end
end
function S.grab(h, e)
	local dead = is_ped(e) and nat("PED::IS_PED_DEAD_OR_DYING", "h,b->b", e, true) == true
	local got = Carry.grab(h, e)
	if dead and (S.grabs or 0) < 12 then
		S.grabs = (S.grabs or 0) + 1
		vise.log("superman: a body picked up: " .. tostring(got))
	end
	return got
end
function S.run_to(h, go, me)
	local way = sub(Moves.reach.place(go.e, me, 1.0) or me, me)
	local d = sqrt(way[1] ^ 2 + way[2] ^ 2)
	if not go.t then
		go.t, go.d, go.best, go.best_t = S.time, d, d, S.time
	end
	if d < 1.6 and abs(way[3]) < 3 then
		S.dash = nil
		return arrive(h, go)
	end
	if d < go.best - 0.5 then go.best, go.best_t = d, S.time
	elseif S.time - go.best_t > 0.7 then
		vise.log(string.format("superman: %.0f m of %.0f run, he flies the rest", go.d - go.best, go.d))
		go.run = nil
		take_off(h, false)
	end
end
local function grab(h)
	if S.dash and S.dash.run then S.dash = nil S.run_off() end
	local dir = cam()
	local H = Carry.held
	if H then
		if H.gentle then Carry.set_down() elseif not H.swing then Carry.release() end
		return
	end
	local look = S.flying and dir or norm({dir[1], dir[2], 0})
	local me, near, seen = S.me_at or coords(h) or listener, in_front(h, look, 3, true), S.look and is_ped(S.look) and S.look or nil
	local v = seen and People.list[seen]
	local e = S.lock or v and v.dead and len(sub(v.at, me)) < 7 and seen or near and is_ped(near) and near
		or People.body(me, 3.5) or S.look or near or closest_car(me, 7)
	local at = e and coords(e)
	if at and len(sub(at, S.me_at or at)) > 7 then
		S.dash = {e = e, until_t = S.time + 9, grab = true, foot = S.back_down or not S.flying, run = S.can_run(h, e, sub(at, S.me_at or at))}
		snd("basic_move_sound_short_2", 0.8)
		if not S.flying and not S.dash.run then take_off(h, false) end
		return
	end
	if exists(e) and e ~= h then S.grab(h, e) end
end
local function smash_at(at)
	snd("explode_ground1", 1, at)
	snd("jump_exp", 0.8, at)
	flash({255, 255, 255}, 0.14, 0.45)
	boom(sub(at, {0, 0, 0.9}), C.big_explosion, C.destruction and 1.0 or 0.05, true, 2.0)
	light(at, {255, 200, 150}, 15, 8)
	ground_fx(at, 2)
end
function S.lock_yaw()
	local at = S.heat and S.lock and not S.gun and S.lock_at
	local d = at and S.me_at and sub(at, S.me_at)
	if d and d[1] * d[1] + d[2] * d[2] > 0.25 then return math.atan2(-d[1], d[2]) end
end
local function face_camera(h)
	local steps = S.steps(S.pose_state)
	if S.flying or S.steered and not steps then return end
	local _, _, yaw = cam()
	yaw = S.lock_yaw() or yaw
	local off = yaw - (S.faced or 0)
	if S.pose_state ~= "laser" and not steps then S.stood = nil elseif S.stood and abs(math.atan2(sin(off), cos(off))) < (steps and 0.002 or 0.02) then return end
	set_rot(h, 0, yaw, 0, steps)
	S.faced = yaw
	S.stood = S.pose_state == "laser" or steps
end
Fx.scale = careful("GRAPHICS::SET_PARTICLE_FX_LOOPED_SCALE", "i32,f32->")
Fx.evo = careful("GRAPHICS::SET_PARTICLE_FX_LOOPED_EVOLUTION", "i32,i32,f32->")
Fx.move = careful("GRAPHICS::SET_PARTICLE_FX_LOOPED_OFFSETS", "i32,v3,v3->")
Trail.offset = function(e, p)
	local x, y, z = nat("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS", "h,v3->v3", e, p[1], p[2], p[3])
	return x and {x, y, z}
end
Trail.fx, Trail.ground = Fx, ground_z
Trail.view = function() local d, _, _, at = cam() return at, d end
Trail.ignite, Trail.exists = fire_on, exists
Trail.burning = careful("FIRE::IS_ENTITY_ON_FIRE", "h->b")
Trail.on_fire = function(e)
	local on = Trail.burning(e) == true
	if S.fire_seen ~= on then S.fire_seen = on vise.log("superman: somebody the beam lit burns: " .. tostring(on)) end
	return on
end
Trail.light = function(p, k) light(p, {255, 120, 40}, 5, 4 * k) end
local function burn_at(p, from, leave, n, ent)
	local wet = p and S.wet(p)
	local cold = C.heat_mode == 2
	Fx.keep("laser_fire", "ent_core_amb", "ent_amb_fire_bonfire", not leave and not wet and not cold and p or nil, 0.5, nil, 0.6, 0.6)
	Fx.keep("laser_haze", "ent_core_amb", "ent_amb_heathaze", p, 1.0, p and sub(from, p), 2, 1)
	if not (p and leave) then Trail.lift() end
	if not p then return end
	if not leave then return end
	local w = not ent and not wet and water_z(p)
	if wet or w and abs(w - p[3]) < 0.5 then
		if ready("laser_steam", 0.15) then Fx.once("exp_core", "exp_sht_steam", p, 1.2) end
		return Trail.lift()
	end
	local size = clamp(len(sub(p, from)) / 50, 1, 4)
	if cold then return Trail.lift() end
	Trail.to(p, size, n, ent)
end
S.cut_on = function(e, hs, p, dir, secs, whole)
	if hs.done or hs.t < secs or S.time - (hs.cut or -9) < (whole and 0.35 or 0.1) then return end
	local part, off = S.part_at(e, p, whole)
	if part ~= hs.part then hs.part, hs.part_t = part, S.time end
	if (hs.cut or People.fn.dead(e)) and (off > 0.45 or S.time - hs.part_t < secs) then return end
	local ok, already = S.sever(e, part, dir)
	if already then return end
	hs.cut = S.time
	if not ok then hs.done = true kill(e) end
end
S.face_at = {0, 0}
function S.face(h, to, dt)
	local a = S.face_at
	if not to and a[1] == 0 and a[2] == 0 then return end
	local k = to and min(0.35, dt * 15) or min(1, dt * 6)
	local head = to and head_at(h)
	local up, fwd, left = head and tag_at(h, HEAD_TAG, 1, 0, 0), head and tag_at(h, HEAD_TAG, 0, 1, 0), head and tag_at(h, HEAD_TAG, 0, 0, 1)
	if up and fwd and left then
		local d = norm(sub(to, head))
		local x, y, z = dot(d, sub(up, head)), dot(d, sub(fwd, head)), dot(d, sub(left, head))
		a[1] = clamp(a[1] + k * math.deg(math.atan2(z, y)), -80, 80)
		a[2] = clamp(a[2] + k * math.deg(math.atan2(-x, math.sqrt(y * y + z * z))), -50, 50)
	else
		for i = 1, 2 do a[i] = abs(a[i]) < 1 and 0 or a[i] * (1 - k) end
	end
	local r = {a[1] / 2, 0, a[2] / 2}
	Poses.turns(h, {skel_neck_1 = r, skel_head = r}, 200)
end
function S.blast_wave(p, met)
	for _, v in ipairs(People.around(p, 12, 8)) do
		local e = v.e
		if e ~= met and e ~= S.ped and not (Carry.held and Carry.held.e == e) and (not v.car or C.destruction)
			and (C.invincible or not S.me_at or len(sub(v.at, S.me_at)) > 7) and ready(e, 1.5) then
			local off = sub(v.at, p)
			local way = norm(add(norm({off[1], off[2], 0}), {0, 0, 0.35}))
			if v.car then
				explode_car(e)
				Carry.launch(e, S.ped, way, 36, function() end, true)
			else hit(e, way, 2, nil, nil, nil, true) end
		end
	end
end
function S.things(car)
	if S.things_of == car then return S.things_in end
	S.things_of, S.things_in = car, {}
	local at, size = coords(car), Moves.reach.size(car)
	local x, y, z = nat("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", car)
	if not at or not x then return S.things_in end
	local f, skip = {x, y, z}, {car}
	local r, lo, hi = norm(cross(f, UP)), size[1], size[2]
	for k = 0, 5 do
		local from = add(add(at, mul(r, (k % 2 - 0.5) * 0.4 * (hi[1] - lo[1]))), {0, 0, lo[3] + (hi[3] - lo[3]) * (0.3 + 0.15 * (k // 2))})
		for _ = 1, 3 do
			local _, _, e = S.cast(add(from, mul(f, lo[2])), add(from, mul(f, hi[2])), S.ped, skip, 16)
			if not exists(e) then break end
			local on = e
			for _ = 1, 3 do on = exists(on) and on ~= car and nat("ENTITY::GET_ENTITY_ATTACHED_TO", "h->h", on) or on end
			if on == car then table.insert(S.things_in, e) end
			table.insert(skip, e)
		end
	end
	return S.things_in
end
S.all_riders = function(car)
	local all = table.clone(People.fn.riders(car, 15))
	for _, e in ipairs(S.things(car)) do table.insert(all, e) end
	return all
end
S.BURN_S = 2
local function heat_vision(h, dt)
	S.blast_t = C.heat_mode == 3 and S.blast_t + dt or 0
	local was = S.blast_lv
	S.blast_lv = S.blast_t >= 3 and 1 or 0
	if S.blast_lv > was then snd("laser_start_1", 0.9) end
	face_camera(h)
	local target, ent, landed, facing = aim(C.laser_range, true)
	if S.flying and (S.mode == "fast" or S.mode == "hyper") and S.lock and not S.gun and S.me_at and dot(sub(target, S.me_at), S.way[1]) < 0 then
		target, ent, landed, facing = add(S.me_at, mul(S.way[1], 300)), nil, false, nil
		S.aim, S.aim_ent, S.aim_hit, S.aim_n = target, nil, false, nil
	end
	local H = Carry.held
	local mine = H and H.ped and not H.gentle and not H.body
	if not mine then S.held_face = nil else
		local x, y, z = nat("PED::GET_PED_BONE_COORDS", "h,i32,v3->v3", H.e, 21030, 0, 0, 0)
		S.held_face = nil
		if x then
			target, ent, landed = {x, y, z}, nil, true
			S.held_face = sub(target, (select(3, eyes(h))))
		end
		H.burnt = (H.burnt or 0) + dt
		if not H.popped and (C.heat_mode == 3 or H.burnt >= S.BURN_S) then
			H.popped, H.body, H.gentle, H.died = true, true, nil, H.age
			if not Carry.tackling then Carry.let_loose(H) S.relax(H.e) end
			if not S.sever(H.e, "head", (cam())) then kill(H.e) end
			vise.log(string.format("superman: lasered the head off the one he holds after %.1f s", H.burnt))
		end
	end
	if C.heat_mode == 4 and not H and not (S.lock and not S.gun) then
		local e = ent and is_ped(ent) and ent or closest_ped(target, clamp(len(sub(target, S.me_at or target)) * 0.25, 4, 25))
		if e and e ~= ent and not S.sees(e) then e = nil end
		local head = e and mark_at(e)
		if head then target, ent, landed, S.aim = head, e, true, head end
	end
	local el, er, c = eyes(h)
	S.beam_cut = false
	S.beam_far = len(sub(target, (select(4, cam()))))
	if not H then
		local way = norm(sub(target, c))
		local p, n, e = S.cast(add(c, mul(way, 0.05)), add(target, mul(way, 0.5)), h, {Anchor.object(), Carry.held and Carry.held.e})
		local short = p and dot(sub(target, p), way) > 0.5
		e = e and (is_ped(e) or is_veh(e)) and e or nil
		S.beam_cut = short or false
		if p and not (e and e == ent and is_ped(e)) and (short or e or not ent) then
			target, ent, landed, facing = p, e, true, n
			S.aim, S.aim_ent, S.aim_hit, S.aim_n = target, ent, true, n
		end
	end
	if not H and not (ent and is_ped(ent)) then
		local way, far = norm(sub(target, c)), len(sub(target, c))
		local k, car
		for e, v in pairs(People.list) do
			local to = v.car and v.at and sub(v.at, c)
			if to and not (Carry.held and Carry.held.e == e) and len(sub(to, mul(way, clamp(dot(to, way), 0, far)))) < 3.5 then
				local at = S.wreck.inside(e, c, target)
				if at and at < (k or 1) and (1 - at) * far > 0.5 then k, car = at, e end
			end
		end
		if k then
			target, ent, landed, facing = add(c, mul(way, far * k)), car, true, nil
			S.aim, S.aim_ent, S.aim_hit, S.aim_n, S.beam_cut = target, ent, true, nil, true
		end
	end
	local rotor
	if C.destruction then
		local way, far = norm(sub(target, c)), len(sub(target, c))
		for e, v in pairs(People.list) do
			local to = v.car and v.at and sub(v.at, c)
			local x = to and clamp(dot(to, way), 0, far)
			if x and len(sub(to, mul(way, x))) < 13 and S.is_heli(e, v) then
				local at = S.wreck.cross(e, c, target)
				if at then
					target, ent, landed, facing, rotor = add(c, mul(way, far * at)), e, true, nil, true
					S.aim, S.beam_cut = target, true
					far = far * at
					snd("laser_cut_metal", 1.8, target)
					vise.log("superman: the beam met a rotor: it snaps")
				end
			end
		end
	end
	local outer = LASERS[C.laser] or LASERS[1]
	S.draw.beams = {project_line(el, target, 12), project_line(er, target, 12)}
	S.draw.beam_color = outer
	S.draw.dots = {}
	local function dot_at(p, size, col)
		local x, y = screen(p)
		if x then table.insert(S.draw.dots, {x, y, size, col}) end
	end
	dot_at(el, 6, outer[2]) dot_at(er, 6, outer[2])
	dot_at(target, 22, outer[2])
	local way = sub(target, c)
	local far = len(way)
	way = norm(way)
	local lamp = add(c, {0, 0, -0.35})
	if far > 3.2 then light(add(lamp, mul(way, 2.8)), outer[2], 2.2, 8) end
	for i = 1, 3 do local d = min(far, 40) * i / 4 if d > 1.6 then light(add(lamp, mul(way, d)), outer[2], 3, 2) end end
	light(target, outer[2], 7 + 6 * S.blast_lv, (14 + 3 * sin(S.time * 31)) * (1 + S.blast_lv))
	burn_at(landed and target or nil, c, not rotor and not mine and (not ent or is_veh(ent)), facing, ent)
	if not C.destruction and ent and not is_ped(ent) then return end
	if C.heat_mode == 3 then
		S.loud = S.time
		if mine then return end
		if ent and is_ped(ent) then
			local dir = norm(sub(target, c))
			S.sever(ent, "all", dir)
			if not S.sever(ent, "head", dir) then kill(ent) end
		end
		if landed and ready(ent or "heat_blast", 0.33) then
			local lv = S.blast_lv
			local car = ent and is_veh(ent)
			if car then
				local x, y, z = nat("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", ent, -1)
				if x then target = add(target, mul({x, y, z}, dt)) end
			end
			snd("sentry_light_blast_shoot", 0.7, target)
			if C.destruction then boom(target, C.explosion, len(sub(target, S.me_at or target)) < 9 + 6 * lv and 0.05 or 0.7 + 0.8 * lv, true, 0) end
			if car then
				explode_car(ent)
				Carry.launch(ent, S.ped, norm(sub(target, c)), 36 + 24 * lv, function() end, true)
				snd(pick({"hPunch_1", "hPunch_2"}), 1, target)
			elseif ent then hit(ent, norm(sub(target, c)), 1.6 + 0.6 * lv, nil, nil, nil, true) end
			if lv > 0 then S.blast_wave(target, ent) end
		end
		return
	end
	local cuts = C.heat_mode == 2 or C.heat_mode == 5
	local wrecks = ent and is_veh(ent)
	if wrecks then return S.wreck.beam(ent, target, norm(sub(target, c)), dt, cuts) end
	if ent and C.heat_mode ~= 1 then
		local hs = S.hot[ent] or {t = 0}
		S.hot[ent] = hs
		hs.t, hs.seen = hs.t + dt, S.time
		if cuts and is_ped(ent) then
			if C.heat_mode == 5 and not S.wet(target) then Trail.body(ent) end
			return S.cut_on(ent, hs, target, norm(sub(target, c)), 0)
		end
		if hs.done or hs.t < 0.15 then return end
		hs.done = true
		local dir = norm(sub(target, c))
		if is_veh(ent) then snd("laser_cut_metal", 1.8, target) explode_car(ent)
		elseif C.heat_mode == 4 then if not S.sever(ent, "head", dir) then kill(ent) end
		end
		return
	end
	if ent then
		local hs = S.hot[ent] or {t = 0}
		S.hot[ent] = hs
		if is_ped(ent) and not S.wet(target) then Trail.body(ent) end
		hs.t, hs.seen = hs.t + dt, S.time
		if is_ped(ent) then S.cut_on(ent, hs, target, norm(sub(target, c)), 1.0, true)
		end
	end
end
local function busy() return GameMenu.open or S.wheel or Moves.now ~= nil or Driver.busy() end
local function key(k) return not busy() and vise.input.is_down(k) end
local press_cache, press_tick = {}, -1
local function pressed(k, always)
	if S.rebind and not GameMenu.open then return false end
	if busy() and not always then return false end
	if press_tick ~= clock then press_cache, press_tick = {}, clock end
	local v = press_cache[k]
	if v == nil then v = vise.input.just_pressed(k) press_cache[k] = v end
	return v
end
function S.drain()
	for id, k in pairs(K) do if id ~= "powers" and id ~= "menu" then pressed(k, true) end end
end
S.WHEEL_KEYS = {9, 20, 4, 5, 6, "DPAD_LEFT", "DPAD_RIGHT", "DPAD_UP", "DPAD_DOWN"}
for vk = 0x30, 0x5A do if vk < 0x3A or vk > 0x40 then table.insert(S.WHEEL_KEYS, vk) end end
vise.events.on("vi_emotes:pose", function(m)
	if type(m) ~= "table" or m.cmd ~= "wheel" and m.cmd ~= "wheel_ka" and m.cmd ~= "wheel_lock" then return end
	S.wheel_told = (m.cmd == "wheel_ka" or m.open == "1" or m.hold == "1") and clock or nil
end)
function S.wheel_tick()
	local function down(k) if type(k) == "string" then return vise.input.pad_is_down(k) end return vise.input.is_down(k) end
	local slow = not S.slow and (nat("MISC::_GET_SCRIPT_TIME_SCALE", "->f32") or 1) < 0.95
	if not slow then S.wheel_key = nil
	elseif not S.wheel_slow then
		for _, k in ipairs(S.WHEEL_KEYS) do
			local his = false
			for id, v in pairs(K) do his = his or v == k and id ~= "freelook" end
			if not his and down(k) then S.wheel_key = k break end
		end
	elseif S.wheel_key and not down(S.wheel_key) then S.wheel_key = nil end
	S.wheel_slow = slow
	if S.wheel_key or S.wheel_told and clock - S.wheel_told < 1.5 then S.wheel_t = clock end
	local open = clock - (S.wheel_t or -9) < 0.3
	if open and not S.wheel then
		vise.log("superman: another mod's wheel is open, the keys are its own")
		if clock - (S.freelook_t or -9) < 0.3 then S.freelook, S.freelook_t = not S.freelook, nil end
		S.stance_off = clock + S.MOOD_S
	end
	S.wheel = open
	if open then S.drain() end
end
S.pads, S.pad_was, S.pad_read = {}, {}, {}
for _, b in ipairs(Def.PADS) do S.pads[b[1]] = b[3] end
do
	local saved = vise.storage.get("pad_binds")
	if type(saved) == "table" then for k, v in pairs(saved) do if S.pads[k] and Def.pad_ok(v) then S.pads[k] = v end end end
end
function S.save_pads()
	local out = {}
	for _, b in ipairs(Def.PADS) do if S.pads[b[1]] ~= b[3] then out[b[1]] = S.pads[b[1]] end end
	vise.storage.set("pad_binds", out)
end
function S.pad_button(i)
	if S.pad_t ~= clock then S.pad_t, S.pad_read = clock, {} end
	local r = S.pad_read[i]
	if not r then
		local b = Def.PAD[i]
		local v = b.axis and vise.input.pad_axis(b[1]) or not b.axis and vise.input.pad_is_down(b[1]) and 1 or 0
		local hit
		if b.axis then hit = v > 0.5 and not S.pad_was[i] else hit = vise.input.pad_just_pressed(b[1]) end
		S.pad_was[i] = v > 0.5
		for _, k in ipairs(b.keys) do if (v > 0 or hit) and vise.input.is_down(k) then v, hit = 0, false end end
		r = {v, hit}
		S.pad_read[i] = r
	end
	return r[1], r[2]
end
function S.pad(id)
	local v = S.pads[id]
	local i, with = Def.pad_parts(v)
	if i == 0 then return 0, false end
	if with > 0 then
		if S.pad_button(with) <= 0.5 then return 0, false end
	else
		for _, o in pairs(S.pads) do
			local b, hold = Def.pad_parts(o)
			if hold > 0 and b == i and S.pad_button(hold) > 0.5 then return 0, false end
		end
	end
	return S.pad_button(i)
end
function S.pad_new(id) local _, hit = S.pad(id) return hit end
function S.menu_pad()
	if GameMenu.open then S.menu_pad_t = clock end
	S.pad_foreign = false
	if not GameMenu.open then for _, b in ipairs({"BACK", "TOUCHPAD", "START"}) do if vise.input.pad_is_down(b) then return -1 end end end
	if clock - (S.menu_pad_t or -99) > 1 or not vise.input.pad_connected() then return 0 end
	local v, kind = Def.PAD_ON, vise.input.pad_type()
	for i in ipairs(Def.PAD) do if S.pad_button(i) > 0.5 then v += 2 ^ (i - 1) end end
	S.pad_foreign = kind ~= "xbox"
	return v + ((kind == "dualshock" or kind == "dualsense") and Def.PAD_PS or 0) + (S.pad_foreign and Def.PAD_OTHER or 0)
end
function S.keep_pad()
	block("INPUT_MELEE_ATTACK", "INPUT_MELEE_ATTACK_LIGHT", "INPUT_MELEE_ATTACK_HEAVY", "INPUT_ENTER", "INPUT_JUMP", "INPUT_RELOAD", "INPUT_COVER",
		"INPUT_DUCK", "INPUT_OPEN_WHEEL_MENU", "INPUT_LOOK_BEHIND", "INPUT_NEXT_CAMERA", "INPUT_PHONE", "INPUT_MAP")
end
function S.launch_down()
	if S.charge_by == "pad" then return S.pad("dive") > 0.5 end
	return vise.input.is_down(K.fly)
end
S.hops = {took = false, lost = 0}
local press_next = careful("PAD::SET_CONTROL_VALUE_NEXT_FRAME", "i32,u32,f32->b")
function S.hop_tick(h)
	local o = S.hops
	if S.charge and S.charge_by == "key" and K.fly == 0x20 and (o.took or o.lost < 3) then block("INPUT_JUMP") end
	if not S.hop_t then return end
	local t = S.time - S.hop_t
	local at = coords(h)
	if S.flying or t > 1.2 then
		if not S.flying and not o.took then o.lost += 1 vise.log("superman: the game did not take the jump") end
		S.hop_t = nil
	elseif t > 0.05 and (nat("ENTITY::IS_ENTITY_IN_AIR", "h->b", h) == true or at and o.z and at[3] > o.z + 0.15) then
		if not o.took then o.took = true vise.log("superman: a tap of Space is still a jump") end
		S.hop_t = nil
	elseif t < 0.12 then press_next(0, vise.joaat("INPUT_JUMP"), 1.0) end
end
function S.uncharge()
	if not S.charge then return false end
	local crouched = S.crouched
	S.charge, S.crouched, S.charge_k = nil, nil, nil
	for i in ipairs(S.rocks or {}) do Fx.keep("charge_rocks" .. i, nil) end
	S.rocks = nil
	if S.charge_snd then vise.audio.stop(S.charge_snd) S.charge_snd = nil end
	if Moves.now and Moves.now.spec == Moves.CHARGE then Moves.cancel() end
	return crouched
end
local function pad_down(id) return busy() and 0 or (S.pad(id)) end
local function pad_hit(id) return not busy() and S.pad_new(id) end
local function pad_axis(a) return busy() and 0 or vise.input.pad_axis(a) end
local function shake(k)
	local name = vise.joaat(k >= 1 and "MEDIUM_EXPLOSION_SHAKE" or "SMALL_EXPLOSION_SHAKE")
	nat("CAMERA::SHAKE_GAMEPLAY_CAM", "i32,f32->", name >= 2147483648 and name - 4294967296 or name, 0.25 * k)
end
local FXS = {
	snd = snd, light = light, kill = kill, push = push, hit = hit,
	floor = ground_z, flies = S.flies,
	under = function(p, h) local q = S.cast({p[1], p[2], p[3] + 0.5}, {p[1], p[2], p[3] - 1}, h, {Anchor.object() or false}, 81) return q and q[3] or ground_z(p) end,
	blow = function(e, dir, power) Combat.impact(e, dir, power, feel({at = S.touch(e)})) end, sever = S.sever,
	shake = shake, flash = flash, ready = ready,
	once = Fx.once, aim = aim, head = head_at,
	ground = function(at, size) ground_fx(at, size) end,
	near = function(p, r) return closest_ped(p, r) or closest_car(p, r) end,
	pose = function(clip) set_pose(clip or (S.flying and "hover" or nil), not clip and 0.2 or nil) end,
}
FXS.body = function(e)
	local at, a, b = coords(e), tag_at(e, Carry.bone_tag("SKEL_Pelvis")), head_at(e)
	if at and a and b and len(sub(a, at)) < 3 and len(sub(b, at)) < 3 then return a, b end
end
FXS.fist = function(M)
	local me, to = coords(M.ped), is_veh(M.target) and M.side or coords(M.target)
	local best, d
	for _, name in ipairs(me and to and M.spec.limbs or {}) do
		local p = tag_at(M.ped, Carry.bone_tag(name))
		local l = p and len(sub(p, me)) < 3 and len(sub(p, to))
		if l and (not d or l < d) then best, d = p, l end
	end
	return best, me
end
FXS.stand = function(p)
	local q, n = S.cast({p[1], p[2], p[3] + 0.9}, {p[1], p[2], p[3] - 1.8}, S.ped, {Anchor.object() or false}, 17)
	return q and n and n[3] > 0.4 and q[3] or nil
end
FXS.walls = function(a, b)
	if not (C.solid and S.ray_ok) then return b end
	return (Solid.block(a, b, 0.5, function(p, q)
		local at, n, e, back = S.cast(p, q, S.ped, {Anchor.object() or false, Carry.held and Carry.held.e or false}, 81)
		if at and (back or n[3] <= 0.6) then return at, n, e, back end
	end))
end
FXS.between = function(a, p, e)
	if not S.ray_ok then return false end
	local at = S.cast(a, p, S.ped, {Anchor.object() or false, e}, 81)
	return at ~= nil and len(sub(p, at)) > 0.35
end
Moves.fx = FXS
Moves.reach.ground, Moves.reach.dims = ground_z, careful("MISC::GET_MODEL_DIMENSIONS", "u64,buf,buf->")
Moves.reach.cast = function(a, b) return S.cast(a, b, S.ped, {Anchor.object() or false, Carry.held and Carry.held.e or false}, 2) end
Carry.cast = function(a, b) return S.cast(a, b, S.ped, nil, 2) end
Carry.aim = function() return (aim(600, true)) end
Carry.view = function() local dir, _, _, cp = cam() return cp, dir end
Driver.setup({careful = careful, fx = FXS, bone_at = bone_at, h32 = Bridge.h32,
	land = function() if S.flying then local y = S.yaw land(S.ped, false) if y then set_rot(S.ped, 0, y) end end end,
	fly = function() if not S.flying then take_off(S.ped, false) end end})
Combat.car, Carry.size = closest_car, Moves.reach.size
local near_cars = careful("PED::GET_PED_NEARBY_VEHICLES", "h,buf->")
local cars, cars_t, cars_n = {}, -1, -1
FlightFx.fireless = function() return S.ped and (nat("DECORATOR::DECOR_GET_INT", "h,i32->i32", S.ped, Bridge.h32("sm_sea")) or 0) >= 1 end
S.real = function(c) return exists(c) and nat("DECORATOR::DECOR_GET_INT", "h,i32->i32", c, Bridge.h32("sm_ver")) ~= 1 end
People.near = careful("PED::GET_PED_NEARBY_PEDS", "h,buf,i32->")
People.near_t, People.said = -1, 0
local function within(c, at)
	local s = Moves.reach.size(c)
	if s[2][2] - s[1][2] < 7.5 or s[2][3] - s[1][3] < 2.3 then return false end
	local o = Trail.offset(c, at)
	return o ~= nil and o[1] > s[1][1] + 0.3 and o[1] < s[2][1] - 0.3 and o[2] > s[1][2] + 0.3 and o[2] < s[2][2] - 0.3 and o[3] > s[1][3] and o[3] < s[2][3] - 0.35
end
function S.aboard(e)
	local at = coords(e)
	if not at then return nil end
	if nat("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", e, false, false, false) == true then
		local c = nat("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", e, false)
		return exists(c) and c or nil
	end
	for c, v in pairs(People.list) do
		if v.long and len(sub(v.at, at)) < 25 and exists(c) and within(c, at) then return c end
	end
	if nat("PED::IS_PED_ON_VEHICLE", "h,b->b", e, false) == true then
		local _, _, c = S.cast(at, {at[1], at[2], at[3] - 2.5}, e, nil, 2)
		if c and is_veh(c) and within(c, at) then return c end
	end
	return nil
end
function S.whole(e)
	if not e or is_veh(e) then return e end
	local c = S.aboard(e)
	if c and ready("aboard_said", 5) then vise.log("superman: somebody in a vehicle: it is taken, not them; on a seat: " .. tostring(nat("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", e, false, false, false))) end
	return c and S.real(c) and c or e
end
People.fn = {whole = S.whole, long = function(c)
	local s = Moves.reach.size(c)
	local l = (s[2][2] - s[1][2]) / 2
	if l < 3.75 then return nil end
	local x, y, z = nat("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", c)
	return x and mul({x, y, z}, l - 1.5) or nil
end, driver = function(car)
	local e = nat("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", car, -1)
	return e and exists(e) and e or nil
end, riders = function(car, last)
	local all = {}
	for i = -1, last or 2 do
		local e = nat("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", car, i)
		if e and exists(e) and e ~= S.ped then table.insert(all, e) end
	end
	return all
end, killed = function(e)
	if not exists(e) then return nil end
	return nat("PED::IS_PED_DEAD_OR_DYING", "h,b->b", e, true) == true
end, find = closest_ped, peds = function(now)
	if now - People.near_t < 0.25 and now >= People.near_t then return nil end
	People.near_t = now
	local all, hub = {}, {}
	for e, v in pairs(People.list) do if not v.car and not v.dead then table.insert(hub, e) end end
	local e = hub[math.random(max(#hub, 1))]
	for _, from in ipairs({S.ped, e and exists(e) and e or nil}) do
		for _, p in ipairs(Cars.near(from, function(who, out) People.near(who, out, 0) end)) do
			if People.list[p] then table.insert(all, p)
			elseif exists(p) and p ~= S.ped and not (Carry.held and p == Carry.held.e) then
				local at = coords(p)
				if at and S.me_at and len(sub(at, S.me_at)) >= 0.8 then table.insert(all, p) end
			end
		end
	end
	if #all > People.said * 2 then People.said = #all vise.log("superman: people near: " .. #all .. ", known: " .. People.n) end
	return all
end, cars = function(now)
	if now - cars_t < 0.25 and now >= cars_t then return cars end
	cars_t, People.near_t = now, now - 0.125
	cars = {}
	for _, c in ipairs(Cars.near(S.ped, near_cars)) do if S.real(c) then table.insert(cars, c) end end
	local far = {}
	for e, v in pairs(People.list) do if not v.car and not v.dead and len(sub(v.at, S.me_at or v.at)) > 40 then table.insert(far, e) end end
	local e = far[math.random(max(#far, 1))]
	for _, c in ipairs(exists(e) and Cars.near(e, near_cars) or {}) do if S.real(c) then table.insert(cars, c) end end
	if (#cars > 0) ~= (cars_n > 0) then cars_n = #cars vise.log("superman: cars near him: " .. #cars) end
	return cars
end, ride = function(e)
	return S.aboard(e)
end, dead = function(e)
	return nat("PED::IS_PED_DEAD_OR_DYING", "h,b->b", e, true) == true and nat("PED::IS_PED_HUMAN", "h->b", e) ~= false
		and not S.aboard(e)
end, ground = ground_z, coords = coords, alive = function(e, car)
	if car then return nat("ENTITY::IS_ENTITY_DEAD", "h->b", e) ~= true and not (Carry.held and Carry.held.e == e) end
	return Carry.posable(e) and not S.aboard(e)
end}
for _, clip in ipairs(Moves.clips()) do Poses.add(clip) end
for _, p in ipairs(Moves.PUNCHES) do if p.file then Poses.add(p.clip, false, p.file, p.from) end end
Poses.add("s_elbowspin") Poses.add("p_left", false, "s_heavy", 0.92)
Poses.add("s_charge", false, "s_charge", 2.35) Poses.STATES.s_charge.blend_in = 0.3
Poses.STATES.s_charge.rate = 0.08
Poses.add("s_slap") Poses.add("gentle", true, "carry") Poses.add("carried", true) Poses.add("flycarried", true)
Poses.add("flycarry", true) Poses.STATES.flycarry.flat = true
local seen = {}
S.sees = function(e)
	local was = seen[e]
	if was and S.time - was.t < 0.15 and S.time >= was.t then return was.v end
	if S.seen_t ~= floor(S.time / 10) then S.seen_t, seen = floor(S.time / 10), {} end
	local at = mark_at(e) or coords(e)
	local _, _, _, cp = cam()
	local v = at == nil
	for _, up in ipairs({0, 0.6}) do
		if v then break end
		local to = {at[1], at[2], at[3] + up}
		local p = S.cast(cp, to, S.ped, {Anchor.object() or false, Carry.held and Carry.held.e or false}, 17)
		v = not p or len(sub(p, to)) < 1
	end
	local last = v and S.time or was and was.last or -9
	v = S.time - last < (e == S.lock and 1.2 or 0.6)
	seen[e] = {t = S.time, v = v, last = last}
	return v
end
S.how = function() return {who = C.target_who, by = C.target_by} end
local function lock_on()
	if S.lock and (not S.look or S.look == S.lock) then S.lock, S.auto_off = nil, C.auto_lock > 1 return end
	if S.auto_off then S.auto_off = nil return end
	local dir, _, _, cp = cam()
	local e = S.look or People.look(cp, dir, S.me_at or cp, 0.35, 300, nil, true, S.sees, S.how()) or select(2, aim(300))
	e = S.whole(e)
	if e and (C.target_who == 1 or is_veh(e) == (C.target_who == 3)) and S.sees(e) then S.lock = e snd("glowingEyes_on", 1.5) end
end
local AUTO = {false, 2, 3, 1}
S.auto_tick = function(cp, dir)
	if S.lock and S.lock ~= S.auto then S.auto = nil return end
	local who = AUTO[C.auto_lock]
	if not who then S.auto_off = nil end
	if not who or S.auto_off or S.gun then S.lock, S.auto = nil, nil return end
	if S.heat then
		local at = S.lock and not S.freelook and S.lock_at
		if at and dot(dir, norm(sub(at, cp))) < 0.7 then S.lock, S.lock_at, S.auto = nil, nil, nil end
		return
	end
	if not ready("auto_lock", 0.2) then return end
	local v = S.lock and People.list[S.lock]
	if v and not v.dead and (S.dash or Moves.now) then return end
	S.lock = People.look(cp, dir, S.me_at or cp, 0.6, 100, nil, true, S.sees, {who = who, by = C.target_by, alive = true, on = S.lock or false})
	S.auto = S.lock
end
local function lock_tick()
	if not S.lock then return end
	if ready("aboard", 0.5) then S.lock = S.whole(S.lock) end
	local at = S.lock ~= People.held and exists(S.lock) and coords(S.lock)
	if not at or len(sub(at, S.me_at or at)) > 500 or not S.sees(S.lock) then S.lock, S.lock_at = nil, nil return end
	S.lock_at = mark_at(S.lock) or at
end
local solid_at, solid_ok = careful("MISC::IS_POSITION_OCCUPIED", "v3,f32,b,b,b,b,b,h,b->b")
local function occupied(p, with_cars)
	return solid_at(p[1], p[2], p[3] + 0.15, 0.45, true, with_cars, false, true, false, Anchor.object() or S.ped, false) == true
end
function S.damp(v, a, want, w, dt)
	local out, acc, e = {}, {}, math.exp(-w * dt)
	for i = 1, 3 do
		local c = v[i] - want[i]
		local t = (a[i] + w * c) * dt
		out[i], acc[i] = want[i] + (c + t) * e, (a[i] - w * t) * e
	end
	return out, acc
end
function S.leans(r, u)
	local function over(v, name, on, off) return v > (S.pose_state == name and off or on) and name end
	return over(-r, "fast_left", 0.5, 0.18) or over(r, "fast_right", 0.5, 0.18) or over(u, "fast_up", 0.6, 0.15) or over(-u, "fast_down", 0.6, 0.15)
end
function S.fights(yaw, v)
	if S.time - (S.fight_t or -99) >= S.MOOD_S then return nil end
	local a, b = v[2] * cos(yaw) - v[1] * sin(yaw), v[1] * cos(yaw) + v[2] * sin(yaw)
	local side = S.pose_state == "fight_left" or S.pose_state == "fight_right"
	local want = abs(b) > abs(a) * (side and 0.8 or 1.25) and (b < 0 and "fight_left" or "fight_right") or a < 0 and "fight_back" or "fight_ahead"
	return Poses.there(want) and want or nil
end
S.OTHER = {0x20, 0x46, 0x43, 0x09, 0x11, 0x45, 0x51, 0x52, 0x02}
function S.steps(pose) return pose ~= nil and string.sub(pose, 1, 5) == "walk_" end
function S.stride()
	for _, k in ipairs(S.OTHER) do if key(k) then return nil end end
	local x = pad_axis("LX") + (key(K.d) and 1 or 0) - (key(K.a) and 1 or 0)
	local y = pad_axis("LY") + (key(K.w) and 1 or 0) - (key(K.s) and 1 or 0)
	if abs(x) + abs(y) <= 0.2 then return S.steps(S.pose_state) and S.pose_state or nil end
	local _, _, yaw = cam()
	local to = (math.atan2(-x, y) + yaw - (S.lock_yaw() or yaw)) / (math.pi / 4)
	local now = S.steps(S.pose_state) and tonumber(string.sub(S.pose_state, 6, 6))
	if not now or abs((to - now + 4) % 8 - 4) > 0.65 then now = floor(to + 0.5) % 8 end
	return "walk_" .. now .. (key(0x10) and "+" or "")
end
function S.stand(h, dt)
	local was, steps = S.pose_state, nil
	local k = S.flying and 0 or clamp((S.held_up or 0) + (S.steps(was) and dt or -dt) * 4, 0, 1)
	if k > 0 or (S.held_up or 0) > 0 then Poses.upright(h, k, tag_at, Carry.bone_tag) end
	S.held_up = k
	if was and was ~= "laser" and was ~= "stance" and not S.steps(was) then return end
	local want
	if S.heat then
		if S.steered then steps = S.stride() end
		want = steps or "laser"
	elseif S.time - (S.struck_t or -99) < S.MOOD_S and S.time > (S.stance_off or 0) then want = "stance" end
	if want and (S.flying or S.steered and not steps or S.gun or S.charge or S.sprint or S.dash or S.hop_t or S.down() or S.dazed or S.arc or Carry.held or Carry.foot
		or Moves.now or Driver.busy()) then want = nil end
	if want == "stance" then
		local other = false
		for _, k in ipairs(S.OTHER) do other = other or key(k) end
		for i in ipairs(Def.PAD) do other = other or S.pad_button(i) > 0.5 end
		if other then S.stance_off, want = S.time + 1.5, nil end
	end
	if want and (not steps and S.held_up == 0 and (nat("ENTITY::GET_ENTITY_SPEED", "h->f32", h) or 0) > 0.6 or nat("ENTITY::IS_ENTITY_IN_AIR", "h->b", h) == true or nat("PED::IS_PED_RAGDOLL", "h->b", h) == true
		or S.swims(h) == true or not Poses.there(want)) then want = nil end
	if want ~= was then set_pose(want, (steps or S.steps(was)) and 0.25 or was == "laser" and (want and 0.4 or 0.45) or was and 0.3 or nil) end
end
function S.fly_cam(h, dir, far)
	local skip, see = {Anchor.object() or false, Carry.held and Carry.held.e or false}, cam()
	local keep = S.ray_ok and not S.cast(S.pos, add(S.pos, mul(see, -3.4)), h, skip, 83) and 200000 or 0
	if not far or S.freelook then return keep > 0 and 501 + keep or 0 end
	local back, near = 2.5, 0
	if S.ray_ok then
		local p = S.cast(S.pos, add(S.pos, mul(dir, -5.5 - back)), h, skip, 81)
		if p then back, near = clamp(len(sub(p, S.pos)) - 5.5, 0, back), 1 end
	end
	return 1 + floor(clamp(S.roll * 0.2 / RAD, -15, 15) * 10 + 500.5) + 1000 * floor(back * 10 + 0.5) + 100000 * near + keep
end
local function flight(h, dt)
	local smooth = true
	local dir, _, yaw = cam()
	if S.freelook and (not S.heat or S.lock and not S.gun) then dir, yaw = S.way[1], S.way[2] else S.way = {dir, yaw} end
	local right = {cos(yaw), sin(yaw), 0}
	local f = (key(K.w) and 1 or 0) - (key(K.s) and 1 or 0) + pad_axis("LY")
	local sd = (key(K.d) and 1 or 0) - (key(K.a) and 1 or 0) + pad_axis("LX")
	local vert = (key(K.up) and S.time - (S.takeoff_t or -9) > 0.35 and 1 or 0) - (key(K.down) and 1 or 0)
	vert += pad_down("up") - pad_down("down")
	f, sd, vert = clamp(f, -1, 1), clamp(sd, -1, 1), clamp(vert, -1, 1)
	if pressed(K.freelook) or pad_hit("freelook") then
		S.freelook, S.freelook_t = not S.freelook, clock
		vise.log("superman: freelook " .. (S.freelook and "on" or "off"))
	end
	if S.beside then
		S.left, S.left_t = S.beside.e, S.time + 1.5
		if S.dash or Carry.held or abs(f) + abs(sd) + abs(vert) > 0.2 or not S.flies(S.beside.e) then S.beside = nil end
	end
	local go = S.dash or S.beside
	if go and (S.time >= go.until_t or not exists(go.e)) then S.dash, S.beside, go = nil, nil, nil end
	local function spared(e) return go and go.e == e or S.time < (S.left_t or 0) and S.left == e end
	if S.dash and not S.dash.v then Moves.reach.forget() end
	local ahead = f > 0.2 and not S.boost
	if S.fast_tap then
		if C.fly_pose == 1 and S.rushed and S.gear < S.GEARS and S.time - S.rush_t >= LAUNCH_S then S.rush_t = S.time end
		S.gear, S.gear_wait = min(S.gear + 1, S.GEARS), S.time + 1
	end
	if ahead then S.gear_wait = 0 elseif S.time >= S.gear_wait then S.gear = 0 end
	local fast = S.gear > 0 and ahead and not go
	if not fast then S.rush_t, S.rushed = nil, false elseif not S.rush_t then S.rush_t = S.time end
	if fast and Carry.held then S.rush_t = -LAUNCH_S end
	local launching = fast and not Carry.held and S.time - S.rush_t < LAUNCH_S
	if fast and not launching and not S.rushed then S.rushed = true end
	if S.gear >= 2 and fast and not launching and not S.hyper then
		S.hyper = true
		snd("sonic_boom_v2", 1.2)
	end
	if not fast or S.gear < 2 then S.hyper = false end
	local speed = launching and (S.rushed and S.reached or smooth and C.speed + max(0, C.fast_speed - C.speed) * 0.3 or C.speed * 0.6) or S.hyper and C.hyper_speed + max(0, S.TOP - C.hyper_speed) * (S.gear - 2) / (S.GEARS - 2) or (fast and C.fast_speed or C.speed)
	if not launching then S.reached = speed end
	local want, there
	if go then
		go.to = go.door and Driver.door(go.e) or nil
		go.over = go.to and (S.wreck.is_heli(go.e) and Driver.under(go, S.pos) or not S.wreck.is_air(go.e) and Driver.over(go, S.pos))
		local d
		want, d = Moves.reach.steer(go, S.pos, S.vel, dt, C.hyper_speed)
		there = d < (go.door and 1.2 or 0.9) and not go.over
		go.eta = d / max(len(S.vel), 1)
		if go.door and d < 9 then S.see_door(Driver.side(go.e), dt) end
	else
		local hl = sqrt(f * f + sd * sd)
		if hl > 1 then f, sd = f / hl, sd / hl end
		want = add(add(mul(dir, f * speed), mul(right, sd * speed * 0.6)), {0, 0, vert * C.up_speed})
	end
	if S.boost then
		if S.boost.hold then
			S.boost.t = S.time
			if GameMenu.open or not S.launch_down() then S.boost.hold, S.boost.s = false, 0.6 end
		end
		local x = (S.time - S.boost.t) / S.boost.s
		if x >= 1 or go or vert < 0 then S.boost = nil
		else want = add(add(mul({-sin(yaw), cos(yaw), 0}, f * C.speed), mul(right, sd * C.speed * 0.6)), {0, 0, S.boost.v * (1 - x * x)}) end
	end
	local lt = S.lift_t and (S.time - S.lift_t) / LIFT_S
	if lt and lt < 1 then want[3] += S.lift_by * 12 * lt * (1 - lt) ^ 2 / LIFT_S else S.lift_t = nil end
	if S.caught and (fast or go or len(S.vel) < 2) then S.caught = nil end
	local k = 1 - math.exp(-(S.hyper and 6 or S.caught and 3 or 4) * dt)
	if S.vel ~= S.flown or go or S.boost then S.acc = {0, 0, 0} end
	if smooth and not (go or S.boost or S.caught) then
		local v, to = len(S.vel), len(want)
		S.vel, S.acc = S.damp(S.vel, S.acc, want, fast and to > v and 3 + 3 * v / to or (fast or v > C.speed * 1.2) and 5 + v / 200 or S.EASE, dt)
	else S.vel = (go or S.boost) and want or lerp(S.vel, want, k) end
	if S.hulled and (go or ready("hulled", 0.1)) then S.hulled = not go and S.in_body(S.pos, S.hulled) or nil end
	if S.hulled then S.vel[3] = max(S.vel[3], 3) end
	local rel = go and go.near and sub(S.vel, go.v) or S.vel
	local spd = len(S.vel)
	local nextp = add(S.pos, mul(S.vel, dt))
	local way = S.vel
	local ram = (fast and (S.rushed or not launching)) or (go and not go.near)
	local slow = not ram and not go
	local function met(n)
		local into = -dot(S.vel, n)
		if into > 0 then S.vel = add(S.vel, mul(n, into)) end
		S.acc = add(S.acc, mul(n, max(0, -dot(S.acc, n))))
		if n[3] < -0.3 then S.boost = nil end
		if ram and into > 25 and abs(n[3]) < 0.6 and ready("wall", 0.6) then
			S.smash(add(nextp, mul(n, -0.5)), n, into)
			shake(0.5)
		end
		if go and len(sub(S.vel, go.v)) < (go.near and 1.5 or 4) then S.dash, S.beside = nil, nil end
	end
	local deck
	if C.solid and spd > 0.01 then
		local skip = {Anchor.object() or false, Carry.held and Carry.held.e or false}
		local walls
		local hits = slow and not S.hulled and 83 or 81
		nextp, walls = Solid.block(S.pos, nextp, (S.mode == "fast" or S.mode == "hyper") and 0.9 or 0.5, function(a, b)
			local p, n, e, back = S.cast(a, b, h, skip, hits)
			for _ = 1, 3 do
				if not (e and S.burst(e, spd)) then break end
				local d = sub(b, p)
				if len(d) < 0.3 then return nil end
				p, n, e, back = S.cast(add(p, mul(norm(d), 0.2)), b, h, skip, hits)
			end
			if e and not back and n[3] > 0.6 and a[3] - p[3] > 0.8 and len(sub(a, S.pos)) == 0 then deck = p[3] end
			if back and (S.backs or 0) < 10 and ready("back_log", 5) then
				S.backs = (S.backs or 0) + 1
				vise.log(string.format("superman: flew into the back of a surface at %.1f %.1f %.1f", p[1], p[2], p[3]))
			end
			return p, n, e, back
		end)
		for _, n in ipairs(walls) do met(n) end
		S.jam = slow and not S.hulled and len(want) > 1 and len(sub(nextp, S.pos)) < len(want) * dt * 0.15 and (S.jam or 0) + dt or 0
		if S.jam > 0.4 then S.jam, S.hulled = 0, S.in_body(S.pos) end
	end
	if C.solid and not ram and not S.hulled then for e, v in pairs(People.list) do
		if v.car and v.at and len(sub(v.at, S.pos)) < 14 and not (go and go.door and go.e == e) and not (Carry.held and Carry.held.e == e)
			and exists(e) and not S.wreck.is_air(e) and len(Moves.reach.velocity(e)) > 0.5 then nextp, S.vel = Moves.reach.shove(e, S.pos, nextp, S.vel, dt) end
	end end
	if C.destruction then for e, v in pairs(People.list) do
		if v.car and v.at and len(sub(v.at, S.pos)) < 14 and not (go and go.door and go.e == e) then
			if S.is_heli(e, v) and S.wreck.fly(e, S.pos, nextp) then
				snd(pick({"hPunch_1", "hPunch_2"}), 1, nextp)
				vise.log("superman: flew into a rotor: it snaps")
			end
		end
	end end
	local g = ground_z(nextp) or ground_z(add(nextp, {0, 0, 6}))
	if deck then g = max(g or deck, deck) end
	local w = FlightFx.water_z({nextp[1], nextp[2], max(S.pos[3], nextp[3], S.under and S.sea or -1e9) + 2})
	S.over_water = (w ~= nil and (g == nil or w > g)) or false
	local deep = S.over_water and (g == nil or w - g > 1.5)
	if S.over_water and not (S.under or go) and vert >= 0 and want[3] > -0.25 * len(want) and S.pos[3] > w + 0.5 and nextp[3] < w + 1 then
		nextp[3], S.vel[3] = max(nextp[3], min(w + 1, S.pos[3] + 8 * dt)), max(S.vel[3], 0)
	end
	if C.solid and S.ray_ok and g and g > nextp[3] then
		local p, _, _, back = S.cast(nextp, {nextp[1], nextp[2], g + 1}, h, {Anchor.object() or false, Carry.held and Carry.held.e or false}, 81)
		if p and not back then g = nil end
	end
	local along = sqrt(S.vel[1] ^ 2 + S.vel[2] ^ 2)
	local down = (vert < 0 and along < 8) or (S.vel[3] < -14 and -S.vel[3] > spd * 0.8)
	if g and down and not deep and S.vel[3] < -0.05 and nextp[3] - g < 1.1 and not S.dash then
		S.pos = {nextp[1], nextp[2], g + 1.0}
		if S.anchored then Anchor.stop(h) S.anchored = false end
		nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", h, S.pos[1], S.pos[2], S.pos[3], false, false, false, 0.0)
		local hard = S.vel[3] < -14 and g ~= deck
		local impact = -S.vel[3]
		if not hard then snd(S.vel[3] < -7 and "jump_exp" or "bPunch_2", S.vel[3] < -7 and 0.5 or 0.9, S.pos) end
		S.vel = {S.vel[1] * 0.3, S.vel[2] * 0.3, 0}
		land(h, hard, impact)
		return spd
	end
	local low_by = g and Carry.dragging and not S.over_water and want[3] <= 0.25 * len(want) and S.DRAG_H or 1.0
	if low_by ~= 1.0 then nextp[3], S.vel[3] = max(g + low_by, min(nextp[3], S.pos[3]) - 8 * dt), 0 end
	if g and nextp[3] < g + low_by then
		nextp[3] = g + low_by
		S.vel[3] = max(S.vel[3], 0)
	end
	if S.over_water then
		S.sea = w
		local d = nextp[3] - w
		local under = d < -0.3 or (S.under and d < 0.3) or false
		if under ~= S.under then
			S.under = under
			if deep then FlightFx.splash({nextp[1], nextp[2], w}, spd, not under, S.vel) end
		end
	elseif S.under and nextp[3] > S.sea then S.under = false end
	if S.under then
		if not S.breath then S.breath = true S.breathe(h, 1e6) end
	end
	local BUMP = 8
	local car
	if spd > BUMP and S.ray_ok and not (go and go.near) then
		local to = norm(way)
		local thing
		local e = Solid.ram(S.pos, nextp, to, function(a, b)
			local p, n, e = S.cast(a, b, h, {Anchor.object() or false, Carry.held and Carry.held.e or false}, 83)
			if not e then return p, n end
			if is_veh(e) then thing = false return p, n, e end
			if S.burst(e, spd) then return p, n end
			thing = S.is_thing(e) == true
			return p, n, thing and e or nil
		end)
		if e and thing then
			if not spared(e) and ready(e, 0.5) then
				Carry.wake(e)
				local v = add(mul(to, min(40, spd)), {0, 0, 1 + spd * 0.06})
				push(e, v)
				nat("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", e, v[1], v[2], v[3])
				snd("bPunch_2", clamp(spd / 40, 0.3, 0.9), nextp)
				Fx.once("core", "col_bang_metal", add(nextp, to), 1.0)
			end
		elseif e and ram then car = e
		elseif e and not spared(e) and dot(sub(way, Moves.reach.velocity(e)), to) > BUMP and ready(e, 1.5) then hit(e, to, spd / 14, false, false, true) end
	end
	if ram and spd > 12 then
		local to = norm(S.vel)
		for d = 2.5, 2.5 + spd * dt, 4 do
			local ahead = add(S.pos, mul(to, d))
			local e = car or not S.ray_ok and closest_car(ahead, 2.5) or nil
			if e and not spared(e) and ready(e, 1.5) then
				hit(e, to, clamp(spd / 14, 1, 7), false, false, true)
			end
			e = spd > 25 and closest_ped(ahead, 2.0)
			if e and not (spared(e) or spared(nat("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", e, false))) and ready("crash", 0.25) then hit(e, to, clamp(spd / 40, 1, 4)) end
		end
	end
	if C.solid and not S.ray_ok and solid_ok() then
		local n
		nextp, n = Solid.move(S.pos, nextp, function(p) return occupied(p, slow and not Carry.held) end)
		if n then met(n) end
	end
	S.pos = nextp
	S.bob_w = (S.bob_w or 0) + (((spd < 2) and 1 or 0) - (S.bob_w or 0)) * min(1, dt * 1.2)
	local bob = S.bob_w * (sin(S.time * 1.05) * 0.08 + sin(S.time * 1.9 + 1) * 0.02)
	local how = MOVES[S.move_i or 1]
	if how == "velocity" then
		local at = coords(h)
		if at then
			local err = sub({S.pos[1], S.pos[2], S.pos[3] + bob}, at)
			if len(err) > 12 then
				nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", h, S.pos[1], S.pos[2], S.pos[3], false, false, false, 0.0)
				S.pose_state = nil
			else
				local v = add(S.vel, mul(err, 4))
				nat("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", h, v[1], v[2], v[3])
			end
		end
	elseif how == "deferred" then
		nat("ENTITY::_SET_ENTITY_COORDS_NO_OFFSET_DEFERRED", "h,v3,b,b,b,f32->", h, S.pos[1], S.pos[2], S.pos[3] + bob, false, false, false, 0.0)
	else
		local on = not Anchor.failed() and Anchor.holding()
		if on ~= (S.anchored or false) then
			S.anchored = on
			freeze(h, not on)
			vise.log("superman: flight " .. (on and "on the anchor" or "by warping"))
		end
		if not on then
			nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", h, S.pos[1], S.pos[2], S.pos[3] + bob, false, false, false, 0.0)
			if C.pose and S.pose_state then Poses.refresh(h) end
		end
	end
	local m = S.mode
	local hs = sqrt(rel[1] * rel[1] + rel[2] * rel[2])
	local mode
	if S.hyper then mode = "hyper"
	elseif S.boost and S.boost.v > 60 then mode = "fast"
	elseif (go and not go.near) or (fast and (S.rushed or not launching)) then mode = "fast"
	elseif hs > 5 or (m == "fly" and hs > 2) then mode = "fly"
	else mode = "hover" end
	local was_flat = m == "fast" or m == "hyper"
	if mode ~= m and not was_flat and mode ~= "fast" and S.time - (S.mode_t or 0) < 0.35 and m ~= "ground" then mode = m end
	if go then S.brake_t = nil elseif was_flat and mode ~= "fast" and mode ~= "hyper" then
		S.brake_t, S.brake_hard = S.time, (m == "hyper" or f < -0.2) and Poses.there("brake2")
	end
	local thrown = Carry.facing()
	local dy = (thrown and math.atan2(-thrown[1], thrown[2]) or go and go.yaw or (mode == "hover" or mode == "fly") and not (Carry.held and not Carry.held.ped) and S.lock_yaw() or yaw) - (S.yaw or yaw)
	if dy > math.pi then dy -= 2 * math.pi elseif dy < -math.pi then dy += 2 * math.pi end
	S.yaw = (S.yaw or yaw) + dy * min(1, dt * (S.heat and 22 or thrown and 16 or smooth and fast and 7 or 10))
	yaw = S.yaw or yaw
	local turn = yaw - (S.last_yaw or yaw)
	if turn > math.pi then turn -= 2 * math.pi elseif turn < -math.pi then turn += 2 * math.pi end
	S.last_yaw = yaw
	local state
	local low = g and S.pos[3] - g < 2.6
	Carry.tackling = (Carry.held and Carry.held.ped and (mode == "fast" or mode == "hyper")) or false
	Carry.lasered = Carry.tackling and S.heat and not Carry.held.gentle and not Carry.held.body and Poses.there("grablaser")
	if Carry.move() then state = Carry.move()
	elseif Carry.tackling and Carry.held.gentle then state = "flycarry"
	elseif Carry.tackling and low and not S.over_water then
		state = "drag"
		local H = Carry.held
		H.dragged = (H.dragged or 0) + dt
		if ready("drag_fx", 0.07) then
			local at = {S.pos[1] + S.vel[1] * dt, S.pos[2] + S.vel[2] * dt, g + 0.1}
			Fx.once("core", "debris_dust", at, 1.3) Fx.once("core", "col_bang_concrete", at, 1.2)
		end
		if ready("drag_shake", 0.3) then shake(0.5) end
		if H.dragged > 2.5 and not H.popped then
			H.popped = true
			if not S.sever(H.e, "head", norm(S.vel)) then kill(H.e) end
		end
	elseif Carry.tackling then state = Carry.lasered and "grablaser" or "tackle"
	elseif Carry.held then state = Carry.held.gentle and "gentle" or Carry.held.ped and "carry" or "lift"
	elseif S.dash and go and not (go.grab or go.door) and go.eta < 0.8 and Poses.there("strike") then state = "strike"
	elseif launching then state = "launch"
	elseif mode == "fast" or mode == "hyper" then
		S.lean = C.fly_pose == 3 and S.leans(S.roll or 0, S.tilting and S.tilting[1] or 0) or nil
		if S.lean and not Poses.there(S.lean) then S.lean = nil end
		state = S.lean or mode
	elseif S.heat and Poses.there(C.heat_mode == 3 and "laser_blast" or "laser_fly") then state = C.heat_mode == 3 and "laser_blast" or "laser_fly"
	elseif S.brake_t and S.brake_hard and S.time - S.brake_t < 1.6 and (spd > 10 or S.time - S.brake_t < 0.6) then state = "brake2"
	elseif S.brake_t and not S.brake_hard and S.time - S.brake_t < BRAKE_S then state = "brake"
	else state = mode == "fly" and (S.fights(yaw, rel) or "move") or "hover" end
	Carry.dragging = state == "drag"
	S.blood_trail(Carry.dragging and {S.pos[1], S.pos[2], g + 0.03} or nil)
	loop("drag1", Carry.dragging, 0.8)
	local pitch_to, roll_to
	if state == "strike" then pitch_to, roll_to = math.atan2(S.vel[3], hs), 0
	elseif Poses.flat(state) or not C.pose then
		pitch_to = spd > 4 and math.atan2(S.vel[3], hs) or 0
		if not C.pose then pitch_to = (pitch_to - 90 * RAD) * clamp(spd / C.speed, 0, 1) end
		S.turning = lerp({S.turning or 0, 0, 0}, {turn / dt, 0, 0}, 1 - math.exp(-8 * dt))[1]
		roll_to = smooth and clamp(sd * 0.4 - S.turning * 0.7, -1.35, 1.35) or clamp(-turn / dt * 0.45, -1.2, 1.2)
	else
		pitch_to, roll_to = state == "launch" and 0 or clamp(math.asin(clamp((thrown or dir)[3], -1, 1)), -80 * RAD, 80 * RAD), 0
	end
	Carry.leans = C.pose and (thrown or Carry.held and not Carry.held.ped) and true or false
	if smooth and not Carry.leans then
		local at = {S.pitch, S.roll or 0, 0}
		at, S.tilting = S.damp(at, S.tilting or {0, 0, 0}, {pitch_to, roll_to, 0}, S.heat and not Poses.flat(state) and 16 or 7, dt)
		S.pitch, S.roll = at[1], at[2]
	else
		S.pitch += (pitch_to - S.pitch) * min(1, dt * (Carry.leans and 12 or 7))
		S.roll, S.tilting = (S.roll or 0) + (roll_to - (S.roll or 0)) * min(1, dt * 5), nil
	end
	S.cam_way, S.flown = S.fly_cam(h, dir, smooth and (fast or Poses.flat(state))), S.vel
	local p, y, r = S.righted(S.pitch, yaw, S.roll)
	S.turned = {p, y, r}
	if S.anchored then
		Anchor.rot_scale = rot_deg and (1 / RAD) or 1
		Anchor.move({S.pos[1], S.pos[2], S.pos[3] + bob}, p, y, r)
	else
		set_rot(h, p, y, r)
	end
	FlightFx.tick(h, S.pos, S.vel, mode, g and not S.under and (S.pos[3] - 1.0 - g) or 99)
	block("INPUT_JUMP", "INPUT_DUCK", "INPUT_SPRINT")
	if mode ~= S.mode then
		S.mode_t = S.time
		if mode == "hyper" then snd("supersonicStart", 0.8)
		elseif mode == "fast" and S.mode ~= "hyper" and not S.boost then snd("fastFlight_start", 0.8)
		elseif S.mode == "fast" then snd("fastFlight_fadeoff", 0.7)
		elseif S.mode == "hyper" and not fast then snd("fasterFlight_fadeoff", 2) snd("supersonicEnd", 1) end
		S.mode = mode
	end
	loop("fasterFlight_loop", mode == "hyper", 2)
	loop("fastFlight_loop", mode == "fast", 0.8)
	local soft = smooth and not Carry.held and (Poses.flat(state) and (S.pose_state == "launch" and (C.fly_pose == 1 and 0.3 or 0.6) or 0.45) or (state == "brake" or state == "brake2") and 0.35
		or (S.pose_state == "brake" or S.pose_state == "brake2") and 0.6 or state == "launch" and 0.2 or Poses.flat(S.pose_state) and 0.35
			or (S.pose_state == "laser_fly" or S.pose_state == "laser_blast") and 0.55 or (state == "laser_fly" or state == "laser_blast") and 0.3)
	set_pose(state, soft or state == "launch" and S.rushed and 0.2 or nil)
	if there and S.dash and (Anchor.failed() or Anchor.ready() or S.time - (S.takeoff_t or 0) > 1) then
		S.dash = nil
		S.vel = add(go.v, mul(rel, 0.2))
		arrive(h, go)
	end
	return spd
end
local FALL_SPEED = 13
function S.run_tick(h, dt, way, top)
	local s = S.sprint
	if not s then
		local at = coords(h)
		if not at or not way then return end
		local _, _, z = nat("ENTITY::GET_ENTITY_ROTATION", "h,i32->v3", h, 2)
		s = {v = max(5, nat("ENTITY::GET_ENTITY_SPEED", "h->f32", h) or 0), yaw = z and (rot_deg and z * RAD or z) or 0, pos = at, stuck = 0}
		S.sprint = s
		Anchor.rot_scale = rot_deg and (1 / RAD) or 1
		Anchor.start(h, at, {0, s.yaw, 0})
	end
	if not s.on then
		if not Anchor.failed() and not Anchor.holding() then s.pos = coords(h) or s.pos return s.v end
		s.on = true
		nat("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", h, false, false, false)
		Poses.run(C.run_speed)
		set_pose("run")
	end
	s.v += ((way and top or 0) - s.v) * min(1, dt * (way and top > s.v and 5 or 9))
	if way then
		local by = (math.atan2(-way[1], way[2]) - s.yaw + math.pi) % (2 * math.pi) - math.pi
		s.yaw += by * min(1, dt * 12)
	end
	local f = {-sin(s.yaw), cos(s.yaw), 0}
	if key(K.up) or key(0x20) or not busy() and S.pad_button(7) > 0.5 and S.pad_button(2) <= 0.5 then
		S.leap = {t = S.time, v = s.v, yaw = s.yaw}
		S.run_off({f[1] * min(s.v, 12), f[2] * min(s.v, 12), 4.5}) S.run_wait = S.time + 0.6
		return s.v
	end
	if not way and s.v < 7 then S.run_off(mul(f, s.v)) return s.v end
	local skip = {Anchor.object() or false, Carry.held and Carry.held.e or false}
	local to = add(s.pos, mul(f, s.v * dt))
	if S.ray_ok then to = Solid.block(s.pos, to, 0.5, function(a, b) return S.cast(a, b, h, skip, s.v > 12 and 81 or 83) end) end
	local p = S.cast({to[1], to[2], to[3] + 0.3}, {to[1], to[2], to[3] - 3}, h, skip, 83)
	local g = p and p[3] or not S.ray_ok and ground_z(to) or nil
	local w = water_z(to)
	if not g or to[3] - g > 2.2 or w and w - g > 0.9 then
		if S.dash and S.dash.run then S.dash.run = nil take_off(h, false) return s.v end
		S.run_off(mul(f, min(s.v, 15))) S.run_wait = S.time + 0.6 return s.v
	end
	to[3] = max(g + 0.9, s.pos[3] + (g + 0.95 - s.pos[3]) * min(1, dt * 20))
	local went = sqrt((to[1] - s.pos[1]) ^ 2 + (to[2] - s.pos[2]) ^ 2)
	s.stuck = went < s.v * dt * 0.25 and s.stuck + dt or 0
	s.pos = to
	if s.stuck > 0.3 and not S.dash then S.run_off() S.run_wait = S.time + 1 return 0 end
	if Anchor.failed() then
		set_rot(h, 0, s.yaw)
		nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", h, to[1], to[2], to[3], false, false, false, 0.0)
		Poses.refresh(h)
	else Anchor.move(to, 0, s.yaw, 0) end
	return s.v
end
function S.coast_off(h)
	local c = S.coast
	S.coast = nil
	if c and c.held then S.let_go(h, c) end
end
function S.down() return S.coast ~= nil or S.tumble ~= nil and S.tumble.limp == true end
function S.end_ways(p)
	S.run_off() S.coast_off(p) S.steady(p) S.view_off()
	S.tumble, S.ploughs, S.arc, S.super_run, S.dazed, S.sober = nil, nil, nil, nil, nil, nil
end
function S.let_go(h, c)
	c.held = nil
	Anchor.stop(h)
	nat("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", h, true, true, false)
	set_pose(nil)
	nat("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", h, c.v[1], c.v[2], c.v[3])
end
function S.coast_tick(h, dt)
	local c = S.coast
	local x, y, z = nat("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", h, -1)
	local t, limp = S.time - c.t, S.tumble and S.tumble.limp
	if limp then c.limp = c.limp or S.time end
	local v = c.v
	if c.held then
		c.v = {v[1], v[2], max(v[3] - 9.8 * dt, min(v[3], -60))}
		local spd = len(c.v)
		if spd > S.LIMP_MAX then c.v = mul(c.v, max(math.exp(-4 * dt), S.LIMP_MAX / spd)) end
		if S.arc then c.turn = {c.turn[1] * max(1 - 3 * dt, 0), c.turn[2], c.turn[3] * max(1 - 3 * dt, 0)} end
		if not S.tumble and S.time > c.t and (not S.arc or -c.v[3] >= S.RAG_SPEED) and spd <= S.LIMP_MAX * 1.4 and (not c.flat or t > S.LOOSEN - 0.05) then S.go_limp(h) end
		local step = mul(c.v, dt)
		local way = add(step, mul(c.v, 1.5 / max(len(c.v), 1)))
		local met, up = S.cast(c.pos, add(c.pos, way), h, {Anchor.object() or false}, 81)
		if not met and S.arc then
			local to = add(c.pos, step)
			met, up = S.cast(to, add(to, {0, 0, -1.05}), h, {Anchor.object() or false}, 81)
		end
		if met and up[3] > 0.6 and S.arc and not limp and not S.tumble and -c.v[3] > FALL_SPEED and not (water_z(met) and water_z(met) > met[3]) then
			local hit = -c.v[3]
			vise.log(string.format("superman: lands after %.2f s at %.0f m/s", t, len(c.v)))
			S.arc, S.coast = nil, nil
			S.let_go(h, c)
			S.pos, S.vel, S.over_water = {met[1], met[2], met[3] + 1.0}, {0, 0, 0}, false
			nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", h, S.pos[1], S.pos[2], S.pos[3], false, false, false, 0.0)
			return S.touch_down(h, hit)
		end
		if limp or met or S.tumble and S.time - S.tumble.t > 0.3 or t > 2 and not S.arc or S.arc and water_z(c.pos) and c.pos[3] < water_z(c.pos) + 0.5 or Anchor.failed() then
			vise.log(string.format("superman: let go after %.2f s at %.0f m/s, limp: %s%s", t, len(c.v), tostring(limp == true), c.flat and string.format(", tipped %.0f of 90", min(t / S.LOOSEN, 1) * 90) or ""))
			c.t = S.time
			return S.let_go(h, c)
		end
		c.pos = add(c.pos, step)
		local k = c.flat and min((t + dt) / S.LOOSEN, 1) or 0
		Anchor.move(c.pos, c.turn[1] - 90 * RAD * k, c.turn[2], c.turn[3] * (1 - k))
		return
	end
	local flat = v[1] ^ 2 + v[2] ^ 2
	local met = t > 0.2 and x and flat > 9 and x * v[1] + y * v[2] < flat * 0.4
	c.met = met and (c.met or 0) + 1 or 0
	if c.met > 2 or limp and S.time - c.limp > 0.3 or t > 0.2 and nat("ENTITY::IS_ENTITY_IN_AIR", "h->b", h) ~= true and not limp
		or S.in_water(h) == true or t > 30 or nat("PED::IS_PED_IN_ANY_VEHICLE", "h,b->b", h, true) == true then
		if S.in_water(h) == true then S.falls_in(h, len(c.v)) end
		S.coast = nil
		return
	end
	c.v0 = c.v0 or v
	c.v = {v[1], v[2], max(v[3] - 9.8 * dt, min(v[3], -60))}
	if not limp or not x or len({x, y, z}) < len(v) * 0.7 then nat("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", h, c.v[1], c.v[2], c.v[3]) end
end
function S.falls_in(h, speed)
	local at = coords(h)
	local w = at and FlightFx.water_z({at[1], at[2], at[3] + 10})
	if w then FlightFx.splash({at[1], at[2], w}, speed, false) end
end
function S.plough(h, v)
	local spd, at = len(v), coords(h)
	if spd < 8 or not at then return end
	local d = mul(v, 1 / spd)
	local p = add(at, mul(d, 1.8))
	S.ploughed = S.ploughed or {}
	for _, e in ipairs({closest_ped(p, 1.5) or false, closest_car(p, 2.5) or false}) do
		if e and S.time > (S.ploughed[e] or 0) then
			S.ploughed[e] = S.time + 1
			hit(e, {d[1], d[2], max(d[3], 0.15)}, clamp(spd / 12, 1, 3), false, false, true, true)
		end
	end
end
local function ground(h, dt)
	local vx, vy, vz = nat("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", h, -1)
	if vz and not (S.sprint and S.sprint.on) then
		if S.coast and S.coast.held then vx, vy, vz = S.coast.v[1], S.coast.v[2], S.coast.v[3] end
		S.tumble_tick(h, {vx, vy, vz})
		if S.tumble or S.coast then S.plough(h, {vx, vy, vz}) else S.ploughed = nil end
	end
	if S.coast and S.coast_tick(h, dt) then return 0 end
	if S.arc and not S.coast and nat("ENTITY::IS_ENTITY_IN_AIR", "h->b", h) ~= true then S.arc = nil end
	if S.woozy_t and S.time > S.woozy_t then S.steady(h) end
	if S.dazed and S.time > S.dazed and not S.tumble then S.undaze(h, true) end
	local spd = S.coast and len(S.coast.v) or nat("ENTITY::GET_ENTITY_SPEED", "h->f32", h) or 0
	if S.fast_tap then
		if S.super_run then S.super_run, S.run_tap = nil, nil
		elseif S.time - (S.run_tap or -9) < 0.4 then S.super_run, S.run_tap = S.time, nil
		else S.run_tap = S.time end
	end
	if ready("anchor", 2) then Anchor.prepare(S.me_at) end
	local go = S.dash and S.dash.run and S.dash
	local way, top
	if go then
		local at = S.sprint and S.sprint.on and S.sprint.pos or coords(h) or S.pos
		local to = exists(go.e) and sub(Moves.reach.place(go.e, at, 1.0) or at, at) or {0, 0, 0}
		local d = sqrt(to[1] ^ 2 + to[2] ^ 2)
		if d > 0.05 then way, top = {to[1] / d, to[2] / d, 0}, min(C.run_speed, max(6, d * 9)) end
	elseif S.super_run and C.super_speed and not S.gun and not S.down() and S.time > (S.run_wait or 0) then
		local a = clamp((key(K.w) and 1 or 0) - (key(K.s) and 1 or 0) + pad_axis("LY"), -1, 1)
		local b = clamp((key(K.d) and 1 or 0) - (key(K.a) and 1 or 0) + pad_axis("LX"), -1, 1)
		if abs(a) + abs(b) > 0.3 and (S.sprint or nat("ENTITY::IS_ENTITY_IN_AIR", "h->b", h) ~= true and S.swims(h) ~= true) then
			local _, _, y = cam()
			way, top = norm({-sin(y) * a + cos(y) * b, cos(y) * a + sin(y) * b, 0}), C.run_speed
		end
	end
	if way then S.run_way = S.time elseif S.super_run and S.time - max(S.super_run, S.run_way or 0) > 0.5 then S.super_run = nil end
	local fast = way ~= nil
	if fast or S.sprint then spd = S.run_tick(h, dt, way, top) or spd end
	if fast and spd > 12 and ready("runhit", 0.1) then
		local f, at = facing(h), coords(h)
		local e = at and (closest_ped(add(at, mul(f, 1.2)), 1.2) or closest_car(add(at, mul(f, 2)), 2.5))
		local to = e and not (go and go.e == e) and S.time > (S.ran_into and S.ran_into[e] or 0) and sub(coords(e) or at, at)
		if to and abs(to[1] * f[2] - to[2] * f[1]) < 1.4 then
			S.ran_into = {[e] = S.time + 1}
			hit(e, {f[1], f[2], 0.15}, clamp(spd / 10, 1, 2), false, false, true, true)
		end
	end
	if S.sprint and S.sprint.on then return spd end
	if vz and vz < -FALL_SPEED and not (S.coast and S.coast.held) and not (S.tumble and S.tumble.limp) and (S.arc or not (S.coast and len(S.coast.v) >= S.RAG_SPEED)) and nat("PED::IS_PED_IN_ANY_VEHICLE", "h,b->b", h, true) ~= true then
		local hag = nat("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND", "h,b->f32", h, true)
		local at = coords(h)
		local g = at and S.floor(at, h, 6)
		local w = at and water_z(at)
		if hag and g and not (w and w > g) and hag < 1.2 + -vz * dt * 1.5 then
			S.pos, S.vel, S.over_water = {at[1], at[2], g + 1.0}, {(vx or 0) * 0.3, (vy or 0) * 0.3, 0}, false
			nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", h, S.pos[1], S.pos[2], S.pos[3], false, false, false, 0.0)
			S.tumble_off(h)
			land(h, true, -vz)
		end
	end
	return spd
end
vise.on_tick(function(dt)
	S.tick_t0, NCALLS = now_ms(), 0
	dt = clamp(dt or 0.016, 0.001, 0.1)
	S.time += dt
	Combat.tick(dt)
	clock = S.time
	local h = nat("PLAYER::PLAYER_PED_ID", "->h")
	if not valid(h) then return end
	if h ~= S.ped then
		local old = S.ped
		if old ~= nil and C.powers then
			S.uncharge() Moves.cancel()
			if S.coast then S.coast.v = {0, 0, 0} end
			S.end_ways(exists(old) and old or h)
			Driver.cancel()
			Carry.release()
			S.vel = {0, 0, 0}
			if S.flying then land(exists(old) and old or h, false) end
			stop_loops()
			S.dash, S.flare, S.peak_hp = nil, nil, 0
			if exists(old) then
				set_pose(nil) freeze(old, false) Bridge.clear(old)
				if S.breath then S.breathe(old, 30.0) end
				vise.timer.after(10000, function() if exists(old) and (old ~= S.ped or not C.powers) then protect(old, false) S.toughen(old, false) end end)
			end
		end
		if S.ped == nil and not Bridge.ran(h) then C.powers, S.greet = false, (S.first or C.auto_menu) and S.time or nil end
		if S.ped == nil and C.powers and Bridge.was_flying(h)
			and (nat("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND", "h,b->f32", h, true) or 0) > 3 then
			vise.timer.after(0, function() if not S.flying then take_off(h, false) end end)
		elseif S.ped == nil then Anchor.free(h) end
		S.ped, S.eyes_idx, S.eye_try, S.pose_state, S.eyes_scanned = h, nil, 0, nil, false
		S.breath = nil
		S.lock = nil table.clear(People.list)
		if C.powers then protect(h, S.guarded()) Poses.preload() Fx.preload(FX_ASSETS) end
	end
	local dir, _, yaw, cp = cam()
	listener = cp
	vise.audio.listener(cp[1], cp[2], cp[3], yaw)
	sound_tick()
	for i = #follow, 1, -1 do if not vise.audio.move(follow[i], cp[1], cp[2], cp[3]) then table.remove(follow, i) end end
	watch_units(h)
	S.draw = {}
	S.me_at = coords(h)
	for _, v in pairs(S.pads) do local i, with = Def.pad_parts(v) if i > 0 then S.pad_button(i) end if with > 0 then S.pad_button(with) end end
	do
		local _, with = Def.pad_parts(S.pads.menu)
		if with > 0 and S.pad_button(with) > 0.5 then block("INPUT_PHONE", "INPUT_MAP") end
	end
	if not S.guard.tick(h, dt, S.guard_hook) then
		if C.powers then S.was_on = true powers(false) end
		if S.bridge_on then S.bridge_on = false Bridge.clear(h) end
		if GameMenu.open then GameMenu.toggle() end
		S.greet = S.greet and S.time
		Bridge.menu(h, GameMenu.state(), K.menu, 0, S.menu_pad())
		return
	end
	if S.was_on then S.was_on = nil powers(true) end
	if not S.guard.view(h, dt) then
		if GameMenu.open then GameMenu.toggle() end
		S.greet = S.greet and S.time
	end
	S.wheel_tick()
	local kept = S.pad_foreign or Def.PAGES[GameMenu.page].id == "p_pad"
	local leave = vise.input.pad_is_down("START") or not kept and (vise.input.pad_is_down("BACK") or vise.input.pad_is_down("TOUCHPAD"))
	if leave and not S.leave and GameMenu.open then GameMenu.toggle() end
	S.leave = leave
	if not GameMenu.open and not S.wheel and (pressed(K.menu, true) or S.pad_new("menu")) and not S.rebind then GameMenu.toggle() snd("basic_move_sound_short_1", 0.4) end
	if S.greet then
		if GameMenu.open or C.powers then S.greet = nil
		elseif nat("CAMERA::IS_SCREEN_FADED_IN", "->b") ~= true or nat("DLC::GET_IS_LOADING_SCREEN_ACTIVE", "->b") == true
			or nat("STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS", "->b") == true then S.greet = S.time
		elseif S.time - S.greet > 2 then S.greet = nil GameMenu.toggle() save() vise.log("superman: the game has started, menu open") end
	end
	local shown = GameMenu.open
	GameMenu.tick(shown and Bridge.menu_key(h) or 0)
	if shown and not GameMenu.open then for _, r in pairs(S.pad_read) do r[2] = false end end
	if GameMenu.open and (S.pad_foreign or Def.PAGES[GameMenu.page].id == "p_pad") then
		S.keep_pad() block("INPUT_ATTACK", "INPUT_AIM", "INPUT_SPRINT")
	end
	Bridge.menu(h, GameMenu.state(), K.menu, 0, S.menu_pad())
	S.fast_tap = pressed(K.fast, true)
	if S.pad_new("fast") then S.fast_tap = true end
	if busy() then S.fast_tap = false end
	if not C.powers or GameMenu.open then S.drain() end
	if not S.flying then pressed(K.freelook, true) end
	pressed(K.vehicle, true)
	if not GameMenu.open and not S.wheel and (pressed(K.powers, true) or S.pad_new("powers")) then powers(not C.powers) end
	if not C.powers then
		if S.flying then land(h, false) end
		if S.bridge_on then S.bridge_on = false Bridge.clear(h) end
		S.unblur()
		return
	end
	if nat("PED::IS_PED_DEAD_OR_DYING", "h,b->b", h, true) == true then
		Moves.cancel()
		Driver.cancel()
		Carry.release()
		if S.flying then land(h, false) end
		S.end_ways(h) table.clear(Carry.thrown) S.drain()
		S.uncharge()
		S.flare, S.dash = nil, nil
		stop_loops() burn_at(nil)
		if S.bridge_on then S.bridge_on = false Bridge.clear(h) end
		return
	end
	S.bridge_on = true
	S.mood(h)
	S.clips_there()
	S.panic()
	S.toughen(h, C.super_hp, dt)
	if not C.invincible and S.guarded() ~= (S.shielded[h] or false) then protect(h, S.guarded()) end
	if C.invincible then
		if ready("protect", 1) then protect(h, true) end
		local hp = nat("ENTITY::GET_ENTITY_HEALTH", "h->i32", h) or 0
		if hp > S.peak_hp then S.peak_hp = hp end
		if hp > 0 and hp < S.peak_hp and ready("regen", 0.25) then
			nat("ENTITY::SET_ENTITY_HEALTH", "h,i32,h,b,b->", h, min(S.peak_hp, hp + 25), h, false, false)
		end
	end
	if (S.eyes_idx == nil or S.eyes_idx == false) and S.time > S.eye_try then
		S.eye_try = S.time + 5
		S.eyes_idx = find_eyes(h, S.eyes_scanned)
		if S.eyes_idx == false then S.eyes_scanned = true end
	end
	Trail.tick(S.time)
	if S.back_down and not Moves.now and not S.dash then
		local g = S.flying and S.floor(S.pos, h, 4)
		if g and S.pos[3] - g < 4 then land(h, false, nil, true) end
		S.back_down = nil
	end
	Driver.tick(dt)
	if S.at_door and not Driver.busy() then
		if S.flying then S.hulled = S.in_body(coords(h), nil, S.at_door) end
		S.at_door = nil
	end
	S.see_door(Driver.side(), dt)
	if S.rip_foot and not Driver.busy() then
		if S.flying then land(h, false, nil, true) end
		S.rip_foot = nil
	end
	local in_car = nat("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", h, false, false, false) == true
		or nat("PED::IS_PED_GETTING_INTO_A_VEHICLE", "h->b", h) == true
	if Carry.held and in_car then Carry.release() end
	S.gun_tick(h, in_car)
	S.view_look(h, dt)
	local spd = 0
	if in_car then
		if S.pose_state == "stance" or S.pose_state == "laser" or S.steps(S.pose_state) then set_pose(nil) end
		S.shake_off(h)
		S.view_off()
		if S.woozy_t and S.time > S.woozy_t then S.steady(h) end
		S.unblur()
		S.drain()
		Moves.cancel()
		S.heat, S.beam, S.hand, S.flare, S.do_move, S.do_power = false, nil, nil, nil, nil, nil
		S.uncharge()
		burn_at(nil)
		if S.sprint then S.run_off() S.super_run, S.dash = nil, nil end
		if S.flying then S.vel = {0, 0, 0} land(h, false) end
		stop_loops()
	else
		do
			local dir, _, _, cp = cam()
			People.held = Carry.held and Carry.held.e
		People.tick(S.me_at or cp, dir, S.time, cp)
			local H = Carry.held
			local taken = H and H.ped and not H.gentle and (H.act or S.heat or Carry.tackling)
			if taken then S.lock, S.auto = nil, nil end
			S.look = not S.gun and not taken and People.look(cp, dir, S.me_at or cp, C.target_by == 3 and 0.35 or 0.05, 300, nil, true, S.sees, S.how()) or nil
			if not taken then S.auto_tick(cp, dir) end
		end
		lock_tick()
		if pressed(K.lock) or pad_hit("lock") or (K.lock == KDEF.lock and pressed(0x30) and not S.taken(0x30)) then if not S.gun and not (Carry.held and (Carry.held.act or S.heat or Carry.tackling)) then lock_on() end end
		local tapped = dtap("fly", pressed(K.fly)) or pad_hit("fly")
		if tapped then
			if S.flying then land(h, false, nil, true)
			else
				local s = S.sprint and S.sprint.on and S.sprint or S.leap and S.time - S.leap.t < 0.7 and S.leap
				local on = s and (key(K.w) or pad_axis("LY") > 0.2)
				if s then
					take_off(h, false, nil, on and "fast" or nil)
					S.leap, S.vel, S.caught = nil, {-sin(s.yaw) * s.v, cos(s.yaw) * s.v, 0}, not on or nil
					if on then S.gear, S.gear_wait, S.rush_t, S.rushed = 1, S.time + 1, S.time - LAUNCH_S, true end
					vise.log(string.format("superman: off the ground at %.0f m/s%s", s.v, on and ", into fast flight" or ""))
				end
				local c = S.coast
				local air = c ~= nil or nat("ENTITY::IS_ENTITY_IN_AIR", "h->b", h) == true
				local x, y, z = nat("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", h, -1)
				if c then x, y, z = c.v[1], c.v[2], c.v[3] end
				if not s then take_off(h, not air) end
				if s then
				elseif air and z and S.flying and len({x, y, z}) > 5 and (z < -4 or len({x, y, z}) > 12) then
					local v = {x, y, z}
					v = mul(v, min(1, 60 / len(v)))
					local g = ground_z(S.pos)
					if g then v[3] = max(v[3], -2.4 * max(S.pos[3] - 1.5 - g, 0)) end
					S.vel, S.caught = v, true
				elseif S.flying then
					S.vel = {x or 0, y or 0, air and z or 0}
					local g = air and ground_z(S.pos)
					local by = g and g + 1 + S.LIFT - S.pos[3]
					if by and by > -2 and by < S.LIFT then S.lift_t, S.lift_by = S.time, by - S.vel[3] * 2 / S.EASE end
				end
			end
		end
		if S.flying then
			S.uncharge()
		elseif S.charge then
			local held = S.time - S.charge
			local k = clamp((held - 0.35) / (S.CHARGE_S - 0.35), 0, 1)
			local down = S.launch_down()
			if GameMenu.open or (Moves.now and Moves.now.spec ~= Moves.CHARGE) then S.uncharge()
			elseif down and k < 1 then
				if k > 0 then
					if not S.crouched then
						S.crouched = true
						calm()
						Moves.start(h, Moves.CHARGE, nil, here(h))
						S.charge_snd = snd("flightCharge_start", 0.5)
					end
					S.charge_k = k
					local at = coords(h) or listener
					if ready("charge_rocks", 0.15) then
						S.rocks = S.rocks or {}
						for i = 1, 2 + floor(4 * k) do
							local p = S.rocks[i]
							if not p then
								local a, r, s = i * 2.4 + rand(), 0.7 + rand() * 1.3, 1.5 + k
								p = {at[1] + cos(a) * r, at[2] + sin(a) * r, at[3], s = s}
								p[3] = (ground_z(p) or at[3] - 1) + 0.02 + 0.11 * s
								S.rocks[i] = p
							end
							Fx.keep("charge_rocks" .. i, "ent_core", "ent_anm_tool_jackhammer", p, p.s)
						end
					end
					if ready("charge_burst", 0.6 - 0.3 * k) then
						local a, r = rand() * 6.283, 0.6 + rand() * (1.2 + 1.3 * k)
						Fx.once("ent_core", "ent_brk_rock", {at[1] + cos(a) * r, at[2] + sin(a) * r, (ground_z(at) or at[3] - 1) + 0.05}, 0.5 + 0.4 * k)
					end
					if ready("charge_dust", 0.45 - 0.25 * k) then
						local a = rand() * 6.283
						Fx.once("core", "debris_dust", {at[1] + cos(a) * (1 + k), at[2] + sin(a) * (1 + k), at[3] - 0.9}, 0.6 + 0.8 * k)
					end
					light(at, {200, 220, 255}, 3 + 6 * k, 2 + 6 * k)
				end
			elseif not S.uncharge() then
				if S.charge_by == "key" and K.fly == 0x20 then S.hop_t, S.hops.z = S.time, (coords(h) or listener)[3] end
			else
				local at = coords(h) or listener
				smash_at(at)
				take_off(h, true, true)
				S.boost = {t = S.time, v = 30 + 190 * k, s = 1 + 2 * k, hold = down}
				if k < 0.95 then snd("sonic_boom_v2", 0.5 + 0.5 * k)
				else snd("sonic_boom_v2", 1.4) snd("sentry_tk_shockwave1", 0.7) end
				vise.log(string.format("superman: launched, charge %.2f", k))
			end
		elseif (pad_hit("dive") or pressed(K.fly)) and nat("ENTITY::IS_ENTITY_IN_AIR", "h->b", h) ~= true then
			if pad_hit("dive") then if not S.down() and S.swims(h) ~= true then S.charge, S.charge_by = S.time, "pad" end
			elseif not (tapped or S.coast or S.sprint or S.tumble and S.tumble.limp) and S.swims(h) ~= true then S.charge, S.charge_by = S.time, "key" end
		end
		S.hop_tick(h)
		if Moves.now then
			Anchor.rot_scale = rot_deg and (1 / RAD) or 1
			local M = Moves.now
			Moves.tick(dt)
			if S.flying then S.pos, S.yaw, S.last_yaw, S.vel, S.pitch, S.roll = M.pos, M.yaw, M.yaw, M.vel or {0, 0, 0}, 0, 0 end
			if S.flying and M.ride and Moves.now ~= M then S.beside = {e = M.target, until_t = S.time + 4} end
		elseif S.flying then S.beam = nil spd = flight(h, dt)
		else S.beam = nil spd = ground(h, dt) end
		S.view_tick(h, dt)
		for _, v in pairs(S.pads) do local _, with = Def.pad_parts(v) if with > 0 and S.pad_button(with) > 0.5 then S.keep_pad() break end end
		local click = pressed(K.punch)
		if K.punch == 1 then
			if not S.gun then block("INPUT_ATTACK", "INPUT_MELEE_ATTACK", "INPUT_MELEE_ATTACK_LIGHT", "INPUT_MELEE_ATTACK_HEAVY") end
			if S.time - (S.menu_t or -9) < 0.3 then click = false end
		end
		if Carry.held or S.throwing() then
			block("INPUT_ATTACK", "INPUT_ATTACK2", "INPUT_MELEE_ATTACK", "INPUT_MELEE_ATTACK_LIGHT", "INPUT_MELEE_ATTACK_HEAVY", "INPUT_MELEE_ATTACK1", "INPUT_MELEE_ATTACK2", "INPUT_MELEE_BLOCK")
		end
		local M = Moves.now
		if M and M.spec.lands and not GameMenu.open and S.pad_new("punch") then S.again = S.time end
		if S.again and S.time - S.again > 2 then S.again = nil end
		local due = S.again and not GameMenu.open and (not M or M.landed and not M.ride)
		if not S.gun and (Carry.held or not S.down()) and (click or pad_hit("punch") or due) then punch(h) end
		local melee = nat("PED::IS_PED_PERFORMING_MELEE_ACTION", "h->b", h) == true
		if melee and not S.melee and not (Carry.held or S.throwing()) then
			vise.timer.after(220, function()
				if S.gun or not valid(S.ped) then return end
				local f = facing(S.ped)
				local e = in_front(S.ped, f, 2.2)
				if e then hit(e, {f[1], f[2], 0.1}, 1.0, false, true) end
			end)
		end
		S.melee = melee
		if not S.flying and S.dash then
			if exists(S.dash.e) and S.time < S.dash.until_t then
				local to = sub(coords(S.dash.e) or S.pos, coords(h) or S.pos)
				if len(to) < 2.6 then local dash = S.dash S.dash = nil arrive(h, dash)
				elseif S.dash.run then S.run_to(h, S.dash, coords(h) or S.pos) end
			else S.dash = nil end
		end
		local take = pressed(K.grab)
		if K.grab == 2 then
			if not S.gun then block("INPUT_AIM") end
			if S.gun or S.time - (S.menu_t or -9) < 0.3 then take = false end
		end
		if (take or pad_hit("grab")) and (Carry.held or not S.down()) then grab(h) end
		if pressed(K.vehicle) or pad_hit("vehicle") then vehicle(h) end
		if pressed(K.heat_next) or pad_hit("heat_next") then
			C.heat_mode = ({2, 5, 1, 1, 3})[C.heat_mode] or 1
			S.save_now = true
			snd("basic_move_sound_short_1", 0.4)
			vise.log("superman: laser type " .. Def.HEAT[C.heat_mode])
		end
		if pressed(K.eyes) or pad_hit("eyes") then
			S.eyes = not S.eyes
			snd(S.eyes and "glowingEyes_on" or "glowingEyes_off", 2)
		end
		local heat_on = key(K.heat) or pad_down("heat") > 0.5
		if heat_on and not S.heat then snd("laser_start_1", 0.9) end
		if not heat_on and S.heat then snd("sentry_light_blast_loop_end", 0.8) end
		S.heat = heat_on
		if not heat_on then
			S.blast_t = 0
			if Carry.held then Carry.held.burnt = nil end
		end
		loop("laser", heat_on or (S.beam ~= nil and not S.hand), 0.9, nil, "laserLoop1")
		S.steered = key(K.w) or key(K.a) or key(K.s) or key(K.d) or abs(pad_axis("LX")) + abs(pad_axis("LY")) > 0.2
		if heat_on then heat_vision(h, dt) else burn_at(nil) end
		S.face(h, heat_on and S.aim or nil, dt)
		S.stand(h, dt)
	end
	Carry.cfg, Carry.fx, Carry.sound, Carry.flying = C, Fx, snd, S.flying
	Carry.half_turn = rot_deg and 180 or math.pi
	if not S.flying then Carry.tackling, Carry.leans = false, false end
	Carry.around, Carry.met, Carry.struck = People.list, S.bowled, S.breaks
	Carry.riders = S.all_riders
	Carry.tick(dt)
	for k, hs in pairs(S.hot) do if S.time - (hs.seen or 0) > 1.5 then S.hot[k] = nil end end
	if S.flash then
		local k = (S.time - S.flash.t0) / S.flash.sec
		if k >= 1 then S.flash = nil else S.draw.flash = {S.flash.c, S.flash.a * (1 - k)} end
	end
	do
		local B, f = Bridge, Bridge.POWERS
		if S.flying then f += B.FLYING end
		if S.heat then f += B.HEAT + (C.heat_mode == 3 and B.BIG + B.BLAST * S.blast_lv or 0) end
		if S.eyes or f // B.HEAT % 2 == 1 then f += B.EYES end
		if S.flare or S.charge_k then f += B.CHARGE end
		S.in_car = in_car
		local plain = in_car or nat("CAMERA::IS_SCREEN_FADED_OUT", "->b") == true or nat("DLC::GET_IS_LOADING_SCREEN_ACTIVE", "->b") == true
			or nat("STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS", "->b") == true
		if C.hud and not plain then f += B.HUD end
		local face = S.heat and not S.beam and S.held_face
		if face then f += B.HELD end
		local target = S.beam or face or (S.heat and S.aim) or nil
		if target then f += B.AIM end
		if S.heat and not S.beam and not S.beam_cut and (S.gun or not S.lock) and C.heat_mode ~= 4 and not face then f += B.FREE end
		local cut = S.heat and not S.beam and S.beam_cut and (S.gun or not S.lock) and C.heat_mode ~= 4 and not face
		if cut then f += B.CUT end
		if S.freelook then f += B.FREELOOK end
		local marked
		if S.lock_at and S.lock and not plain and not S.gun then f += B.LOCK target, marked = target or S.lock_at, S.lock end
		if C.crosshair and not plain and not S.gun then f += B.HAIR end
		if not plain and S.look and People.list[S.look] then f += B.LOOK target, marked = target or mark_at(S.look) or People.list[S.look].at, marked or S.look end
		local charge = S.flare and clamp((S.time - S.flare) / 1.5, 0, 1)
			or S.charge_k or cut and (S.beam_far or 0) / 1000 or 0
		if S.flying and FlightFx.wake() then f += Bridge.WAKE end
		f += Bridge.RAY
		if C.army and S.six then f += Bridge.ARMY end
		if (S.wanted or 0) >= 3 then f += Bridge.COPS end
	local R = S.reserve
	Bridge.publish(h, {hp = C.hp_bar and not plain and R and 1 + floor(max(R.left, R.hp)) or 0, flags = f, mode = S.flying and S.mode or "ground",
			target = target, who = marked, caller = S.caller.who, kmh = spd * 3.6, val = charge, laser = C.laser + 100 + 10000 * C.heat_mode,
		 fov = C.fov, cam = S.flying and S.cam_way or 0, dial = 1 + C.dial_x + 1000 * C.dial_y + 1000000 * C.dial_size, hp_at = 1 + C.hp_x + 1000 * C.hp_y + 1000000 * (C.hair_color - 1)})
	end
	S.draw.hud = {mode = (S.flying and string.upper(S.mode) or "GROUND") .. (S.freelook and "  FREELOOK" or ""), kmh = floor(spd * 3.6),
		flare = S.flare and clamp((S.time - S.flare) / 1.5, 0, 1) or nil}
	local ms = now_ms() - S.tick_t0
end)
vise.ui.on_menu(function() S.menu_t = S.time end)
function S.taken(vk) for _, v in pairs(K) do if v == vk then return true end end return false end
function S.give_key(id, vk)
	local old, twin, swapped = K[id], id == "fly" and "up" or id == "up" and "fly" or nil, false
	if vk == old then return end
	K[id] = vk
	for k, v in pairs(K) do
		if v == vk and k ~= id and k ~= twin then
			K[k], swapped = old, true
			vise.log(string.format("superman: %s had %s, it is now %s", k, key_name(vk), key_name(old)))
		end
	end
	if swapped and twin and K[twin] == old then K[twin] = vk end
	vise.log(string.format("superman: %s is now %s", id, key_name(vk)))
end
function S.give_pad(id, v)
	local old = S.pads[id]
	if v == old or old == 0 and v == S.pads.menu then return end
	if v > 0 then for k, o in pairs(S.pads) do if o == v then S.pads[k] = old end end end
	S.pads[id] = v
	S.save_pads()
	vise.log(string.format("superman: controller, %s is now %s", id, Def.pad_name(v)))
end
local function set_key(vk)
	local id = S.rebind.id
	S.rebind = nil
	local pad = string.match(id, "^pad_(.+)")
	if pad then
		if vk == S.pads[pad] and pad ~= "menu" then vk = 0 elseif vk == 0 then return end
		if Def.pad_ok(vk) then S.give_pad(pad, vk) end
		return
	end
	if vk == 0x1B or vk > 254 then return end
	S.give_key(id, vk)
	save_binds()
end
local function capture_key()
	if S.reset_binds then
		S.reset_binds, S.rebind = nil, nil
		for k, v in pairs(KDEF) do K[k] = v end
		save_binds()
		vise.log("superman: keys reset to defaults")
	end
	local rb = S.rebind
	if not rb then return end
	if string.sub(rb.id, 1, 4) == "pad_" then
		if not GameMenu.open then S.rebind = nil end
		return
	end
	if S.time - rb.t < 0.15 then for vk = 1, 6 do vise.input.just_pressed(vk) end return end
	if vise.input.just_pressed(0x1B) then set_key(0x1B) return end
	for vk = 1, 254 do
		if vk ~= 3 and vise.input.just_pressed(vk) then set_key(vk) return end
	end
end
local MenuBridge = require("@/menu_bridge")
local ext = MenuBridge.new()
local page = ext:add_menu("superman", Def.NAME .. " " .. Def.VERSION, "Powers, settings and keys")
page:add_toggle("powers", "Powers", "His powers on or off", C.powers, function(on) S.want_powers = on end)
for _, t in ipairs({{"invincible", "Invincible"}, {"super_hp", "Super HP (not invincible)"}, {"hp_bar", "HP bar"}, {"destruction", "Destruction"}, {"army", "Military at 6 stars"}, {"chatter", "Police chatter"},
	{"hud", "Speed display"}, {"crosshair", "Crosshair"},
	}) do
	page:add_toggle(t[1], t[2], nil, C[t[1]], function(on) C[t[1]] = on S.either(t[1], on) S.save_now = true end)
end
for _, b in ipairs(BINDS) do
	page:add_action("key_" .. b[1], b[2] .. ":  " .. key_name(K[b[1]]), "Click, then press the new key (Esc cancels)",
		function() S.rebind = {id = b[1], t = S.time} end)
end
local function looks()
	Poses.choose(C.fly_pose, C.idle_pose)
	S.pose_state, S.mood_now = nil, nil
end
looks()
S.MOOD_S, S.BADLY = 10, 0.35
S.foes = careful("PED::COUNT_PEDS_IN_COMBAT_WITH_TARGET", "h->i32")
function S.mood(h)
	if S.heat or Moves.now and Moves.now.spec ~= Moves.CHARGE then S.fight_t, S.struck_t = S.time, S.time end
	if S.dash or Carry.move() then S.fight_t = S.time end
	if not ready("mood", 0.25) then return end
	local hunted = (S.stars(h) or 0) >= 4
	if hunted or (S.foes(h) or 0) > 0 then S.fight_t = S.time end
	local hp, full = nat("ENTITY::GET_ENTITY_HEALTH", "h->i32", h) or 0, S.full_hp(h) or 0
	if hp > 0 and hp < full * S.BADLY then S.bad_t = S.time end
	local want = S.time - (S.bad_t or -99) < S.MOOD_S and 9 or S.time - (S.fight_t or -99) < S.MOOD_S and (hunted and 7 or 4) or 1
	if want == (S.mood_now or 1) then return end
	S.mood_now = want
	Poses.choose(C.fly_pose, want)
	vise.log("superman: levitates " .. (want == 9 and "badly hurt" or want == 4 and "ready to fight" or want == 7 and "hunted, 4 stars or more" or "relaxed"))
	local now = S.pose_state
	if now == "hover" or now == "move" then S.pose_state = nil set_pose(now, 0.6) end
end
S.full_hp = careful("PED::GET_PED_MAX_HEALTH", "h->i32")
function S.clips_there()
	S.clips_t = S.clips_t or S.time
	if S.clips_said or S.time - S.clips_t < 10 then return end
	if Poses.there("hover") then S.clips_said = true return end
	local known = Poses.known("hover")
	if known and S.time - S.clips_t < 60 then return end
	S.clips_said = true
	if known then
		vise.log("superman: the game knows his animations but has not read them in a minute")
		pcall(function() vise.subtitle.show("SuperGTA: the game can't read his animations. Run INSTALL.cmd from the zip again and restart the game. If that does not help, try it without other animation mods.", 15000) end)
		return
	end
	vise.log("superman: the game has not got his animations: mods\\stream\\superman is not there, or the mod loader reads no mods\\stream (VISE's own does)")
	pcall(function() vise.subtitle.show("SuperGTA: the game did not get his animations. Run INSTALL.cmd from the zip and start the game again. If that does not help, your mod loader does not read mods\\stream: use VISE itself.", 15000) end)
end
GameMenu.hooks = {
	get = function(id)
		if id == "volume" then return floor(C.volume * 100 + 0.5) end
		local k = string.match(id, "^key_(.+)")
		if k then return K[k] end
		k = string.match(id, "^pad_(.+)")
		if k then return S.pads[k] end
		return C[id]
	end,
	set = function(id, v)
		if id == "powers" then S.want_powers = v return end
		if id == "volume" then C.volume = v / 100 else C[id] = v S.either(id, v) end
		if id == "fly_pose" then looks() end
		S.save_now = true
	end,
	act = function(id)
		if id == "reset_tab" then
			local p = Def.PAGES[GameMenu.page]
			for _, row in ipairs(p.rows) do if DEFAULTS[row[1]] ~= nil then C[row[1]] = DEFAULTS[row[1]] end end
			looks()
			S.save_now = true
			vise.log("superman: " .. p.id .. " reset to defaults")
			return
		end
		if id == "reset_keys" then S.reset_binds = true return end
		if id == "six_now" then S.six_now() return end
		if id == "reset_pads" then
			for _, b in ipairs(Def.PADS) do S.pads[b[1]] = b[3] end
			S.save_pads()
			vise.log("superman: controller reset to defaults")
			return
		end
		if id == "keys_only" then
			for k, v in pairs({punch = 0x54, grab = 0x59, lock = 0x30}) do S.give_key(k, v) end
			save_binds()
			return
		end
		GameMenu.open = false
	end,
	capture = function(k) S.rebind = {id = k, t = S.time} end,
	capturing = function() return S.rebind and S.rebind.id end,
	captured = set_key,
}
S.guard_hook = {get = GameMenu.hooks.get, set = function(id, v)
	local k = string.match(id, "^key_(.+)")
	local pad = string.match(id, "^pad_(.+)")
	if pad then S.pads[pad] = v S.save_pads() elseif k then K[k] = v save_binds() else GameMenu.hooks.set(id, v) end
end}
page:add_action("six_now", "Get 6 stars now", nil, function() S.six_now() end)
page:add_action("reset_keys", "Reset keys to defaults", nil, function() S.reset_binds = true end)
local function ext_tick()
	if not ready("ext_menu", 0.1) then return end
	S.chatter()
	for _, id in ipairs({"powers", "invincible", "super_hp", "hp_bar", "destruction", "army", "chatter", "hud", "crosshair",
		}) do
		page:set_toggle(id, C[id])
	end
	for _, b in ipairs(BINDS) do
		local waiting = S.rebind and S.rebind.id == b[1]
		page:set_label("key_" .. b[1], b[2] .. ":  " .. (waiting and "press a key..." or key_name(K[b[1]])))
	end
	ext:sync()
	ext:poll()
end
vise.on_tick(function()
	capture_key()
	ext_tick()
	if S.want_powers ~= nil then local v = S.want_powers S.want_powers = nil if valid(S.ped) then powers(v) end end
	if S.save_now then S.save_now = nil save() if C.powers and valid(S.ped) then protect(S.ped, S.guarded()) end end
	Poses.enabled = C.pose
	if valid(S.ped) then Poses.free(S.ped, S.time, not (S.flying or S.coast or Moves.now or S.pose_state or Carry.foot or Carry.held and (Carry.held.swing or Carry.held.act))) end
	if valid(S.ped) and not S.coast then Poses.keep(S.ped, S.time) end
end)
vise.on_unload(function(reason)
	S.gore.stop() S.wreck.stop()
	S.view_off()
	Combat.stop()
	if reason == "shutdown" then return end
	S.caller.clear()
	if valid(S.ped) then Moves.cancel() S.run_off() end
	if valid(S.ped) then Driver.cancel() end
	S.wreck.clear() Trail.clear() Fx.stop_all() FlightFx.stop_all() NibFx.stop_all()
	local h = S.ped
	if not valid(h) then return end
	S.coast_off(h)
	if S.flying and (reason ~= "reload" or (nat("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND", "h,b->f32", h, true) or 0) <= 3) then land(h, false) end
	if not S.flying then freeze(h, false) end
	Carry.release()
	if reason ~= "reload" then Bridge.clear(h) end
	if reason ~= "reload" or not S.flying then Anchor.cleanup() end
	if C.powers then protect(h, false) S.toughen(h, false) end
	if S.breath then S.breathe(h, 30.0) end
	Poses.apply(h, pose_id(h), nil)
end)
vise.log("superman: loaded; M opens the menu")
