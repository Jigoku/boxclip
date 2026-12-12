-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

local walker = enemies:register("walker", { killable = true })

walker.sprite = love.graphics.newImage("data/images/enemies/walker/walker.png")
walker.size = 50   -- size of each frame
walker.frames = 62 -- total number of frames
enemies.textures["walker"] = textures:loadsprite(walker.sprite, walker.size, walker.frames)

function walker:worldInsert(x,y,movespeed,movedist,dir,name)
	movedist = movedist or 200
	table.insert(world.entities.enemy, {
		movespeed = movespeed or 100,
		movedist = movedist,
		movex = 1,
		dir = 0,
		xorigin = x,
		yorigin = y,
		x = love.math.random(x,x+movedist),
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


function walker:checkCollision(enemy, dt)
	physics:applyGravity(enemy, dt)
	physics:movex(enemy, dt)
	physics:crates(enemy,dt)
	physics:traps(enemy, dt)
	physics:platforms(enemy, dt)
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


function walker:draw(enemy)
	love.graphics.setColor(1,1,1,1)
	if enemy.movespeed < 0 then
		love.graphics.draw(self.sprite, enemy.texture, enemy.x, enemy.y, 0, 1, 1)
	elseif enemy.movespeed > 0 then
		love.graphics.draw(self.sprite, enemy.texture , enemy.x+enemy.w, enemy.y, 0, -1, 1)
	end
end


function walker:drawdebug(enemy, i)
	enemies:debugbox(enemy)
	enemies:debugpath(enemy, enemy.xorigin, enemy.y, enemy.movedist + self.size, self.size)
end

