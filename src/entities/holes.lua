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
	holes: rectangles cut out of the platforms they overlap, for detail
	(windows, gaps) inside a platform. They only change how platforms are
	drawn; collisions are unchanged, so place them inside a platform's bounds.

	A hole belongs to the platforms whose starting area (xorigin, yorigin)
	it overlaps, and moves with them, so it stays in place on moving and
	falling platforms. Swinging platforms are not cut.
--]]

holes = {}

-- the false depth drawn inside a hole: the platform's inner walls along
-- the bottom and right, as if seen a little from the top left, drawn with
-- the platform's own texture and theme colour, darkened
holes.depth = 14        -- px the walls show, at most a third of the hole's size
holes.floor = 0.6       -- brightness of the bottom wall (it faces the light)
holes.side = 0.4        -- brightness of the right wall
holes.edge = 0.35       -- alpha of the dark line where the walls end

entities:register("hole", holes, {
	draworder = 140, saveorder = 20,
	tab = "Platforms",
	save = function(e)
		return "holes:add("..math.round(e.x)..","..math.round(e.y)..","..e.w..","..e.h..")"
	end,
})
entities:palette("hole", "hole", {
	drag = function(x, y, w, h) holes:add(x, y, w, h) end,
	thumbarea = { 60, 36 },
	-- a hole shows in the platform it cuts
	thumbsetup = function()
		platforms:add(-30, -20, 120, 76, true, false, false, 0, 0, false, 0, editor.texturesel, editor.surfacesel)
	end,
})


function holes:add(x,y,w,h)
	table.insert(world.entities.hole, {
		--position
		x = x or 0,
		y = y or 0,
		w = w or 20,
		h = h or 20,

		--properties
		group = "hole",
	})
end


-- clear the holes over a platform from the stencil buffer; call after
-- the platform's own shape is written to it, while it is drawn
function holes:cut(platform)
	if platform.swing or #world.entities.hole == 0 then return end

	local px, py, pw, ph = platform.xorigin, platform.yorigin, platform.w, platform.h
	local dx, dy = platform.x - px, platform.y - py
	local r = platforms.radius

	love.graphics.stencil(function()
		for _, hole in ipairs(world.entities.hole) do
			if hole.x < px + pw and px < hole.x + hole.w
			and hole.y < py + ph and py < hole.y + hole.h then
				love.graphics.rectangle("fill", hole.x + dx, hole.y + dy, hole.w, hole.h, r, r)
			end
		end
	end, "replace", 0, true)
end


-- the depth inside the holes over a platform; call after the platform
-- (and its surface) is drawn
function holes:drawdepth(platform)
	if platform.swing or #world.entities.hole == 0 then return end

	local px, py, pw, ph = platform.xorigin, platform.yorigin, platform.w, platform.h
	local dx, dy = platform.x - px, platform.y - py
	local r = platforms.radius

	for _, hole in ipairs(world.entities.hole) do
		if hole.x < px + pw and px < hole.x + hole.w
		and hole.y < py + ph and py < hole.y + hole.h then
			local x, y, w, h = hole.x + dx, hole.y + dy, hole.w, hole.h
			local d = math.min(self.depth, w / 3, h / 3)

			-- the far opening is the hole moved d up and left; between its
			-- edges and the hole's, the walls show, meeting at a diagonal
			local floor = { x - d, y + h - d, x + w - d, y + h - d, x + w, y + h, x, y + h }
			local side = { x + w - d, y - d, x + w, y, x + w, y + h, x + w - d, y + h - d }

			self:drawwall(platform, x, y, w, h, floor, self.floor)
			self:drawwall(platform, x, y, w, h, side, self.side)

			-- where the walls end
			love.graphics.stencil(function()
				love.graphics.rectangle("fill", x, y, w, h, r, r)
			end, "replace", 1)
			love.graphics.setStencilTest("greater", 0)
			love.graphics.setColor(0, 0, 0, self.edge)
			love.graphics.setLineWidth(2)
			love.graphics.line(x - d, y + h - d, x + w - d, y + h - d, x + w - d, y - d)
			love.graphics.setLineWidth(1)
			love.graphics.setStencilTest()
		end
	end
end


-- the platform's texture, darkened to brightness, only inside polygon
-- wall and the hole (x, y, w, h) on the platform
function holes:drawwall(platform, x, y, w, h, wall, brightness)
	local r = platforms.radius
	love.graphics.stencil(function()
		love.graphics.rectangle("fill", platform.x, platform.y, platform.w, platform.h, r, r)
	end, "replace", 1)
	love.graphics.stencil(function()
		love.graphics.rectangle("fill", x, y, w, h, r, r)
	end, "increment", 1, true)
	love.graphics.stencil(function()
		love.graphics.polygon("fill", wall)
	end, "increment", 1, true)
	love.graphics.setStencilTest("equal", 3)
	love.graphics.setColor(brightness, brightness, brightness, 1)
	love.graphics.draw(platform.mesh, platform.x, platform.y)
	love.graphics.setStencilTest()
end


function holes:draw()
	if not (editing or debug) then return end

	local r = platforms.radius
	for _, hole in ipairs(world.entities.hole) do
		if world:inview(hole) then
			love.graphics.setColor(0,1,1,0.15)
			love.graphics.rectangle("fill", hole.x, hole.y, hole.w, hole.h, r, r)
			love.graphics.setColor(0,1,1,1)
			love.graphics.rectangle("line", hole.x, hole.y, hole.w, hole.h, r, r)
		end
	end
end
