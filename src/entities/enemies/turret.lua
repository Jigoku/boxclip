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
	A security turret, fixed to a surface and unaffected by gravity. Its
	dir (0,1,2,3) is the way its top faces: up, right, down, left. Idle,
	it sweeps its head slowly with its lens dim. When the player comes in
	range, in its arc and not behind a platform, its alarm light comes on
	and it turns to track them, and when they get closer it fires shots
	at them. Shots stop on platforms and crates. A jump on it breaks it.
	The images are made by tools/genturret.py
--]]

local turret = enemies:register("turret", {})
turret.base = love.graphics.newImage("data/images/enemies/turret/base.png")
turret.head = love.graphics.newImage("data/images/enemies/turret/head.png")
enemies.textures["turret"] = { turret.base }

-- the head turns about this point of head.png, and on this point of
-- base.png (standing up, dir 0)
turret.headx, turret.heady = 12, 12
turret.socketx, turret.sockety = 22, 14
-- from the head's pivot to the muzzle
turret.muzzle = 27

-- it sees the player this far away, and fires at them this close
turret.range = 520
turret.firerange = 340
-- how far the head turns from facing straight out, either way (radians)
turret.arc = 1.75
-- how fast the head turns (radians a second) tracking, and sweeping idle
turret.turn = 2.6
turret.sweepturn = 0.9
-- seconds from seeing the player to the first shot, between shots, and
-- the alarm stays on after losing sight of them
turret.warmup = 0.5
turret.reload = 1.3
turret.forget = 1.2
-- fires when aimed this close to the player (radians)
turret.aimed = 0.12

-- shots: speed, seconds before they fade, and half their size
turret.shotspeed = 380
turret.shotlife = 3
turret.shotsize = 4

turret.score = 200


-- the smallest angle from a to b, -pi to pi
local function turnto(a, b)
	return (b - a + math.pi) % (2 * math.pi) - math.pi
end


function turret:worldInsert(x,y,movespeed,movedist,dir,name)
	dir = dir or 0
	local w, h = self.base:getWidth(), self.base:getHeight()
	if dir == 1 or dir == 3 then w, h = h, w end
	local enemy = {
		x = x or 0,
		y = y or 0,
		xorigin = x,
		yorigin = y,
		w = w,
		h = h,
		group = "enemy",
		type = name,
		alive = true,
		movespeed = 0,
		movedist = 0,
		dir = dir,
		editor_canrotate = true,
		score = self.score,
		-- the sweep starts at a different point for each turret
		sweep = love.math.random() * math.pi * 2,
		tracking = false,
		alarm = 0,
		lost = 0,
		cooldown = 0,
		flash = 0,
		blink = love.math.random() * 2,
		shots = {},
	}
	enemy.aim = self:facing(enemy)
	table.insert(world.entities.enemy, enemy)
end


-- the way its top faces, as an angle
function turret:facing(enemy)
	return (enemy.dir - 1) * math.pi / 2
end


-- where the head turns, in the world
function turret:pivot(enemy)
	local r = enemy.dir * math.pi / 2
	local ox = self.socketx - self.base:getWidth() / 2
	local oy = self.sockety - self.base:getHeight() / 2
	local c, s = math.cos(r), math.sin(r)
	return enemy.x + enemy.w / 2 + ox * c - oy * s, enemy.y + enemy.h / 2 + ox * s + oy * c
end


-- the angle a, kept within its arc
function turret:clamp(enemy, a)
	local face = self:facing(enemy)
	local rel = math.max(-self.arc, math.min(self.arc, turnto(face, a)))
	return face + rel
end


-- turn the head toward the angle a, by at most step
local function turntoward(enemy, a, step)
	local d = turnto(enemy.aim, a)
	enemy.aim = enemy.aim + math.max(-step, math.min(step, d))
	return math.abs(d)
end


-- whether a solid platform is in the way from x1,y1 to x2,y2
function turret:blocked(x1, y1, x2, y2)
	local dx, dy = x2 - x1, y2 - y1
	for _, p in ipairs(world.entities.platform) do
		if p.clip then
			-- the segment against the box, one axis at a time
			local t0, t1 = 0, 1
			local hit = true
			for axis = 1, 2 do
				local o, d, lo, hi
				if axis == 1 then o, d, lo, hi = x1, dx, p.x, p.x + p.w
				else o, d, lo, hi = y1, dy, p.y, p.y + p.h end
				if d == 0 then
					if o <= lo or o >= hi then hit = false break end
				else
					local a, b = (lo - o) / d, (hi - o) / d
					if a > b then a, b = b, a end
					t0, t1 = math.max(t0, a), math.min(t1, b)
					if t0 >= t1 then hit = false break end
				end
			end
			if hit then return true end
		end
	end
	return false
