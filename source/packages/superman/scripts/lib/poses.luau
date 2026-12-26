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
	brake = {clip = own("stop"), once = true, blend_in = 0.12, blend_out = 0.35, bones = {}},
	brake2 = {clip = own("brake2"), once = true, blend_in = 0.25, blend_out = 0.5, bones = {}},
	fight_ahead = {clip = own("fight_ahead"), rate = LOOP, blend_in = 0.4, blend_out = 0.4, bones = {}},
	fight_back = {clip = own("fight_back"), rate = LOOP, blend_in = 0.4, blend_out = 0.4, bones = {}},
	fight_left = {clip = own("fight_left"), rate = LOOP, blend_in = 0.4, blend_out = 0.4, bones = {}},
	fight_right = {clip = own("fight_right"), rate = LOOP, blend_in = 0.4, blend_out = 0.4, bones = {}},
	strike = {clip = own("strike"), rate = LOOP, blend_in = 0.2, blend_out = 0.3, bones = {}},
	rise = {clip = own("rise1"), once = true, blend_in = 0.22, blend_out = 0.35, bones = {}},
	roll_right = {clip = own("roll1"), flat = true, once = true, blend_in = 0.1, blend_out = 0.3, bones = {}},
	roll_left = {clip = own("roll2"), flat = true, once = true, blend_in = 0.1, blend_out = 0.3, bones = {}},
	stance = {clip = own("stance"), rate = LOOP, blend_in = 0.35, blend_out = 0.15, bones = {}},
	laser = {clip = own("laser"), rate = LOOP, blend_in = 0.2, blend_out = 0.2, bones = {}},
	laser_fly = {clip = own("laser_fly"), rate = LOOP, blend_in = 0.25, blend_out = 0.35, bones = {}},
	laser_blast = {clip = own("laser_blast"), rate = LOOP, blend_in = 0.25, blend_out = 0.35, bones = {}},
	grablaser = {clip = own("grablaser"), flat = true, rate = LOOP, blend_in = 0.2, blend_out = 0.2, bones = {}},
	fall = {clip = {"gameplay@behaviors@falling@loops", "vertical_up"}, blend_in = 0.3, blend_out = 0.15, bones = {}},
	dip1 = {clip = own("dip1"), once = true, blend_in = 0.12, blend_out = 0.3, bones = {}},
	dip2 = {clip = own("dip2"), once = true, blend_in = 0.12, blend_out = 0.35, bones = {}},
	land = {clip = own("land"), once = true, blend_in = 0.14, blend_out = 0.30, bones = {}},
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
local JASON = "gameplay@melee@unarmed@chr_jason@"
local ONCE = {
	punch = {clip = {JASON .. "combat", "att_d3_punch_high_overhand_v1"}, ms = 380, bones = {}},
}
function Poses.flat(state)
	local d = state and STATES[state]
	return d ~= nil and d.flat == true
end
Poses.enabled = true
Poses.tempo = 1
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
local IDLE = {own("hover"), own("idle2"), own("idle3"), [4] = own("idle4"), [7] = own("idle7"), [9] = own("idle9")}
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
-- one clip of the flight grid (S.flow builds the name): true once loaded, else it is asked for
-- shortcut: visited clips stay loaded, about 28 MB if he shows all 445; release far ones if memory gets tight
function Poses.cell(name, flat)
	STATES[name] = STATES[name] or {clip = own(name), flat = flat, cell = true, rate = LOOP, blend_in = 0.4, blend_out = 0.4, bones = {}}
	if Poses.there(name) then return true end
	pcall(vise.anim.request_dict, STATES[name].clip[1])
	return false
end
function Poses.idle_there(i)
	local ok, got = pcall(vise.anim.has_dict_loaded, IDLE[i][1])
	return not (ok and got == false)
end
function Poses.known(state)
	local ok, got = pcall(vise.anim.dict_exists, STATES[state].clip[1])
	return not (ok and got == false)
end
local function own_loop(c, once) return c ~= nil and not once and string.sub(c[1], 1, 9) == "superman_" end
local playing_once = false
-- all our loops are equally long and breathe together: start the next one where this one is, so the change does not show
local function beat(h, want, once)
	if not (own_loop(playing, playing_once) and own_loop(want, once)) then return nil end
	local ok, at = pcall(vise.native.call, "ENTITY::GET_ENTITY_ANIM_CURRENT_TIME", "h,u32,u32->f32", h, vise.joaat(playing[1]), vise.joaat(playing[2]))
	return ok and type(at) == "number" and at > 0 and at < 1 and at or nil
end
function Poses.apply(h, pid, state, blend, phase)
	current, look = state, {at = look.at}
	if pose_api and pid then pcall(pose_api.clear, pid) end
	local d = state and STATES[state]
	local want = d and d.clip
	if not (want and playing and want[1] == playing[1] and want[2] == playing[2]) then
		playing_out = blend and math.max(blend, playing_out) or playing_out
		local at = h and beat(h, want, d and d.once)
		stop_clip(h)
		if want and h then
			local ok, r = pcall(vise.anim.play, h, want[1], want[2], {loop = not d.once, hold_last_frame = d.once,
				blend_in = blend or d.blend_in or 0.25, blend_out = d.once and (d.blend_out or 0.25) or 1.5, rate = d.rate and d.rate * (d.flat and Poses.tempo or 1), start_phase = phase or d.phase or at, auto_request = true,
				ik_flags = vise.anim.ik_flags and vise.anim.ik_flags.DISABLE_LEG_IK or nil})
			if not d.cell then vise.log(string.format("superman: clip %s/%s -> %s %s", want[1], want[2], tostring(ok),
				type(r) == "table" and tostring(r.status) or tostring(r))) end
			if ok and type(r) == "table" and r.status ~= "unavailable" then
				playing, playing_out, playing_once = want, d.blend_out or 0.25, d.once == true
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
-- hands what he is playing to the next version of the script, which takes it over without starting it again
function Poses.now() return {state = current, clip = playing, out = playing_out, once = playing_once, flat = Poses.flat(current), cell = current and STATES[current] and STATES[current].cell} end
function Poses.resume(k)
	if not (k and k.state and k.clip) then return nil end
	if k.cell then Poses.cell(k.state, k.flat) end
	if not STATES[k.state] then return nil end
	current, playing, playing_out, playing_once = k.state, k.clip, k.out, k.once
	return k.state
end
function Poses.keep(h, t)
	local d = current and STATES[current]
	if not (playing and d and not d.once) or t - (look.at or -1) < 0.1 then return end
	look.at, look.from = t, look.from or t
	local ok, on = pcall(vise.anim.is_playing, h, playing[1], playing[2])
	if not ok then return end
	if on then
		local got, now = pcall(vise.native.call, "ENTITY::GET_ENTITY_ANIM_CURRENT_TIME", "h,u32,u32->f32", h,
			vise.joaat(playing[1]), vise.joaat(playing[2]))
		if not got or now ~= look.phase then look.moved, look.phase, look.still = look.seen and got, got and now or nil, t end
		look.seen = true
		if not look.moved or t - look.still < 1 then return end
	elseif not look.seen and (t - look.from < 1 or (look.tries or 0) >= 3) then return end
	vise.log(string.format("superman: the game %s %s: started again", on and "froze" or "dropped", playing[2]))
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
