-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

--[[
	The brute, a boss: a rock golem that stands its ground and throws
	boulders. Idle until the player comes in range and in sight, it then
	fights on (in sight or not): a windup with a boulder held overhead, a
	throw at where the player is, a pause, and again. After movedist
	throws it tires, kneeling for a while: a jump on it then costs it one
	health, and the player bounces off. Hit or not it gets back up, a
	little faster after each hit. At no health it's beaten, and the gates
	waiting on it open (gates.lua). Touched outside tired, it kills.

	Its one save line has no arguments of its own, so its throws before it
	tires are fitted into movedist ([ / ] in the editor). Its link id is
	e.link, as any killable enemy's (enemies:add); maps saved before that
	kept it in movespeed, which it's still read from. It doesn't move, so
	movespeed is always 0. It fights only in game mode.
	The images are made by tools/genbrute.py
--]]

local brute = enemies:register("brute", { killable = true }, { movedist = 3, movespeed = 0 })
brute.path = "data/images/enemies/brute/"
brute.images = {
	idle = love.graphics.newImage(brute.path .. "idle.png"),
	windup = love.graphics.newImage(brute.path .. "windup.png"),
	tired = love.graphics.newImage(brute.path .. "tired.png"),
}
brute.boulder = love.graphics.newImage(brute.path .. "boulder.png")
enemies.textures["brute"] = { brute.images.idle }

-- it starts fighting with the player this close (from its head) and in
-- sight
brute.range = 700
-- seconds: holding a boulder up before a throw, the pause after one, a
-- boulder's flight to where the player was, kneeling tired, and the
-- flash after a hit (no damage taken meanwhile)
brute.windup = 0.6
brute.pause = 0.7
brute.flight = 1.1
brute.tiredtime = 2.5
brute.hurttime = 0.4
-- each hit taken shortens the windup and pause by this much, down to
-- fastest of them
brute.quicken = 0.12
brute.fastest = 0.5
brute.health = 5
brute.score = 2000
-- throws before it tires: 1 to 9
brute.minthrows, brute.maxthrows = 1, 9

-- boulders: their pull down (px/s², screen y down), half their size, and
-- seconds before one that hit nothing is gone
brute.gravity = 900
brute.radius = 13
brute.boulderlife = 4
-- crumbs of a broken boulder: how many, and how long they last
brute.crumbs = 6
brute.crumblife = 0.8

-- where the boulder is held overhead in windup.png, facing right
brute.holdx, brute.holdy = 49, -4
-- how much lower its top is kneeling (tired.png)
brute.kneel = 34


function brute:worldInsert(x, y, movespeed, movedist, dir, name)
	local w, h = self.images.idle:getDimensions()
	local throws = math.max(self.minthrows, math.min(self.maxthrows, math.floor(tonumber(movedist) or 3)))
	table.insert(world.entities.enemy, {
		x = x or 0,
		y = y or 0,
		xorigin = x,
		yorigin = y,
		w = w,
		h = h,
		xvel = 0,
		yvel = 0,
		group = "enemy",
		type = name,
		alive = true,
		-- its throws before it tires, and an old map's link id (see the top)
		movespeed = 0,
		link = (tonumber(movespeed) or 0) >= 1 and math.floor(movespeed) or nil,
		movedist = throws,
		throwsheld = throws + 0.5,
		dir = dir or 0,
		facing = -1,
		score = self.score,
		-- the fight: its state and time left in it, throws since it last
		-- tired, hits taken, health and the bar's eased lost part
		state = "idle",
		timer = 0,
		fighting = false,
		thrown = 0,
		hits = 0,
		health = self.health,
		shown = self.health,
		flash = 0,
		shots = {},
		crumbs = {},
	})
end


-- a windup or pause, quicker after each hit
function brute:quick(e, t)
	return t * math.max(self.fastest, 1 - self.quicken * e.hits)
end


-- the middle of its head, where it looks from
function brute:head(e)
	return e.x + e.w / 2, e.y + 20
end


-- where it holds a boulder overhead
function brute:hold(e)
	local x = e.facing > 0 and self.holdx or e.w - self.holdx
	return e.x + x, e.y + self.holdy
end


-- the box that hurts the player, or is jumped on when it's tired
function brute:hitbox(e)
	local top = (e.state == "tired" or e.state == "hurt") and self.kneel or 8
	return e.x + 10, e.y + top, e.w - 20, e.h - top
end


