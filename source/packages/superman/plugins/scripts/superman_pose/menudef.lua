--!nocheck
local D = {}
D.NAME, D.VERSION, D.AUTHOR = "SuperGTA", "v1.2.1", "DannyMZ"
D.PUBLIC = true
D.ROWS = 12
D.UNITS, D.SPEED = {"mph", "km/h"}, {2.23694, 3.6}
D.SUPER = 10000
D.LANGS = {"Automatic", "English", "Spanish", "Portuguese", "French", "German", "Italian", "Polish", "Russian", "Turkish", "Japanese", "Korean",
	"Chinese (Simplified)", "Chinese (Traditional)"}
function D.T(s) return s end
D.HEAT = {"Burn", "Slice", "Blast", "Auto-aim heads", "Burn + slice"}
D.WHO = {"People and vehicles", "People", "Vehicles"}
D.NEAREST = {"Crosshair and distance", "Crosshair", "Distance"}
D.HAIR = {"By target", "Red", "Yellow", "Blue", "White"}
D.AUTO = {"Off", "People", "Vehicles", "People and vehicles"}
D.VEHICLE = {"Grab the driver", "Rip the driver out", "Carry the driver gently", "Rip out and get in", "Get in"}
D.FLY = {"Both fists ahead", "One fist ahead", "Arms back", "Hands behind the back"}
D.BINDS = {
	{"menu", "Open this menu"}, {"powers", "Powers on / off"},
	{"fly", "Take off (2 taps), launch (hold)"}, {"up", "Fly up"}, {"down", "Fly down"}, {"fast", "Fast (again: faster)"},
	{"punch", "Punch / throw"}, {"grab", "Grab / let go"}, {"lock", "Lock on / let go"},
	{"heat", "Heat vision (hold)"}, {"heat_next", "Next laser type"},
	{"eyes", "Glowing eyes"},
	{"vehicle", "Car: driver out / get in"},
	{"freelook", "Look around freely"}, {"w", "Forward"}, {"s", "Back"}, {"a", "Left"}, {"d", "Right"},
}
D.PAD = {
	{"LB", "lb", "LB", ps = "L1", keys = {9}}, {"RB", "rb", "RB", ps = "R1", keys = {81, 6}},
	{"LT", "lt", "LT", ps = "L2", keys = {2}, axis = true}, {"RT", "rt", "RT", ps = "R2", keys = {1}, axis = true},
	{"A", "a", "A", ps = "Cross", keys = {16, 13}}, {"B", "b", "B", ps = "Circle", keys = {82, 8}},
	{"X", "x", "X", ps = "Square", keys = {32, 88}}, {"Y", "y", "Y", ps = "Triangle", keys = {70}},
	{"LS", "ls", "LS", ps = "L3", keys = {17}}, {"RS", "rs", "RS", ps = "R3", keys = {67, 4}},
	{"DPAD_UP", "up", "D-pad up", keys = {38}}, {"DPAD_DOWN", "down", "D-pad down", keys = {40}},
	{"DPAD_LEFT", "left", "D-pad left", keys = {37}}, {"DPAD_RIGHT", "right", "D-pad right", keys = {39, 69}},
	{"BACK", "back", "View", ps = "Share / Create", keys = {86}},
	{"TOUCHPAD", "touchpad", "Touchpad", keys = {}},
	{"START", "start", "Menu", ps = "Options", keys = {}},
	{"GUIDE", "guide", "Guide", ps = "PS", keys = {}},
}
D.PAD_PLAYSTATION = 2 ^ #D.PAD
D.PAD_CONNECTED = 2 * D.PAD_PLAYSTATION
D.MENU_KEY_RANGE = 1024
D.PADS = {
	{"menu", "Open this menu", 43}, {"powers", "Powers on / off", 0},
	{"fly", "Take off / land", 33}, {"up", "Fly up", 4}, {"down", "Fly down", 3}, {"fast", "Fast (again: faster)", 41},
	{"dive", "Launch (hold)", 37}, {"punch", "Punch / throw", 39}, {"grab", "Grab / let go", 40}, {"lock", "Lock on / let go", 0},
	{"heat", "Heat vision (hold)", 36}, {"heat_next", "Next laser type", 0},
	{"eyes", "Glowing eyes", 0},
	{"vehicle", "Car: driver out / get in", 0}, {"freelook", "Look around freely", 0},
}
-- Keep the existing binding IDs for the original 15 buttons.
function D.pad_binding(button, modifier)
	if button < 16 and modifier < 16 then return modifier * 16 + button end
	return 256 + modifier * 32 + button
end
function D.pad_parts(v)
	if v < 256 then return v % 16, v // 16 end
	return (v - 256) % 32, (v - 256) // 32
