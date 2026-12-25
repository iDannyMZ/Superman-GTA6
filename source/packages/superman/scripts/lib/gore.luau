local Gore = {}
local function add(a, b) return {a[1] + b[1], a[2] + b[2], a[3] + b[3]} end
local function mul(a, k) return {a[1] * k, a[2] * k, a[3] * k} end
local function dist(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2) end
local VERSION, HIPS, ANSWERED = 1, 0x4800, 0x1000000
local SPLIT = 0x2000000
local PARTS = {
	lhand = {0x8, "SKEL_L_Hand", "SKEL_L_Forearm"}, lelbow = {0x10, "SKEL_L_Forearm", "SKEL_L_Forearm"}, larm = {0x20, "SKEL_L_UpperArm", "SKEL_L_Forearm"},
	rhand = {0x40, "SKEL_R_Hand", "SKEL_R_Forearm"}, relbow = {0x80, "SKEL_R_Forearm", "SKEL_R_Forearm"}, rarm = {0x100, "SKEL_R_UpperArm", "SKEL_R_Forearm"},
	lfoot = {0x200, "SKEL_L_Foot", "SKEL_L_Calf"}, lknee = {0x400, "SKEL_L_Calf", "SKEL_L_Calf"}, lleg = {0x800, "SKEL_L_Thigh", "SKEL_L_Calf"},
	rfoot = {0x1000, "SKEL_R_Foot", "SKEL_R_Calf"}, rknee = {0x2000, "SKEL_R_Calf", "SKEL_R_Calf"}, rleg = {0x4000, "SKEL_R_Thigh", "SKEL_R_Calf"},
	half = {SPLIT, "SKEL_Spine0"},
	all = {0x4920},
}
local COARSE = {larm = "SKEL_L_Forearm", rarm = "SKEL_R_Forearm", lleg = "SKEL_L_Calf", rleg = "SKEL_R_Calf"}
local ABOVE = {lhand = {"lelbow", "larm"}, lelbow = {"larm"}, rhand = {"relbow", "rarm"}, relbow = {"rarm"},
	lfoot = {"lknee", "lleg", "half"}, lknee = {"lleg", "half"}, lleg = {"half"}, rfoot = {"rknee", "rleg", "half"}, rknee = {"rleg", "half"}, rleg = {"half"}}
