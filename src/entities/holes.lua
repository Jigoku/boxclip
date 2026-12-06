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
	holes: shapes cut out of the solid platforms they overlap, for detail
	(windows, gaps) inside a platform. Placed like a platform, dragged out
	to a rectangle, and shaped like one in the editor's shape mode (Q, see
	editor/shape.lua): a hole with points has that outline, local to its
	x, y as a platform's is, instead of its rectangle. They only change how
	platforms are drawn; collisions are unchanged.

	A hole cuts the solid (clip) platforms whose starting area (xorigin,
	yorigin, w, h) its box overlaps, and moves with them, so it stays in
	place on falling platforms. Platforms behind (not clip) and swinging
	platforms are not cut. All a hole draws is kept to the platforms it
	cuts: nothing shows where it overlaps none.
--]]

holes = {}

-- the false depth drawn inside a hole: the platform's inner walls along
-- the edges facing down and right, as if seen a little from the top left,
-- drawn with the platform's own texture and theme colour, darkened
holes.depth = 14        -- px the walls show, at most a third of the hole's size
holes.floor = 0.6       -- brightness of a wall facing up (it faces the light)
holes.side = 0.4        -- brightness of a wall facing aside
holes.edge = 0.35       -- alpha of the dark line where the walls end

entities:register("hole", holes, {
	draworder = 140, saveorder = 20,
	tab = "Platforms",
	save = function(e)
		local points = e.points and "," .. platforms:pointstext(e.points) or ""
		return "holes:add("..math.round(e.x)..","..math.round(e.y)..","..e.w..","..e.h..points..")"
	end,
	-- a pasted shaped hole gets its own outline
	paste = function(e)
		if e.points then
			e.points = { unpack(e.points) }
			holes:reshape(e)
		end
	end,
	-- shape mode (Q) shapes it
	shape = holes,
})
entities:palette("hole", "hole", {
	drag = function(x, y, w, h) holes:add(x, y, w, h) end,
	thumbarea = { 60, 36 },
	-- a hole shows in the platform it cuts
	thumbsetup = function()
		platforms:add(-30, -20, 120, 76, true, false, false, 0, 0, false, 0, editor.texturesel, editor.surfacesel)
	end,
})


-- points: a shaped hole's outline, { x1, y1, x2, y2, ... } local to x, y
function holes:add(x,y,w,h,points)
	local hole = {
		--position
		x = x or 0,
		y = y or 0,
		w = w or 20,
		h = h or 20,

		--properties
		group = "hole",
	}
	if points then
		if collision.polyvalid(points) then
			hole.points = { unpack(points) }
			self:reshape(hole)
		else
			console:warn("hole", "outline at %d,%d isn't a shape; a rectangle instead", hole.x, hole.y)
		end
	end
	table.insert(world.entities.hole, hole)
end


-- move a shaped hole's outline to start at 0, 0 (moving the hole the
-- other way, so it stays put), and fit its w and h to it
function holes:refit(hole)
	local p = hole.points
	local minx, miny, maxx, maxy = math.huge, math.huge, -math.huge, -math.huge
	for i = 1, #p, 2 do
		minx, maxx = math.min(minx, p[i]), math.max(maxx, p[i])
		miny, maxy = math.min(miny, p[i + 1]), math.max(maxy, p[i + 1])
	end
	for i = 1, #p, 2 do
		p[i], p[i + 1] = p[i] - minx, p[i + 1] - miny
	end
	hole.x, hole.y = hole.x + minx, hole.y + miny
	hole.w, hole.h = maxx - minx, maxy - miny
end


-- after its outline changes: clockwise, and its triangles
function holes:reshape(hole)
	local p = hole.points
	if collision.polyarea(p) < 0 then
		local r = {}
		for i = #p - 1, 1, -2 do r[#r + 1] = p[i]; r[#r + 1] = p[i + 1] end
		for i = 1, #r do p[i] = r[i] end
	end
	hole.tris = love.math.triangulate(p)
end


-- a shaped hole back to its rectangle
function holes:unshape(hole)
	hole.points, hole.tris = nil, nil
end


-- the hole filled (for a stencil), moved by dx, dy: its outline, or its
-- rectangle with a platform's rounded corners
function holes:fill(hole, dx, dy)
	if hole.tris then
		love.graphics.push()
		love.graphics.translate(hole.x + dx, hole.y + dy)
		for _, t in ipairs(hole.tris) do love.graphics.polygon("fill", t) end
		love.graphics.pop()
	else
		local r = platforms.radius
		love.graphics.rectangle("fill", hole.x + dx, hole.y + dy, hole.w, hole.h, r, r)
	end
end


-- true if the hole cuts the platform: a solid, not swinging, platform
-- whose starting area the hole's box overlaps
function holes:cuts(hole, platform)
	if platform.swing or not platform.clip then return false end
	local px, py = platform.xorigin, platform.yorigin
	return hole.x < px + platform.w and px < hole.x + hole.w
		and hole.y < py + platform.h and py < hole.y + hole.h
end