end
function D.pad_ok(v)
	if type(v) ~= "number" or v < 0 or v >= D.MENU_KEY_RANGE or v % 1 ~= 0 then return false end
	if v == 0 then return true end
	local button, modifier = D.pad_parts(v)
	return D.PAD[button] ~= nil and (modifier == 0 or D.PAD[modifier] ~= nil)
		and button ~= modifier and v == D.pad_binding(button, modifier)
end
local function pad_label(i, ps)
	local b = D.PAD[i]
	return D.T(ps and b.ps or b[3])
end
function D.pad_name(v, ps)
	if not D.pad_ok(v) or v == 0 then return D.T("none") end
	local button, modifier = D.pad_parts(v)
	local s = pad_label(button, ps)
	return modifier == 0 and s or pad_label(modifier, ps) .. " + " .. s
end
D.PAGES = {
	{id = "home", title = "MAIN MENU", rows = {
		{"powers", "Powers", "toggle", about = "Turn this on to get superpowers. How to fly and fight is under Keys and Controller"},
		{"heat_mode", "Laser type", "choice", options = D.HEAT, about = "Burn: fire. Slice: cuts. Blast: explodes, hold 3 seconds for the big beam. Auto-aim: the nearest head"},
		{"p_abil", "Health and abilities", "page", about = "Invincible, Super HP, destruction and super speed"},
		{"p_flight", "Flight", "page", about = "How fast he flies, and whether walls stop him"},
		{"p_combat", "Combat", "page", about = "Lock-on, and how hard he punches and throws"},
		{"p_heat", "Laser", "page", about = "How far the beam reaches, in metres"},
		{"p_screen", "Camera, screen and sound", "page", about = "Field of view, crosshair, volume and the speed display"},
		{"p_keys", "Keys", "page", about = "See and change every key"},
		{"p_pad", "Controller", "page", about = "See and change every controller button"},
		{"language", "Language", "choice", options = D.LANGS, about = "Automatic: the language of this device"},
	}},
	{id = "p_abil", title = "HEALTH AND ABILITIES", rows = {
		{"invincible", "Invincible", "toggle", about = "Nothing hurts him. Turns Super HP off"},
		{"super_hp", "Super HP", "toggle", about = "10,000 health, but he can die. Heals slowly after 30 seconds without a hit. Turns Invincible off"},
		{"hp_bar", "HP bar", "toggle", about = "Shows how much health is left while Super HP is on"},
		{"hp_x", "HP bar: left / right", "num", min = 0, max = 100, step = 1, about = "0 is the left edge, 100 the right one"},
		{"hp_y", "HP bar: up / down", "num", min = 0, max = 100, step = 1, about = "0 is the top edge, 100 the bottom one"},
		{"destruction", "Destruction", "toggle", about = "Hits and landings cause explosions, the laser wrecks vehicles"},
		{"super_speed", "Super speed", "toggle", about = "On foot: tap the Fast key twice to run. A punch at somebody far away runs there"},
		{"run_speed", "Running speed", "num", min = 10, max = 60, step = 5, speed = true, about = "How fast he runs with super speed"},
	}},
	{id = "p_flight", title = "FLIGHT", rows = {
		{"speed", "Levitating speed", "num", min = 10, max = 60, step = 5, speed = true, about = "Slow flight, before the Fast key is pressed"},
		{"fast_speed", "Fast speed", "num", min = 40, max = 200, step = 5, speed = true, about = "After one press of the Fast key"},
		{"hyper_speed", "Hyper speed", "num", min = 100, max = 500, step = 20, speed = true, about = "After two presses of the Fast key. Three more: 1200 mph"},
		{"up_speed", "Climb speed", "num", min = 5, max = 60, step = 1, speed = true, about = "Straight up and down"},
		{"solid", "Walls stop him", "toggle", about = "Off: he flies through buildings"},
		{"fly_pose", "Fast flight pose", "choice", options = D.FLY, about = "How he holds himself in fast flight"},
	}},
	{id = "p_combat", title = "COMBAT", rows = {
		{"auto_lock", "Automatic lock-on", "choice", options = D.AUTO, about = "Locks on without a key press. The lock-on key lets go"},
		{"target_who", "Lock on to", "choice", options = D.WHO, about = "Who or what he can lock on to"},
		{"target_by", "Pick the closest to", "choice", options = D.NEAREST, about = "Closest to the crosshair, closest to him, or a mix of both"},
		{"punch_force", "Punch force: people", "num", min = 20, max = 600, step = 10, about = "How far a punch throws somebody"},
		{"car_force", "Punch force: cars", "num", min = 100, max = 3000, step = 50, about = "How far a punch throws a car"},
		{"throw_speed", "Throw speed", "num", min = 20, max = 200, step = 5, speed = true, about = "How fast people and cars leave his hands"},
		{"calls", "People call the police", "toggle", about = "Whoever sees him kill may phone the police. Off: only the police themselves notice"},
		{"army", "Military at 6 stars", "toggle", about = "A 7th star: tanks, helicopters, jets and soldiers join the police"},
		{"six_now", "Get 6 stars now", "act", about = "The whole police after you at once, and the military if it is on"},
		{"chatter", "Police chatter", "toggle", about = "The game's own police scanner, yours while the powers are on"},
		{"vehicle", "On a car with a driver", "choice", options = D.VEHICLE, about = "What the car key does. An empty car: he gets in"},
	}},
	{id = "p_heat", title = "LASER", rows = {
		{"laser_range", "Laser range", "num", min = 500, max = 10000, step = 500, about = "How far the beam reaches, in metres"},
	}},
	{id = "p_screen", title = "CAMERA, SCREEN AND SOUND", rows = {
		{"fov", "Field of view", "num", min = 50, max = 100, step = 1, about = "Higher shows more around him. The game's own is 50"},
		{"crosshair", "Crosshair", "toggle", about = "Shows where he aims. The marks on targets stay"},
		{"hair_color", "Crosshair colour", "choice", options = D.HAIR, about = "By target: red locked on, yellow aimed at, blue nobody there"},
		{"auto_menu", "Open menu at game start", "toggle", about = "This menu opens by itself each time the game has started"},
		{"volume", "Volume", "num", min = 0, max = 100, step = 5, about = "How loud this mod's sounds are"},
		{"hud", "Speed display", "toggle", about = "The speed dial"},
		{"units", "Show speed in", "choice", options = D.UNITS, about = "Miles or kilometres an hour, in this menu too"},
		{"dial_size", "Speed display: size", "num", min = 50, max = 200, step = 5, about = "100 is normal"},
		{"dial_x", "Speed display: left / right", "num", min = 0, max = 100, step = 1, about = "0 is the left edge, 100 the right one"},
		{"dial_y", "Speed display: up / down", "num", min = 0, max = 100, step = 1, about = "0 is the top edge, 100 the bottom one"},
	}},
	{id = "p_keys", title = "KEYS", rows = {}},
	{id = "p_pad", title = "CONTROLLER", rows = {}},
}
local place = {}
for i, p in ipairs(D.PAGES) do place[p.id] = i end
for _, p in ipairs(D.PAGES) do for _, r in ipairs(p.rows) do if r[3] == "page" then r.page = place[r[1]] end end end
for id, what in pairs({p_abil = "ability", p_flight = "flight", p_combat = "combat", p_screen = "screen and sound",
	p_heat = "laser",
	}) do
	table.insert(D.PAGES[place[id]].rows, {"reset_tab", "Reset " .. what .. " settings", "act", about = "This page only: back to how the mod came"})
