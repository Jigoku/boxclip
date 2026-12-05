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

-- the false depth drawn inside a hole, as if the platform had thickness:
-- an inner shadow along the top and left edges, fading over depth px,
-- and a light lip along the bottom and right
holes.depth = 12        -- px, at most a third of the hole's size
holes.steps = 6         -- strips the shadow fades over
holes.shade = 0.55      -- shadow alpha at the top edge (the left is lighter)
holes.lip = 0.18        -- alpha of the light lip

table.insert(editor.entities, {"hole", "hole"})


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

	-- 1 over the platform, 2 where a hole is: draw only where both are
	love.graphics.stencil(function()
		love.graphics.rectangle("fill", platform.x, platform.y, pw, ph, r, r)
	end, "replace", 1)
	love.graphics.stencil(function()
		for _, hole in ipairs(world.entities.hole) do
			if hole.x < px + pw and px < hole.x + hole.w
			and hole.y < py + ph and py < hole.y + hole.h then
				love.graphics.rectangle("fill", hole.x + dx, hole.y + dy, hole.w, hole.h, r, r)
			end
		end
	end, "increment", 1, true)
	love.graphics.setStencilTest("equal", 2)

	for _, hole in ipairs(world.entities.hole) do
		if hole.x < px + pw and px < hole.x + hole.w
		and hole.y < py + ph and py < hole.y + hole.h then
			local x, y, w, h = hole.x + dx, hole.y + dy, hole.w, hole.h
			local d = math.min(self.depth, w / 3, h / 3)
			local s = d / self.steps

			-- inner shadow, darkest at the edge
			for i = 0, self.steps - 1 do
				local a = self.shade * (1 - i / self.steps)
				love.graphics.setColor(0, 0, 0, a)
				love.graphics.rectangle("fill", x, y + i * s, w, s)
				love.graphics.setColor(0, 0, 0, a * 0.6)
				love.graphics.rectangle("fill", x + i * s, y + s * self.steps, s, h - s * self.steps)
			end

			-- light lip on the far edges
			love.graphics.setColor(1, 1, 1, self.lip)
			love.graphics.rectangle("fill", x, y + h - 2, w, 2)
			love.graphics.rectangle("fill", x + w - 2, y, 2, h - 2)
		end
	end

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
