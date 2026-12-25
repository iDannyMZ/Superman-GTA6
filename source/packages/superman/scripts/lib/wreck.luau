--!nocheck
local Wreck = {}
local KIND = {
	tyre = {0.5, 0.5, 0.4, 0}, window = {0.55, 0.55, 0.3, 0}, lamp = {0.25, 0.25, 0.5, 0}, tank = {0.6, 0.75, false, false},
	door = {0.6, 0.6, false, 0}, lid = {0.8, 0.8, false, 0}, bumper = {0.8, 0.8, false, 0}, wing = {1.2, 1.6, 3, false},
	engine = {0.8, 1.5, 1.4, 1}, prop = {0.9, 0.9, 1.6, 0}, rotor = {1.2, 1.2, 1.6, 0},
	cut = {0, 0, false, 0},
}
local BLOW = {window = 1, lamp = 1, rotor = 1, prop = 1, door = 2, lid = 2, bumper = 2, tyre = 3}
local HOLD = 2
local WIDE = 3
local SEVERE = "EngineSevereDamageThreshold"
local ROTORS, ROTOR_OFF = 0x978A90CC, 0x4B023845
local SPOTS = {
	{"engine", "engine", {"engine", "engineblock"}}, {"engine", "engine_l", {"engine_l"}}, {"engine", "engine_r", {"engine_r"}},
	{"engine", "engine_l", {"turbine_1"}}, {"engine", "engine_r", {"turbine_2"}},
	{"rotor", "rotor_main", {"rotor_main_disc", "rotor_main_mast", "rotor_main"}}, {"rotor", "rotor_rear", {"rotor_rear_disc", "rotor_rear_fast_n", "rotor_rear"}},
	{"prop", "prop_1", {"prop_1"}}, {"prop", "prop_2", {"prop_2"}}, {"prop", "prop_3", {"prop_3"}}, {"prop", "prop_4", {"prop_4"}},
	{"tyre", "wheel_lf", {"wheel_lf"}, 0}, {"tyre", "wheel_rf", {"wheel_rf"}, 1}, {"tyre", "wheel_lm1", {"wheel_lm1"}, 2}, {"tyre", "wheel_rm1", {"wheel_rm1"}, 3},
	{"tyre", "wheel_lr", {"wheel_lr"}, 4}, {"tyre", "wheel_rr", {"wheel_rr"}, 5},
	{"window", "window_lf", {"window_lf"}, 0}, {"window", "window_rf", {"window_rf"}, 1}, {"window", "window_lr", {"window_lr"}, 2}, {"window", "window_rr", {"window_rr"}, 3},
	{"window", "windscreen", {"windscreen"}, 6}, {"window", "windscreen_r", {"windscreen_r"}, 7},
	{"door", "door_dside_f", {"door_dside_f"}, 0, -0.5}, {"door", "door_pside_f", {"door_pside_f"}, 1, -0.5}, {"door", "door_dside_r", {"door_dside_r"}, 2, -0.5}, {"door", "door_pside_r", {"door_pside_r"}, 3, -0.5},
	{"lid", "bonnet", {"bonnet"}, 4, 0.55}, {"lid", "boot", {"boot"}, 5, -0.4},
	{"lamp", "headlight_l", {"headlight_l"}}, {"lamp", "headlight_r", {"headlight_r"}}, {"lamp", "taillight_l", {"taillight_l"}}, {"lamp", "taillight_r", {"taillight_r"}},
	{"bumper", "bumper_f", {"bumper_f"}, nil, 0.55}, {"bumper", "bumper_r", {"bumper_r"}, nil, -0.65},
	{"wing", "wing_l", {"wing_l"}}, {"wing", "wing_r", {"wing_r"}}, {"wing", "tail", {"tail"}},
	{"tank", "fuel_tank", {"fuel_tank", "petroltank"}}, {"tank", "fuel_tank", {"fuel_tank_1"}}, {"tank", "fuel_tank", {"fuel_cap"}},
}
local CUTS = {
	{"wing_@_tip", {"wing_@_tip_vfx"}, {"wingtip_#", "navlight_@s"}, 1.2},
	{"wing_@", {"wing_@", "airbrake_@", "flap_@"}, {"wing_@_tip_vfx", "wingtip_#", "navlight_@s", "aileron_@"}, 1.2, true},
	{"wing_@_upper_tip", {"wing_@_upper_tip_vfx"}, {"wingtip_#"}, 0.8}, {"wing_@_upper", {"wing_@_upper"}, {"wing_@_upper_tip_vfx"}, 0.8, true},
	{"wing_@_lower_tip", {"wing_@_lower_tip_vfx"}, {}, 0.8}, {"wing_@_lower", {"wing_@_lower"}, {"wing_@_lower_tip_vfx"}, 0.8, true},
	{"aileron_@", {"aileron_@"}, {}, 0.5}, {"flap_@", {"flap_@"}, {}, 0.5}, {"airbrake_@", {"airbrake_@"}, {}, 0.4},
	{"tail", {"tail_root", "tail"}, {"rotor_rear", "tail"}, 0.7, true}, {"tail_fin", {"tail_fin_vfx", "tail_fin"}, {}, 0.9}, {"rudder", {"rudder"}, {}, 0.7},
	{"stabilizer_@", {"stabilizer_@"}, {"stabilizer_@_vfx", "elevator_@", "navlight_@s"}, 0.6}, {"elevator_@", {"elevator_@"}, {}, 0.5},
	{"skid_@f", {"wheel_@f", "skid_@f"}, {"wheel_@r"}, 0.45}, {"float_@", {"float_@"}, {}, 1},
	{"gear_f", {"gear_f"}, {}, 0.5}, {"gear_@f", {"gear_@f"}, {}, 0.5}, {"gear_@r", {"gear_@r"}, {}, 0.5}, {"gear_r@", {"gear_r@"}, {}, 0.5}, {"gear_@m1", {"gear_@m1"}, {}, 0.5},
	{"door_dside_m_2", {"door_dside_m_2"}, {}, 0.7}, {"door_pside_m_2", {"door_pside_m_2"}, {}, 0.7},
}
local function dist(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2) end
local function away(q, s)
	if not s.to then return dist(q, s.p) end
	local a, d, dot, len = s.p, {}, 0, 0
	for i = 1, 3 do d[i] = s.to[i] - a[i] dot += (q[i] - a[i]) * d[i] len += d[i] ^ 2 end
	local k = math.clamp(dot / math.max(len, 1e-6), 0, 1)
	return dist(q, {a[1] + d[1] * k, a[2] + d[2] * k, a[3] + d[3] * k})
