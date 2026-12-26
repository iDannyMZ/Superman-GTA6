--!strict
-- How flying feels: every number to tune is in TUNE and ANIM_CONFIG. Seconds, metres, degrees. Rates are "per second" for 1 - exp(-rate * dt): higher is quicker.
local Feel = {}
export type Vec = { number }
export type Sway = { kind: string, at: Vec, v: Vec, c: Vec, name: string, t: number, seen: number }
export type View = { wide: number, back: number, kick: number, spd: number }
Feel.TUNE = {
	hoverSpeed = 10, hoverBack = 8,             -- cruise starts above the first, ends below the second, so it never flickers
	flareSpeed = 16,                            -- gliding out of a boost: rears up to stop from here
	supersonicSpeed = 65, supersonicBack = 58,
	takeoffSpeed = 3.5,                         -- top speed of the push off the ground
	velBoost = 4.5, velBoostEnd = 1.5,          -- speeding up: quick kick
	velHold = 5, velBrake = 5.5, velCoast = 2.2, -- at speed / holding back / let go: long, heavy glide
	rotSmooth = 7, turnSmooth = 8, bankFactor = 0.7, strafeBank = 23, maxBank = 60,
	blendDuration = 0.45, blendArms = 0.7,       -- the second one: arms going ahead for supersonic flight, or back again
	swayRate = 8, swayDamp = 0.5,               -- the body's own spring: damp below 1 swings past and settles
	cellGap = 0.12,                             -- shortest time between two clips of the flight grid
	tempoSlow = 0.94, tempoFast = 1.22,         -- how quick his clips run at hover speed / at 135 m/s and up
	fovWide = 12, fovKick = 6, fovSmooth = 3, backNear = 1.6, backFar = 3.4, camSmooth = 2.5,
	shake = 0.06, shakeKick = 0.14, rumble = 40,
	softTouch = 1.5, deepTouch = 6,             -- landing speeds: below the first he just stands, above the second he drops into a crouch; 14 and up kneels
}
Feel.ANIM_CONFIG = {
	-- flight grid: f + letter (flight pose and speed) + turn 1..9 + climb 1..5, and m + side 1..5 + ahead 1..6 + up 1..3; all in mods/stream/superman
	grid = { f = { { -4, 4 }, { -2, 2 } }, m = { { -2, 2 }, { -2, 3 }, { -1, 1 } } } :: { [string]: { Vec } },
	supersonicArms = 2,                         -- arms ahead at supersonic speed: 1 both fists, 2 one fist, 0 keeps the pose from the menu
	softLanding = "dip1", deepLanding = "dip2",
	softSeconds = 0.5, deepSeconds = 0.85,
}
local T, A = Feel.TUNE, Feel.ANIM_CONFIG
local function clamp(x: number, lo: number, hi: number): number return math.max(lo, math.min(hi, x)) end
local function ease(x: number): number x = clamp(x, 0, 1) return x * x * (3 - 2 * x) end
function Feel.alpha(rate: number, dt: number): number return 1 - math.exp(-rate * dt) end
function Feel.cruising(was: boolean, spd: number, along: number, glide: boolean): boolean
	return spd > (was and (glide and T.flareSpeed or T.hoverBack) or T.hoverSpeed) and along > spd * (was and 0.6 or 0.8)
end
function Feel.supersonic(was: boolean, spd: number): boolean return spd >= (was and T.supersonicBack or T.supersonicSpeed) end
function Feel.vel_rate(boost: boolean, back: boolean, v: number, to: number, slow: number, easy: number): number
	if boost and to > v then return T.velBoost + T.velBoostEnd * v / to end
	if boost then return T.velHold + v / 200 end
	if v > slow * 1.2 then return back and T.velBrake + v / 200 or T.velCoast end
	return easy
