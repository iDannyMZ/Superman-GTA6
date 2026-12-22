local seen, still, last = nil, 9000, nil
return function(v, now)
	still, last = still + math.min(now - (last or now), 100), now
	if v ~= seen then
		seen = v
		if v > 0 and v // 65536 == (v % 65536 * 40503 + 12289) // 8 % 32768 then still = 0 end
	end
	return still < 1500
end