end
local hash = vise.joaat
function Wreck.setup(o)
	local careful, exists = o.careful, o.exists
	local function V(name, sig) return careful("VEHICLE::" .. name, sig) end
	local engine, health = V("SET_VEHICLE_ENGINE_HEALTH", "h,f32->"), V("GET_VEHICLE_ENGINE_HEALTH", "h->f32")
	local tank, tank_health = V("SET_VEHICLE_PETROL_TANK_HEALTH", "h,f32->"), V("GET_VEHICLE_PETROL_TANK_HEALTH", "h->f32")
	local part, part_ok = V("_SET_VEHICLE_PART_DAMAGE", "h,u32,f32,b,b,h,i32->")
	local group, add_ok = V("_SET_VEHICLE_PART_GROUP_DAMAGE", "h,u32,f32,b,b,h,i32->")
	local part_state, state_ok = V("_SET_VEHICLE_PART_DAMAGE_STATE", "h,u32,u32,b,h,i32->")
	local group_state, group_ok = V("_SET_VEHICLE_PART_GROUP_DAMAGE_STATE", "h,u32,u32,b,h,i32->")
	local hurt = V("_GET_VEHICLE_PART_RELATIVE_DAMAGE", "h,u32->f32")
	local burst, burst_ok = V("SET_VEHICLE_TYRE_BURST", "h,i32,b,f32->")
	local is_burst = V("IS_VEHICLE_TYRE_BURST", "h,i32,b->b")
	local smash, smash_ok = V("SMASH_VEHICLE_WINDOW", "h,i32->")
	local whole = V("IS_VEHICLE_WINDOW_INTACT", "h,i32->b")
	local door, door_ok = V("SET_VEHICLE_DOOR_BROKEN", "h,i32,b->")
	local door_hurt = V("IS_VEHICLE_DOOR_DAMAGED", "h,i32->b")
	local turn, running = V("SET_VEHICLE_ENGINE_ON", "h,b,b,b->"), V("GET_IS_VEHICLE_ENGINE_RUNNING", "h->b")
	local fail = V("_TRIGGER_ENGINE_FAILURE", "h->")
	local engine_fires, tank_fires = V("SET_DISABLE_VEHICLE_ENGINE_FIRES", "h,b->"), V("SET_DISABLE_VEHICLE_PETROL_TANK_FIRES", "h,b->")
	local by_blast, by_contact = V("SET_VEHICLE_EXPLODES_ON_HIGH_EXPLOSION_DAMAGE", "h,b->"), V("SET_ALLOW_VEHICLE_EXPLODES_ON_CONTACT", "h,b->")
	local resist, sturdy = V("SET_HELI_RESIST_TO_EXPLOSION", "h,b->"), V("SET_DISABLE_EXPLODE_FROM_BODY_DAMAGE_ON_COLLISION", "h,b->")
	local shield = careful("ENTITY::SET_ENTITY_INVINCIBLE", "h,b->")
	local heli, boat = V("IS_THIS_MODEL_A_HELI", "u64->b"), V("IS_THIS_MODEL_A_BOAT", "u64->b")
	local bone = careful("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,i32->i32")
	local snap_at, snap_ok = careful("ENTITY::_BREAK_ENTITY_FRAGMENT_AT_BONE", "h,i32,b->")
	local snapped = careful("ENTITY::_IS_FRAGMENT_BONE_BROKEN", "h,i32->b")
	local count = V("GET_VEHICLE_NUM_OF_BROKEN_OFF_PARTS", "h->i32")
	local cars, smokes = {}, {}
	local said = {}
	local function tell(kind, e, text, ask)
		said[kind] = (said[kind] or 0) + 1
		if said[kind] > 3 then return end
		vise.timer.after(400, function() if exists(e) then vise.log("superman: " .. text .. ": " .. tostring((ask()))) end end)
	end
	local function spots_of(e)
		local list, has, size = {}, {}, o.size(e)
		local lo, hi = size[1], size[2]
		local function put(kind, name, n, p) has[kind], has[name] = true, true table.insert(list, {kind = kind, part = name, n = n, p = p}) end
		local function find(names)
			for _, name in ipairs(names) do
				local i = bone(e, o.h32(name))
				local at = i and i > 0 and o.bone_at(e, i)
				local p = at and o.offset(e, at)
				if p and dist(p, {0, 0, 0}) > 0.05 then return p end
			end
		end
		for _, s in ipairs(SPOTS) do
			local p = find(s[3])
			if p then put(s[1], s[2], s[4], {s[1] == "bumper" and 0 or p[1], p[2] + (s[5] or 0), p[3]}) end
		end
		local cuts = {}
		for _, s in ipairs(CUTS) do
			for side, l in ipairs(s[1]:find("@") and {"l", "r"} or {""}) do
				local function name(n) return (n:gsub("@", l):gsub("#", tostring(side))) end
				local function names(all) local r = {} for i, n in ipairs(all) do r[i] = name(n) end return r end
				local i = bone(e, o.h32(name(s[1])))
				local p = i and i > 0 and find(names(s[2]))
				if p then table.insert(cuts, {kind = "cut", part = name(s[1]), p = p, to = find(names(s[3])), r = s[5] and math.max(s[4], hi[1] * 0.16) or s[4], falls = s[5]}) end
			end
		end
		if not (has.tyre or has.engine or has.rotor) then
			local x, y, z = hi[1], hi[2], (lo[3] + hi[3]) / 2
			local model = o.nat("ENTITY::GET_ENTITY_MODEL", "h->u64", e)
			if model and heli(model) == true then
				put("rotor", "rotor_main", nil, {0, 0, hi[3] - 0.2}) put("rotor", "rotor_rear", nil, {0, lo[2] * 0.92, z}) put("engine", "engine", nil, {0, -0.5, z})
			elseif x > 2.75 then put("engine", "engine", nil, {0, y * 0.8, z}) has.wing = true
			else
				local bike, w = x < 0.6, lo[3] + 0.35
				put("engine", "engine", nil, {0, bike and 0 or y * 0.66, z + 0.1})
				for i, k in ipairs(bike and {0.72, -0.72} or {0.6, 0.6, -0.6, -0.6}) do
					local name = (bike and {"wheel_lf", "wheel_lr"} or {"wheel_lf", "wheel_rf", "wheel_lr", "wheel_rr"})[i]
					put("tyre", name, bike and (i - 1) * 4 or ({0, 1, 4, 5})[i], {bike and 0 or (i % 2 == 1 and -1 or 1) * (x - 0.2), y * k, w})
				end
			end
		end
		local air = (has.rotor or has.prop or has.wing and hi[1] > 2.75) == true
		if not air and hi[1] > 3 then
			local model = o.nat("ENTITY::GET_ENTITY_MODEL", "h->u64", e)
			air = model ~= nil and boat(model) ~= true
		end
		local bike = has.tyre and not (has.wheel_rf or has.wheel_rr or air)
		local out, engines = {}, {}
		for _, s in ipairs(list) do
			s.r = KIND[s.kind][air and 2 or 1]
			if air and (s.kind == "engine" or s.kind == "prop") then s.r = math.max(s.r, hi[1] * 0.12) end
			if s.kind == "tyre" then
				s.r = math.clamp(s.p[3] - lo[3] + 0.1, 0.35, 0.9)
				if bike then s.n = s.n == 0 and 6 or 7 end
			elseif bike and (s.kind == "engine" or s.kind == "tank") then s.r = s.kind == "engine" and 0.45 or 0.3
			elseif s.kind == "engine" and not air then
				s.r = math.max(s.r, 0.1 + math.min(hi[1] - math.abs(s.p[1]), hi[2] - s.p[2], s.p[2] - lo[2], hi[3] - s.p[3]))
			end
			if s.kind == "engine" then engines[s.part] = true end
			if not (s.kind == "tyre" and has.rotor) then table.insert(out, s) end
		end
		local n = 0
		for _ in pairs(engines) do n += 1 end
		return {spots = out, cuts = cuts, air = air, blade = math.max(5, hi[1]), heli = has.rotor, engines = n, lo = lo, hi = hi}
	end
	local function unsmoke(C) if C.smoke then o.fx.stop(C.smoke) C.smoke = nil table.remove(smokes, table.find(smokes, C)) end end
	local unready
	function Wreck.clear() unready() for _, C in pairs(cars) do unsmoke(C) end end
	local function car(e)
		local t = o.now()
		local C = cars[e]
		if not C then
			for k, v in pairs(cars) do if t - v.seen > 60 or not exists(k) then unsmoke(v) cars[k] = nil end end
			C = spots_of(e)
			C.heat, C.gone, C.dead, C.beam, C.scorch, C.level = {}, {}, {}, -9, 0, 1
			C.cut_t = -9
			C.tank = math.clamp(tank_health(e) or 1, 0, 1)
			cars[e] = C
		end
		C.seen = t
		return C
	end
	function Wreck.is_air(e) return car(e).air == true end
	function Wreck.calm(e, on)
		engine_fires(e, on) tank_fires(e, on) by_blast(e, not on)
		sturdy(e, on)
		if on then by_contact(e, false)
		elseif cars[e] and cars[e].shield then
			shield(e, false)
			if Wreck.is_heli(e) then resist(e, false) end
		end
		if not on and cars[e] then unsmoke(cars[e]) cars[e] = nil end
	end
	local function bare(e) return (health(e) or 1) > 1.5 end
	local function level(e, C) C.level = math.min(C.level, math.clamp(health(e) or 1, 0, 1)) return C.level end
	local function worse(e, C, to)
		local much = level(e, C) - to
		if much <= 0 or next(C.dead) then return end
		C.level = to
		group(e, hash("engines"), much, true, true, o.me(), 0)
		if not add_ok() then engine(e, to) end
	end
	function Wreck.hold(e)
		local C = cars[e]
		if not C then return end
		tank(e, C.tank)
		if C.level > 0.05 and not next(C.dead) then engine(e, C.level) end
	end
	local function smoke(e, C)
		if C.smoke then return end
		if #smokes >= 6 then unsmoke(smokes[1]) end
		local p = {0, C.hi[2] * 0.6, 0.3}
		for _, s in ipairs(C.spots) do if s.kind == "engine" then p = s.p break end end
		local id = o.fx.loop_on("veh_core", C.heli and "veh_engine_smoke_heli" or C.air and "veh_engine_smoke_plane" or "veh_engine_smoke_panelshut", e, p, 1.0)
		if not id then return end
		o.fx.evo(id, o.h32("damage"), 1.0)
		C.smoke = id
		table.insert(smokes, C)
	end
	local function lost(e, C)
		if C.off then return end
		C.off = true
		if not Wreck.is_heli(e) then fail(e) end
		local function off(left)
			if not exists(e) then return end
			turn(e, false, true, true)
			if left > 0 then vise.timer.after(500, function() off(left - 1) end) end
		end
		off(20)
		smoke(e, C)
		tell("power", e, "engine switched off, runs", function() return running(e) end)
	end
	local function check_power(e, C)
		for _, s in ipairs(C.spots) do
			if s.kind == "engine" or s.kind == "prop" then
				local dead = false
				for _, q in ipairs(C.spots) do dead = dead or (C.gone[q] or C.dead[q.part]) and (q.kind == "engine" or q.kind == "prop") and math.abs(q.p[1] - s.p[1]) < 1.5 end
				if not dead then return end
			end
		end
		lost(e, C)
	end
	local safe, trying = {}, {}
