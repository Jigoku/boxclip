--[[
 * Copyright (C) 2015 - 2022 Ricky K. Thomson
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

textures = {}


-- name a sorts before name b, comparing runs of digits as numbers
function textures.naturalless(a, b)
	local function key(s)
		return (s:gsub("%d+", function(n) return ("%012d"):format(tonumber(n)) end))
	end
	return key(a) < key(b)
end


function textures:load(path)
	--returns table of loaded images from 'path' directory
	local t = {}
	local supported = { ".png", ".bmp", ".jpg", ".tga" }

	-- in name order, numbers by value ("2" before "10"): maps refer to
	-- textures by their place in the list, animations play in it, and the
	-- filesystem's listing order is not guaranteed
	local files = love.filesystem.getDirectoryItems(path)
	table.sort(files, textures.naturalless)

	for _,file in ipairs(files) do
		for _,ext in ipairs(supported) do
			if file:find(ext) then
				table.insert(t,love.graphics.newImage(path..file))
			end
		end
	end

	return t
end

function textures:loadsprite(sprite, size, frames )
	-- returns a table of quads used for sprite animation
	local x, y, quad, quads = 0, 0, love.graphics.newQuad, {}

	for n=1,frames do
		quads[n] = quad(x, y, size, size, sprite:getWidth(), sprite:getHeight())
		x = x + size
		if x >= sprite:getWidth() then
			x = 0
			y = y + size
		end
	end

	return quads
end
