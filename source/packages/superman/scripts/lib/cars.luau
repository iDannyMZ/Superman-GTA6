--!nocheck
local Cars = {read = vise.memory and vise.memory.read}
local out = buffer.create(8)
function Cars.near(ped, call)
	buffer.fill(out, 0, 0)
	call(ped, out)
	local at = buffer.readu32(out, 0) + buffer.readu32(out, 4) * 4294967296
	if at == 0 or not Cars.read then return {} end
	local head = Cars.read(at, 40)
	if not head or buffer.readu32(head, 16) ~= 16 then return {} end
	local n = math.min(buffer.readu32(head, 8), 64)
	local body = n > 0 and Cars.read(at + 40, n * 16)
	local list = {}
	if body then for i = 0, n - 1 do table.insert(list, buffer.readstring(body, i * 16, 16)) end end
	return list
end
return Cars
