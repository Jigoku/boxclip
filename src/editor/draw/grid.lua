-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

-- the editor's grid lines and the checkerboard behind the map while
-- editing


-- the snap grid's lines, crisp 1px lines on whole screen pixels at any
-- zoom (drawn in screen space, though called with the camera attached),
-- and the cursor's crosshair on the snapped pointer
function editor:drawgrid()
	local sw, sh = love.graphics.getDimensions()
	local size = self:snapsize()
	local fade = self:gridfade()
	love.graphics.push()
	love.graphics.origin()
	love.graphics.setLineWidth(1)
	love.graphics.setLineStyle("rough")

	if size > 0 and fade > 0 then
		local left, top = camera:toWorldCoords(0, 0)
		local right, bottom = camera:toWorldCoords(sw, sh)
		love.graphics.setColor(1, 1, 1, 0.07 * fade)
		for x = math.floor(left / size) * size, right, size do
			local px = math.floor(camera:toCameraCoords(x, 0)) + 0.5
			love.graphics.line(px, 0, px, sh)
		end
		for y = math.floor(top / size) * size, bottom, size do
			local _, py = camera:toCameraCoords(0, y)
			py = math.floor(py) + 0.5
			love.graphics.line(0, py, sw, py)
		end
	end

	-- The cursor crosshair uses the exact same snapped world position as mouse
	-- placement, so it remains aligned at every camera zoom level.
	love.graphics.setColor(0.78, 0.78, 1, 0.3)
	local cx, cy = camera:toCameraCoords(self:snap(self.mouse.x), self:snap(self.mouse.y))
	cx, cy = math.floor(cx) + 0.5, math.floor(cy) + 0.5
	love.graphics.line(cx, 0, cx, sh)
	love.graphics.line(0, cy, sw, cy)

	love.graphics.setLineStyle("smooth")
	love.graphics.pop()
end


-- while editing, a fixed checkerboard in place of the map's background
-- (L shows the background instead): squares a whole number of snap steps
-- across, at least checkersize world units, so snapped points fall on
-- their corners; doubled while zooming out brings them under checkerminpx
editor.checker = true
editor.checkersize = 80
editor.checkerminpx = 12
editor.checkercolours = { { 0.15, 0.16, 0.19 }, { 0.18, 0.19, 0.22 } }

function editor:drawchecker()
	if not self.checkerimage then
		local data = love.image.newImageData(2, 2)
		local a, b = self.checkercolours[1], self.checkercolours[2]
		data:setPixel(0, 0, a[1], a[2], a[3], 1)
		data:setPixel(1, 1, a[1], a[2], a[3], 1)
		data:setPixel(1, 0, b[1], b[2], b[3], 1)
		data:setPixel(0, 1, b[1], b[2], b[3], 1)
		-- its own settings: no mipmaps (see tools.lua), so it stays sharp
		self.checkerimage = love.graphics.newImage(data, { mipmaps = false })
		self.checkerimage:setFilter("nearest", "nearest")
		self.checkerimage:setWrap("repeat", "repeat")
		self.checkerquad = love.graphics.newQuad(0, 0, 1, 1, 2, 2)
	end

	local step = self:snapsize()
	if step <= 0 then step = self.gridunit end
	local cell = step * math.ceil(self.checkersize / step)
	while cell * camera.scale < self.checkerminpx do cell = cell * 2 end

	-- the quad's viewport in texels, one texel a square, from the world
	-- point at the screen's top left; drawn scaled to the squares' size
	local sw, sh = love.graphics.getDimensions()
	local left, top = camera:toWorldCoords(0, 0)
	local px = cell * camera.scale
	self.checkerquad:setViewport(left / cell, top / cell, sw / px + 1, sh / px + 1, 2, 2)
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(self.checkerimage, self.checkerquad, 0, 0, 0, px, px)
end
