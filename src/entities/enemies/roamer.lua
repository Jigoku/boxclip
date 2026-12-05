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
	roamer: walks in one direction with no fixed range, and turns
	around when it walks into something solid (a clipping platform,
	a crate or a brick). It does not turn at ledges, so it can walk
	off one and fall.

	dir is the starting direction: 3 (left) walks left, 1 (right)
	walks right; any other value takes it from the sign of movespeed.
	movedist is unused, but kept so maps save the usual arguments.
--]]

local roamer = enemies:register("roamer", {})

-- shares the walker's sprite sheet, tinted so the two can be told apart
roamer.sprite = love.graphics.newImage("data/images/enemies/walker/walker.png")
roamer.size = 50   -- size of each frame
roamer.frames = 62 -- total number of frames
roamer.tint = {1, 0.65, 0.4, 1}
enemies.textures["roamer"] = textures:loadsprite(roamer.sprite, roamer.size, roamer.frames)

function roamer:worldInsert(x,y,movespeed,movedist,dir,name)
	local speed = math.abs(movespeed or 100)
	if dir == 3 or (dir ~= 1 and (movespeed or 0) < 0) then
		dir = 3
	else
		dir = 1
	end

	table.insert(world.entities.enemy, {
		movespeed = dir == 3 and -speed or speed,
		movedist = movedist or 0,
		dir = dir,
		xorigin = x,
		yorigin = y,
		x = x,
		y = y or 0,
		texture = enemies.textures[name][1],
		w = self.size,
		h = self.size,
		framecycle = 0,
		frame = 1,
		framedelay = 0.005,
		group = "enemy",
		type = name,
		xvel = 0,
		yvel = 0,
		alive = true,
		score = 100
	})
end


function roamer:move(enemy, dt)
	if editing then
		-- stays where it was placed, so it can be selected and moved
		enemy.newX = enemy.xorigin
		enemy.x = enemy.xorigin
	else
		enemy.newX = enemy.x + enemy.movespeed *dt
	end
end


function roamer:checkCollision(enemy, dt)
	physics:applyGravity(enemy, dt)
	self:move(enemy, dt)

	-- the side checks in physics:crates, :traps and :platforms stop an
	-- object by setting xvel to 0, so a non-zero xvel going in tells
	-- whether a wall was hit
	local intended = enemy.newX
	enemy.xvel = 1
	physics:crates(enemy,dt)
	physics:traps(enemy, dt)
	physics:platforms(enemy, dt)
	local hitwall = enemy.xvel == 0
	enemy.xvel = 0

	if hitwall and not editing then
		-- walk away from whatever pushed it back
		if enemy.newX > intended then
			enemy.movespeed = math.abs(enemy.movespeed)
		elseif enemy.newX < intended then
			enemy.movespeed = -math.abs(enemy.movespeed)
		end
	end

	physics:update(enemy)

	-- fell out of the world
	if enemy.out_of_bounds and mode == "game" then
		enemy.alive = false
		console:debug("enemy", "%s fell out of bounds", enemy.type)
		return
	end

	-- NOT ACTIVE WHILST EDITING
	if mode == "game" and player.alive and collision:check(player.newX,player.newY,player.w,player.h,
		enemy.x+5,enemy.y+5,enemy.w-10,enemy.h-10) then
		-- if we land on top, kill enemy
		if collision:above(player,enemy) then
			if player.jumping or player.invincible or player.sliding then

				if player.y > enemy.y then
					player.yvel = -player.jumpheight
				elseif player.y < enemy.y then
					player.yvel = player.jumpheight
				end
				popups:add(enemy.x+enemy.w/2,enemy.y+enemy.h/2,"+"..enemy.score)
				player.score = player.score + enemy.score
				enemy.alive = false
				sound:play(sound.effects["kill"])
				console:debug("enemy", "%s killed", enemy.type)
				joystick:vibrate(0.5,0.5,0.5)
				return true

			else
				player:die(enemy.type)
			end
		end
	end
end


function roamer:draw(enemy)
	love.graphics.setColor(self.tint)
	if enemy.movespeed < 0 then
		love.graphics.draw(self.sprite, enemy.texture, enemy.x, enemy.y, 0, 1, 1)
	else
		love.graphics.draw(self.sprite, enemy.texture , enemy.x+enemy.w, enemy.y, 0, -1, 1)
	end
end


function roamer:drawdebug(enemy, i)
	--bounds
	love.graphics.setColor(1,0,0,1)
	love.graphics.rectangle("line", enemy.x+5, enemy.y+5, enemy.w-10, enemy.h-10)

	--hitbox
	love.graphics.setColor(1,0.78,0.39,1)
	love.graphics.rectangle("line", enemy.x, enemy.y, enemy.w, enemy.h)

	--starting direction
	local cx, cy = enemy.x + enemy.w/2, enemy.y - 10
	local s = enemy.dir == 3 and -1 or 1
	love.graphics.setColor(1,0,1,1)
	love.graphics.line(cx - 15*s, cy, cx + 15*s, cy)
	love.graphics.polygon("fill", cx + 15*s, cy - 5, cx + 22*s, cy, cx + 15*s, cy + 5)
end
