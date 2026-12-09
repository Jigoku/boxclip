-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

textures = {}


-- name a sorts before name b, comparing runs of digits as numbers
function textures.naturalless(a, b)
	local function key(s)
		return (s:gsub("%d+", function(n) return ("%012d"):format(tonumber(n)) end))
	end
	return key(a) < key(b)
end


textures.supported = { png = true, bmp = true, jpg = true, tga = true }

-- the image files in the 'path' directory, and their names without the
-- extension, in name order, numbers by value ("2" before "10"): maps refer
-- to textures by their place in the list, animations play in it, and the
-- filesystem's listing order is not guaranteed. Lists built from a folder
-- (props, pickups) use it too, so a name's place is its image's
function textures:files(path)
	local files, names = {}, {}
	for _, file in ipairs(love.filesystem.getDirectoryItems(path)) do
		local name, ext = file:match("^(.+)%.([^.]+)$")
		if name and self.supported[ext:lower()] then
			table.insert(files, file)
		end
	end
	table.sort(files, textures.naturalless)
	for i, file in ipairs(files) do names[i] = file:match("^(.+)%.[^.]+$") end
	return files, names
end


function textures:load(path)
	--returns table of loaded images from 'path' directory
	local t = {}
	for _, file in ipairs(self:files(path)) do
		table.insert(t, love.graphics.newImage(path .. file))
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