-- the fraction (0 to 1) along the step from x1, y1 to x2, y2 where it
-- first meets the box x, y, w, h grown by r, or nil
local function segbox(x1, y1, x2, y2, x, y, w, h, r)
	local lo, hi = 0, 1
	local dx, dy = x2 - x1, y2 - y1
	for axis = 1, 2 do
		local o, d, a, b
		if axis == 1 then o, d, a, b = x1, dx, x - r, x + w + r
		else o, d, a, b = y1, dy, y - r, y + h + r end
		if d == 0 then
			if o <= a or o >= b then return nil end
		else
			local t0, t1 = (a - o) / d, (b - o) / d
			if t0 > t1 then t0, t1 = t1, t0 end
			lo, hi = math.max(lo, t0), math.min(hi, t1)
			if lo > hi then return nil end
		end
	end
	return lo
end


-- where along a boulder's step from x1, y1 to x2, y2 it first hits
-- something solid: a solid platform (a shaped one by its outline), the
-- top of a one-way one coming down, a crate or a shut gate; or nil
function brute:solidat(x1, y1, x2, y2)
	local r = self.radius * 0.6
	local first
	local function hit(t) if t and (not first or t < first) then first = t end end
	for _, p in ipairs(world.entities.platform) do
		if p.clip then
			if p.points then
				if collision.inpoly(p, x2, y2) then hit(1) end
			else
				hit(segbox(x1, y1, x2, y2, p.x, p.y, p.w, p.h, r))
			end
		elseif y2 > y1 and y1 + r <= p.y and y2 + r > p.y then
			local t = (p.y - y1 - r) / (y2 - y1)
			local x = x1 + (x2 - x1) * t
			if x > p.x and x < p.x + p.w then hit(t) end
		end
	end
	for _, c in ipairs(world.entities.crate) do
		if not c.destroyed then hit(segbox(x1, y1, x2, y2, c.x, c.y, c.w, c.h, r)) end
	end
	for _, g in ipairs(world.entities.gate) do
		local x, y, w, h = gates:solid(g)
		if x then hit(segbox(x1, y1, x2, y2, x, y, w, h, r)) end
	end
	return first
end


-- throw a boulder from overhead at where the player is, landing there
-- after flight seconds
function brute:throw(e)
	local x0, y0 = self:hold(e)
	local tx, ty = player.x + player.w / 2, player.y + player.h / 2
	local t = self.flight
	table.insert(e.shots, {
		x0 = x0, y0 = y0,
		vx = (tx - x0) / t,
		-- screen y is down, so the pull adds: y0 + vy t + g t² / 2 = ty
		vy = (ty - y0) / t - self.gravity * t / 2,
		t = 0,
		x = x0, y = y0,
		spin = 0,
	})
	if world:inview(e) then sound:play(sound.effects["bounce"]) end
end


-- a boulder at x, y breaks into crumbs
function brute:shatter(e, x, y)
	for i = 1, self.crumbs do
		local a = -math.pi * (i - 0.5) / self.crumbs
		local speed = 120 + love.math.random() * 160
		table.insert(e.crumbs, {
			x = x, y = y,
			xvel = math.cos(a) * speed,
			yvel = math.sin(a) * speed,
			size = 3 + love.math.random() * 4,
			spin = love.math.random() * 6,
			t = 0,
		})
	end
	if world:inview({ x = x - 20, y = y - 20, w = 40, h = 40 }) then sound:play(sound.effects["brick"]) end
end


-- boulders follow their arc (the same at any frame rate: their place is
-- worked out from when and where they were thrown) and hit what their
-- step from the last place crosses; crumbs fall and fade
function brute:updateshots(e, dt)
	local r, g = self.radius, self.gravity
	for i, s in ripairs(e.shots) do
		s.t = s.t + dt
		local x = s.x0 + s.vx * s.t
		local y = s.y0 + s.vy * s.t + g * s.t * s.t / 2
		s.spin = s.spin + s.vx / r * dt
		local hits = mode == "game" and player.alive
			and segbox(s.x, s.y, x, y, player.x, player.y, player.w, player.h, r * 0.8)
		local solid = self:solidat(s.x, s.y, x, y)
		if hits and (not solid or hits <= solid) then
			table.remove(e.shots, i)
			self:shatter(e, s.x + (x - s.x) * hits, s.y + (y - s.y) * hits)
			if not player.invincible then player:die(e.type) end
		elseif solid then
			table.remove(e.shots, i)
			self:shatter(e, s.x + (x - s.x) * solid, s.y + (y - s.y) * solid)
		elseif s.t >= self.boulderlife or y > world.deadzone then
			table.remove(e.shots, i)
		else
			s.x, s.y = x, y
		end
	end
	for i, c in ripairs(e.crumbs) do
		c.t = c.t + dt
		if c.t >= self.crumblife then
			table.remove(e.crumbs, i)
		else
			c.yvel = c.yvel + g * dt
			c.x, c.y = c.x + c.xvel * dt, c.y + c.yvel * dt
		end
	end
