-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team
 
local hopper = enemies:register("hopper", { killable = true })
enemies.textures["hopper" ] = textures:load("data/images/enemies/hopper/")

function hopper:worldInsert(x,y,movespeed,movedist,dir,name)
	movedist = movedist or 200
	
	local texture = enemies.textures[name][1]
	table.insert(world.entities.enemy, {
		movespeed = movespeed or 100,
		movedist = movedist,
		movex = 1,
		dir = 0,
		xorigin = x,
		yorigin = y,
		x = love.math.random(x,x+movedist),
		y = y or 0,
		texture = texture,
		w = texture:getWidth(),
		h = texture:getHeight(),
		framecycle = 0,
		frame = 1,
		framedelay = 0.025,
		group = "enemy",
		type = name,
		xvel = 0,
		yvel = 0,
		alive = true,
		score = 100
	})
end


function hopper:checkCollision(enemy, dt)
	
	physics:applyGravity(enemy, dt)

	physics:movex(enemy, dt)	
	physics:crates(enemy,dt)
	physics:traps(enemy, dt)
	physics:platforms(enemy, dt)
	
	if enemy.carried then
		if enemy.x <= enemy.xorigin or enemy.x >= enemy.xorigin + enemy.movedist then
			enemy.yvel=600
		end
	end
	
	physics:update(enemy)
	
	-- NOT ACTIVE WHILST EDITING
	if mode == "game" and player.alive and collision:check(player.newX,player.newY,player.w,player.h,
		enemy.x+5,enemy.y+5,enemy.w-10,enemy.h-10) then
		
		-- landing on top, or a slide into it anywhere (one taller than
		-- twice the slide, or up a slope above it), kills it
		if collision:above(player,enemy) or player.sliding then
			if player.jumping or player.invincible or player.sliding then
				
				if player.sliding and player.carried then
					-- a slide along the ground carries on: no bounce (down a
					-- slope, the player's top is above its top). Falling onto
					-- it still sliding bounces, as a jump does
				elseif player.y > enemy.y then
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


function hopper:draw(enemy)
	love.graphics.setColor(1,1,1,1)
	if enemy.movespeed < 0 then
		love.graphics.draw(enemy.texture, enemy.x, enemy.y, 0, 1, 1)
	elseif enemy.movespeed > 0 then
		love.graphics.draw(enemy.texture, enemy.x+enemy.w, enemy.y, 0, -1, 1)
	end
end


function hopper:drawdebug(enemy, i)
	enemies:debugbox(enemy)
	enemies:debugpath(enemy)
end


