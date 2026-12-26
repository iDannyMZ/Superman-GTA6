--!nocheck
local Poses = {}
local BONES = {
	"skel_spine0", "skel_spine2", "skel_spine3", "skel_neck_1", "skel_head",
	"skel_r_clavicle", "skel_r_upperarm", "skel_r_forearm", "skel_r_hand",
	"skel_l_clavicle", "skel_l_upperarm", "skel_l_forearm", "skel_l_hand",
	"skel_r_thigh", "skel_r_calf", "skel_r_foot", "skel_l_thigh", "skel_l_calf", "skel_l_foot",
}
local function own(name) return {"superman_" .. name, "superman_" .. name} end
local LOOP = 0.96
local STATES = {
	hover = {clip = own("hover"), rate = LOOP, blend_in = 0.35, blend_out = 0.35, bones = {}},
	move = {clip = own("hover"), rate = LOOP, blend_in = 0.35, blend_out = 0.35, bones = {}},
	launch = {clip = own("launch"), once = true, blend_in = 0.10, blend_out = 0.12, bones = {}},
	fast = {clip = own("fly3"), flat = true, rate = LOOP, blend_in = 0.14, blend_out = 0.12, bones = {}},
	hyper = {clip = own("fly3"), flat = true, rate = LOOP, blend_in = 0.14, blend_out = 0.12, bones = {}},
	fast_left = {clip = own("lean_left"), flat = true, blend_in = 0.35, blend_out = 0.35, bones = {}},
	fast_right = {clip = own("lean_right"), flat = true, blend_in = 0.35, blend_out = 0.35, bones = {}},
	fast_up = {clip = own("lean_up"), flat = true, blend_in = 0.35, blend_out = 0.35, bones = {}},
	fast_down = {clip = own("lean_down"), flat = true, blend_in = 0.35, blend_out = 0.35, bones = {}},
	brake = {clip = own("stop"), once = true, blend_in = 0.12, blend_out = 0.35, bones = {}},
	brake2 = {clip = own("brake2"), rate = LOOP, blend_in = 0.25, blend_out = 0.5, bones = {}},
	fight_ahead = {clip = own("fight_ahead"), rate = LOOP, blend_in = 0.4, blend_out = 0.4, bones = {}},
	fight_back = {clip = own("fight_back"), rate = LOOP, blend_in = 0.4, blend_out = 0.4, bones = {}},
	fight_left = {clip = own("fight_left"), rate = LOOP, blend_in = 0.4, blend_out = 0.4, bones = {}},
	fight_right = {clip = own("fight_right"), rate = LOOP, blend_in = 0.4, blend_out = 0.4, bones = {}},
	strike = {clip = own("strike"), rate = LOOP, blend_in = 0.2, blend_out = 0.3, bones = {}},
	stance = {clip = own("stance"), rate = LOOP, blend_in = 0.35, blend_out = 0.15, bones = {}},
	laser = {clip = own("laser"), rate = LOOP, blend_in = 0.2, blend_out = 0.2, bones = {}},
	laser_fly = {clip = own("laser_fly"), rate = LOOP, blend_in = 0.25, blend_out = 0.35, bones = {}},
	laser_blast = {clip = own("laser_blast"), rate = LOOP, blend_in = 0.25, blend_out = 0.35, bones = {}},
	grablaser = {clip = own("grablaser"), flat = true, rate = LOOP, blend_in = 0.2, blend_out = 0.2, bones = {}},
	fall = {clip = {"gameplay@behaviors@falling@loops", "vertical_up"}, blend_in = 0.3, blend_out = 0.15, bones = {}},
	land = {clip = own("land"), once = true, blend_in = 0.08, blend_out = 0.30, bones = {}},
	carry = {clip = own("hold2"), rate = LOOP, blend_in = 0.2, bones = {}},
	throw = {clip = own("throw2"), once = true, blend_in = 0.1, blend_out = 0.3, bones = {}},
	throw_car = {clip = own("heave"), once = true, blend_in = 0.1, blend_out = 0.3, bones = {}},
	throw_car_foot = {clip = own("heave_foot"), once = true, bones = {}},
	throw_foot = {clip = own("throw_foot2"), once = true, bones = {}},
	tackle = {clip = own("tackle"), flat = true, rate = LOOP, blend_in = 0.18, bones = {}},
	drag = {clip = own("drag"), flat = true, once = true, blend_in = 0.15, bones = {}},
	jab1 = {clip = own("jab1"), flat = true, once = true, blend_in = 0.08, blend_out = 0.15, bones = {}},
	jab2 = {clip = own("jab2"), flat = true, once = true, blend_in = 0.08, blend_out = 0.15, bones = {}},
	snap = {clip = own("snap"), once = true, blend_in = 0.15, blend_out = 0.3, bones = {}},
	lift = {clip = own("holdup"), rate = LOOP, blend_in = 0.25, bones = {}},
	run = {clip = own("run"), blend_in = 0.15, blend_out = 0.2, bones = {}},
}
for i, way in ipairs({"fwd_0", "fwd_-45", "fwd_-90", "bwd_-135", "bwd_180", "bwd_135", "fwd_90", "fwd_45"}) do
	for more, d in pairs({[""] = {"move", 1.15}, ["+"] = {"move_fast", 1.7}}) do
		STATES["walk_" .. i - 1 .. more] = {clip = {"gameplay@melee@loco@male_character@jason@strafe@normal@unarmed@" .. d[1] .. "@stance_left_wide", "move_" .. way},
			rate = d[2], legs = true, blend_in = 0.25, blend_out = 0.25, bones = {}}
	end
