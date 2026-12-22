--!nocheck
local D = {}
D.NAME, D.VERSION, D.AUTHOR = "SUPERMAN", "v1", "DannyMZ"
D.PUBLIC = true
D.ROWS = 12
D.HEAT = {"Burn", "Slice", "Blast", "Auto-aim heads"}
D.BINDS = {
	{"menu", "Open this menu"}, {"powers", "Powers on / off"},
	{"punch", "Punch / throw"}, {"grab", "Grab / let go"}, {"lock", "Lock on (person or car)"},
	{"heat", "Heat vision (hold)"}, {"heat_next", "Laser type: burn, slice, blast"}, {"eyes", "Glowing eyes"}, {"dive", "Smash / launch (hold) / dive"},
	{"fly", "Take off / drop (double tap)"}, {"up", "Fly up"}, {"down", "Fly down"}, {"fast", "Fast, again: hyper speed"},
	{"freelook", "Freelook (toggle)"}, {"w", "Forward"}, {"s", "Back"}, {"a", "Left"}, {"d", "Right"},
}
D.PAGES = {
	{id = "home", title = "MAIN MENU", rows = {
		{"powers", "Powers", "toggle", about = "Turn Superman on or off."},
		{"p_abil", "Abilities", "page", about = "Open the ability preferences."},
		{"p_flight", "Flight", "page", about = "Open the flight preferences."},
		{"p_combat", "Combat", "page", about = "Open the combat preferences."},
		{"p_heat", "Heat vision", "page", about = "Open the laser preferences."},
		{"p_screen", "Camera, screen and sound", "page", about = "Field of view, crosshair and volume."},
		{"p_keys", "Keys", "page", about = "See and change every key."},
	}},
	{id = "p_abil", title = "ABILITIES", rows = {
		{"invincible", "Invincible", "toggle", about = "Nothing hurts him"},
		{"destruction", "Destruction", "toggle", about = "His hits and landings cause explosions"},
	}},
	{id = "p_flight", title = "FLIGHT", rows = {
		{"speed", "Levitating speed", "num", min = 10, max = 60, step = 5, about = "Metres a second"},
		{"fast_speed", "Fast speed", "num", min = 40, max = 200, step = 5, about = "Metres a second, after one press of Shift"},
		{"hyper_speed", "Hyper speed", "num", min = 100, max = 500, step = 20, about = "Metres a second, after two presses of Shift"},
		{"up_speed", "Climb speed", "num", min = 5, max = 60, step = 1, about = "Metres a second, straight up or down"},
		{"solid", "Walls stop him", "toggle", about = "Off: he flies through buildings"},
	}},
	{id = "p_combat", title = "COMBAT", rows = {
		{"punch_force", "Punch force on people", "num", min = 20, max = 600, step = 10, about = "How far a punch throws somebody"},
		{"car_force", "Punch force on cars", "num", min = 100, max = 3000, step = 50, about = "How far a punch throws a car"},
		{"throw_speed", "Throw speed", "num", min = 20, max = 200, step = 5, about = "Metres a second"},
	}},
	{id = "p_heat", title = "HEAT VISION", rows = {
		{"heat_mode", "Mode", "choice", options = D.HEAT, about = "What the laser does to people"},
	}},
	{id = "p_screen", title = "CAMERA, SCREEN AND SOUND", rows = {
		{"fov", "Field of view", "num", min = 50, max = 100, step = 1, about = "Degrees, while the powers are on (60 is normal)"},
		{"crosshair", "Crosshair", "toggle", about = "Shows where he aims and who is targeted"},
		{"hud", "Speed display", "toggle", about = "Flight mode and speed, top left"},
		{"volume", "Volume", "num", min = 0, max = 100, step = 5, about = "Of the mod's own sounds, in percent"},
	}},
	{id = "p_keys", title = "KEYS", rows = {}},
}
local place = {}
for i, p in ipairs(D.PAGES) do place[p.id] = i end
for _, p in ipairs(D.PAGES) do for _, r in ipairs(p.rows) do if r[3] == "page" then r.page = place[r[1]] end end end
local keys = D.PAGES[place.p_keys].rows
for _, b in ipairs(D.BINDS) do table.insert(keys, {"key_" .. b[1], b[2], "key", key = b[1]}) end
table.insert(keys, {"keys_only", "Play without mouse buttons", "act", about = "Punch and throw T, grab Y, lock on 0"})
table.insert(keys, {"reset_keys", "Reset all keys", "act", about = "Back to the keys the mod came with"})
local NAMES = {[1] = "Left click", [2] = "Right click", [4] = "Middle click", [5] = "Mouse side 1", [6] = "Mouse side 2", [8] = "Backspace", [9] = "Tab", [13] = "Enter", [16] = "Shift", [17] = "Ctrl", [18] = "Alt",
	[20] = "Caps Lock", [32] = "Space", [33] = "Page Up", [34] = "Page Down", [35] = "End", [36] = "Home", [37] = "Left",
	[38] = "Up", [39] = "Right", [40] = "Down", [45] = "Insert", [46] = "Delete", [186] = ";", [187] = "=", [188] = ",",
	[189] = "-", [190] = ".", [191] = "/", [192] = "`", [219] = "[", [220] = "\\", [221] = "]", [222] = "'",
	[160] = "Left Shift", [161] = "Right Shift", [162] = "Left Ctrl", [163] = "Right Ctrl", [164] = "Left Alt",
	[165] = "Right Alt"}
function D.key_name(vk)
	if NAMES[vk] then return NAMES[vk] end
	if (vk >= 48 and vk <= 57) or (vk >= 65 and vk <= 90) then return string.char(vk) end
	if vk >= 112 and vk <= 123 then return "F" .. string.format("%d", vk - 111) end
	if vk >= 96 and vk <= 105 then return "Num " .. string.format("%d", vk - 96) end
	return string.format("key %d", vk)
end
return D
