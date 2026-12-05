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
	The Boxclip logo on the title screen, above the menu: the name in big
	square letters made of a platform's checker dirt, darker towards the
	bottom, with a dark outline and a drop shadow
--]]

logo = {}
logo.text = "BOXCLIP"
logo.font = love.graphics.newFont("data/fonts/0xa000/0xA000-Squareish-Bold.ttf", 104)

-- keeps only a glyph's solid pixels when drawn to the stencil
logo.mask = love.graphics.newShader([[
	vec4 effect(vec4 colour, Image tex, vec2 tc, vec2 sc) {
		if (Texel(tex, tc).a < 0.5) discard;
		return vec4(1.0);
	}
]])


-- how far below where text is printed its capitals start (the font's
-- ascent includes room above them), found once from a drawn "B"
function logo:captop()
	if self.cap then return self.cap end
	local f = self.font
	local canvas = love.graphics.newCanvas(f:getWidth("B") + 4, f:getHeight() + 4)
	love.graphics.push("all")
	love.graphics.setCanvas(canvas)
	love.graphics.clear(0, 0, 0, 0)
	love.graphics.setFont(f)
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.print("B", 2, 0)
	love.graphics.pop()
	local data = canvas:newImageData()
	self.cap = 0
	for y = 0, data:getHeight() - 1 do
		for x = 0, data:getWidth() - 1 do
			local _, _, _, a = data:getPixel(x, y)
			if a > 0.5 then
				self.cap = y
				return y
			end
		end
	end
	return 0
end


-- the height the logo takes, px
function logo:height()
	return self.font:getHeight() - self:captop() + 24
end


-- the platform's texture tiled over x, y, w, h
local quad
local function tile(image, x, y, w, h)
	image:setWrap("repeat", "repeat")
	quad = quad or love.graphics.newQuad(0, 0, w, h, image:getDimensions())
	quad:setViewport(0, 0, w, h)
	love.graphics.draw(image, quad, x, y)
end


-- the logo centred on cx, the tops of its letters at y
function logo:draw(cx, y)
	local f = self.font
	local w = f:getWidth(self.text)
	local x = math.floor(cx - w / 2)
	local ty = y - self:captop()
	local h = f:getHeight()
	love.graphics.push("all")
	love.graphics.setFont(f)

	-- drop shadow, then a dark outline round the letters
	love.graphics.setColor(0, 0, 0, 0.38)
	love.graphics.print(self.text, x + 10, ty + 14)
	love.graphics.setColor(0.12, 0.08, 0.05, 1)
	for ox = -3, 3, 3 do
		for oy = -3, 3, 3 do
			love.graphics.print(self.text, x + ox, ty + oy)
		end
	end

	-- the letters: the platform's dirt, darker towards the bottom
	love.graphics.stencil(function()
		love.graphics.setShader(self.mask)
		love.graphics.print(self.text, x, ty)
		love.graphics.setShader()
	end, "replace", 1)
	love.graphics.setStencilTest("greater", 0)
	love.graphics.setColor(platform_r or 1, platform_g or 0.7, platform_b or 0.4, 1)
	tile(platforms.textures[1], x - 8, y - 8, w + 16, h)
	love.graphics.setColor(0, 0, 0, 0.3)
	love.graphics.rectangle("fill", x - 8, y + (h - self:captop()) * 0.62, w + 16, h)
	love.graphics.setStencilTest()
	love.graphics.pop()
end
