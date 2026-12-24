--!nocheck
local Anchor = {}
local MODELS = {"prop_am_camera_action_01a", "prop_am_garden_sprinkler_03a"}
local ATTACH_SIG = "h,h,i32,v3,v3,b,b,b,b,i32->"
local REPLY_RADIUS = 0.1
local SPAWN_WAIT_S, SPAWN_TRIES, MISSES_BEFORE_NEXT, BUSY_WAIT_S = 6, 4, 2, 2
local PIN_TRIES, SETTLE_S, CHECK_S, ASKED_S, DELETE_TRIES = 3, 0.12, 1, 300, 5
Anchor.rot_scale = 1
local A
local function fresh(keep_failed)
	A = {stage = "idle", ped = nil, obj = nil, pos = nil, model_i = 0, model = nil, tries = 0, spawn_t = 0,
		next_spawn = 0, pinned_t = 0, pin_fails = 0, check_t = 0, failed = keep_failed or false,
		asked = A and A.asked or {}, leftover = A and A.leftover or {}}
end
fresh()
local now_s = 0
vise.on_tick(function(dt) now_s += dt or 0 end)
local function clock() return now_s end
local function call(name, sig, ...)
	local ok, a, b, c = pcall(vise.native.call, name, sig, ...)
	if not ok then
		vise.log("superman anchor: " .. name .. " failed: " .. tostring(a))
		return false
	end
	return true, a, b, c
end
local function exists(h)
	if h == nil or not vise.native.handle_valid(h) then return false end
	local ok, yes = call("ENTITY::DOES_ENTITY_EXIST", "h->b", h)
	return ok and yes == true
end
local function model_of(h)
	local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
	return ok and m or nil
end
local function same_model(a, b)
	local x = tonumber(a)
	return x ~= nil and x == tonumber(b)
end
local function ours(h)
	local m = model_of(h)
	for _, name in MODELS do
		if same_model(vise.mm3_64(name), m) then return true end
	end
	return false