-- clear the holes over a platform from the stencil buffer; call after
-- the platform's own shape is written to it, while it is drawn
function holes:cut(platform)
	if platform.swing or not platform.clip or #world.entities.hole == 0 then return end
	local dx, dy = platform.x - platform.xorigin, platform.y - platform.yorigin
	love.graphics.stencil(function()
		for _, hole in ipairs(world.entities.hole) do
			if self:cuts(hole, platform) then self:fill(hole, dx, dy) end
		end
	end, "replace", 0, true)
end


-- a shaped or rectangular hole's corners, clockwise, local to its x, y
local box = {}
local function outline(hole)
	if hole.points then return hole.points end
	box[1], box[2], box[3], box[4] = 0, 0, hole.w, 0
	box[5], box[6], box[7], box[8] = hole.w, hole.h, 0, hole.h
	return box
end


-- the depth inside the holes over a platform; call after the platform
-- (and its surface) is drawn
function holes:drawdepth(platform)
	if platform.swing or not platform.clip or #world.entities.hole == 0 then return end
	local dx, dy = platform.x - platform.xorigin, platform.y - platform.yorigin

	for _, hole in ipairs(world.entities.hole) do
		if self:cuts(hole, platform) then
			local x, y = hole.x + dx, hole.y + dy
			local d = math.min(self.depth, hole.w / 3, hole.h / 3)
			local p, n = outline(hole), (hole.points and #hole.points or 8)

			-- the walls: in the platform and the hole, but not in the far
			-- opening (the hole moved d up and left): 2 in the stencil
			love.graphics.stencil(function() platforms:fillshape(platform) end, "replace", 1)
			love.graphics.stencil(function() self:fill(hole, dx, dy) end, "increment", 1, true)
			love.graphics.stencil(function() self:fill(hole, dx - d, dy - d) end, "decrement", 1, true)

			-- each edge facing down or right (outward, on a clockwise
			-- outline) shows the wall between it and the far opening's edge,
			-- lit by how much it faces down rather than aside
			for i = 1, n, 2 do
				local j = i + 2 > n and 1 or i + 2
				local ax, ay, bx, by = x + p[i], y + p[i + 1], x + p[j], y + p[j + 1]
				local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
				local nx, ny = (by - ay) / len, -(bx - ax) / len
				local down, aside = math.max(0, ny), math.max(0, nx)
				if len > 0 and down + aside > 0 then
					local light = (self.floor * down + self.side * aside) / (down + aside)
					local quad = { ax, ay, bx, by, bx - d, by - d, ax - d, ay - d }
					-- (the quad lifts the walls to 3 while it is drawn)
					love.graphics.stencil(function() love.graphics.polygon("fill", quad) end, "increment", 1, true)
					love.graphics.setStencilTest("equal", 3)
					love.graphics.setColor(light, light, light, 1)
					love.graphics.draw(platform.mesh, platform.x, platform.y)
					love.graphics.setStencilTest()
					love.graphics.stencil(function() love.graphics.polygon("fill", quad) end, "decrement", 1, true)
				end
			end

			-- where the walls end: the far opening's edges, in the hole
			love.graphics.stencil(function() platforms:fillshape(platform) end, "replace", 1)
			love.graphics.stencil(function() self:fill(hole, dx, dy) end, "increment", 1, true)
			love.graphics.setStencilTest("equal", 2)
			love.graphics.setColor(0, 0, 0, self.edge)
			love.graphics.setLineWidth(2)
			for i = 1, n, 2 do
				local j = i + 2 > n and 1 or i + 2
				local ax, ay, bx, by = x + p[i], y + p[i + 1], x + p[j], y + p[j + 1]
				-- (an edge facing down or right, as above: its outward
				-- normal, unscaled, is by - ay, ax - bx)
				if by - ay > 0 or ax - bx > 0 then
					love.graphics.line(ax - d, ay - d, bx - d, by - d)
				end
			end
			love.graphics.setLineWidth(1)
			love.graphics.setStencilTest()
		end
	end
end


-- in the editor: each hole where it cuts a platform, and its outline
-- (faint where it cuts none, so it can still be found and moved)
function holes:draw()
	if not (editing or debug) then return end

	for _, hole in ipairs(world.entities.hole) do
		if world:inview(hole) then
			love.graphics.stencil(function()
				for _, platform in ipairs(world.entities.platform) do
					if self:cuts(hole, platform) then platforms:fillshape(platform) end
				end
			end, "replace", 1)
			love.graphics.setStencilTest("greater", 0)
			love.graphics.setColor(0,1,1,0.15)
			self:fill(hole, 0, 0)
			love.graphics.setColor(0,1,1,1)
			self:line(hole)
			love.graphics.setStencilTest()
			love.graphics.setColor(0,1,1,0.3)
			self:line(hole)
		end
	end
end


function holes:line(hole)
	if hole.points then
		love.graphics.push()
		love.graphics.translate(hole.x, hole.y)
		love.graphics.polygon("line", hole.points)
		love.graphics.pop()
	else
		local r = platforms.radius
		love.graphics.rectangle("line", hole.x, hole.y, hole.w, hole.h, r, r)
	end
end
