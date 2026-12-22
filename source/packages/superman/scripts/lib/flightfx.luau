--!nocheck
local Fx = require("@/fx")
local NibFx = require("@/nibfx")
NibFx.fx = NibFx.fx or Fx
local FlightFx = {}
local WASH_HEIGHT = 9
local BLOW_MS = 500
local SKIM_HEIGHT = 4
local SKIM_SPEED = 15
local function clamp(x, a, b) return x < a and a or (x > b and b or x) end
local function now()
	local ok, t = pcall(vise.native.call, "MISC::GET_GAME_TIMER", "->i32")
	return (ok and t or 0) / 1000
end
local last = {}
local function cool(key, gap)
	local t = now()
	if last[key] and t - last[key] < gap then return false end
	last[key] = t
	return true
end
local wbuf = buffer.create(16)
local function water_z(p)
	local ok, found = pcall(vise.native.call, "WATER::GET_WATER_HEIGHT_NO_WAVES", "v3,buf->b", p[1], p[2], p[3], wbuf)
	if ok and found == true then return buffer.readf32(wbuf, 0) end
end
FlightFx.water_z = water_z
local probe = nil
local function surface(pos, hag)
	local t = now()
	if not probe or t - probe.t > 0.2 or (probe.p[1] - pos[1]) ^ 2 + (probe.p[2] - pos[2]) ^ 2 > 9 then
		probe = {t = t, p = pos, w = water_z(pos)}
	end
	local g = hag and hag < 99 and pos[3] - 1 - hag or nil
	local w = probe.w
	if w and (not g or w > g - 0.05) then return "water", w, pos[3] - 1 - w end
	if g then return "ground", g, hag end
end
local blow = nil
local function end_blow() if blow then Fx.stop(blow.id) blow = nil end end
local preloaded = false
function FlightFx.tick(ped, pos, vel, mode, height_above_ground)
	if not ped or not pos or mode == "ground" then FlightFx.stop_all() return end
	if not preloaded then preloaded = true Fx.preload({"anm_csc_ysr"}) end
	vel = vel or {0, 0, 0}
	local hs = math.sqrt(vel[1] * vel[1] + vel[2] * vel[2])
	local kind, z, h = surface(pos, height_above_ground)
	local at = kind and {pos[1], pos[2], z}
	if blow and Fx.move then
		local d, r = blow.dir, blow.rot
		Fx.move(blow.id, pos[1] + d[1] * 3, pos[2] + d[2] * 3, pos[3] + d[3] * 3, r[1], r[2], r[3])
	end
	if kind == "ground" and h < WASH_HEIGHT and hs < SKIM_SPEED then
		Fx.keep("ffx_wash", "veh_core", "veh_air_downwash_dirt", at, clamp(1.4 - h / WASH_HEIGHT, 0.4, 1.4), nil, 2.5)
	else
		Fx.keep("ffx_wash", nil)
	end
	if kind == "water" and h > -1 and h < SKIM_HEIGHT and hs >= SKIM_SPEED then
		local dir = {vel[1] / hs, vel[2] / hs, 0}
		Fx.keep("ffx_skim", "veh_core", "veh_splash_trail", at, clamp(hs / 30, 0.6, 2.0), dir, 3.0)
		if mode == "hyper" and cool("skim_burst", 0.25) then Fx.once("exp_core", "exp_water", at, 0.5, dir) end
	else
		Fx.keep("ffx_skim", nil)
	end
end
function FlightFx.takeoff(pos, strength)
	if not pos or not cool("takeoff", 0.5) then return end
	local s = strength or 1
	local w = water_z({pos[1], pos[2], pos[3] + 2})
	if w and w > pos[3] - 0.2 then
		Fx.once("core", "ped_splash_in_huge", {pos[1], pos[2], w}, clamp(s, 0.6, 2.5))
		return
	end
	Fx.once("exp_core", "sp_interaction_ground_dust_med", pos, 1.2 * s)
	Fx.once("core", "debris_dust", pos, 1.0 * s)
	if s >= 1.5 then Fx.once("exp_core", "mtl_exp_concrete", pos, 0.8 * s) end
end
function FlightFx.splash(p, speed, out)
	if speed < 8 or not cool(out and "splash_out" or "splash_in", 0.6) then return end
	local s = clamp(speed / 25, 0.7, 3)
	Fx.once("core", "ped_splash_in_huge", p, s)
	if out then Fx.once("exp_core", "exp_water", p, s)
	elseif speed > 15 then Fx.once("veh_core", "veh_splash_in_large", p, s) end
end
function FlightFx.land(pos, strength)
	FlightFx.stop_all()
	if not pos or not cool("land", 0.3) then return end
	local s = strength or 1
	local tier = s < 1 and "light" or (s < 2.5 and "heavy" or "crater")
	local w = water_z({pos[1], pos[2], pos[3] + 2})
	if w and w > pos[3] - 0.2 then
		local p = {pos[1], pos[2], w}
		if tier == "light" then Fx.once("core", "obj_splash_in", p, 1.0)
		elseif tier == "heavy" then Fx.once("core", "ped_splash_in_huge", p, clamp(s, 1, 2))
		else Fx.once("veh_core", "veh_splash_in_large", p, 2.0) Fx.once("exp_core", "exp_water", p, 1.0) end
		return tier
	end
	Fx.once("core", "debris_dust", pos, tier == "light" and 0.7 or 1.2 * s)
	Fx.once("exp_core", "sp_interaction_ground_dust_med", pos, tier == "light" and 0.8 or 1.2 * s)
	if tier ~= "light" then
		NibFx.play("ground_break", pos, clamp(s / 2.5, 0.4, 1.6))
	end
	if tier == "crater" then
		NibFx.play("rock_explode", pos, 1)
	end
	return tier
end
function FlightFx.boom(pos, dir)
	if not pos then return end
	end_blow()
	dir = dir or {0, 1, 0}
	local ahead = {pos[1] + dir[1] * 3, pos[2] + dir[2] * 3, pos[3] + dir[3] * 3}
	local rot = Fx.stand({-dir[1], -dir[2], -dir[3]})
	local id = Fx.loop_at("veh_core", "veh_air_downwash_water", ahead, 1.4, nil, rot)
	if not id then return end
	local b = {id = id, dir = dir, rot = rot}
	blow = b
	vise.timer.after(BLOW_MS, function() if blow == b then end_blow() end end)
end
function FlightFx.stop_all()
	end_blow()
	Fx.keep("ffx_wash", nil)
	Fx.keep("ffx_skim", nil)
end
return FlightFx
