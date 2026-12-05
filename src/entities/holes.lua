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
