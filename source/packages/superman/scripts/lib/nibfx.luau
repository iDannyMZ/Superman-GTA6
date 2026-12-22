--!nocheck
local Bridge = require("@/bridge")
local NibFx = {}
NibFx.fx = nil
NibFx.NAMES = {
	"sonic_boom", "shockwave", "ground_break", "rock_explode",
	"eyes_smoke"}
local NUMBER = {}
for i, n in ipairs(NibFx.NAMES) do NUMBER[n] = i end
local ON_HIM = {
	eyes_smoke = true}
local SHOCK = {"anm_csc_ysr", "anm_csc_ysr_dbb_exp_shockwave"}
local GAME = {
	sonic_boom = {{SHOCK[1], SHOCK[2], 1.0}},
	shockwave = {{SHOCK[1], SHOCK[2], 1.0}},
	ground_break = {{"exp_core", "mtl_exp_concrete", 2.5}, {"core", "col_bang_stone_lrg", 1.5}},
	rock_explode = {{"ent_core", "ent_brk_rock", 2.0}, {"exp_core", "mtl_exp_dirt", 3.0}},
}
local LOOPED = {
	laser_haze = {"ent_core_amb", "ent_amb_heathaze", 1.0}, laser_hit_haze = {"ent_core_amb", "ent_amb_heathaze", 1.0},
}
local GAME_ONLY = {ground_break = true, rock_explode = true}
function NibFx.play(name, place, scale, dir)
	local n, game = NUMBER[name], GAME[name]
	if not place or not (n or game) then return false end
	scale = scale or 1
	if n and not GAME_ONLY[name] then Bridge.event(Bridge.NIB, place, scale, n, dir) end
	if NibFx.fx then for _, g in ipairs(game or {}) do NibFx.fx.once(g[1], g[2], place, g[3] * scale, dir) end end
	return true
end
local kept, used = {}, {}
function NibFx.keep(id, name, place, scale, dir)
	local k = kept[id]
	if k and k.name ~= name then
		if k.slot then Bridge.event(Bridge.NIB_LOOP, k.p, 0, k.slot * 64) used[k.slot] = nil end
		if NibFx.fx then NibFx.fx.keep("nib_" .. id, nil) end
		kept[id], k = nil, nil
	end
	if not name or not place then return end
	scale = scale or 1
	if not k then
		k = {name = name, p = place, t = -9}
		if NUMBER[name] then
			for i = 1, 31 do if not used[i] then k.slot = i used[i] = true break end end
		end
		kept[id] = k
	end
	local g = LOOPED[name]
	if g and NibFx.fx then NibFx.fx.keep("nib_" .. id, g[1], g[2], place, g[3] * scale, dir, 0.4) end
	if not k.slot then return end
	local ok, ms = pcall(vise.native.call, "MISC::GET_GAME_TIMER", "->i32")
	local t = (ok and ms or 0) / 1000
	local moved = not ON_HIM[name] and math.abs(place[1] - k.p[1]) + math.abs(place[2] - k.p[2]) + math.abs(place[3] - k.p[3]) > 0.3
	if t - k.t < (moved and 0.1 or 0.5) then return end
	if Bridge.event(Bridge.NIB_LOOP, place, scale, NUMBER[name] + k.slot * 64, dir) then k.t, k.p = t, place end
end
function NibFx.stop_all() for id in pairs(kept) do NibFx.keep(id, nil) end end
return NibFx