end


-- beaten, and what it threw is gone
function brute:kill(e)
	e.shots, e.crumbs = {}, {}
	e.fighting = false
end


-- [ / ] set its throws before it tires, 1 to 9: held, a few a second
function brute:attribute(e, dir, dt)
	e.throwsheld = math.max(self.minthrows, math.min(self.maxthrows + 0.99, (e.throwsheld or e.movedist + 0.5) + dir * 4 * dt))
	e.movedist = math.floor(e.throwsheld)
	return true
end


-- whether the player, moving to newX, newY, comes down onto the top of
-- box x, y, w, h (their feet above it before)
local function ontop(x, y, w, h)
	return collision:check(player.newX, player.newY, player.w, player.h, x, y, w, h)
		and player.y + player.h <= y + 16 and player.yvel <= 0
end


function brute:checkCollision(e, dt)
	-- it stands where it is: gravity only
	e.newX = e.x
	physics:applyGravity(e, dt)
	physics:crates(e, dt)
	physics:traps(e, dt)
	physics:platforms(e, dt)
	physics:update(e)

	self:updateshots(e, dt)
	e.flash = math.max(0, e.flash - dt)
	-- the bar's lost part shrinks after a hit
	e.shown = math.max(e.health, e.shown - dt * 1.5)

	if mode ~= "game" then return end

	local hx, hy = self:head(e)
	local px, py = player.x + player.w / 2, player.y + player.h / 2
	if e.state == "idle" then
		local dx, dy = px - hx, py - hy
		if player.alive and dx * dx + dy * dy <= self.range * self.range and not enemies:blocked(hx, hy, px, py) then
			e.fighting = true
			e.state, e.timer = "windup", self:quick(e, self.windup)
			console:debug("enemy", "brute fights")
		end
		return self:touch(e)
	end

	-- it turns to face the player, but for kneeling
	if e.state ~= "tired" and e.state ~= "hurt" then
		e.facing = px < e.x + e.w / 2 and -1 or 1
	end

	e.timer = e.timer - dt
	if e.state == "windup" and e.timer <= 0 then
		self:throw(e)
		e.thrown = e.thrown + 1
		e.state, e.timer = "throw", self:quick(e, self.pause)
	elseif e.state == "throw" and e.timer <= 0 then
		if e.thrown >= e.movedist then
			e.thrown = 0
			e.state, e.timer = "tired", self.tiredtime
		else
			e.state, e.timer = "windup", self:quick(e, self.windup)
		end
	elseif (e.state == "tired" or e.state == "hurt") and e.timer <= 0 then
		-- back up, and on with the fight
		e.state, e.timer = "windup", self:quick(e, self.windup)
	end

	return self:touch(e)
end


-- the player against it: a jump on it while it's tired hits it, else a
-- touch kills them
function brute:touch(e)
	if not player.alive then return end
	local x, y, w, h = self:hitbox(e)
	if e.state == "tired" then
		if ontop(x, y, w, h) and (player.jumping or player.sliding) then
			self:hit(e, y)
			return true
		end
	end
	if e.state ~= "tired" and collision:check(player.newX, player.newY, player.w, player.h, x, y, w, h) then
		if not player.invincible then player:die(e.type) end
	end
end


-- jumped on while tired: one health less, the player bounced off its top
-- at y; beaten at none
function brute:hit(e, y)
	player.newY = y - player.h - physics.gap
	player.y = player.newY
	player.yvel = player.jumpheight
	player.jumping = true
	player.sliding = false
	e.health = e.health - 1
	e.hits = e.hits + 1
	e.flash = self.hurttime
	joystick:vibrate(0.5, 0.5, 0.4)
	camera:shake(6, 1, 30, 'XY')
	if e.health <= 0 then
		popups:add(e.x + e.w / 2, e.y + e.h / 2, "+" .. e.score)
		player.score = player.score + e.score
		enemies:kill(e)
		sound:play(sound.effects["kill"])
		console:debug("enemy", "brute beaten")
	else
		e.state, e.timer = "hurt", self.hurttime
		sound:play(sound.effects["hit"])
		console:debug("enemy", "brute hit, %d health left", e.health)
	end
end


