-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team
 
local icicle = enemies:register("icicle", {})
enemies.textures["icicle"] = { love.graphics.newImage( "data/images/enemies/icicle.png"),}
enemies:styles("icicle", "icicle")

function icicle:worldInsert(x,y,movespeed,movedist,dir,name)
	table.insert(world.entities.enemy, {		
		x = x or 0,
		y = y or 0,
		xorigin = x,
		yorigin = y,
		w = enemies.textures[name][1]:getWidth(),
		h = enemies.textures[name][1]:getHeight(),
		group = "enemy",
		type = name,
		alive = true,
		falling = false,
		yvel = 0,
		jumping = 0,
		movespeed = 0,
		movedist = 0,
		dir = 0,
	})
end


function icicle:checkCollision(enemy, dt)
	
	if enemy.falling then
					
		physics:applyGravity(enemy, dt)
		
		--kill enemies hit by icicle
		local i,e
		for i, e in ipairs(world.entities.enemy) do
			if e.alive and not (e.type == "icicle") then
				if collision:check(e.x,e.y,e.w,e.h,
				enemy.x,enemy.newY,enemy.w,enemy.h) then
					enemies:kill(e)
					sound:play(sound.effects["kill"])
					console:debug("enemy", "%s killed by %s", e.type, enemy.type)
				end
			end
		end
		
		--stop falling when colliding with platform
		local i,platform
		for i,platform in ipairs(world.entities.platform) do
				local floor
				local hit
				if platform.points then
					floor = collision.edgeat(platform, "floor", enemy.x + enemy.w / 2, enemy.y + enemy.h)
					hit = floor and enemy.newY + enemy.h >= floor
				else
					hit = collision:check(platform.x,platform.y,platform.w,platform.h,
						enemy.x,enemy.newY,enemy.w,enemy.h)
				end
				if hit then
					
					if platform.clip and not platform.movex and not platform.movey then
						-- landed: broken, harmless (kept an icicle, which
						-- saves where it hung)
						enemy.falling, enemy.landed = false, true
						sound:play(sound.effects["slice"])
						enemy.h = enemies.textures["icicle_d"][1]:getHeight()
						enemy.newY = platform.y-enemy.h
						if floor then enemy.newY = floor-enemy.h end
						joystick:vibrate(0.35,0.35,0.5)
					end
				end
			
		end
		
		physics:update(enemy)

	end
	
	-- NOT ACTIVE WHILST EDITING
	if mode == "game" and player.alive then
		if collision:check(player.newX,player.newY,player.w,player.h,
			enemy.x-50,enemy.y,enemy.w+50,enemy.h+200) and enemy.y == enemy.yorigin then
			enemy.falling = true
		end

		if collision:check(player.newX,player.newY,player.w,player.h,
			enemy.x+5,enemy.y+5,enemy.w-10,enemy.h-10) and enemy.falling then
			if not player.invincible then
				player.yvel = -player.yvel
				player:die(enemy.type)
			end
		end
	end

end


function icicle:draw(enemy)
	local texture = enemies:image(enemy, enemy.landed and "icicle_d" or "icicle")
	love.graphics.setColor(1,1,1,1)
	love.graphics.draw(texture, enemy.x, enemy.y, 0,1,1)
end