end
local JASON = "gameplay@melee@unarmed@chr_jason@"
local ONCE = {
	punch = {clip = {JASON .. "combat", "att_d3_punch_high_overhand_v1"}, ms = 380, bones = {}},
}
function Poses.flat(state)
	local d = state and STATES[state]
	return d ~= nil and d.flat == true
end
Poses.enabled = true
function Poses.run(v)
	local ok, there = pcall(vise.anim.has_dict_loaded, "superman_run")
	local d = STATES.run
	d.clip = ok and there == true and own("run") or {"gameplay@locomotion@male_character@jason@jog@standing@sprint@stance_neutral", "move"}
	d.rate = 1.066 * math.clamp(v / 7.5, 1, 1.5)
end
function Poses.right()
	local ok, there = pcall(vise.anim.has_dict_loaded, "superman_s_heavyright")
	STATES.p_right.clip = own(ok and there == false and "s_heavy" or "s_heavyright")
end
local CLIP_S = 6.4667
function Poses.at(h, state)
	local d = STATES[state]
	if not (d and d.clip) then return end
	local ok, at = pcall(vise.native.call, "ENTITY::GET_ENTITY_ANIM_CURRENT_TIME", "h,u32,u32->f32", h, vise.joaat(d.clip[1]), vise.joaat(d.clip[2]))
	return ok and type(at) == "number" and (at - (d.phase or 0)) * CLIP_S or nil
end
function Poses.add(name, looped, file, from)
	STATES[name] = {clip = own(file or name), once = not looped, blend_in = 0.1, blend_out = 0.2, rate = looped and LOOP or nil, phase = from and from / CLIP_S, bones = {}}
end
local FLY = {own("fly"), own("fly2"), own("fly3"), own("fly7")}
local IDLE = {own("hover"), [4] = own("idle4"), [7] = own("idle7"), [9] = own("idle9")}
function Poses.choose(fly, idle)
	for _, s in ipairs({"fast", "hyper"}) do
		STATES[s].clip = FLY[fly] or FLY[3]
	end
	local clip = IDLE[idle or 1]
	for _, s in ipairs({"hover", "move"}) do STATES[s].clip, STATES[s].rate = clip, idle == 9 and 1.072 or LOOP end
end
Poses.STATES, Poses.ONCE, Poses.BONES = STATES, ONCE, BONES
local function quat(r)
	local hx, hy, hz = math.rad(r[1]) / 2, math.rad(r[2]) / 2, math.rad(r[3]) / 2
	local cx, sx, cy, sy, cz, sz = math.cos(hx), math.sin(hx), math.cos(hy), math.sin(hy), math.cos(hz), math.sin(hz)
	return {
		x = sx * cy * cz - cx * sy * sz,
		y = cx * sy * cz + sx * cy * sz,
		z = cx * cy * sz - sx * sy * cz,
		w = cx * cy * cz + sx * sy * sz,
	}
end
local pose_api = vise.anim and vise.anim.pose
local playing = nil
local playing_out = 0.25
local current = nil
local look = {}
local function turns(pid, bones, ttl)
	if not (pose_api and pid) then return end
	for b, r in pairs(bones) do
		if r[1] ~= 0 or r[2] ~= 0 or r[3] ~= 0 then
			pcall(pose_api.set, pid, b, {rot = quat(r), additive = true, weight = 1, ttl = ttl or 0})
		end
	end
