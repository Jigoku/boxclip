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
	A spider: a robotic claw hanging on a cable from a mount on a ceiling,
	placed at the mount. When the player passes beneath, within its reach
	(movedist, set with [ / ] in the editor) and not behind a platform, its
	alarm light comes on and it drops with its claws open. If it catches
	the player it closes on them and reels them up, lying down and
	helpless; at the top it hurts them (player:die, which a shield takes)
	and lets go. If it misses it climbs back. Either way it rests a moment
	before it can drop again. The images are made by tools/genspider.py
--]]

local spider = enemies:register("spider", {}, { movedist = 320 })
spider.mount = love.graphics.newImage("data/images/enemies/spider/mount.png")
spider.body = love.graphics.newImage("data/images/enemies/spider/body.png")
spider.claw = love.graphics.newImage("data/images/enemies/spider/claw.png")
enemies.textures["spider"] = { spider.body }

-- where the parts meet, in their images (see tools/genspider.py)
spider.cablex, spider.cabley = 15, 10     -- under the mount
spider.lensx, spider.lensy = 18, 15       -- on the body
spider.hingey, spider.hinges = 20, { 5, 31 }
spider.clawx, spider.clawy = 4, 3         -- the claw's own hinge

-- the cable hangs this far at rest
spider.rest = 14
-- how far either side of its cable it sees the player
spider.sight = 70
-- px/s: dropping, reeling the player in, and climbing back empty
spider.dropspeed = 800
spider.reelspeed = 240
spider.climbspeed = 300
-- seconds: at the bottom after a miss, and resting before another drop
spider.linger = 0.25
spider.cooldown = 1.2
-- claw angles (radians, out from hanging straight): at rest, open as it
-- drops, closed on the player; and how fast they move
spider.angles = { rest = 0.12, open = 0.7, shut = -0.18 }
spider.clawspeed = 9
-- the claws' reach below the body's top, holding the player
spider.grip = 34


function spider:worldInsert(x,y,movespeed,movedist,dir,name)
	local h = self.hingey + self.claw:getHeight() - self.clawy
	local enemy = {
		x = x or 0,
		y = y or 0,
		xorigin = x,
		yorigin = y,
		w = self.body:getWidth(),
		h = h,
		group = "enemy",
		type = name,
		alive = true,
		movespeed = 0,
		movedist = movedist or 320,
		reach = movedist or 320,
		dir = 0,
		state = "rest",
		length = self.rest,
		wait = 0,
		angle = self.angles.rest,
		alarm = 0,
		blink = love.math.random() * 2,
	}
	self:place(enemy)
	table.insert(world.entities.enemy, enemy)
end


-- where the cable leaves the mount
function spider:top(enemy)
	return enemy.xorigin + self.cablex, enemy.yorigin + self.cabley
end


-- put the body at the end of its cable
function spider:place(enemy)
	local cx, cy = self:top(enemy)
	enemy.x = cx - self.body:getWidth() / 2
	enemy.y = cy + enemy.length
	enemy.newX, enemy.newY = enemy.x, enemy.y
end


-- the fixed area to select it by in the editor: the mount and the body at
-- rest
function spider:selectbounds(enemy)
	local cx = enemy.xorigin + self.cablex
	local w = self.body:getWidth()
	return cx - w / 2, enemy.yorigin, w, self.cabley + self.rest + enemy.h
end


-- whether the player is beneath, in reach and in sight
function spider:sees(enemy)
	if not player.alive or player.grabbed then return false end
	local cx, cy = self:top(enemy)
	local px, py = player.x + player.w / 2, player.y + player.h / 2
	if math.abs(px - cx) > self.sight then return false end
	if py < cy or py > cy + self.rest + enemy.reach + enemy.h then return false end
	return not enemies:blocked(cx, cy, px, py)
end


-- whether the claws, open below the body, are on the player
function spider:catches(enemy)
	return collision:check(player.x, player.y, player.w, player.h,
		enemy.x - 4, enemy.y + self.hingey, enemy.w + 8, enemy.h - self.hingey)
end


-- hold the player under the claws, lying down
function spider:hold(enemy)
	player.x = enemy.x + enemy.w / 2 - player.w / 2
	player.y = enemy.y + self.grip
	player.newX, player.newY = player.x, player.y
	player.sliding, player.jumping, player.xvel, player.yvel = true, false, 0, 0
	collision:updateShape(player)
end


