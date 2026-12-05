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

traps = {}

traps.textures = {
	["log"] = love.graphics.newImage("data/images/traps/log.png"),
	["bridge"] = love.graphics.newImage("data/images/traps/bridge.png"),
	["brick"] = love.graphics.newImage("data/images/traps/brick.png"),
}

-- the log's variations, the same size as log.png (some cracked). The
-- editor picks one at random for each log it places or pastes, and maps
-- save it
traps.logs = {
	traps.textures["log"],
	love.graphics.newImage("data/images/traps/log2.png"),
	love.graphics.newImage("data/images/traps/log3.png"),
	love.graphics.newImage("data/images/traps/log4.png"),
}


-- a variation for a log at x, y, for maps saved before logs had one:
-- the same every time the map loads, mixed so a row of logs doesn't
-- repeat in step
function traps:logvariant(x, y)
	local h = math.sin(x * 12.9898 + y * 78.233) * 43758.5453
	return math.floor((h - math.floor(h)) * #self.logs) + 1
end


-- a random variation, for a newly placed log
function traps:newvariant()
	return love.math.random(#self.logs)
end

entities:register("trap", traps, {
	draworder = 120, saveorder = 140,
	tab = "Hazards",
	mmap = {1, 1, 1, 1},
	save = function(e)
		return "traps:add("..math.round(e.x)..","..math.round(e.y)..","..mapio.quote(e.type)..(e.variant and ","..e.variant or "")..")"
	end,
	-- a pasted log is a new one, so it picks its own variation
	paste = function(e)
		if e.variant then e.variant = traps:newvariant() end
	end,
})
-- a placed log picks a variation
entities:palette("log", "trap", { place = function(x, y) traps:add(x, y, "log", traps:newvariant()) end })
entities:palette("bridge", "trap", { place = function(x, y) traps:add(x, y, "bridge") end })
entities:palette("brick", "trap", { place = function(x, y) traps:add(x, y, "brick") end })



-- variant: which of traps.logs a log draws (from its position if left out)
function traps:add(x,y,type,variant)

	if type == "brick" then
		table.insert(world.entities.trap, {
			--dimensions
			x = x or 0,
			y = y or 0,
			w = self.textures[type]:getWidth()*2,
			h = self.textures[type]:getHeight()*2,
			--properties
			group = "trap",
			type = type,
			falling = false,
			active = true,
			timer = 0.00,
			mass = 800,
			segments = {
				[1] = {x=0,y=0 } ,
				[2] = {x=self.textures[type]:getWidth(),y=0 } ,
				[3] = {x=0,y=self.textures[type]:getHeight() } ,
				[4] = {x=self.textures[type]:getWidth(),y=self.textures[type]:getHeight() } ,
			},
			xvel = 100,
			yvel = 0,
			score = 100,
		})
		collision:newShape(world.entities.trap[#world.entities.trap], "trap")

		return
	end


	table.insert(world.entities.trap, {
		--dimensions
		x = x or 0,
		y = y or 0,
		w = self.textures[type]:getWidth(),
		h = self.textures[type]:getHeight(),
		--properties
		group = "trap",
		type = type,
		falling = false,
		active = true,
		timer = 0.05,
		mass = 800,
		xvel = 0,
		yvel = 0,
		variant = type == "log" and (self.logs[variant] and variant or self:logvariant(x or 0, y or 0)) or nil,
	})
	collision:newShape(world.entities.trap[#world.entities.trap], "trap")

end


function traps:draw()
	local count = 0

	for i, trap in ipairs(world.entities.trap) do
		if world:inview(trap) and trap.active then
			count = count +1

			love.graphics.setColor(1,1,1,1)

			local texture = trap.variant and self.logs[trap.variant] or self.textures[trap.type]

			if trap.type == "brick"  then
				love.graphics.draw(texture, trap.x+trap.segments[1].x,trap.y+trap.segments[1].y,0, 1, 1)
				love.graphics.draw(texture, trap.x+trap.segments[2].x,trap.y+trap.segments[2].y,0, 1, 1)
				love.graphics.draw(texture, trap.x+trap.segments[3].x,trap.y+trap.segments[3].y,0, 1, 1)
				love.graphics.draw(texture, trap.x+trap.segments[4].x,trap.y+trap.segments[4].y,0, 1, 1)
			else
				if trap.falling then
					local wobble = 1.5
					love.graphics.draw(texture, trap.x+love.math.random(-wobble,wobble),trap.y,0, 1, 1)
				else
					love.graphics.draw(texture, trap.x,trap.y,0, 1, 1)
				end
			end

			if editing or debug then
				traps:drawdebug(trap, i)
			end

		end
	end

	world.traps = count
end


function traps:drawdebug(trap, i)
	love.graphics.setColor(1,0,0.60,0.39)
	love.graphics.rectangle(
		"line",
		trap.x,
		trap.y,
		trap.w,
		trap.h
	)

end