function Wreck.stop() for key in pairs(trying) do vise.storage.set(key, "ok") end end
	local function may_cut(name)
		if safe[name] == nil then
			local key = "cut " .. name
			local was = vise.storage.get(key)
			safe[name] = was ~= "trying"
			if was == "trying" then vise.log("superman: " .. key .. " stopped the game last time, so it is not cut any more")
			elseif was ~= "ok" then
				trying[key] = true
				vise.storage.set(key, "trying")
				vise.timer.after(2000, function() trying[key] = nil vise.storage.set(key, "ok") end)
			end
		end
		return safe[name] and snap_ok()
	end
	local function is_off(e, name)
		local i = bone(e, o.h32(name))
		return i and i > 0 and snapped(e, i) == true
	end
	local function snap(e, name)
		local i = bone(e, o.h32(name))
		if i and i > 0 and not is_off(e, name) and may_cut(name) then snap_at(e, i, false) end
	end
	local function snap_soon(e, name) vise.timer.after(100, function() if exists(e) then snap(e, name) end end) end
	local function blades(e)
		local hub, disc = bone(e, o.h32("rotor_main")), bone(e, o.h32("rotor_main_disc"))
		local at = hub and hub > 0 and disc and disc - hub > 3 and o.bone_at(e, hub)
		if not at or not may_cut("blades") then return false end
		local far, out, long = 1, {}, false
		for i = hub + 1, disc - 1 do
			local p = o.bone_at(e, i)
			out[i] = p and dist(p, at) or 0
			far = math.max(far, out[i])
		end
		local n = 0
		for i = hub + 3, disc - 1 do
			if out[i] > far * 0.7 then
				if long and snapped(e, i - 2) ~= true then snap_at(e, i - 2, false) n += 1 end
				long = true
			end
		end
		return n > 0
	end
	local function tell_cut(e, name)
		if (said["cut " .. name] or 0) >= 3 then return end
		tell("cut " .. name, e, string.format("%s cut, parts off %s before, now", name, tostring((count(e)))), function()
			return tostring(count(e)) .. (o.nat("ENTITY::IS_ENTITY_DEAD", "h->b", e) == true and ", and it blew up" or "") end)
	end
	local function kill_engine(e, C, s, slice)
		C.dead[s.part] = true
		if slice then
			tell_cut(e, s.part)
			snap_soon(e, s.part)
			local pod = s.part == "engine_l" and "turbine_1" or s.part == "engine_r" and "turbine_2"
			if pod then snap_soon(e, pod) end
		end
		local one = C.engines < 2
		if one then group_state(e, hash("engines"), hash(SEVERE), true, o.me(), 0) else part_state(e, hash(s.part), hash(SEVERE), true, o.me(), 0) end
		if one and not group_ok() then engine(e, math.min(level(e, C), 0.2)) elseif not one and not state_ok() then part(e, hash(s.part), 0.8, true, true, o.me(), 0) end
		tell("engine", e, s.part .. " dead, engine health", function() return health(e) end)
		smoke(e, C)
		check_power(e, C)
	end
	local function break_off(e, C, s, off, at)
		C.gone[s] = true
		local name = hash(s.part)
		local function by_part() part(e, name, 1.0, true, false, o.me(), 0) end
		if s.kind == "cut" and is_off(e, s.part) then C.cut_t = -9 return end
		if off and s.kind ~= "tyre" and s.kind ~= "window" and s.kind ~= "lamp" then tell_cut(e, s.part) end
		if off and C.air then
			if Wreck.is_heli(e) then resist(e, true) end
			shield(e, true)
			C.shield = (C.shield or 0) + 1
			local n = C.shield
			vise.timer.after(3000, function() if exists(e) and C.shield == n then shield(e, false) end end)
		end
		if s.kind == "cut" then
			snap(e, s.part)
			if not may_cut(s.part) then by_part() end
			o.fx.once("core", "col_bang_metal", at, 1.2)
			if s.falls and C.air then lost(e, C) end
		elseif s.kind == "tyre" then
			burst(e, s.n, off, 1000.0)
			if not burst_ok() then by_part() end
			tell("tyre", e, "tyre " .. s.n .. " burst", function() return is_burst(e, s.n, off) end)
		elseif s.kind == "window" then
			smash(e, s.n)
			if not smash_ok() then by_part() end
			tell("window", e, "window " .. s.n .. " whole", function() return whole(e, s.n) end)
		elseif s.kind == "door" or s.kind == "lid" then
			door(e, s.n, false)
			if not door_ok() then by_part() end
			o.fx.once("core", "col_bang_metal", at, 1.2)
			tell("door", e, "door " .. s.n .. " (" .. s.part .. ") damaged", function() return door_hurt(e, s.n) end)
		else
			by_part()
			if s.kind == "lamp" then o.fx.once("veh_core", "veh_light_smash_clear", at, 1.0) end
			if s.kind == "prop" then part_state(e, name, hash("PropellerBreakOffThreshold"), true, o.me(), 0) end
			if off and s.kind == "bumper" then snap(e, s.part) elseif off and s.part == "rotor_main" then
				vise.timer.after(100, function() if exists(e) and not is_off(e, s.part) and not blades(e) then snap(e, s.part) end end)
			elseif off and s.kind ~= "lamp" then snap_soon(e, s.part) end
			if s.part == "rotor_main" then group_state(e, ROTORS, ROTOR_OFF, true, o.me(), 0) end
			tell(s.kind, e, s.part .. " broken, its damage", function() return hurt(e, name) end)
			if s.kind == "rotor" or s.kind == "wing" then lost(e, C) elseif s.kind == "prop" then check_power(e, C) end
		end
	end
	local function panels(e, C, much)
		group(e, hash("bodypanels"), much, true, true, o.me(), 0)
		if C.engines > 0 and bare(e) then smoke(e, C) end
		tell("body", e, string.format("body %.2f worse, bonnet's damage", much), function() return hurt(e, hash("bonnet")) end)
	end
	local PRESS, HOLDS = 28, 0.05
	local BALL, HIGH, dents = vise.mm3_64("prop_am_camera_action_01a"), 40, 0
	local spawn = careful("VISE::_CREATE_OBJECT", "u64,v3,b->i32")
	local apart, wake = careful("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->"), careful("PHYSICS::ACTIVATE_PHYSICS", "h->")
	local dim = careful("GRAPHICS::REMOVE_PARTICLE_FX_IN_RANGE", "v3,f32->")
	local bent = V("_GET_VEHICLE_PERMANENT_DEFORMATION", "h->f32")
	local ball, asked = nil, -9
	local function solid(b, on) o.nat("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", b, on, on, false) end
	local function put(b, x, y, z) o.nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", b, x, y, z, false, false, false, 0.0) end
	function Wreck.ready(at)
		if ball and exists(ball) or o.now() - asked < 1 then return end
		ball, asked = nil, o.now()
		local x, y, z, t0 = at[1], at[2], at[3] + HIGH, asked
		if (spawn(BALL, x, y, z, true) or 0) == 0 then return end
		local function look()
			for _, mission in ipairs({true, false}) do
				local b = o.nat("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "v3,f32,u64,u64,b->h", x, y, z, 6, BALL, 0, mission)
				if exists(b) then
					ball = b
					o.nat("ENTITY::SET_ENTITY_VISIBLE", "h,b->", b, false) solid(b, false)
					return o.nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", b, true)
				end
			end
			if o.now() - t0 < 6 then vise.timer.after(o.now() - t0 < 0.5 and 16 or 200, look) end
		end
		look()
	end
	function unready() if ball and exists(ball) then o.nat("OBJECT::DELETE_OBJECT", "buf->", buffer.fromstring(ball)) end ball = nil end
	local function dent(e, C, q, dir, done)
		local b = ball
		local low = C.lo[3] + 0.5 * (C.hi[3] - C.lo[3])
		local ax, ay, az = o.nat("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", e, q[1], q[2], dir[3] < -0.7 and q[3] or math.min(q[3], low))
		if not ax then return false end
		local at = {ax, ay, az}
		local px, py, pz = o.nat("ENTITY::GET_ENTITY_COORDS", "h,b->v3", e, true)
		local vx, vy, vz = o.nat("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", e, -1)
		local rx, ry, rz = o.nat("ENTITY::GET_ENTITY_ROTATION", "h,i32->v3", e, 2)
		if not (b and exists(b) and px and vx and rx) then return false end
		local t0, was = o.now(), bent(e)
		apart(b, o.me(), false)
		put(b, at[1] - dir[1] * 0.3, at[2] - dir[2] * 0.3, at[3] - dir[3] * 0.3)
		solid(b, true) wake(e) apart(e, o.me(), true)
		o.nat("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", e, -dir[1] * PRESS, -dir[2] * PRESS, -dir[3] * PRESS)
		local function press()
			apart(e, o.me(), true)
			dim(at[1], at[2], at[3], 1.5)
			local x, y, z = o.nat("ENTITY::GET_ENTITY_COORDS", "h,b->v3", e, true)
			local came = x and -((x - px) * dir[1] + (y - py) * dir[2] + (z - pz) * dir[3]) or 9
			if came < 0.6 and o.now() - t0 < HOLDS then return vise.timer.after(1, press) end
			if exists(b) then solid(b, false) put(b, at[1], at[2], at[3] + HIGH) end
			if not exists(e) then return end
			put(e, px, py, pz + 0.1)
			o.nat("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", e, rx, ry, rz, 2, true)
			for ms = 0, 160, 40 do vise.timer.after(ms, function() dim(at[1], at[2], at[3], 1.5) end) end
			o.nat("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", e, vx, vy, vz)
			o.nat("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", "h,v3->", e, 0, 0, 0)
			Wreck.hold(e)
			done({vx, vy, vz})
			dents += 1
			if dents <= 12 then vise.timer.after(600, function() if exists(e) then vise.log(string.format("superman: dent %d, came %.2f m, %.2f %.2f %.2f on it, panels to %.2f: bent %s, now %s", dents, came, q[1], q[2], q[3], low, tostring(was), tostring(bent(e)))) end end) end
		end
		vise.timer.after(1, press)
		return true
	end
	function Wreck.strike(e, at, n, from, dir, flying, done)
		local C = car(e)
		Wreck.calm(e, true)
		local was = level(e, C)
		if not at or flying then worse(e, C, 1 - (flying and 0.15 or 0.22) * n) end
		tank(e, C.tank)
		if not at or bare(e) then panels(e, C, 0.1) end
		local q = (at or from) and o.offset(e, at or from)
		if not q then return end
		local falls = C.air and o.nat("ENTITY::IS_ENTITY_IN_AIR", "h->b", e) == true
		local dented_in = at and dir and not flying and not falls and dent(e, C, q, dir, done)
		if not at then for i = 1, 3 do q[i] = math.clamp(q[i], C.lo[i], C.hi[i]) end end
		local near, far = nil, math.huge
		local panel, off, dented = nil, math.huge, false
		for _, s in ipairs(C.spots) do
			local d, first = dist(q, s.p), BLOW[s.kind]
			if not C.gone[s] and (s.kind == "tyre" or s.kind == "window") and d < far then near, far = s, d end
			if not C.gone[s] and (s.kind == "door" or s.kind == "lid" or s.kind == "bumper") and d < off then panel, off = s, d end
			local flies = s.kind == "rotor" or s.kind == "prop" or s.kind == "engine"
			if not C.gone[s] and s.kind ~= "tank" and d < s.r + (flies and 0 or at and 0.2 or 0.2 * n) then
				dented = dented or s.kind == "door" or s.kind == "lid" or s.kind == "bumper" or s.kind == "wing"
				if first and n >= first then break_off(e, C, s, false, at or from)
				elseif s.kind ~= "engine" or flying then part(e, hash(s.part), 0.35, true, true, o.me(), 0) end
				if s.kind == "engine" then worse(e, C, math.max(0.1, C.level - 0.15)) end
			end
		end
		if at and not dented and panel then part(e, hash(panel.part), 0.35, true, true, o.me(), 0) end
		if near and not C.gone[near] and bare(e) then break_off(e, C, near, false, at or from) end
		if n >= 3 then smoke(e, C) end
		tell("blow", e, string.format("blow %d, engine health %.2f before, %.2f asked, now", n, was, C.level), function() return bare(e) and "none, no parts" or health(e) end)
		return dented_in
	end
	function Wreck.is_heli(e)
		local model = o.nat("ENTITY::GET_ENTITY_MODEL", "h->u64", e)
		return model ~= nil and heli(model) == true
	end
	function Wreck.fly(e, a, b)
		local C, p, q = car(e), o.offset(e, a), o.offset(e, b)
		if not (p and q) then return false end
		local n = math.clamp(math.ceil(dist(p, q) / 0.7), 1, 12)
		for _, s in ipairs(C.spots) do
			if s.kind == "rotor" and not C.gone[s] then
				for i = 0, n do
					local d = {}
					for j = 1, 3 do d[j] = p[j] + (q[j] - p[j]) * i / n - s.p[j] end
					local into
					if s.part == "rotor_main" then into = math.abs(d[3]) < 1.1 and d[1] ^ 2 + d[2] ^ 2 < C.blade ^ 2
					else into = math.abs(d[1]) < 0.9 and d[2] ^ 2 + d[3] ^ 2 < 1.6 ^ 2 end
					if into then
						Wreck.calm(e, true)
						break_off(e, C, s, true, b)
						return true
					end
				end
			end
		end
		return false
	end
	function Wreck.inside(e, a, b)
		local C = car(e)
		local lo, hi = C.lo, C.hi
		local long, tall = hi[2] - lo[2], hi[3] - lo[3]
		if C.air or hi[1] < 0.7 or long > 7 or tall > 2.6 then return nil end
		local p, q = o.offset(e, a), o.offset(e, b)
		if not (p and q) then return nil end
		local x, best = hi[1] - 0.2, nil
		for _, box in ipairs({{{-x, lo[2] + 0.2, lo[3] + 0.35}, {x, hi[2] - 0.2, lo[3] + tall * 0.55}},
			{{-x, lo[2] + long * 0.22, lo[3] + tall * 0.5}, {x, hi[2] - long * 0.38, hi[3] - 0.15}}}) do
			local t0, t1 = 0, 1
			for i = 1, 3 do
				local d = q[i] - p[i]
				if math.abs(d) < 1e-6 then if p[i] < box[1][i] or p[i] > box[2][i] then t0 = 2 end
				else
					local u, v = (box[1][i] - p[i]) / d, (box[2][i] - p[i]) / d
					t0, t1 = math.max(t0, math.min(u, v)), math.min(t1, math.max(u, v))
				end
			end
			if t0 > 0 and t0 <= t1 and t0 < (best or 2) then best = t0 end
		end
		return best
	end
	function Wreck.cross(e, a, b)
		local C, p, q = car(e), o.offset(e, a), o.offset(e, b)
		if not (p and q) or o.now() - C.cut_t < 1 then return nil end
		local hit, at
		for _, s in ipairs(C.spots) do
			if s.kind == "rotor" and not C.gone[s] then
				local main = s.part == "rotor_main"
				local k = main and 3 or 1
				local way = q[k] - p[k]
				local x = math.abs(way) > 1e-4 and (s.p[k] - p[k]) / way or -1
				if x >= 0 and x <= 1 and x < (at or 2) then
					local u = {}
					for j = 1, 3 do u[j] = j == k and s.p[k] or p[j] + (q[j] - p[j]) * x end
					if dist(u, s.p) < (main and C.blade or 1.2) then hit, at = s, x end
				end
			end
		end
		if not hit then return nil end
		Wreck.calm(e, true)
		local w = {}
		for j = 1, 3 do w[j] = a[j] + (b[j] - a[j]) * at end
		C.cut_t, C.cut_q = o.now(), o.offset(e, w)
		break_off(e, C, hit, true, w)
		return at
	end
	local function explode(e)
		Wreck.calm(e, false)
		o.explode(e)
	end
	function Wreck.beam(e, at, dir, dt, slice)
		if o.nat("ENTITY::IS_ENTITY_DEAD", "h->b", e) == true then return end
		local C, t = car(e), o.now()
		if t - C.beam > 1.5 then o.snd("laser_cut_metal", 1.8, at) Wreck.calm(e, true) end
		C.held = t - C.beam < 0.25 and (C.held or 0) + dt or 0
		C.beam = t
		if C.held >= HOLD then vise.log("superman: the beam stayed on it: it blows up") return explode(e) end
		local q, s, best = o.offset(e, at), nil, 1
		local function nearest() for _, list in ipairs(slice and {C.spots, C.cuts} or {C.spots}) do
			for _, x in ipairs(list) do
				local d = q and not C.gone[x] and KIND[x.kind][slice and 4 or 3] and away(q, x) / x.r or math.huge
				if slice and q and x.part == "rotor_main" and not C.gone[x] and t - C.cut_t > 1 and math.abs(q[3] - x.p[3]) < 0.4 then d = math.min(d, dist({q[1], q[2], 0}, {x.p[1], x.p[2], 0}) / C.blade) end
				if d < best then s, best = x, d end
			end
		end end
		nearest()
		if not s and slice and C.air and t - C.cut_t > 0.6 then best = WIDE nearest() end
		if not s then
			C.scorch += dt
			if C.scorch < 0.4 then return end
			C.scorch = 0
			panels(e, C, slice and 0.08 or 0.04)
			return worse(e, C, math.max(0.5, C.level - 0.01))
		end
		local key, over = s.kind == "engine" and s.part or s, KIND[s.kind][slice and 4 or 3]
		if slice and C.air and not C.heli and s.kind == "engine" then over = 0.2 end
		local h = C.heat[key] or {t = 0, seen = t, step = 0}
		C.heat[key] = h
		if t - h.seen > 1.5 then h.t = C.dead[key] and KIND.engine[3] or s.kind == "engine" and h.t or 0 end
		h.t, h.seen = h.t + dt, t
		if s.kind == "engine" then
			if C.dead[key] then return end
			if h.t >= over then return kill_engine(e, C, s, slice) end
			h.step += dt
			if h.step < 0.25 then return end
			local k = 0.7 * h.step / over
			h.step = 0
			if C.engines > 1 and part_ok() then part(e, hash(s.part), k, true, true, o.me(), 0) else worse(e, C, math.max(0.3, C.level - k)) end
		elseif h.t >= over then
			if over == 0 then
				if t - C.cut_t < 0.35 and dist(q, C.cut_q) < 0.6 then return end
				C.cut_t, C.cut_q = t, q
			end
			break_off(e, C, s, slice, at)
		end
	end
end
return Wreck
