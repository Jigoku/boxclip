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

function collision:check(x1,y1,w1,h1, x2,y2,w2,h2)
	world.collision = world.collision + 1
	return x1 < x2+w2 and
		x2 < x1+w1 and
		y1 < y2+h2 and
		y2 < y1+h1
end

function collision:right(a,b)
	world.collision = world.collision +1
	return a.newX < b.x+b.w and a.x > b.x+b.w
end


function collision:left(a,b)
	world.collision = world.collision +1
	return a.newX+a.w > b.x and a.x+a.w < b.x
end


function collision:top(a,b)
	world.collision = world.collision +1
	return a.newY+a.h > b.y and a.y+a.h-10 < b.y

end


function collision:bottom(a,b)
	world.collision = world.collision +1
	return a.newY < b.y+b.h and a.y > b.y+b.h
end


function collision:above(a,b)
	--use this for a bigger intersect, eg; attacking a small enemy from above
	world.collision = world.collision +1
	return a.newY+a.h > b.y and a.y-a.h < b.y
end