end
local function find(at, radius, model)
	for _, mission in {true, false} do
		local ok, h = call("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "v3,f32,u64,u64,b->h", at[1], at[2], at[3], radius, model, 0, mission)
		if ok and exists(h) and same_model(model_of(h), model) then return h end
	end
	return nil
end
local function drop(h, tries)
	if not exists(h) then return end
	call("ENTITY::DETACH_ENTITY", "h,b,b->", h, false, false)
	call("OBJECT::DELETE_OBJECT", "buf->", buffer.fromstring(h))
	if exists(h) and (tries or 1) < DELETE_TRIES then table.insert(A.leftover, {h = h, tries = (tries or 1) + 1}) end
end
local function retry_leftover()
	local list = A.leftover
	A.leftover = {}
	for _, e in list do drop(e.h, e.tries) end
end
local function pin()
	A.pinned_t = clock()
	call("ENTITY::ATTACH_ENTITY_TO_ENTITY", ATTACH_SIG, A.ped, A.obj, -1, 0, 0, 0, 0, 0, 0, false, false, false, false, 2)
end
local function place(pos)
	call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", A.obj, pos[1], pos[2], pos[3], false, false, false, 0.0)
end
local function turn(r)
	local k = Anchor.rot_scale
	call("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", A.obj, r[1] * k, (r[3] or 0) * k, r[2] * k, 2, true)
end
local function take(h)
	A.obj, A.tries, A.pin_fails = h, 0, 0
	call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", h, false)
	call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", h, false, false, false)
	call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", h, true)
	if A.pos then place(A.pos) end
	if A.rot then turn(A.rot) end
	if not A.ped then return end
	pin()
	A.stage = "pinned"
	vise.log("superman anchor: object came, attaching the player")
end
local function give_up(why, once)
	vise.log("superman anchor: " .. why .. ": giving up, flight warps instead")
	if A.obj then
		if A.ped then call("ENTITY::DETACH_ENTITY", "h,b,b->", A.ped, false, false) end
		drop(A.obj)
	end
	A.obj, A.stage, A.failed, A.once = nil, "idle", true, once
end
local function choose_model()
	for i, name in MODELS do
		local ok, valid = call("STREAMING::IS_MODEL_VALID", "u64->b", vise.mm3_64(name))
		if (ok and valid == true) or i == #MODELS then
			A.model_i, A.model = i, vise.mm3_64(name)
			return
		end
	end
end
local function request(now)
	if A.tries >= SPAWN_TRIES then return give_up(string.format("no object after %d tries", A.tries)) end
	if A.model_i == 0 then choose_model() end
	local at = A.pos
	local ok, queued = call("VISE::_CREATE_OBJECT", "u64,v3,b->i32", A.model, at[1], at[2], at[3], false)
	if ok and queued == 0 then A.next_spawn = now + BUSY_WAIT_S return end
	A.tries += 1
	A.spawn_t = now
	table.insert(A.asked, {at = at, t = now, model = A.model})
	A.stage = "spawning"
end
local function sweep(now, want)
	local keep = {}
	for i = #A.asked, 1, -1 do
		local e = A.asked[i]
		if now - e.t < ASKED_S then
			local h = find(e.at, REPLY_RADIUS, e.model)
			if h and want and A.obj == nil then take(h)
			elseif h and h ~= A.obj then drop(h)
			else table.insert(keep, 1, e) end
		end
	end
	A.asked = keep
end
local function step()
	local now = clock()
	if #A.leftover > 0 then retry_leftover() end
	local st = A.stage
	if st == "idle" then
		if #A.asked > 0 and (now - A.spawn_t < SPAWN_WAIT_S or now - A.check_t >= CHECK_S) then A.check_t = now sweep(now, not A.failed) end
	elseif st == "none" then
		if now >= A.next_spawn then request(now) end
	elseif st == "spawning" then
		sweep(now, true)
		if A.stage == "spawning" and now - A.spawn_t > SPAWN_WAIT_S then
			A.stage, A.next_spawn = "none", now + BUSY_WAIT_S
			if A.model_i < #MODELS and A.tries >= MISSES_BEFORE_NEXT then
				A.model_i += 1
				A.model, A.tries = vise.mm3_64(MODELS[A.model_i]), 0
				vise.log("superman anchor: trying the model " .. MODELS[A.model_i])
			end
		end
	elseif st == "pinned" then
		if now - A.pinned_t < SETTLE_S then return end
		local ok, yes = call("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY", "h,h->b", A.ped, A.obj)
		if ok and yes == true then
			A.stage, A.check_t, A.pin_fails = "ready", now, 0
			vise.log("superman anchor: the player hangs on the anchor")
		else
			A.pin_fails += 1
			if A.pin_fails >= PIN_TRIES then give_up(string.format("the pin did not hold after %d tries", A.pin_fails), true)
			else
				if A.pin_fails == PIN_TRIES - 1 then call("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", A.ped, false, false) end
				pin()
			end
		end
	elseif st == "ready" and now - A.check_t >= CHECK_S then
		A.check_t = now
		if not exists(A.obj) then
			vise.log("superman anchor: the anchor is gone: asking for another")
			A.obj, A.stage, A.tries, A.next_spawn = nil, "none", 0, now
			return
		end
		local ok, yes = call("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY", "h,h->b", A.ped, A.obj)
		if ok and yes ~= true then
			vise.log("superman anchor: the player came off the anchor: pinning again")
			pin() A.stage = "pinned"
			return
		end
		if #A.asked > 0 then sweep(now, false) end
	end
end
vise.on_tick(function() if A.stage == "idle" then step() end end)
function Anchor.start(ped, pos, rot)
	A.ped, A.pos, A.rot = ped, pos, rot
	if A.failed and not A.once then return end
	A.failed = false
	local ok, old = call("ENTITY::GET_ENTITY_ATTACHED_TO", "h->h", ped)
	if ok and exists(old) and ours(old) then
		A.obj, A.stage, A.check_t = old, "ready", clock()
		vise.log("superman anchor: the player already hangs on one: taking it over")
		return
	end
	if A.obj and exists(A.obj) then
		place(pos) turn(rot)
		pin() A.stage = "pinned"
		return
	end
	A.obj, A.stage, A.tries, A.pin_fails, A.next_spawn = nil, "none", 0, 0, 0
	step()
end
function Anchor.free(ped)
	local ok, old = call("ENTITY::GET_ENTITY_ATTACHED_TO", "h->h", ped)
	if not (ok and exists(old) and ours(old)) then return false end
	local _, seen = call("ENTITY::IS_ENTITY_VISIBLE", "h->b", ped)
	call("ENTITY::DETACH_ENTITY", "h,b,b->", ped, true, true)
	drop(old)
	call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", ped, true, true, false)
	call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ped, false)
	call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", ped, true)
	local _, x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
	for _, name in MODELS do
		local h = x and find({x, y, z}, 3, vise.mm3_64(name))
		if h and h ~= old then drop(h) end
	end
	vise.log("superman anchor: he was left hanging on one: let go, he was visible: " .. tostring(seen))
	return true
end
function Anchor.ready()
	step()
	return A.stage == "ready"
end
function Anchor.failed() return A.failed end
function Anchor.object() return A.obj end
function Anchor.move(pos, pitch, yaw, roll)
	A.pos, A.rot = pos, {pitch, yaw, roll or 0}
	local ready = Anchor.ready()
	if A.obj and (A.stage == "pinned" or ready) then place(pos) turn(A.rot) end
	return ready
end
function Anchor.holding()
	step()
	return A.obj ~= nil and (A.stage == "pinned" or A.stage == "ready")
end
function Anchor.park(ped)
	call("ENTITY::DETACH_ENTITY", "h,b,b->", ped, true, true)
	A.ped, A.stage, A.rot = nil, "idle", nil
end
function Anchor.stop(ped, velocity)
	if A.obj then Anchor.park(ped) end
	A.ped, A.stage, A.rot = nil, "idle", nil
	if velocity then call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", ped, velocity[1], velocity[2], velocity[3]) end
end
function Anchor.prepare(pos)
	if not pos or A.failed or A.stage ~= "idle" or #A.asked > 0 or A.obj and exists(A.obj) then return end
	A.obj, A.pos, A.tries = nil, pos, 0
	request(clock())
	A.stage = "idle"
end
function Anchor.cleanup()
	if A.obj then
		if A.ped then call("ENTITY::DETACH_ENTITY", "h,b,b->", A.ped, true, true) end
		drop(A.obj)
		A.obj = nil
	end
	sweep(clock(), false)
	retry_leftover()
	A.asked, A.leftover = {}, {}
	fresh()
end
return Anchor
