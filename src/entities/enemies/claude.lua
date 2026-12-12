-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

--[[
	claude: a blocky coral pixel critter, like an arcade space invader,
	that patrols like a walker and hops as it goes, a pause on the ground
	between hops (a little random, so a group of them isn't in step). Landed on from above, it's killed; touched
	otherwise, it kills. Art from tools/genclaude.py
--]]

local claude = enemies:register("claude", { killable = true })

claude.hopheight = 90 -- px, a hop's height
claude.hopwait = 0.8  -- s on the ground between hops (up to a third more)
claude.squash = 0.15  -- s before a hop it crouches

claude.frames = {}
for _, name in ipairs({ "idle", "step", "squash", "jump" }) do
	claude.frames[name] = love.graphics.newImage("data/images/enemies/claude/" .. name .. ".png")
end
-- one texture, so enemies:update doesn't cycle frames: the pose is drawn
enemies.textures["claude"] = { claude.frames.idle }


-- s on the ground before the next hop
local function wait()
	return claude.hopwait * (1 + love.math.random() / 3)
end


function claude:worldInsert(x, y, movespeed, movedist, dir, name)
	movedist = movedist or 200
	local texture = self.frames.idle
	table.insert(world.entities.enemy, {
		movespeed = movespeed or 100,
		movedist = movedist,
		movex = 1,
		dir = 0,
		xorigin = x,
		yorigin = y,
		x = love.math.random(x, x + movedist),
		y = y or 0,
		texture = texture,
		w = texture:getWidth(),
		h = texture:getHeight(),
		framecycle = 0,
		frame = 1,
		framedelay = 0,
		group = "enemy",
		type = name,
		xvel = 0,
		yvel = 0,
		alive = true,
		score = 150,
		hop = wait(),   -- s left on the ground before it hops
		walked = 0,     -- px walked, for its step
	})
end


-- the y its area is measured from: where it is, falling (eg; placed in
-- the air, it drops to the ground) or walking; while it hops, the ground
-- the hop left from, so the area stays put in the editor
function claude:base(enemy)
	return enemy.hopfrom or enemy.y
end

-- its whole patrol, and as high as it hops
function claude:selectbounds(enemy)
	return enemy.xorigin, self:base(enemy) - self.hopheight, enemy.movedist + enemy.w, enemy.h + self.hopheight
end


function claude:checkCollision(enemy, dt)
	physics:applyGravity(enemy, dt)
	physics:movex(enemy, dt)
	physics:crates(enemy, dt)
	physics:traps(enemy, dt)
	physics:platforms(enemy, dt)

	-- on the ground (carried: physics found it standing this update)
	if enemy.carried then
		enemy.hopfrom = nil
		enemy.hop = enemy.hop - dt
		if enemy.hop <= 0 then
			enemy.hopfrom = enemy.y
			enemy.yvel = math.sqrt(2 * world.gravity * self.hopheight)
			enemy.newY = enemy.y - enemy.yvel * dt
			enemy.hop = wait()
		end
	end
	enemy.walked = enemy.walked + math.abs(enemy.movespeed) * dt
	enemy.grounded = enemy.carried

	physics:update(enemy)

	-- not while editing
	if mode == "game" and player.alive and collision:check(player.newX, player.newY, player.w, player.h,
		enemy.x + 6, enemy.y + 6, enemy.w - 12, enemy.h - 8) then
		-- landed on from above: killed
		if collision:above(player, enemy) or player.sliding then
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
				popups:add(enemy.x + enemy.w / 2, enemy.y + enemy.h / 2, "+" .. enemy.score)
				player.score = player.score + enemy.score
				enemy.alive = false
				sound:play(sound.effects["kill"])
				console:debug("enemy", "%s killed", enemy.type)
				joystick:vibrate(0.5, 0.5, 0.5)
				return true
			else
				player:die(enemy.type)
			end
		end
	end
end


-- its pose: in the air stretched, crouched just before a hop, else
-- stepping as it walks
function claude:pose(enemy)
	if enemy.grounded == false then return self.frames.jump end
	if enemy.hop and enemy.hop < self.squash then return self.frames.squash end
	if math.floor((enemy.walked or 0) / 12) % 2 == 1 then return self.frames.step end
	return self.frames.idle
end


function claude:draw(enemy)
	love.graphics.setColor(1, 1, 1, 1)
	local img = self:pose(enemy)
	-- facing the way it's going
	if enemy.movespeed < 0 then
		love.graphics.draw(img, enemy.x, enemy.y, 0, 1, 1)
	else
		love.graphics.draw(img, enemy.x + enemy.w, enemy.y, 0, -1, 1)
	end
end


function claude:drawdebug(enemy, i)
	enemies:debugbox(enemy)
	enemies:debugpath(enemy, enemy.xorigin, self:base(enemy), enemy.movedist + enemy.w, enemy.h)
end
