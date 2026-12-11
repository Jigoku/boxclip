-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

local HC = require("game/HC")

collision = {}
collision.collider = HC.new()

function collision:newShape(entity, kind)
	if entity.shape then
		self:removeShape(entity)
	end

	entity.shape = self.collider:rectangle(entity.x, entity.y, entity.w, entity.h)
	entity.shape.entity = entity
	entity.shape.kind = kind or entity.group
	entity.shape_w = entity.w
	entity.shape_h = entity.h
	return entity.shape
end

function collision:updateShape(entity)
	if not entity.shape or entity.shape_w ~= entity.w or entity.shape_h ~= entity.h then
		return self:newShape(entity, entity.group)
	end

	entity.shape:moveTo(entity.x + entity.w / 2, entity.y + entity.h / 2)
end

function collision:removeShape(entity)
	if entity.shape then
		self.collider:remove(entity.shape)
		entity.shape = nil
	end
end

function collision:reset()
	self.collider:resetHash()
end

function collision:rebuild()
	self:reset()
	self:newShape(player, player.group)
	for _, group in pairs(world.entities) do
		for _, entity in ipairs(group) do
			if entity.w and entity.h then
				self:newShape(entity, entity.group)
			end
		end
	end
end

-- Keep the hot-path overlap test allocation-free. HC shapes are maintained for
-- persistent entity geometry, while predicted-position checks remain AABB tests
-- because creating and registering polygons every frame is prohibitively slow.
function collision:overlaps(entity, other, x, y)
	local entity_x = x or entity.x
	local entity_y = y or entity.y
	world.collision = world.collision + 1
	return entity_x < other.x + other.w
		and other.x < entity_x + entity.w
		and entity_y < other.y + other.h
		and other.y < entity_y + entity.h
end

-- like overlaps at newX/newY, but vertically over the whole path from y
-- to newY, so a fast fall can't pass through something thinner than one
-- frame's movement (the side tests, eg; collision:top, already compare the
-- old and new positions)
function collision:swept(entity, other)
	local x = entity.newX or entity.x
	local y1, y2 = entity.y, entity.newY or entity.y
	if y2 < y1 then y1, y2 = y2, y1 end
	world.collision = world.collision + 1
	return x < other.x + other.w
		and other.x < x + entity.w
		and y1 < other.y + other.h
		and other.y < y2 + entity.h
end

-- whether entity's step from x to newX carried it right across other in
-- one step, touching it at neither end, while level with it at newY: a
-- fast step at a low frame rate, which swept (by y) and overlaps miss.
-- The side tests (collision:left, right) then say which side it came from
function collision:crossed(entity, other)
	local x, nx = entity.x, entity.newX or entity.x
	local y = entity.newY or entity.y
	world.collision = world.collision + 1
	return y < other.y + other.h and other.y < y + entity.h
		and ((x + entity.w <= other.x and nx >= other.x + other.w)
		or (x >= other.x + other.w and nx + entity.w <= other.x))
end

function collision:check(x1,y1,w1,h1, x2,y2,w2,h2)
	world.collision = world.collision + 1
	return x1 < x2+w2 and
		x2 < x1+w1 and
		y1 < y2+h2 and
		y2 < y1+h1
end

-- the side tests: moving into b from that side. Touching b's edge counts
-- as outside it (overlaps is strict), or a step landing exactly on the
-- edge is missed on the next frame and a passes through
function collision:right(a,b)
	world.collision = world.collision +1
	return a.newX < b.x+b.w and a.x >= b.x+b.w
end


function collision:left(a,b)
	world.collision = world.collision +1
	return a.newX+a.w > b.x and a.x+a.w <= b.x
end


function collision:top(a,b)
	world.collision = world.collision +1
	return a.newY+a.h > b.y and a.y+a.h-10 < b.y

end


function collision:bottom(a,b)
	world.collision = world.collision +1
	return a.newY < b.y+b.h and a.y >= b.y+b.h
end


function collision:above(a,b)
	--use this for a bigger intersect, eg; attacking a small enemy from above
	world.collision = world.collision +1
	return a.newY+a.h > b.y and a.y-a.h < b.y
end


--[[
	Outlines: a shaped platform's points, { x1, y1, x2, y2, ... }, local to
	its x, y. They make a simple polygon (no edge crosses another), kept
	clockwise on screen, which may be concave. These are plain functions
	over the arrays, allocating nothing in the hot paths (floorat, ceilat).
--]]