end
Poses.turns = turns
local STANCE = {
	skel_spine0 = {-0.0130, -0.0062, 0.0365, 0.9992}, skel_spine1 = {0.0115, -0.0057, -0.0628, 0.9979}, skel_spine2 = {0.0123, -0.0037, 0.0089, 0.9999},
	skel_spine3 = {-0.0058, 0.0040, -0.0092, 0.9999}, skel_spine4 = {-0.0353, 0.0053, 0.1699, 0.9848}, skel_spine5 = {-0.0283, 0.0103, 0.2417, 0.9699},
	skel_spine6 = {0, 0, 0.1121, 0.9937},
	skel_l_clavicle = {-0.1075, -0.7125, -0.2656, 0.6405}, skel_l_upperarm = {0.0373, -0.4525, 0.1786, 0.8729},
	skel_l_forearm = {-0.0081, -0.0886, 0.2022, 0.9753}, skel_l_hand = {0.0238, 0.0335, 0.0623, 0.9972},
	skel_r_clavicle = {0.1057, 0.7734, -0.2396, 0.5772}, skel_r_upperarm = {-0.1854, 0.4042, 0.0686, 0.8930},
	skel_r_forearm = {0.0315, 0.0618, 0.3279, 0.9422}, skel_r_hand = {-0.1676, 0.0233, -0.0149, 0.9855},
}
local HIPS = {-0.0680, -0.7071, -0.0306, 0.7032}
local function times(a, b)
	return {a[4] * b[1] + a[1] * b[4] + a[2] * b[3] - a[3] * b[2], a[4] * b[2] - a[1] * b[3] + a[2] * b[4] + a[3] * b[1],
		a[4] * b[3] + a[1] * b[2] - a[2] * b[1] + a[3] * b[4], a[4] * b[4] - a[1] * b[1] - a[2] * b[2] - a[3] * b[3]}
end
local function between(p, c)
	local m = {}
	for i = 1, 3 do m[i] = {} for j = 1, 3 do m[i][j] = c[i][1] * p[j][1] + c[i][2] * p[j][2] + c[i][3] * p[j][3] end end
	local x, y, z, w = m[1][1], m[2][2], m[3][3], 0
	local q = {math.sqrt(math.max(0, 1 + x - y - z)), math.sqrt(math.max(0, 1 - x + y - z)), math.sqrt(math.max(0, 1 - x - y + z)), math.sqrt(math.max(0, 1 + x + y + z))}
	if m[2][3] < m[3][2] then q[1] = -q[1] end
	if m[3][1] < m[1][3] then q[2] = -q[2] end
	if m[1][2] < m[2][1] then q[3] = -q[3] end
	for i = 1, 4 do w += q[i] * q[i] end
	w = math.sqrt(w)
	for i = 1, 4 do q[i] = q[i] / w end
	return q
end
local function axes(h, n, tag_at)
	local o, m = tag_at(h, n), {}
	for i, d in ipairs({{1, 0, 0}, {0, 1, 0}, {0, 0, 1}}) do
		local p = o and tag_at(h, n, d[1], d[2], d[3])
		if not p then return end
		local x, y, z = p[1] - o[1], p[2] - o[2], p[3] - o[3]
		local l = math.sqrt(x * x + y * y + z * z)
		if l < 0.01 then return end
		m[i] = {x / l, y / l, z / l}
	end
	return m
end
function Poses.upright(h, k, tag_at, tag)
	if not pose_api then return end
	if k <= 0 then for b in pairs(STANCE) do pcall(pose_api.clear, h, b) end return end
	local root, low = axes(h, tag("SKEL_ROOT"), tag_at), axes(h, tag("SKEL_Spine_Root"), tag_at)
	for b, q in pairs(STANCE) do
		if b == "skel_spine0" and root and low then
			local is = between(root, low)
			q = times(times({-is[1], -is[2], -is[3], is[4]}, HIPS), q)
		end
		pcall(pose_api.set, h, b, {rot = {x = q[1], y = q[2], z = q[3], w = q[4]}, additive = false, weight = k, ttl = 150})
	end
end
local function gone(h, c, out, left)
	vise.timer.after(out * 1000 + 150, function()
		if playing and playing[1] == c[1] and playing[2] == c[2] then return end
		local ok, on = pcall(vise.anim.is_playing, h, c[1], c[2])
		if not (ok and on == true) then return end
		vise.log("superman: " .. c[2] .. " still held him: stopped again")
		pcall(vise.anim.stop, h, c[1], c[2], out)
		if left > 0 then gone(h, c, out, left - 1) end
	end)
end
local shown = {{"superman_throw_foot2", "superman_throw_foot2"}}
local function stop_clip(h)
	if playing and h then
		pcall(vise.anim.stop, h, playing[1], playing[2], playing_out)
		gone(h, playing, playing_out, 5)
	end
	playing = nil
end
local idle_t, look_t = nil, 0
function Poses.free(h, t, idle)
	if not idle then idle_t = nil return end
	idle_t = idle_t or t
	if t - idle_t < 0.6 or math.abs(t - look_t) < 0.3 then return end
	look_t = t
	if playing then stop_clip(h) current = nil end
	for _, c in ipairs(shown) do
		local ok, on = pcall(vise.anim.is_playing, h, c[1], c[2])
		if ok and on == true then
			vise.log("superman: " .. c[2] .. " was left on him: taken off")
			pcall(vise.anim.stop, h, c[1], c[2], 0.2)
		end
	end
