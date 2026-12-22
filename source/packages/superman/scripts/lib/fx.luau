--!nocheck
local Fx = {}
local ALWAYS = {core = true, code_core = true, ent_core = true, ent_core_amb = true, ent_kit = true, exp_core = true,
	fire_core = true, veh_core = true, weap_core = true, wheel_core = true}
local hashes = {}
local function h32(name)
	local h = hashes[name]
	if not h then
		h = vise.joaat(name)
		if h >= 2147483648 then h -= 4294967296 end
		hashes[name] = h
	end
	return h
end
local function call(name, sig, ...)
	local ok, r = pcall(vise.native.call, name, sig, ...)
	if ok then return r end
end
local requested = {}
local function ready(asset)
	if ALWAYS[asset] then return true end
	local h = h32(asset)
	if call("STREAMING::HAS_NAMED_PTFX_ASSET_LOADED", "i32->b", h) == true then return true end
	if not requested[asset] then
		requested[asset] = true
		call("STREAMING::REQUEST_NAMED_PTFX_ASSET", "i32->", h)
	end
	return false
end
Fx.ready = ready
local function rot_of(dir)
	if not dir then return 0, 0, 0 end
	local hl = math.sqrt(dir[1] * dir[1] + dir[2] * dir[2])
	return math.atan2(dir[3], hl), 0, math.atan2(-dir[1], dir[2])
end
function Fx.stand(n) return {math.acos(math.clamp(n[3], -1, 1)), 0, math.atan2(n[1], -n[2])} end
function Fx.once(asset, effect, p, scale, dir)
	if not ready(asset) then return end
	call("GRAPHICS::USE_PARTICLE_FX_ASSET", "i32->", h32(asset))
	local rx, ry, rz = rot_of(dir)
	call("GRAPHICS::_TRIGGER_PARTICLE_FX_NON_LOOPED_AT_COORD", "i32,v3,v3,f32,b,b,b,b,i32->i32", h32(effect),
		p[1], p[2], p[3], rx, ry, rz, scale or 1.0, false, false, false, true, 0)
end
function Fx.loop_at(asset, effect, p, scale, dir, rot)
	if not ready(asset) then return nil end
	call("GRAPHICS::USE_PARTICLE_FX_ASSET", "i32->", h32(asset))
	local rx, ry, rz = rot_of(dir)
	if rot then rx, ry, rz = rot[1], rot[2], rot[3] end
	local id = call("GRAPHICS::_START_PTFX_LOOPED_AT_COORD", "i32,v3,v3,f32,b,b,b,b,i32->i32", h32(effect),
		p[1], p[2], p[3], rx, ry, rz, scale or 1.0, false, false, false, true, 0)
	if id and id ~= 0 then return id end
end
function Fx.loop_on(asset, effect, ent, offset, scale, rot)
	if not ready(asset) then return nil end
	call("GRAPHICS::USE_PARTICLE_FX_ASSET", "i32->", h32(asset))
	local o, r = offset or {0, 0, 0}, rot or {0, 0, 0}
	local id = call("GRAPHICS::_START_PTFX_LOOPED_ON_ENTITY", "i32,h,v3,v3,f32,b,b,b,b,i32->i32", h32(effect), ent,
		o[1], o[2], o[3], r[1], r[2], r[3], scale or 1.0, false, false, false, true, 0)
	if id and id ~= 0 then return id end
end
function Fx.line_at(p, ry, rz, scale, spread)
	call("GRAPHICS::USE_PARTICLE_FX_ASSET", "i32->", h32("ent_kit"))
	local id = call("GRAPHICS::_START_PTFX_LOOPED_AT_COORD", "i32,v3,v3,f32,b,b,b,b,i32->i32", h32("ent_amb_kit_amo_sugar_cane_field_fire"),
		p[1], p[2], p[3], 0, ry, rz, scale, false, false, false, true, 0)
	if not id or id == 0 then return nil end
	Fx.evo(id, h32("spread"), spread)
	return id
end
function Fx.line_set(id, p, ry, rz, scale, spread)
	Fx.move(id, p[1], p[2], p[3], 0, ry, rz)
	Fx.scale(id, scale)
	Fx.evo(id, h32("spread"), spread)
end
function Fx.stop(id) if id then call("GRAPHICS::STOP_PARTICLE_FX_LOOPED", "i32->", id) end end
function Fx.colour(id, c) if id then call("GRAPHICS::SET_PARTICLE_FX_LOOPED_COLOUR", "i32,f32,f32,f32->", id, c[1] / 255, c[2] / 255, c[3] / 255) end end
local kept = {}
function Fx.keep(name, asset, effect, p, scale, dir, step, every)
	local k = kept[name]
	if not p then
		if k then Fx.stop(k.id) kept[name] = nil end
		return
	end
	if k then
		local d = math.sqrt((k.p[1] - p[1]) ^ 2 + (k.p[2] - p[2]) ^ 2 + (k.p[3] - p[3]) ^ 2)
		if d < (step or 1.5) or vise.time.clock() - k.t < (every or 0.1) then return k.id end
		Fx.stop(k.id)
	end
	local id = Fx.loop_at(asset, effect, p, scale, dir)
	kept[name] = id and {id = id, p = p, t = vise.time.clock()} or nil
	return id
end
function Fx.stop_all()
	for name in pairs(kept) do Fx.keep(name, nil) end
end
function Fx.preload(list) for _, a in ipairs(list) do ready(a) end end
return Fx
