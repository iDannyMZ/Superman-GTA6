--!nocheck
local Menu = {}
Menu.ui = vise.ui
local GOLD, RED, GREEN, GREY = {1, 0.82, 0.24}, {0.95, 0.25, 0.2}, {0.35, 0.9, 0.45}, {0.7, 0.7, 0.75}
local YELLOW = {1, 0.9, 0.3}
function Menu.draw(C, state)
	state = state or {}
	local ui = Menu.ui
	local out = {changed = false, power_toggle = nil, rebind = nil, reset_binds = false}
	local function coloured(rgb, s) ui.push_color("text", rgb[1], rgb[2], rgb[3], 1) ui.text(s) ui.pop_color() end
	local function header(s) ui.separator() coloured(GOLD, s) end
	local function chk(k, label)
		local v, c = ui.checkbox(label, C[k])
		if c then C[k], out.changed = v, true end
	end
	local function sld(k, label, lo, hi, int)
		local v, c
		if int then v, c = ui.slider_int(label, C[k], lo, hi) else v, c = ui.slider_float(label, C[k], lo, hi) end
		if c then C[k], out.changed = v, true end
	end
	ui.window("Superman", function()
		header("POWERS")
		local v, c = ui.checkbox("Powers", C.powers)
		if c then out.power_toggle = v end
		ui.same_line()
		if C.powers then
			coloured(GREEN, state.flying and "ON - flying" or "ON")
		else
			coloured(RED, "OFF")
		end
		chk("invincible", "Invincible")
		chk("destruction", "Destruction")
		header("FLIGHT")
		sld("speed", "Flight speed (m/s)", 10, 60, true)
		sld("fast_speed", "Fast speed (m/s)", 40, 200, true)
		sld("hyper_speed", "Hyper speed (m/s)", 100, 500, true)
		sld("up_speed", "Climb speed (m/s)", 5, 60, true)
		header("COMBAT")
		sld("punch_force", "Punch force (people)", 20, 600, true)
		sld("car_force", "Punch force (cars)", 100, 3000, true)
		sld("throw_speed", "Throw speed (m/s)", 20, 200, true)
		header("EFFECTS AND HUD")
		chk("hud", "HUD")
		sld("volume", "Volume", 0, 1)
		header("KEYS (click one, then press the new key; Esc cancels)")
		for _, b in ipairs(state.binds or {}) do
			local id, label, name, clash = b[1], b[2], b[3], b[4]
			if state.capturing == id then
				coloured(YELLOW, label .. ":  press a key...")
			elseif ui.button(label .. ":  " .. name) then
				out.rebind = id
			end
			if clash then ui.same_line() coloured(RED, "also " .. clash) end
		end
		if state.binds and ui.button("Reset keys to defaults") then out.reset_binds = true end
		coloured(GREY, "2x fly key: take off / drop    fast key: fast, again: hyper speed    F4 (Fn+4) or Insert: this menu")
	end, {x = 60, y = 80, w = 540, h = 680})
	return out
end
return Menu