end


-- whether it can see the player: in range, in its arc and not behind a
-- platform; returns the angle to them and how far they are
function turret:sees(enemy, px, py)
	if not player.alive then return false end
	local tx, ty = player.x + player.w / 2, player.y + player.h / 2
	local dx, dy = tx - px, ty - py
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist > self.range then return false end
	local angle = math.atan2(dy, dx)
	if math.abs(turnto(self:facing(enemy), angle)) > self.arc then return false end
	if self:blocked(px, py, tx, ty) then return false end
	return true, angle, dist
end


function turret:fire(enemy, px, py)
	local c, s = math.cos(enemy.aim), math.sin(enemy.aim)
	table.insert(enemy.shots, {
		x = px + c * self.muzzle,
		y = py + s * self.muzzle,
		xvel = c * self.shotspeed,
		yvel = s * self.shotspeed,
		t = 0,
	})
	enemy.cooldown = self.reload
	enemy.flash = 0.08
	if world:inview(enemy) then sound:play(sound.effects["blip"]) end
end


-- whether a shot at x, y hits something solid: a platform or a crate
local function solid(x, y)
	for _, p in ipairs(world.entities.platform) do
		if p.clip and x > p.x and x < p.x + p.w and y > p.y and y < p.y + p.h then
			return true
		end
	end
	for _, c in ipairs(world.entities.crate) do
		if not c.destroyed and x > c.x and x < c.x + c.w and y > c.y and y < c.y + c.h then
			return true
		end
	end
	return false
end


function turret:updateshots(enemy, dt)
	local size = self.shotsize
	for i, shot in ripairs(enemy.shots) do
		shot.x = shot.x + shot.xvel * dt
		shot.y = shot.y + shot.yvel * dt
		shot.t = shot.t + dt
		if shot.t >= self.shotlife or solid(shot.x, shot.y) then
			table.remove(enemy.shots, i)
		elseif mode == "game" and player.alive and collision:check(player.x, player.y, player.w, player.h,
			shot.x - size, shot.y - size, size * 2, size * 2) then
			table.remove(enemy.shots, i)
			if not player.invincible then
				player:die(enemy.type)
			end
		end
	end
end


function turret:checkCollision(enemy, dt)
	self:updateshots(enemy, dt)
	enemy.flash = math.max(0, enemy.flash - dt)
	enemy.blink = (enemy.blink + dt) % 2
	enemy.sweep = enemy.sweep + dt * 0.7

	local px, py = self:pivot(enemy)
	local sees, angle, dist = false
	if mode == "game" then
		sees, angle, dist = self:sees(enemy, px, py)
	end

	if sees then
		if not enemy.tracking then
			enemy.tracking = true
			enemy.cooldown = math.max(enemy.cooldown, self.warmup)
			if world:inview(enemy) then sound:play(sound.effects["beep"]) end
		end
		enemy.lost = self.forget
		local off = turntoward(enemy, self:clamp(enemy, angle), self.turn * dt)
		enemy.cooldown = math.max(0, enemy.cooldown - dt)
		if dist <= self.firerange and off <= self.aimed and enemy.cooldown <= 0 then
			self:fire(enemy, px, py)
		end
	else
		enemy.cooldown = math.max(0, enemy.cooldown - dt)
		enemy.lost = math.max(0, enemy.lost - dt)
		if enemy.lost <= 0 then
			enemy.tracking = false
			-- sweep slowly to and fro
			local a = self:facing(enemy) + math.sin(enemy.sweep) * self.arc * 0.55
			turntoward(enemy, a, self.sweepturn * dt)
		end
	end
	-- the alarm light fades in and out
	enemy.alarm = enemy.tracking and math.min(1, enemy.alarm + dt * 6) or math.max(0, enemy.alarm - dt * 2)

	-- a jump on it breaks it
	if mode == "game" and player.alive and collision:check(player.newX,player.newY,player.w,player.h,
		enemy.x+4,enemy.y+4,enemy.w-8,enemy.h-8)
	and collision:above(player,enemy) and (player.jumping or player.invincible or player.sliding) then
		player.yvel = -player.jumpheight
		popups:add(enemy.x+enemy.w/2,enemy.y+enemy.h/2,"+"..enemy.score)
		player.score = player.score + enemy.score
		enemy.alive = false
		enemy.shots = {}
		sound:play(sound.effects["kill"])
		console:debug("enemy", "%s killed", enemy.type)
		joystick:vibrate(0.5,0.5,0.5)
		return true
	end
