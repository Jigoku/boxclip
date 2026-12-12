-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team
 
local bee = enemies:register("bee", { killable = true })
enemies.textures["bee"] = textures:load("data/images/enemies/bee/")

function bee:worldInsert(x,y,movespeed,movedist,dir,name)
	movedist = movedist or 400
	
	local texture = enemies.textures[name][1]
	table.insert(world.entities.enemy, {
		movespeed = movespeed or 100,
		movedist = movedist,
		movex = 1,
		xorigin = x,
		yorigin = y,
		ticks = love.math.random(100),
		yspeed = 0.01,
		x = love.math.random(x,x+movedist),
		y = y or 0,
		texture = texture,
		w = texture:getWidth(),
		h = texture:getHeight(),
		framecycle = 0,
		frame = 1,
		framedelay = 0.05,
		group = "enemy",
		type = name,
		xvel = 0,
		yvel = 0,
		dir = 0,
		alive = true,
		score = 150,
	})
end


-- editor selection: the whole path, including the bob, which moves y
-- between yorigin+10 and yorigin+30 (see checkCollision)
function bee:selectbounds(enemy)
	return enemy.xorigin, enemy.yorigin+10, enemy.movedist+enemy.w, enemy.h+20
end


function bee:checkCollision(enemy, dt)
	
	enemy.y = enemy.yorigin - (10*math.sin(enemy.ticks*enemy.yspeed*math.pi)) + 20
	enemy.ticks = enemy.ticks + dt * 60 -- frames at 60 fps, so it bobs by time
	physics:movex(enemy, dt)
	physics:update(enemy)
	
	-- NOT ACTIVE WHILST EDITING
	if mode == "game" and player.alive and collision:check(player.newX,player.newY,player.w,player.h,
		enemy.x+5,enemy.y+5,enemy.w-10,enemy.h-10) then

		if player.jumping or player.invincible then			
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
		else			
			-- otherwise we die
			player:die(enemy.type)
		end
	end
	
end


function bee:draw(enemy)
	love.graphics.setColor(1,1,1,1)
	if enemy.movespeed < 0 then
		love.graphics.draw(enemy.texture, enemy.x, enemy.y, 0, 1, 1)
	elseif enemy.movespeed > 0 then
		love.graphics.draw(enemy.texture, enemy.x+enemy.w, enemy.y, 0, -1, 1)
	end
end

function bee:drawdebug(enemy, i)
	enemies:debugbox(enemy)
	enemies:debugpath(enemy)
end


