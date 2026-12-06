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

materials = {}
materials.death = love.graphics.newImage("data/images/materials/death.png")
materials.death:setWrap("repeat","repeat")
-- lava: drawn in the game too, flowing (tools/genlava.py)
materials.lava = love.graphics.newImage("data/images/materials/lava.png")
materials.lava:setWrap("repeat","repeat")
materials.flow = { 12, 5 }  -- px a second the lava's texture drifts
materials.time = 0


entities:register("material", materials, {
	draworder = 130, updateorder = 30, saveorder = 130,
	tab = "Hazards",
	save = function(e)
		return "materials:add("..math.round(e.x)..","..math.round(e.y)..","..e.w..","..e.h..","..mapio.quote(e.type)..")"
	end,
})
entities:palette("death", "material", {
	drag = function(x, y, w, h) materials:add(x, y, w, h, "death") end,
	thumbarea = { 120, 60 },
})
entities:palette("lava", "material", {
	drag = function(x, y, w, h) materials:add(x, y, w, h, "lava") end,
	thumbarea = { 120, 60 },
})

function materials:add(x,y,w,h,t)
	table.insert(world.entities.material, {
		--position
		x = x or 0,
		y = y or 0,
		w = w or 10,
		h = h or 10,
		quad = love.graphics.newQuad( 0,0, w,h, (t == "lava" and materials.lava or materials.death):getDimensions() ),
		--properties
		group = "material",
		type = t
	})
end


function materials:update(dt)
	self.time = self.time + dt
	if mode == "editing" then return end
	for _, mat in ipairs(world.entities.material) do
		if world:inview(mat) then
			if collision:check(player.x,player.y,player.w,player.h,mat.x,mat.y,mat.w,mat.h) then
				if mat.type == "death" or mat.type == "lava" then
					player.y = mat.y-player.h
					player:die("death material @ x:".. math.floor(player.x) .. " y:"..math.floor(player.y))
				end
			end
		end
	end
end


function materials:draw()
	-- lava, in the game too: its texture drifting, a bright skin on top
	for _, mat in ipairs(world.entities.material) do
		if mat.type == "lava" and world:inview(mat) then
			local tw, th = self.lava:getDimensions()
			local ox, oy = (self.time * self.flow[1]) % tw, (self.time * self.flow[2]) % th
			mat.quad:setViewport(ox, oy, mat.w, mat.h)
			love.graphics.setColor(1,1,1,1)
			love.graphics.draw(self.lava, mat.quad, mat.x, mat.y)
			local glow = 0.75 + 0.25 * math.sin(self.time * 3 + mat.x * 0.01)
			love.graphics.setColor(1,0.85,0.4,0.8 * glow)
			love.graphics.rectangle("fill", mat.x, mat.y, mat.w, 3)
			love.graphics.setColor(1,0.5,0.1,0.35 * glow)
			love.graphics.rectangle("fill", mat.x, mat.y + 3, mat.w, 5)
			if editing or debug then
				love.graphics.setColor(0,0,0,1)
				love.graphics.rectangle("line",mat.x,mat.y,mat.w,mat.h)
			end
		end
	end

	if editing or debug then

		for i, mat in ipairs(world.entities.material) do
			if world:inview(mat) then
				if mat.type == "death" then

					love.graphics.setColor(0,0,0,0.39)
					love.graphics.rectangle("fill",mat.x,mat.y,mat.w,mat.h)
					love.graphics.setColor(0,0,0,1)
					love.graphics.rectangle("line",mat.x,mat.y,mat.w,mat.h)
					love.graphics.setColor(1,1,1,0.39)
					love.graphics.draw(self.death, mat.quad, mat.x,mat.y)
				end

			end
		end


	end
end