function spider:checkCollision(enemy, dt)
	enemy.blink = (enemy.blink + dt) % 2
	local want = self.angles.rest

	if editing or mode ~= "game" then
		-- still, at rest, in the editor
		enemy.state, enemy.length, enemy.wait, enemy.alarm = "rest", self.rest, 0, 0
		if player.grabbed == enemy then player.grabbed = nil end

	elseif enemy.state == "rest" then
		enemy.wait = math.max(0, enemy.wait - dt)
		if enemy.wait <= 0 and self:sees(enemy) then
			enemy.state = "drop"
			if world:inview(enemy) then sound:play(sound.effects["beep"]) end
		end

	elseif enemy.state == "drop" then
		want = self.angles.open
		enemy.length = math.min(self.rest + enemy.reach, enemy.length + self.dropspeed * dt)
		self:place(enemy)
		if player.alive and not player.grabbed and self:catches(enemy) then
			enemy.state = "reel"
			player.grabbed = enemy
			sound:play(sound.effects["slice"])
			joystick:vibrate(0.6, 0.6, 0.3)
		elseif enemy.length >= self.rest + enemy.reach then
			-- missed: a moment at the bottom, then back up
			enemy.state, enemy.wait = "miss", self.linger
		end

	elseif enemy.state == "miss" then
		want = self.angles.open
		enemy.wait = enemy.wait - dt
		if enemy.wait <= 0 then enemy.state = "climb" end

	elseif enemy.state == "reel" then
		want = self.angles.shut
		if player.grabbed ~= enemy or not player.alive then
			-- let go of (eg; the player died to something else)
			enemy.state = "climb"
		else
			enemy.length = math.max(self.rest, enemy.length - self.reelspeed * dt)
			self:place(enemy)
			self:hold(enemy)
			if enemy.length <= self.rest then
				-- pulled in: hurt, then let go
				player.grabbed = nil
				player.sliding = false
				player:die(enemy.type)
				enemy.state, enemy.wait = "rest", self.cooldown
			end
		end

	elseif enemy.state == "climb" then
		enemy.length = math.max(self.rest, enemy.length - self.climbspeed * dt)
		self:place(enemy)
		if enemy.length <= self.rest then
			enemy.state, enemy.wait = "rest", self.cooldown
		end
	end

	if enemy.state == "rest" then self:place(enemy) end

	-- the claws move toward where they should be
	local step = self.clawspeed * dt
	enemy.angle = enemy.angle + math.max(-step, math.min(step, want - enemy.angle))

	-- the alarm light is on while it hunts
	local hunting = enemy.state ~= "rest" and enemy.state ~= "climb"
	enemy.alarm = hunting and math.min(1, enemy.alarm + dt * 6) or math.max(0, enemy.alarm - dt * 2)
end


-- [ / ] set how far it reaches below its rest, in whole px
function spider:attribute(enemy, dir, dt)
	enemy.reach = math.max(40, enemy.reach + dir * 300 * dt)
	enemy.movedist = math.floor(enemy.reach + 0.5)
	return true
end


-- how bright the lens is, 0 to 1: a short blink every two seconds at
-- rest, a fast flash with the alarm on
function spider:light(enemy)
	local idle = enemy.blink < 0.12 and 0.7 or 0.12
	local alarm = 0.7 + 0.3 * math.sin(world.time * 18)
	return idle + (alarm - idle) * enemy.alarm
end


function spider:draw(enemy)
	local cx, cy = self:top(enemy)
	local bx, by = enemy.x, enemy.y

	-- the cable, dark with a lit edge
	love.graphics.setLineWidth(2)
	love.graphics.setColor(0.09, 0.09, 0.11, 1)
	love.graphics.line(cx, cy, cx, by + 2)
	love.graphics.setLineWidth(1)
	love.graphics.setColor(0.45, 0.47, 0.52, 1)
	love.graphics.line(cx - 0.5, cy, cx - 0.5, by + 2)

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(self.mount, enemy.xorigin, enemy.yorigin)

	-- the claws, behind the body: the left as drawn, hooking inward, the
	-- right mirrored; open swings them out
	local hl, hr = self.hinges[1], self.hinges[2]
	love.graphics.draw(self.claw, bx + hl, by + self.hingey, enemy.angle, 1, 1, self.clawx, self.clawy)
	love.graphics.draw(self.claw, bx + hr, by + self.hingey, -enemy.angle, -1, 1, self.clawx, self.clawy)

	love.graphics.draw(self.body, bx, by)

	-- the lens and its glow
	local lx, ly = bx + self.lensx, by + self.lensy
	local light = self:light(enemy)
	love.graphics.setColor(0.35 + 0.65 * light, 0.05 + 0.25 * light * light, 0.06 + 0.2 * light * light, 1)
	love.graphics.circle("fill", lx, ly, 2.8)
	local glow = weather.glow
	local gw = glow:getWidth()
	love.graphics.setBlendMode("add")
	love.graphics.setColor(1, 0.12, 0.1, 0.25 + 0.6 * light * light)
	local gs = (14 + 30 * enemy.alarm) * (0.7 + 0.3 * light) / gw
	love.graphics.draw(glow, lx, ly, 0, gs, gs, gw / 2, gw / 2)
	love.graphics.setBlendMode("alpha")
	love.graphics.setColor(1, 1, 1, 1)
end


function spider:drawdebug(enemy, i)
	local x, y, w, h = self:selectbounds(enemy)
	love.graphics.setColor(1,0.78,0.39,1)
	love.graphics.rectangle("line", x, y, w, h)

	-- where it sees the player, and how far it drops
	local cx, cy = self:top(enemy)
	local depth = self.rest + enemy.reach + enemy.h
	love.graphics.setColor(1,0,1,0.12)
	love.graphics.rectangle("fill", cx - self.sight, cy, self.sight * 2, depth)
	love.graphics.setColor(1,0,1,0.6)
	love.graphics.rectangle("line", cx - self.sight, cy, self.sight * 2, depth)
	love.graphics.line(cx - 10, cy + self.rest + enemy.reach, cx + 10, cy + self.rest + enemy.reach)
end