end
local keys = D.PAGES[place.p_keys].rows
for _, b in ipairs(D.BINDS) do table.insert(keys, {"key_" .. b[1], b[2], "key", key = b[1]}) end
table.insert(keys, {"keys_only", "Play without mouse buttons", "act", about = "Punch and throw become T, grab Y and lock on 0"})
table.insert(keys, {"reset_keys", "Reset all keys", "act", about = "All keys back to how the mod came"})
local pads = D.PAGES[place.p_pad].rows
for _, b in ipairs(D.PADS) do table.insert(pads, {"pad_" .. b[1], b[2], "pad", key = "pad_" .. b[1]}) end
table.insert(pads, {"reset_pads", "Reset all buttons", "act", about = "All buttons back to how the mod came"})
local NAMES = {[1] = "Left click", [2] = "Right click", [4] = "Middle click", [5] = "Mouse side 1", [6] = "Mouse side 2", [8] = "Backspace", [9] = "Tab", [13] = "Enter", [16] = "Shift", [17] = "Ctrl", [18] = "Alt",
	[20] = "Caps Lock", [32] = "Space", [33] = "Page Up", [34] = "Page Down", [35] = "End", [36] = "Home", [37] = "Left",
	[38] = "Up", [39] = "Right", [40] = "Down", [45] = "Insert", [46] = "Delete", [186] = ";", [187] = "=", [188] = ",",
	[189] = "-", [190] = ".", [191] = "/", [192] = "`", [219] = "[", [220] = "\\", [221] = "]", [222] = "'",
	[160] = "Left Shift", [161] = "Right Shift", [162] = "Left Ctrl", [163] = "Right Ctrl", [164] = "Left Alt",
	[165] = "Right Alt"}
function D.key_name(vk)
	if NAMES[vk] then return D.T(NAMES[vk]) end
	if (vk >= 48 and vk <= 57) or (vk >= 65 and vk <= 90) then return string.char(vk) end
	if vk >= 112 and vk <= 123 then return "F" .. string.format("%d", vk - 111) end
	if vk >= 96 and vk <= 105 then return "Num " .. string.format("%d", vk - 96) end
	return string.format(D.T("key %d"), vk)
end
return D
