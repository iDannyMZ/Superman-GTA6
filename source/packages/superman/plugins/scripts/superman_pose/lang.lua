local WORDS = require("words")
local L = {now = nil}
L.LETTER = "[%z\1-\127\194-\244][\128-\191]*"
local NAMES = {English = "English", Spanish = "Espa\u{F1}ol", Portuguese = "Portugu\u{EA}s", French = "Fran\u{E7}ais", German = "Deutsch", Italian = "Italiano",
	Polish = "Polski", Russian = "\u{420}\u{443}\u{441}\u{441}\u{43A}\u{438}\u{439}", Turkish = "T\u{FC}rk\u{E7}e", Japanese = "\u{65E5}\u{672C}\u{8A9E}", Korean = "\u{D55C}\u{AD6D}\u{C5B4}",
	["Chinese (Simplified)"] = "\u{7B80}\u{4F53}\u{4E2D}\u{6587}", ["Chinese (Traditional)"] = "\u{7E41}\u{9AD4}\u{4E2D}\u{6587}"}
local PLACE = {[0x0A] = 3, [0x16] = 4, [0x0C] = 5, [0x07] = 6, [0x10] = 7, [0x15] = 8, [0x19] = 9, [0x1F] = 10, [0x11] = 11, [0x12] = 12, [0x04] = 13}
local TAIWAN = {[0x0404] = true, [0x0C04] = true, [0x1404] = true, [0x7C04] = true}
function L.use(pick, device)
	if pick < 2 then pick = TAIWAN[device] and 14 or PLACE[device & 0x3FF] or 2 end
	L.now = pick > 2 and pick - 2 or nil
end
function L.text(s, key)
	if NAMES[s] then return NAMES[s] end
	local w = L.now and WORDS[key or s]
	return w and w[L.now] or s
end
return L
