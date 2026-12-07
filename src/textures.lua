-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2015 - 2022 Ricky K. Thomson and the Boxclip development team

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
