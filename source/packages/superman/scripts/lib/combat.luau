--!nocheck
local okFx, Fx = pcall(require, "@/fx")
if not okFx then Fx = require("superman_fx") end
local Combat = {}
local JASON = "gameplay@melee@unarmed@chr_jason@combat"
local SOLO = {
	{clip = "att_d3_punch_high_overhand_v1", hit = 300},
	{clip = "att_d1_punch_high_uppercut_v1", hit = 240},
	{clip = "att_d2_punch_high_hook_v1", hit = 260},
}
local PAIRED = {
	{att = "att_combo_a_pt4x_rb_heavypunch_v1_ko_att", vic = "att_combo_a_pt4x_rb_heavypunch_v1_ko_vic", hit = 320},
	{att = "att_combo_a_pt4x_rb_uppercut_v1_ko_att", vic = "att_combo_a_pt4x_rb_uppercut_v1_ko_vic", hit = 300},
}
Combat.SOLO, Combat.PAIRED = SOLO, PAIRED
Combat.slow_scale, Combat.slow_ms = 0.3, 220
Combat.reach = 3
Combat.car = nil
local function nat(name, sig, ...)
	local ok, a, b, c = pcall(vise.native.call, name, sig, ...)
	if ok then return a, b, c end
end
local function exists(h)
	return h ~= nil and vise.native.handle_valid(h) and nat("ENTITY::DOES_ENTITY_EXIST", "h->b", h) == true
end
local function coords(h)
	local x, y, z = nat("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true)
	if x then return {x, y, z} end
end
local function is_veh(h) return nat("ENTITY::IS_ENTITY_A_VEHICLE", "h->b", h) == true end
local function is_ped(h) return nat("ENTITY::IS_ENTITY_A_PED", "h->b", h) == true end
local function play(h, clip, full)
	pcall(vise.anim.play, h, JASON, clip, full and {blend_in = 0.1, blend_out = 0.3, auto_request = true}
		or {blend_in = 0.1, blend_out = 0.2, upper_body = true, secondary = true, auto_request = true})
end
local pedB = buffer.create(16)
local function skip(h, me, ex) return h == me or (ex ~= nil and h == ex) end
function Combat.target(me, dir, reach, exclude)
	local at = coords(me)
	if not at then return nil end
	for _, d in ipairs({1.6, reach or Combat.reach}) do
		local p = {at[1] + dir[1] * d, at[2] + dir[2] * d, at[3] + dir[3] * d}
		buffer.fill(pedB, 0, 0)
		if nat("PED::GET_CLOSEST_PED", "v3,f32,b,b,buf,b,b,b,b->b", p[1], p[2], p[3], 1.0, true, true, pedB,
			false, true, false, false) == true then
			local h = buffer.readstring(pedB, 0, 16)
			if vise.native.handle_valid(h) and not skip(h, me, exclude) then return h end
		end
		local v = Combat.car and Combat.car(p, 2.5)
		if v and vise.native.handle_valid(v) and not skip(v, me, exclude) then return v end
	end
end
local function push(h, f)
	nat("ENTITY::APPLY_FORCE_TO_ENTITY_CENTER_OF_MASS", "h,i32,v3,u64,b,b,b->", h, 1, f[1], f[2], f[3], 0, false, true, false)
end
local slow = false
local slow_id = 0
local function restore()
	slow = false
	nat("MISC::SET_TIME_SCALE", "f32->", 1.0)
end
function Combat.stop() if slow then restore() end end
function Combat.tick(dt)
	if slow then nat("MISC::SET_TIME_SCALE", "f32->", Combat.slow_scale) end
end
function Combat.impact(e, dir, strength, opts)
	opts = opts or {}
	if not exists(e) then return false end
	strength = strength or 1
	if opts.on_hit then opts.on_hit(e, dir, strength) end
	if not exists(e) then return true end
	local car = is_veh(e)
	local f = car and (opts.car_force or 600) or (opts.punch_force or 150)
	local force = {dir[1] * f * strength, dir[2] * f * strength, dir[3] * f * strength + f * (car and 0.25 or 0.3) * strength}
	if car or not is_ped(e) then push(e, force) elseif opts.knock then opts.knock(e, dir, strength) else vise.timer.after(40, function() if exists(e) then push(e, force) end end) end
	local heavy = opts.heavy or car or strength >= 1.5
	local at = opts.at or coords(e)
	if at and not is_ped(e) then
		Fx.once("core", car and "col_bang_metal" or "col_bang_concrete", at, 1.0 + 0.4 * strength, dir)
	end
	if heavy and Combat.slow_ms > 0 then
		slow = true
		slow_id += 1
		local id = slow_id
		nat("MISC::SET_TIME_SCALE", "f32->", Combat.slow_scale)
		vise.timer.after(Combat.slow_ms, function() if slow_id == id then restore() end end)
	end
	return true
end
local busy_until = 0
local turn = 0
function Combat.punch(ped, opts)
	opts = opts or {}
	local t = vise.perf.now_ms()
	if t < busy_until then return nil, false end
	local dir = opts.dir
	if not dir then
		local x, y, z = nat("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", ped)
		dir = {x or 0, y or 1, z or 0}
	end
	local e = opts.target or Combat.target(ped, dir, opts.reach, opts.exclude)
	local ms
	if e and is_ped(e) then
		turn += 1
		local p = PAIRED[(turn - 1) % #PAIRED + 1]
		play(ped, p.att)
		play(e, p.vic, true)
		ms = p.hit
	else
		turn += 1
		local s = SOLO[(turn - 1) % #SOLO + 1]
		if not opts.still then play(ped, s.clip) end
		ms = s.hit
	end
	busy_until = t + ms
	if e then vise.timer.after(ms, function() Combat.impact(e, dir, opts.strength or 1, opts) end) end
	return e, true
end
return Combat