end


-- how bright the lens is, 0 to 1: a short blink every two seconds idle,
-- a fast flash with the alarm on
function turret:light(enemy)
	local idle = enemy.blink < 0.12 and 0.7 or 0.12
	local alarm = 0.7 + 0.3 * math.sin(world.time * 18)
	return idle + (alarm - idle) * enemy.alarm
end


function turret:draw(enemy)
	local bw, bh = self.base:getWidth(), self.base:getHeight()
	local px, py = self:pivot(enemy)
	love.graphics.setColor(1,1,1,1)
	love.graphics.draw(self.base, enemy.x + enemy.w / 2, enemy.y + enemy.h / 2, enemy.dir * math.pi / 2, 1, 1, bw / 2, bh / 2)

	-- the head, kept the right way up on either side
	local side = turnto(self:facing(enemy), enemy.aim) < 0 and -1 or 1
	-- it kicks back as it fires
	local kick = enemy.flash * 30
	local c, s = math.cos(enemy.aim), math.sin(enemy.aim)
	love.graphics.draw(self.head, px - c * kick, py - s * kick, enemy.aim, 1, side, self.headx, self.heady)

	-- the lens and its glow
	local glow = weather.glow
	local gw = glow:getWidth()
	local light = self:light(enemy)
	love.graphics.setColor(0.35 + 0.65 * light, 0.05 + 0.25 * light * light, 0.06 + 0.2 * light * light, 1)
	love.graphics.circle("fill", px - c * kick, py - s * kick, 2.6)
	love.graphics.setBlendMode("add")
	love.graphics.setColor(1, 0.12, 0.1, 0.25 + 0.6 * light * light)
	local gs = (14 + 30 * enemy.alarm) * (0.7 + 0.3 * light) / gw
	love.graphics.draw(glow, px - c * kick, py - s * kick, 0, gs, gs, gw / 2, gw / 2)

	-- the muzzle flash
	if enemy.flash > 0 then
		local mx, my = px + c * self.muzzle, py + s * self.muzzle
		local fs = 40 * enemy.flash / 0.08 / gw
		love.graphics.setColor(1, 0.5, 0.35, 1)
		love.graphics.draw(glow, mx, my, 0, fs, fs, gw / 2, gw / 2)
	end
	love.graphics.setBlendMode("alpha")
	love.graphics.setColor(1,1,1,1)
end


-- shots fly out of view of the turret, so they are drawn wherever it is
function turret:drawshots(enemy)
	if #enemy.shots == 0 then return end
	local glow = weather.glow
	local gw = glow:getWidth()
	local speed = self.shotspeed
	love.graphics.setBlendMode("add")
	for _, shot in ipairs(enemy.shots) do
		local fade = math.min(1, (self.shotlife - shot.t) / 0.3)
		-- a short trail behind it
		local tx, ty = shot.x - shot.xvel / speed * 14, shot.y - shot.yvel / speed * 14
		love.graphics.setColor(1, 0.15, 0.1, 0.5 * fade)
		love.graphics.setLineWidth(3)
		love.graphics.line(tx, ty, shot.x, shot.y)
		local gs = 26 / gw
		love.graphics.setColor(1, 0.18, 0.12, 0.8 * fade)
		love.graphics.draw(glow, shot.x, shot.y, 0, gs, gs, gw / 2, gw / 2)
		love.graphics.setColor(1, 0.85, 0.8, fade)
		love.graphics.circle("fill", shot.x, shot.y, 2.4)
	end
	love.graphics.setLineWidth(1)
	love.graphics.setBlendMode("alpha")
	love.graphics.setColor(1,1,1,1)
end


function turret:drawdebug(enemy, i)
	--bounds
	love.graphics.setColor(1,0,0,1)
	love.graphics.rectangle("line", enemy.x+4, enemy.y+4, enemy.w-8, enemy.h-8)
	--hitbox
	love.graphics.setColor(1,0.78,0.39,1)
	love.graphics.rectangle("line", enemy.x, enemy.y, enemy.w, enemy.h)

	-- the ranges it sees and fires in, while selected
	if enemy.selected then
		local px, py = self:pivot(enemy)
		local face = self:facing(enemy)
		love.graphics.setColor(1,0,1,0.39)
		love.graphics.arc("line", "pie", px, py, self.range, face - self.arc, face + self.arc)
		love.graphics.setColor(1,0.2,0.2,0.39)
		love.graphics.arc("line", "pie", px, py, self.firerange, face - self.arc, face + self.arc)
	end
end