function brute:draw(e)
	local img = self.images.idle
	if e.state == "windup" then img = self.images.windup
	elseif e.state == "tired" or e.state == "hurt" then img = self.images.tired end

	-- a hit flashes it red; tired it pants and flickers
	local sy = 1
	if e.flash > 0 and math.floor(e.flash * 20) % 2 == 0 then
		love.graphics.setColor(1, 0.35, 0.3, 1)
	elseif e.state == "tired" then
		sy = 1 + 0.03 * math.sin(world.time * 9)
		local b = 0.75 + 0.25 * math.sin(world.time * 14)
		love.graphics.setColor(b, b, b, 1)
	else
		love.graphics.setColor(1, 1, 1, 1)
	end
	local w, h = img:getDimensions()
	-- drawn from its feet, facing the way it faces (the art faces right)
	love.graphics.draw(img, e.x + e.w / 2, e.y + e.h, 0, e.facing, sy, w / 2, h)

	if e.state == "windup" then
		local x, y = self:hold(e)
		local bw = self.boulder:getWidth()
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(self.boulder, x, y, 0, 1, 1, bw / 2, bw / 2)
	end
	love.graphics.setColor(1, 1, 1, 1)
end


-- boulders fly out of view of the brute, so they're drawn wherever it is
function brute:drawshots(e)
	if #e.shots == 0 and #e.crumbs == 0 then return end
	local bw = self.boulder:getWidth()
	love.graphics.setColor(1, 1, 1, 1)
	for _, s in ipairs(e.shots) do
		love.graphics.draw(self.boulder, s.x, s.y, s.spin, 1, 1, bw / 2, bw / 2)
	end
	for _, c in ipairs(e.crumbs) do
		local fade = 1 - c.t / self.crumblife
		local s = c.size / bw * 1.6
		love.graphics.setColor(1, 1, 1, fade)
		love.graphics.draw(self.boulder, c.x, c.y, c.spin + c.t * 8, s, s, bw / 2, bw / 2)
	end
	love.graphics.setColor(1, 1, 1, 1)
end


function brute:drawdebug(e, i)
	local x, y, w, h = self:hitbox(e)
	entities:debugbox(e.x, e.y, e.w, e.h, enemies.debugcolours.bounds)
	entities:debugbox(x, y, w, h, enemies.debugcolours.hitbox)
	-- where it starts to fight, while selected
	if e.selected then
		local hx, hy = self:head(e)
		love.graphics.setColor(1, 0, 1, 0.39)
		love.graphics.circle("line", hx, hy, self.range)
	end
end


-- the nearest brute fighting (started, alive) in game mode, if any
function brute:nearest()
	local best, bestd
	local px, py = player.x + player.w / 2, player.y + player.h / 2
	for _, e in ipairs(world.entities.enemy) do
		if e.type == "brute" and e.alive and e.fighting then
			local d = (e.x + e.w / 2 - px) ^ 2 + (e.y + e.h / 2 - py) ^ 2
			if not bestd or d < bestd then best, bestd = e, d end
		end
	end
	return best
end


-- its health bar, top centre of the screen, while it fights (the nearest
-- one's, if more than one is)
function brute:drawhud(e)
	if mode ~= "game" or not e.fighting or self:nearest() ~= e then return end
	local c = ui.theme.colors
	local bw, bh = 360, 14
	local x = math.floor((love.graphics.getWidth() - bw) / 2)
	local y = 44
	love.graphics.setFont(fonts.hud)
	local label = "BRUTE"
	local lw = fonts.hud:getWidth(label)
	love.graphics.setColor(0, 0, 0, 0.6)
	love.graphics.print(label, x + (bw - lw) / 2 + 1, y - 22 + 1)
	ui.color(c.eyebrowworld)
	love.graphics.print(label, x + (bw - lw) / 2, y - 22)

	-- the bar: its back, the part just lost (eased away), what's left
	ui.color(c.shadow)
	love.graphics.rectangle("fill", x - 3, y - 3, bw + 6, bh + 6, 4)
	ui.color(c.panel)
	love.graphics.rectangle("fill", x, y, bw, bh, 2)
	ui.color(c.cursormark)
	love.graphics.rectangle("fill", x, y, bw * e.shown / self.health, bh, 2)
	ui.color(c.error)
	love.graphics.rectangle("fill", x, y, bw * e.health / self.health, bh, 2)
	-- a notch between each point of health
	ui.color(c.shadow)
	for i = 1, self.health - 1 do
		local nx = x + math.floor(bw * i / self.health)
		love.graphics.rectangle("fill", nx - 1, y, 2, bh)
	end
	ui.color(c.border)
	love.graphics.rectangle("line", x, y, bw, bh, 2)
	love.graphics.setColor(1, 1, 1, 1)
end
