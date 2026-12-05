--[[
 * Copyright (C) 2015 - 2026 Ricky K. Thomson
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 * u should have received a copy of the GNU General Public License
 * along with this program. If not, see <http://www.gnu.org/licenses/>.
 --]]

--[[
	colour conversions: "#rrggbb" hex, and hue / saturation / lightness
	(all 0 - 1) to and from r, g, b (0 - 1)
--]]

-- "#rrggbb" or "rrggbb" to r, g, b; nil if it is not a colour
function ui.fromhex(hex)
	local r, g, b = tostring(hex):match("^#?(%x%x)(%x%x)(%x%x)$")
	if not r then return nil end
	return tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255
end


function ui.tohex(r, g, b)
	local function byte(v) return math.floor(math.max(0, math.min(1, v)) * 255 + 0.5) end
	return ("#%02x%02x%02x"):format(byte(r), byte(g), byte(b))
end


function ui.fromhsl(h, s, l)
	if s <= 0 then return l, l, l end
	local q = l < 0.5 and l * (1 + s) or l + s - l * s
	local p = 2 * l - q
	local function channel(t)
		t = t % 1
		if t < 1 / 6 then return p + (q - p) * 6 * t end
		if t < 1 / 2 then return q end
		if t < 2 / 3 then return p + (q - p) * (2 / 3 - t) * 6 end
		return p
	end
	return channel(h + 1 / 3), channel(h), channel(h - 1 / 3)
end


function ui.tohsl(r, g, b)
	local max, min = math.max(r, g, b), math.min(r, g, b)
	local l = (max + min) / 2
	if max == min then return 0, 0, l end
	local d = max - min
	local s = l > 0.5 and d / (2 - max - min) or d / (max + min)
	local h
	if max == r then
		h = (g - b) / d + (g < b and 6 or 0)
	elseif max == g then
		h = (b - r) / d + 2
	else
		h = (r - g) / d + 4
	end
	return h / 6, s, l
end