end
-- radians: positive leans right; turning is his smoothed turn rate, positive to the left
function Feel.bank(turning: number, strafe: number): number
	return clamp(math.rad(T.strafeBank) * strafe - turning * T.bankFactor, -math.rad(T.maxBank), math.rad(T.maxBank))
end
function Feel.tempo(spd: number): number return T.tempoSlow + (T.tempoFast - T.tempoSlow) * ease(spd / 135) end
function Feel.view(w: View?, spd: number, dt: number): View
	local o: View = w or { wide = 0, back = T.backNear, kick = 0, spd = spd }
	local push = clamp((spd - o.spd) / math.max(dt, 0.001) / 120, 0, 1)
	o.kick = o.kick + (push - o.kick) * Feel.alpha(T.fovSmooth * 2, dt)
	o.wide = o.wide + (T.fovWide * ease((spd - T.hoverSpeed) / 180) + T.fovKick * o.kick - o.wide) * Feel.alpha(T.fovSmooth, dt)
	o.back = o.back + (T.backNear + (T.backFar - T.backNear) * ease(spd / 135) - o.back) * Feel.alpha(T.camSmooth, dt)
	o.spd = spd
	return o
end
function Feel.touch(speed: number): (string?, number)
	if speed >= T.deepTouch then return A.deepLanding, A.deepSeconds end
	if speed >= T.softTouch then return A.softLanding, A.softSeconds end
	return nil, 0
end
function Feel.cell(kind: string, c: Vec, arms: number, fast: boolean): string
	if kind == "m" then return c[1] == 0 and c[2] == 0 and c[3] == 0 and "" or string.format("m%d%d%d", c[1] + 3, c[2] + 3, c[3] + 2) end
	if not fast and c[1] == 0 and c[2] == 0 then return "" end
	if fast and arms > 2 and A.supersonicArms > 0 then arms = A.supersonicArms end
	return string.format("f%s%d%d", string.char(95 + 2 * arms + (fast and 1 or 0)), c[1] + 5, c[2] + 3)
end
-- which clip of the flight grid fits how he moves: want is in grid steps, followed by a loose spring so that he swings past and settles. "" is the plain pose
function Feel.flow(was: Sway?, kind: string, want: Vec, dt: number, now: number, arms: number, fast: boolean, load: (string) -> boolean): Sway
	local grid, step = A.grid[kind], math.min(dt, 0.05)
	local f: Sway
	if was and was.kind == kind and now - was.seen < 0.3 then f = was
	else                                              -- coming from another kind of pose: start where he already leans, not from the middle
		f = { kind = kind, at = { 0, 0, 0 }, v = { 0, 0, 0 }, c = { 0, 0, 0 }, name = "", t = -9, seen = now }
		for i, lim in ipairs(grid) do
			f.at[i] = clamp(want[i], lim[1], lim[2])
			f.c[i] = math.floor(f.at[i] + 0.5)
		end
	end
	f.seen = now
	for i, lim in ipairs(grid) do
		f.v[i] = f.v[i] + ((clamp(want[i], lim[1], lim[2]) - f.at[i]) * T.swayRate ^ 2 - f.v[i] * 2 * T.swayDamp * T.swayRate) * step
		f.at[i] = f.at[i] + f.v[i] * step
		if math.abs(f.at[i] - f.c[i]) > 0.62 then f.c[i] = clamp(math.floor(f.at[i] + 0.5), lim[1], lim[2]) end
	end
	local name = Feel.cell(kind, f.c, arms, fast)
	if name ~= f.name and now - f.t > T.cellGap and (name == "" or load(name)) then
		f.name, f.t = name, now
		for i, lim in ipairs(grid) do                 -- have the neighbours ready
			for d = -1, 1, 2 do
				local c = { f.c[1], f.c[2], f.c[3] }
				c[i] = clamp(c[i] + d, lim[1], lim[2])
				local near = Feel.cell(kind, c, arms, fast)
				if near ~= "" then load(near) end
			end
		end
	end
	return f
end
return Feel