-- true if segments a-b and c-d cross (touching at an end doesn't count)
local function crosses(ax, ay, bx, by, cx, cy, dx, dy)
	local function side(px, py, qx, qy, rx, ry)
		return (qx - px) * (ry - py) - (qy - py) * (rx - px)
	end
	local d1, d2 = side(cx, cy, dx, dy, ax, ay), side(cx, cy, dx, dy, bx, by)
	local d3, d4 = side(ax, ay, bx, by, cx, cy), side(ax, ay, bx, by, dx, dy)
	if ((d1 > 0 and d2 < 0) or (d1 < 0 and d2 > 0)) and ((d3 > 0 and d4 < 0) or (d3 < 0 and d4 > 0)) then
		return true
	end
	-- or touch: an end on the other segment
	local function on(d, px, py, qx, qy, rx, ry)
		return d == 0 and rx >= math.min(px, qx) and rx <= math.max(px, qx)
			and ry >= math.min(py, qy) and ry <= math.max(py, qy)
	end
	return on(d1, cx, cy, dx, dy, ax, ay) or on(d2, cx, cy, dx, dy, bx, by)
		or on(d3, ax, ay, bx, by, cx, cy) or on(d4, ax, ay, bx, by, dx, dy)
end


-- twice the outline's signed area: above 0 if clockwise on screen
function collision.polyarea(points)
	local a, n = 0, #points
	for i = 1, n, 2 do
		local j = i + 2 > n and 1 or i + 2
		a = a + points[i] * points[j + 1] - points[j] * points[i + 1]
	end
	return a
end


-- true if points make an outline: 3 or more points, no edge crossing or
-- touching another, no two points the same, no edge folding back along
-- the one before it, and some area
function collision.polyvalid(points)
	local n = #points
	if n < 6 or n % 2 ~= 0 then return false end
	for i = 1, n, 2 do
		local j = i + 2 > n and 1 or i + 2
		local k = j + 2 > n and 1 or j + 2
		if points[i] == points[j] and points[i + 1] == points[j + 1] then return false end
		local ux, uy = points[j] - points[i], points[j + 1] - points[i + 1]
		local vx, vy = points[k] - points[j], points[k + 1] - points[j + 1]
		if ux * vy - uy * vx == 0 and ux * vx + uy * vy < 0 then return false end
	end
	for i = 1, n, 2 do
		local i2 = i + 2 > n and 1 or i + 2
		for j = i + 4, n, 2 do
			local j2 = j + 2 > n and 1 or j + 2
			if j2 ~= i and crosses(points[i], points[i + 1], points[i2], points[i2 + 1],
				points[j], points[j + 1], points[j2], points[j2 + 1]) then
				return false
			end
		end
	end
	return math.abs(collision.polyarea(points)) > 1
end


-- true if world point x, y is inside a shaped platform's outline
function collision.inpoly(platform, x, y)
	local p, n = platform.points, #platform.points
	x, y = x - platform.x, y - platform.y
	local inside = false
	for i = 1, n, 2 do
		local j = i + 2 > n and 1 or i + 2
		local ax, ay, bx, by = p[i], p[i + 1], p[j], p[j + 1]
		if (ay > y) ~= (by > y) and x < ax + (y - ay) / (by - ay) * (bx - ax) then
			inside = not inside
		end
	end
	return inside
end


-- the y (world) of a shaped platform's edges of a kind ("floor" or
-- "ceil") where they cross world x; of those, the nearest at or past
-- from (going down for a floor, up for a ceiling); nil if there's none.
-- Also the edge, for its slope
function collision.edgeat(platform, kind, x, from)
	local best, bestedge
	local px, py = platform.x, platform.y
	for _, e in ipairs(platform.edges) do
		if e.kind == kind then
			local x1, x2 = e.ax + px, e.bx + px
			if x1 > x2 then x1, x2 = x2, x1 end
			if x >= x1 and x <= x2 and x2 > x1 then
				local t = (x - (e.ax + px)) / (e.bx - e.ax)
				local y = e.ay + py + t * (e.by - e.ay)
				if kind == "floor" then
					if y >= from and (not best or y < best) then best, bestedge = y, e end
				else
					if y <= from and (not best or y > best) then best, bestedge = y, e end
				end
			end
		end
	end
	return best, bestedge
end
