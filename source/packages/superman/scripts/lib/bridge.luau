--!nocheck
local Bridge = {}
local NAMES = {"sm_flags", "sm_tx", "sm_ty", "sm_tz", "sm_spd", "sm_val", "sm_ev", "sm_ex", "sm_ey", "sm_ez", "sm_er", "sm_ed",
	"sm_laser", "sm_ver", "sm_menu", "sm_mtop", "sm_mkey", "sm_pick", "sm_pad", "sm_key", "sm_fov", "sm_cam", "sm_dial",
	"sm_gore", "sm_cut", "sm_cutn", "sm_cutr", "sm_sea", "sm_lng", "sm_beam", "sm_tgt", "sm_shell", "sm_hp", "sm_hpb", "sm_e1", "sm_e2", "sm_e3", "sm_e4", "sm_c1", "sm_c2", "sm_c3", "sm_c4",
	"sm_ok", "sm_cn", "sm_cv", "sm_ck", "sm_gn", "sm_gv", "sm_gk", "sm_vw",
	}
for i = 1, 12 do table.insert(NAMES, "sm_m" .. i) end
Bridge.VERSION = 2
Bridge.POWERS, Bridge.FLYING, Bridge.HEAT, Bridge.EYES, Bridge.CHARGE, Bridge.HUD,
	Bridge.BIG, Bridge.AIM, Bridge.HAND, Bridge.LOCK = 1, 2, 4, 8, 64, 128, 256, 512, 1024, 2048
Bridge.HAIR, Bridge.LOOK = 65536, 131072
Bridge.FREE = 262144
Bridge.CHEST, Bridge.LEFT = 524288, 1048576
Bridge.WAKE = 2097152
Bridge.RAY = 4194304
Bridge.FREELOOK = 268435456
Bridge.CARRY = 1073741824
Bridge.CUT = 536870912
Bridge.BLAST = 8388608
Bridge.HELD = 134217728
Bridge.COPS = 67108864
Bridge.ARMY = 33554432
Bridge.MODES = {ground = 0, hover = 1, fly = 2, fast = 3, hyper = 4, dive = 5}
Bridge.RING, Bridge.FLASH, Bridge.BOOM, Bridge.COLUMN, Bridge.NIB, Bridge.NIB_LOOP = 1, 2, 3, 4, 5, 6
local H = {}
local function h32(name)
	local v = H[name]
	if not v then
		v = vise.joaat(name)
		if v >= 2147483648 then v -= 4294967296 end
		H[name] = v
	end
	return v
end
Bridge.h32 = h32
local registered = false
local function register()
	if registered then return end
	registered = true
	pcall(vise.native.call, "DECORATOR::_DECOR_RELEASE_REGISTER_LOCK", "->")
	for _, n in ipairs(NAMES) do
		pcall(vise.native.call, "DECORATOR::DECOR_REGISTER", "i32,i32->", h32(n), 3)
	end
	pcall(vise.native.call, "DECORATOR::DECOR_REGISTER_LOCK", "->")
end
local last, last_ped = {}, nil
local function set(ped, name, v)
	if ped ~= last_ped then last, last_ped = {}, ped end
	v = math.floor(v + 0.5)
	if v > 2147483647 then v = 2147483647 elseif v < -2147483648 then v = -2147483648 end
	if last[name] == v then return end
	if pcall(vise.native.call, "DECORATOR::DECOR_SET_INT", "h,i32,i32->b", ped, h32(name), v) then last[name] = v end
end
local queue, ev_n = {}, 0
function Bridge.event(kind, p, r, c, d)
	if #queue >= 16 then return false end
	local way = 0
	if d then
		way = 1 + math.floor(math.deg(math.atan2(d[2], d[1])) % 360) + 1000 * math.floor(90.5 + math.deg(math.asin(math.clamp(d[3], -1, 1))))
	end
	table.insert(queue, {kind = kind, p = p, r = r or 0, c = c or 0, d = way})
	return true
end
function Bridge.publish(ped, st)
	register()
	local mode = Bridge.MODES[st.mode] or 0
	set(ped, "sm_flags", st.flags + mode * 4096)
	if st.target then
		set(ped, "sm_tx", st.target[1] * 100) set(ped, "sm_ty", st.target[2] * 100) set(ped, "sm_tz", st.target[3] * 100)
	end
	for name, e in pairs({sm_e = st.who or false, sm_c = st.caller or false}) do
		local who = type(e) == "string" and #e == 16 and buffer.fromstring(e)
		for i = 1, 4 do set(ped, name .. i, who and buffer.readi32(who, i * 4 - 4) or 0) end
	end
	set(ped, "sm_spd", st.kmh or 0)
	set(ped, "sm_val", (st.val or 0) * 1000)
	set(ped, "sm_laser", st.laser or 1)
	set(ped, "sm_dial", st.dial or 0)
	set(ped, "sm_hpb", st.hp_at or 0)
	set(ped, "sm_hp", st.hp or 0)
	set(ped, "sm_cam", st.cam or 0)
	set(ped, "sm_fov", st.fov or 0)
	local e = table.remove(queue, 1)
	if e then
		ev_n = (ev_n + 1) % 65536
		set(ped, "sm_ex", e.p[1] * 100) set(ped, "sm_ey", e.p[2] * 100) set(ped, "sm_ez", e.p[3] * 100)
		set(ped, "sm_er", math.floor(e.r * 100 + 0.5) + e.c * 1000000) set(ped, "sm_ed", e.d)
		set(ped, "sm_ev", ev_n * 256 + e.kind)
	end
end
function Bridge.menu(ped, st, key, pick, pad)
	register()
	Bridge.beat = ((Bridge.beat or 0) + 1) % 1000000
	set(ped, "sm_ver", Bridge.VERSION + Bridge.beat // 5 * 100)
	set(ped, "sm_mkey", key) set(ped, "sm_pick", pick) set(ped, "sm_pad", pad) set(ped, "sm_mtop", st.top)
	if st.head % 2 == 1 then for i, v in ipairs(st.vals) do set(ped, "sm_m" .. i, v) end end
	set(ped, "sm_menu", st.head)
end
function Bridge.menu_key(ped)
	local ok, v = pcall(vise.native.call, "DECORATOR::DECOR_GET_INT", "h,i32->i32", ped, h32("sm_key"))
	return ok and tonumber(v) or 0
end
function Bridge.clear(ped)
	if not ped then return end
	last = {}
	pcall(vise.native.call, "DECORATOR::DECOR_SET_INT", "h,i32,i32->b", ped, h32("sm_flags"), 0)
end
function Bridge.ran(ped)
	local ok, v = pcall(vise.native.call, "DECORATOR::DECOR_GET_INT", "h,i32->i32", ped, h32("sm_mkey"))
	return ok and type(v) == "number" and v ~= 0
end
function Bridge.was_flying(ped)
	local ok, v = pcall(vise.native.call, "DECORATOR::DECOR_GET_INT", "h,i32->i32", ped, h32("sm_flags"))
	return ok and type(v) == "number" and (v // Bridge.FLYING) % 2 == 1
end
return Bridge