local TRUNK = {"SKEL_Pelvis", "SKEL_Spine0", "SKEL_Spine1", "SKEL_Spine2", "SKEL_Spine3"}
function Gore.setup(o)
	local nat, exists, is_ped, kill, tag_at, head_at = o.nat, o.exists, o.is_ped, o.kill, o.tag_at, o.head_at
	local HEAD_GUNS = {0x33B3A657, 0x163B0DF6, 0x750A50D2, 0xB6579B91}
	local SHOTGUN = 0xE33BF980
	local explode = o.careful("PED::EXPLODE_PED_HEAD", "h,u32->")
	local shell = o.careful("MISC::SHOOT_SINGLE_BULLET_BETWEEN_COORDS", "v3,v3,i32,b,u32,h,b,f32,b->")
	local real_gun = o.careful("WEAPON::IS_WEAPON_VALID", "u32->b")
	local cut = {}
	local taken = {}
	local function gone(c, part)
		if c[part] then return true end
		for _, up in ipairs(ABOVE[part] or {}) do if c[up] then return true end end
		return false
	end
	local tried, trying = {}, {}
	local function may(kind, ms)
		local key = "probe " .. kind
		if tried[kind] == nil then tried[kind] = vise.storage.get(key) end
		if tried[kind] == "trying" then return false end
		if tried[kind] ~= "ok" then
			tried[kind] = "ok"
			trying[key] = true
			vise.storage.set(key, "trying")
			vise.timer.after(ms, function() trying[key] = nil vise.storage.set(key, "ok") end)
		end
		return true
	end
	function Gore.stop() for key in pairs(trying) do vise.storage.set(key, "ok") end end
	local function get(e, name)
		local ok, v = pcall(vise.native.call, "DECORATOR::DECOR_GET_INT", "h,i32->i32", e, o.h32(name))
		return ok and tonumber(v) or 0
	end
	local function set(e, name, v) return pcall(vise.native.call, "DECORATOR::DECOR_SET_INT", "h,i32,i32->b", e, o.h32(name), v) and get(e, name) == v end
	function Gore.ready()
		local me = o.me()
		return me ~= nil and get(me, "sm_gore") == VERSION
	end
	function Gore.halved(e)
		local off = get(e, "sm_cutr")
		return bit32.band(off, SPLIT + 1) ~= 0 or bit32.band(off, HIPS) == HIPS
	end
	local function ask(e, part, c)
		if not Gore.ready() then return false end
		local me = o.me()
		local bits = PARTS[part][1]
		if part == "half" and not may("gore half", 5000) then bits = HIPS end
		if part ~= "half" and not may("gore limb", 2000) then return false end
		if not set(e, "sm_cutr", 0) or not set(e, "sm_cut", bits == SPLIT and bits or bit32.bor(get(e, "sm_cut"), bits)) then return false end
		if bits ~= SPLIT then kill(e) end
		set(me, "sm_cutn", (get(me, "sm_cutn") + 1) % 1000000)
		c.wait = part == "half"
		local function look(left)
			if not exists(e) then c.wait = nil return end
			local got = get(e, "sm_cutr")
			if got < ANSWERED and left > 0 then vise.timer.after(100, function() look(left - 1) end) return end
			local off = bit32.band(got, part == "half" and HIPS or bits) ~= 0
			vise.log(string.format("superman: %s asked, answer %07X", part, got))
			c.wait = nil
			if not off then
				kill(e)
				vise.timer.after(1500, function() c[part] = nil end)
			end
		end
		look(part == "half" and 60 or 30)
		return true
	end
	local function shells(e, part, dir)
		local tag = o.bone_tag(PARTS[part][3])
		local function shot(left)
			local p = exists(e) and tag_at(e, tag)
			if not p then return end
			local a, b = add(p, mul(dir, -0.5)), add(p, mul(dir, 0.3))
			shell(a[1], a[2], a[3], b[1], b[2], b[3], 1000, true, SHOTGUN, o.me(), false, -1.0, false)
			if left > 1 then vise.timer.after(60, function() shot(left - 1) end) end
		end
		shot(3)
	end
	function Gore.sever(e, part, dir)
		if e == o.me() or not exists(e) or not is_ped(e) or nat("PED::IS_PED_HUMAN", "h->b", e) ~= true then return false end
		local c = cut[e]
		if not c or o.now() > c.till then c = {till = o.now() + 12} end
		if c.wait or gone(c, part) then return true, true end
		if part == "head" and bit32.band(get(e, "sm_cutr"), 1) ~= 0 then return true, true end
		if part == "head" or not ask(e, part, c) then
			local gun
			for _, g in ipairs(part == "head" and HEAD_GUNS or PARTS[part][3] and {SHOTGUN} or {}) do if not gun and real_gun(g) == true then gun = g end end
			if not gun or not may("sever", 1000) then return false end
			vise.log(string.format("superman: sever %s with 0x%08X", part, gun))
			if part == "head" then
				explode(e, gun)
				taken[e] = taken[e] or {}
				taken[e].head = gun
			else shells(e, part, dir) end
			if o.failed["PED::EXPLODE_PED_HEAD"] or o.failed["MISC::SHOOT_SINGLE_BULLET_BETWEEN_COORDS"] then return false end
			vise.timer.after(300, function() if exists(e) then kill(e) end end)
		elseif part ~= "half" then
			taken[e] = taken[e] or {}
			taken[e][part] = true
		end
		cut[e] = c
		c[part] = true
		return true
	end
	function Gore.again(e, later)
		local c = taken[e]
		if not c or Gore.halved(e) then return end
		if later then c.late = true vise.timer.after(450, function() if exists(e) then Gore.again(e) end c.late = nil end) return end
		for part, gun in pairs(c) do if part == "late" then continue end if part == "head" then explode(e, gun) else ask(e, part, {}) end end
		if c.head and not c.late then
			c.late = true
			local function pop(left)
				if exists(e) then explode(e, c.head) end
				if left > 0 and exists(e) then vise.timer.after(700, function() pop(left - 1) end) else c.late = nil end
			end
			vise.timer.after(450, function() pop(2) end)
		end
	end
	function Gore.part_at(e, p, whole)
		local at = head_at(e)
		local part, best = "head", at and dist(at, p) or math.huge
		local function near(name, bone)
			local q = tag_at(e, o.bone_tag(bone))
			local d = q and dist(q, p) or math.huge
			if d < best then part, best = name, d end
		end
		if not Gore.ready() then
			for name, bone in pairs(COARSE) do near(name, bone) end
			return part, best
		end
		near("head", "SKEL_Neck0")
		for name, v in pairs(PARTS) do if name ~= "half" and v[2] then near(name, v[2]) end end
		if not whole then for _, bone in ipairs(TRUNK) do near("half", bone) end end
		return part, best
	end
end
return Gore