end
function Poses.there(state)
	local ok, got = pcall(vise.anim.has_dict_loaded, STATES[state].clip[1])
	return not (ok and got == false)
end
function Poses.known(state)
	local ok, got = pcall(vise.anim.dict_exists, STATES[state].clip[1])
	return not (ok and got == false)
end
function Poses.apply(h, pid, state, blend, phase)
	current, look = state, {at = look.at}
	if pose_api and pid then pcall(pose_api.clear, pid) end
	local d = state and STATES[state]
	local want = d and d.clip
	if not (want and playing and want[1] == playing[1] and want[2] == playing[2]) then
		playing_out = blend and math.max(blend, playing_out) or playing_out
		stop_clip(h)
		if want and h then
			local ok, r = pcall(vise.anim.play, h, want[1], want[2], {loop = not d.once, hold_last_frame = d.once,
				blend_in = blend or d.blend_in or 0.25, blend_out = d.once and (d.blend_out or 0.25) or 1.5, rate = d.rate, start_phase = phase or d.phase, auto_request = true,
				ik_flags = not d.legs and vise.anim.ik_flags and vise.anim.ik_flags.DISABLE_LEG_IK or nil})
			vise.log(string.format("superman: clip %s/%s -> %s %s", want[1], want[2], tostring(ok),
				type(r) == "table" and tostring(r.status) or tostring(r)))
			if ok and type(r) == "table" and r.status ~= "unavailable" then
				playing, playing_out = want, d.blend_out or 0.25
				if string.sub(want[1], 1, 9) == "superman_" then
					for i = #shown, 1, -1 do if shown[i][1] == want[1] then table.remove(shown, i) end end
					table.insert(shown, want)
					if #shown > 8 then table.remove(shown, 1) end
				end
			end
		end
	end
	if d then turns(pid, d.bones, 0) end
end
function Poses.keep(h, t)
	local d = current and STATES[current]
	local clip = playing or d and d.clip
	if not (clip and d and not d.once) or t - (look.at or -1) < 0.1 then return end
	look.at, look.from = t, look.from or t
	local ok, on = pcall(vise.anim.is_playing, h, clip[1], clip[2])
	if not ok then return end
	if on then
		local got, now = pcall(vise.native.call, "ENTITY::GET_ENTITY_ANIM_CURRENT_TIME", "h,u32,u32->f32", h,
			vise.joaat(clip[1]), vise.joaat(clip[2]))
		if not got or now ~= look.phase then look.moved, look.phase, look.still = look.seen and got, got and now or nil, t end
		look.seen = true
		if not look.moved or t - look.still < 1 then return end
	elseif not look.seen and t - look.from < ((look.tries or 0) < 3 and 1 or 3) then return end
	vise.log(string.format("superman: the game %s %s: started again", on and "froze" or "dropped", clip[2]))
	local tries, phase = look.seen and 0 or (look.tries or 0) + 1, look.phase
	playing = nil
	Poses.apply(h, nil, current, nil, phase and phase > 0 and phase < 1 and phase or nil)
	look.tries = tries
end
function Poses.preload()
	local seen = {}
	for _, c in ipairs(FLY) do pcall(vise.anim.request_dict, c[1]) end
	for _, c in pairs(IDLE) do pcall(vise.anim.request_dict, c[1]) end
	for _, t in ipairs({STATES, ONCE}) do
		for _, d in pairs(t) do
			if d.clip and not seen[d.clip[1]] then
				seen[d.clip[1]] = true
				pcall(vise.anim.request_dict, d.clip[1])
			end
		end
	end
end
function Poses.refresh(h)
	local d = current and STATES[current]
	if not (d and d.clip and h and Poses.enabled) or d.once then return end
	local ok, loaded = pcall(vise.anim.has_dict_loaded, d.clip[1])
	if ok and loaded == false then pcall(vise.anim.request_dict, d.clip[1]) return end
	pcall(vise.anim.play, h, d.clip[1], d.clip[2], {loop = true, blend_in = 0, blend_out = 0.25, start_phase = d.phase or 0.3,
		auto_request = true})
end
function Poses.play_once(h, name)
	local d = ONCE[name]
	if not d then return end
	if d.clip and h then
		pcall(vise.anim.play, h, d.clip[1], d.clip[2], {blend_in = 0.1, blend_out = 0.2, upper_body = true,
			secondary = true, auto_request = true})
	end
	local b = buffer.fromstring(h)
	turns(string.format("0x%08x%08x", buffer.readu32(b, 4), buffer.readu32(b, 0)), d.bones, d.ms)
end
return Poses
