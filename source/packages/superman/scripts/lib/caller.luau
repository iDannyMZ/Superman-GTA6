--!nocheck
local Caller = {who = nil}
local DICT = "ambient@iteminteraction@cellphone@rh@voicecallurgent"
local PHONES = {"prop_am_smartphone_01a", "prop_am_smartphone_03a", "prop_am_smartphone_05a"}
local LINES = {0xA9B10BFB, 0xE63BC4A4, 0xB97E0BC9, 0xC30D247C, 0x1487A022}
local OUT, AWAY, EVERY = 1.6, 1.3, 2.5
local ATTACH = "h,h,i32,v3,v3,b,b,b,b,i32->"
local o, speech, C
local dropped = {}
function Caller.setup(fns)
	o = fns
	speech = o.careful("AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE", "h,buf->b")
end
local function act(clip, opts)
	opts.auto_request, opts.upper_body = true, true
	local ok, r, why = pcall(vise.anim.play, Caller.who, DICT, clip, opts)
end
local function delete(h)
	if not o.exists(h) then return end
	o.nat("ENTITY::DETACH_ENTITY", "h,b,b->", h, false, false)
	o.nat("OBJECT::DELETE_OBJECT", "buf->", buffer.fromstring(h))
end
local function phone(now)
	local at = o.coords(Caller.who)
	if not at then return end
	if not C.model then
		local name = PHONES[math.random(#PHONES)]
		C.model, C.at = vise.mm3_64(name), {at[1], at[2], at[3] - 0.5}
		o.nat("VISE::_CREATE_OBJECT", "u64,v3,b->i32", C.model, C.at[1], C.at[2], C.at[3], false)
		return
	end
	local h = o.nat("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "v3,f32,u64,u64,b->h", C.at[1], C.at[2], C.at[3], 2.5, C.model, 0, false)
	if type(h) ~= "string" or not o.exists(h) or o.nat("ENTITY::IS_ENTITY_ATTACHED", "h->b", h) == true then return end
	C.phone = h
	local i = o.nat("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,i32->i32", Caller.who, o.h32("PH_R_Hand"))
	if not i or i <= 0 then C.phone = nil C.no_phone = true return delete(h) end
	o.nat("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", h, false, false, false)
	o.nat("ENTITY::ATTACH_ENTITY_TO_ENTITY", ATTACH, h, Caller.who, i, 0, 0, 0, 0, 0, 0, false, false, false, false, 2)
end
local function speak()
	for _ = 1, #LINES do
		C.line = C.line % #LINES + 1
		local b = buffer.create(128)
		buffer.writeu32(b, 0x10, LINES[C.line])
		if speech(Caller.who, b) == true then return true end
	end
	return false
end
function Caller.start(e, now)
	Caller.stop()
	Caller.who, C = e, {t0 = now, line = 0, next = now + OUT}
	act("pullout", {blend_in = 0.25, hold_last_frame = true})
end
function Caller.tick(now)
	for i = #dropped, 1, -1 do if now >= dropped[i].t then delete(dropped[i].h) table.remove(dropped, i) end end
	if not Caller.who then return end
	if not C.phone and not C.no_phone and now - C.t0 > 0.4 and now - C.t0 < 4 then phone(now) end
	if not C.looped and now - C.t0 >= OUT then C.looped = true act("base", {blend_in = 0.2, loop = true}) end
	if now >= C.next then
		local said = speak()
		C.next = now + (said and EVERY or 0.6)
		if said and not C.said then C.said = true vise.log(string.format("superman: the caller says line %08X", LINES[C.line])) end
	end
end
function Caller.stop(calm)
	local e, c = Caller.who, C
	if not e then return end
	if o.exists(e) then
		if calm then act("putaway", {blend_in = 0.2}) else pcall(vise.anim.stop, e, DICT, c.looped and "base" or "pullout", 0.2) end
	end
	if c.phone then
		if calm then table.insert(dropped, {h = c.phone, t = calm + AWAY}) else delete(c.phone) end
	end
	Caller.who, C = nil, nil
end
function Caller.clear()
	Caller.stop()
	for _, d in ipairs(dropped) do delete(d.h) end
	dropped = {}
end
return Caller
