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
 
local spikeball = enemies:register("spikeball", {})
enemies.textures["spikeball"] = { love.graphics.newImage( "data/images/enemies/spikeball.png"),}

-- angle: where on its circle it starts, in radians (0 is right of the
-- pivot, and it goes round anticlockwise); set with [ / ] in the editor
function spikeball:worldInsert(x,y,movespeed,movedist,dir,name,angle)
	angle = (angle or 0) % (math.pi * 2)
	table.insert(world.entities.enemy, {
		w = enemies.textures[name][1]:getWidth(),
		h = enemies.textures[name][1]:getHeight(),
		xorigin = x,
		yorigin = y,
		x = x or 0,
		y = y or 0,
		group = "enemy",
		type = name,
		speed = 3,
		alive = true,
		swing = 1,
		angleorigin = angle,
		angle = angle,
		radius = 200,
		movespeed = 0,
		movedist = 0,
		dir = 0,
	})
end


function spikeball:checkCollision(enemy, dt)
	
	
	-- it goes round in the game; in the editor it stays where it starts
	if editing then
		enemy.angle = enemy.angleorigin
	else
		enemy.angle = (enemy.angle - enemy.speed * dt) % (math.pi * 2)
	end

	enemy.newX = enemy.radius * math.cos(enemy.angle) + enemy.xorigin
	enemy.newY = enemy.radius * math.sin(enemy.angle) + enemy.yorigin
		
	physics:update(enemy)
	
	-- NOT ACTIVE WHILST EDITING
	if mode == "game" and player.alive and collision:check(player.newX,player.newY,player.w,player.h,
		enemy.x-enemy.w/2+5,enemy.y-enemy.h/2+5,enemy.w-10,enemy.h-10)  then
		
		if not player.invincible then
			player.yvel = -player.yvel
			player:die(enemy.type)
		end
	end
	
end



-- [ / ] turn where it starts, all the way round
function spikeball:attribute(enemy, dir, dt)
	enemy.angleorigin = (enemy.angleorigin - dir * 2 * dt) % (math.pi * 2)
	enemy.angle = enemy.angleorigin
	return true
end


function spikeball:draw(enemy)
	local texture = enemies.textures[enemy.type][1]
	love.graphics.setColor(1,1,1,1)
	chainlink:draw(enemy)
	
	--spin
	love.graphics.draw(texture, enemy.x, enemy.y, -enemy.angle*2,1,1,enemy.w/2,enemy.h/2)
	
	--no spin
	--love.graphics.draw(texture, enemy.x, enemy.y, 0,1,1,enemy.w/2,enemy.h/2)
end


function spikeball:drawdebug(enemy, i)
	local texture = enemies.textures[enemy.type]
	
	--bounds
	love.graphics.setColor(1,0,0,1)
	love.graphics.rectangle("line", enemy.x-texture[(enemy.frame or 1)]:getWidth()/2+5, enemy.y-texture[(enemy.frame or 1)]:getHeight()/2+5, texture[(enemy.frame or 1)]:getWidth()-10, texture[(enemy.frame or 1)]:getHeight()-10)
	--hitbox
	love.graphics.setColor(1,0.78,0.39,1)
	love.graphics.rectangle("line", enemy.x-texture[(enemy.frame or 1)]:getWidth()/2, enemy.y-texture[(enemy.frame or 1)]:getHeight()/2, texture[(enemy.frame or 1)]:getWidth(), texture[(enemy.frame or 1)]:getHeight())

	--waypoint
	love.graphics.setColor(1,0,1,0.39)
	love.graphics.line(enemy.xorigin,enemy.yorigin,enemy.x,enemy.y)	
	love.graphics.circle("line", enemy.xorigin,enemy.yorigin, enemy.radius,enemy.radius)	
	
	--selectable area in editor
	love.graphics.setColor(1,0,0,0.39)
	love.graphics.rectangle("line", 
		enemy.xorigin-chainlink.textures["origin"]:getWidth()/2,enemy.yorigin-chainlink.textures["origin"]:getHeight()/2,
		chainlink.textures["origin"]:getWidth(),chainlink.textures["origin"]:getHeight()
	)
end

