--!nocheck
local okD, Def = pcall(require, "@/menudef")
if not okD then Def = require("superman_menudef") end
local G = {ok = false}
local H = {}
for _, n in ipairs({"sm_ok", "sm_cn", "sm_cv", "sm_ck", "sm_gn", "sm_gv", "sm_gk"}) do
	local v = vise.joaat(n)
	H[n] = v >= 2147483648 and v - 4294967296 or v
end
local function get(ped, name)
	local ok, v = pcall(vise.native.call, "DECORATOR::DECOR_GET_INT", "h,i32->i32", ped, H[name])
	return ok and tonumber(v) or 0
end
local function set(ped, name, v) pcall(vise.native.call, "DECORATOR::DECOR_SET_INT", "h,i32,i32->b", ped, H[name], v) end
local SAVED = {}
for _, p in ipairs(Def.PAGES) do
	for _, r in ipairs(p.rows) do if r[3] ~= "page" and r[3] ~= "act" and r[1] ~= "powers" then table.insert(SAVED, r) end end
end
local function clean(row, v)
	local kind = row[3]
	if kind == "toggle" then return v ~= 0 end
	if kind == "num" then return math.clamp(v, row.min, row.max) end
	if kind == "choice" then return row.options[v] and v end
	return v >= 1 and v <= 254 and v ~= 3 and v
end
local function int(v) if v == true then return 1 elseif not v then return 0 end return v end
local ped, known, ready, heard, count, sent = nil, {}, false, 0, 0, nil
local function settings(h, hook)
	if h ~= ped then
		ped, known, ready, sent = h, {}, false, nil
		heard, count = get(h, "sm_cn"), get(h, "sm_gk") // 256
		set(h, "sm_ck", -1)
		return
	end
	local c = get(h, "sm_cn")
	if c ~= heard then
		heard = c
		local i = c % 256 + 1
		local row = SAVED[i]
		if i == 256 then ready = true
		elseif row then
			local v = clean(row, get(h, "sm_cv"))
			if v ~= nil and v ~= false or row[3] == "toggle" then
				hook.set(row[1], v)
				known[i] = int(v)
			end
		end
		set(h, "sm_ck", c)
	end
	if not ready or sent and get(h, "sm_gk") ~= sent then return end
	for i, row in ipairs(SAVED) do
		local v = int(hook.get(row[1]))
		if v ~= known[i] then
			count = count % 4000000 + 1
			known[i], sent = v, count * 256 + i - 1
			set(h, "sm_gv", v) set(h, "sm_gn", sent)
			return
		end
	end
end
local seen, still = nil, 9
function G.tick(h, dt, hook)
	local v = get(h, "sm_ok")
	still += dt
	if v ~= seen then
		seen = v
		if v > 0 and v // 65536 == (v % 65536 * 40503 + 12289) // 8 % 32768 then still = 0 end
	end
	G.ok = still < 1.5
	if G.ok then settings(h, hook) end
	return G.ok
end
return G
