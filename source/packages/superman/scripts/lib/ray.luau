--!nocheck
local HITS = 1 + 2 + 4 + 8 + 16 + 64
return function(careful, valid, through)
	local start = careful("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32")
	local result = careful("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->i32")
	local hit, at, way, who = buffer.create(16), buffer.create(16), buffer.create(16), buffer.create(16)
	local function v3(b) return {buffer.readf32(b, 0), buffer.readf32(b, 4), buffer.readf32(b, 8)} end
	return function(a, b, me, skip, hits)
		local d = {b[1] - a[1], b[2] - a[2], b[3] - a[3]}
		local l = math.sqrt(d[1] ^ 2 + d[2] ^ 2 + d[3] ^ 2)
		if l < 0.05 then return nil end
		for _ = 1, 3 do
			local id = start(a[1], a[2], a[3], b[1], b[2], b[3], hits or HITS, me, 4)
			if not id or id == 0 then return nil end
			buffer.fill(hit, 0, 0) buffer.fill(who, 0, 0)
			if result(id, hit, at, way, who, true) ~= 2 or buffer.readi32(hit, 0) == 0 then return nil end
			local p, n, e = v3(at), v3(way), buffer.readstring(who, 0, 16)
			local t = ((p[1] - a[1]) * d[1] + (p[2] - a[2]) * d[2] + (p[3] - a[3]) * d[3]) / (l * l)
			local off = math.sqrt((a[1] + d[1] * t - p[1]) ^ 2 + (a[2] + d[2] * t - p[2]) ^ 2 + (a[3] + d[3] * t - p[3]) ^ 2)
			local nl = math.sqrt(n[1] ^ 2 + n[2] ^ 2 + n[3] ^ 2)
			if not (off < 0.5 and t > -0.01 and t < 1.01 and nl > 0.9 and nl < 1.1) then return nil end
			local back = n[1] * d[1] + n[2] * d[2] + n[3] * d[3] > 0
			if back then n = {-n[1], -n[2], -n[3]} end
			if not valid(e) then e = nil end
			if not (e and skip and (e == skip[1] or e == skip[2])) and not (e and through and through(e)) then return p, n, e, back end
			a = {p[1] + d[1] / l * 0.4, p[2] + d[2] / l * 0.4, p[3] + d[3] / l * 0.4}
			if (b[1] - a[1]) * d[1] + (b[2] - a[2]) * d[2] + (b[3] - a[3]) * d[3] <= 0 then return nil end
		end
	end
end
