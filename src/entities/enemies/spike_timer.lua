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
 
local spike_timer = enemies:register("spike_timer", {})
enemies.textures["spike_timer"] = {love.graphics.newImage( "data/images/enemies/spike.png"),}

function spike_timer:worldInsert(x,y,movespeed,movedist,dir,name)
	-- turned on its side (dir 1 or 3), its width and height swap
	local width = enemies.textures[name][1]:getWidth()
	local height = enemies.textures[name][1]:getHeight()
	if dir == 3 or dir == 1 then
		width, height = height, width
	end

	table.insert(world.entities.enemy, {		
		x = x or 0,
		y = y or 0,
		xorigin = x,
		yorigin = y,
		w = width,
		h = height,
		group = "enemy",
		type = name,
		alive = true,
		timer = 1.25,
		timer_cycle = love.math.random(0,125)/100,
		movedist = 0,
		dir = dir,
		movespeed = 0,
		movedist = 0,
		retract = 0,
		editor_canrotate = true
	})
end


-- the way it retracts, facing dir: 0 up, 1 right, 2 down, 3 left
spike_timer.retractdir = { [0] = {0,1}, {-1,0}, {0,-1}, {1,0} }

-- how far it retracts: its length along the way it faces
function spike_timer:travel(enemy)
	return enemy.dir % 2 == 0 and enemy.h or enemy.w
end

-- put it where it stands, retract from its origin (the extended position)
function spike_timer:place(enemy)
	local v = self.retractdir[enemy.dir % 4]
	local r = math.min(enemy.retract or 0, self:travel(enemy))
	enemy.x = enemy.xorigin + v[1] * r
	enemy.y = enemy.yorigin + v[2] * r
end


-- editor selection: the extended position; x, y move as the spike retracts
function spike_timer:selectbounds(enemy)
	return enemy.xorigin, enemy.yorigin, enemy.w, enemy.h
end


function spike_timer:checkCollision(enemy, dt)
	
	enemy.timer_cycle = math.max(0, enemy.timer_cycle - dt)
	if enemy.timer_cycle <= 0 then

		if world:inview(enemy) then
			sound:play(sound.effects["slice"])
		end
		
		enemy.switch = not enemy.switch
		enemy.timer_cycle = enemy.timer
		
	end
	
	local travel = self:travel(enemy)
	if enemy.switch then
		enemy.retract = math.max(0, enemy.retract - 400 *dt)
	else
		enemy.retract = math.min(travel, enemy.retract + 400 *dt)
	end
	self:place(enemy)
	
	-- NOT ACTIVE WHILST EDITING
	if mode == "game" and player.alive and collision:check(player.newX,player.newY,player.w,player.h,
		enemy.x+5,enemy.y+5,enemy.w-10,enemy.h-10) then
		
		if enemy.retract < travel then
			-- only die when entity is active
			player.yvel = -player.yvel
			player:die(enemy.type)
		end
	end

end


function spike_timer:draw(enemy) 
	local texture = enemies.textures[enemy.type][1]
	love.graphics.setColor(1,1,1,1)
	local x,y = camera:toCameraCoords(enemy.xorigin, enemy.yorigin)
	love.graphics.setScissor( x,y,enemy.w*camera.scale,enemy.h*camera.scale)
	-- placed here too, so a turn in the editor shows before it updates
	self:place(enemy)
	-- the texture points up; turned as a spike is
	if enemy.dir == 1 then
		love.graphics.draw(texture, enemy.x, enemy.y, math.rad(90), 1, 1, 0, enemy.w)
	elseif enemy.dir == 2 then
		love.graphics.draw(texture, enemy.x, enemy.y, 0, -1, -1, enemy.w, enemy.h)
	elseif enemy.dir == 3 then
		love.graphics.draw(texture, enemy.x, enemy.y, math.rad(-90), 1, 1, enemy.h, 0)
	else
		love.graphics.draw(texture, enemy.x, enemy.y, 0, 1, 1)
	end
	love.graphics.setScissor()
end


function spike_timer:drawdebug(enemy, i)
	--bounds
	love.graphics.setColor(1,0,0,1)
	love.graphics.rectangle("line", enemy.x+5, enemy.y+5, enemy.w-10, enemy.h-10)
	--the selectable area: where it stands extended (not its whole travel)
	love.graphics.setColor(1,0.78,0.39,1)
	love.graphics.rectangle("line", self:selectbounds(enemy))
end



