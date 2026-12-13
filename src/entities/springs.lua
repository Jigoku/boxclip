-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

springs = {}

--[[
	Springs: a pad on a coil, standing on a surface, facing dir (0,1,2,3:
	up, right, down, left). The player touching one is thrown the way it
	faces (coins and pickups too), and the pad shoots out, stretching the coil, then wobbles back.
	The images are made by tools/gensprings.py: the whole spring at rest
	(its size and palette thumbnail), and the parts it is drawn from
--]]

springs.path = "data/images/springs/"

-- the kinds, in palette order: how hard each throws (px/s)
springs.kinds = {
	{ name = "spring_s", vel = 1200 },
	{ name = "spring_m", vel = 1500 },
	{ name = "spring_l", vel = 1800 },
}

-- the parts, placed as in the whole image at rest (60x30, standing up):
-- the pad along the top, the coil from coiltop to coilbottom, the base
-- along the bottom
springs.coil = love.graphics.newImage(springs.path .. "parts/coil.png")
springs.base = love.graphics.newImage(springs.path .. "parts/base.png")
springs.coiltop, springs.coilbottom = 11, 25

-- the pad's stretch as it fires: out to reach (px per 100 px/s it
-- throws) in rise seconds, then a wobble back, settled after settle
springs.reach = 1 / 75
springs.rise = 0.06
springs.settle = 0.7
springs.wobble = 26   -- radians a second
springs.damping = 6

springs.byname = {}
for _, kind in ipairs(springs.kinds) do
	kind.image = love.graphics.newImage(springs.path .. kind.name .. ".png")
	kind.pad = love.graphics.newImage(springs.path .. "parts/pad_" .. kind.name:sub(-1) .. ".png")
	springs.byname[kind.name] = kind
end

entities:register("spring", springs, {
	draworder = 40, updateorder = 60, saveorder = 90,
	tab = "Bouncy",
	mmap = {1, 0.25, 1, 1},      -- bouncy: magenta
	save = function(e)
		return "springs:add("..math.round(e.x)..","..math.round(e.y)..","..e.dir.. ","..mapio.quote(e.type)..")"
	end,
})
for _, kind in ipairs(springs.kinds) do
	entities:palette(kind.name, "spring", {
		place = function(x, y) springs:add(x, y, editor.entdir, kind.name) end,
	})
end


function springs:add(x,y,dir,type)
	local kind = self.byname[type]
	if not kind then
		console:warn("spring", "unknown type %q", tostring(type))
		return
	end
	dir = dir or 0

	-- on its side (dir 1 or 3), its width and height swap
	local w, h = kind.image:getWidth(), kind.image:getHeight()
	if dir == 1 or dir == 3 then w, h = h, w end

	table.insert(world.entities.spring, {
		--dimensions
		x = x or 0,
		y = y or 0,
		w = w,
		h = h,

		--properties
		group = "spring",
		type = type,
		vel = kind.vel,
		dir = dir,
		-- seconds since it fired, while it moves; nil at rest
		fired = nil,

		editor_canrotate = true,
	})
end


-- how far the pad is out from rest, in px (less than 0 pushed in)
function springs:stretch(spring)
	local t = spring.fired
	if not t then return 0 end
	local reach = spring.vel * self.reach
	if t < self.rise then
		return reach * t / self.rise
	end
	t = t - self.rise
	return reach * math.exp(-t * self.damping) * math.cos(t * self.wobble)
end


function springs:update(dt)
	if editing then return end
	for _, spring in ipairs(world.entities.spring) do
		if spring.fired then
			spring.fired = spring.fired + dt
			if spring.fired >= self.settle then spring.fired = nil end
		end

		if world:inview(spring) then
			if self:touched(spring) then
				if spring.dir == 0 or spring.dir == 2 then
					player.jumping = true
					player.sliding = false
					player.carried = false
				end
				joystick:vibrate(1,1,0.25)
				self:throw(spring, player, dt)
				-- moved out of it: its step is no longer a path to test
				player.fromx = nil
			end
		end

		-- coins and pickups bounce on it too, or one that fell onto it
		-- would rest inside it, out of reach (#125). In view or not: a
		-- thrown one can be seen above a spring that's off screen
		for _, list in ipairs({ world.entities.coin, world.entities.pickup }) do
			for _, e in ipairs(list) do
				if not e.collected and not e.attract and collision:check(e.x, e.y, e.w, e.h,
					spring.x, spring.y, spring.w, spring.h) then
					self:throw(spring, e, dt)
				end
			end
		end
	end
end


-- the part t0..t1 of a step from..to (along one axis) that is strictly
-- inside lo..hi; nil if none
local function slab(from, to, lo, hi, t0, t1)
	local d = to - from
	if d == 0 then
		if from <= lo or from >= hi then return end
		return t0, t1
	end
	local a, b = (lo - from) / d, (hi - from) / d
	if a > b then a, b = b, a end
	t0, t1 = math.max(t0, a), math.min(t1, b)
	if t0 < t1 then return t0, t1 end
end


-- whether the player touches spring: where it is now, or anywhere along
-- its step this update (player.fromx, fromy to where it is), so a fast
-- step at a low frame rate can't pass right across it. The step is the
-- start point against the spring grown by the player's size. A dead
-- player touches nothing
function springs:touched(spring)
	local p = player
	if not p.alive then return false end
	if collision:check(p.x, p.y, p.w, p.h, spring.x, spring.y, spring.w, spring.h) then return true end
	if not p.fromx then return false end
	local t0, t1 = slab(p.fromx, p.x, spring.x - p.w, spring.x + spring.w, 0, 1)
	return t0 ~= nil and slab(p.fromy, p.y, spring.y - p.h, spring.y + spring.h, t0, t1) ~= nil
end


-- throw e (the player, a coin or a pickup) the way the spring faces, out
-- of it, and fire it (heard only in view)
function springs:throw(spring, e, dt)
	spring.fired = 0
	if world:inview(spring) then sound:play(sound.effects["spring"]) end
	if spring.dir == 0 then
		e.y = spring.y -e.h -physics.gap
		e.yvel = spring.vel
	elseif spring.dir == 2 then
		e.y = spring.y +spring.h +physics.gap
		e.yvel = -spring.vel
	elseif spring.dir == 1 then
		e.x = spring.x +spring.w +physics.gap
		e.xvel = spring.vel
	elseif spring.dir == 3 then
		e.x = spring.x -e.w -physics.gap
		e.xvel = -spring.vel
	end
end


function springs:draw()
	local count = 0

	for i, spring in ipairs(world.entities.spring) do
		if world:inview(spring) then
			count = count +1
			self:drawspring(spring)

			if editing or game.debug then
				springs:drawdebug(spring, i)
			end
		end
	end

	world.springs = count
end


-- one spring from its parts, turned the way it faces, its pad out by its
-- stretch and the coil stretched to meet it
function springs:drawspring(spring)
	local kind = self.byname[spring.type]
	local W, H = kind.image:getWidth(), kind.image:getHeight()
	local out = self:stretch(spring)

	love.graphics.push()
	-- the frame of the image standing up, centred on the spring
	love.graphics.translate(spring.x + spring.w / 2, spring.y + spring.h / 2)
	love.graphics.rotate(spring.dir * math.pi / 2)
	if spring.flip then love.graphics.scale(-1, 1) end
	love.graphics.translate(-W / 2, -H / 2)
	love.graphics.setColor(1,1,1,1)

	local base, coil = self.base, self.coil
	local rest = self.coilbottom - self.coiltop
	local length = math.max(rest * 0.4, rest + out)
	love.graphics.draw(coil, (W - coil:getWidth()) / 2, self.coilbottom - length, 0, 1, length / rest)
	love.graphics.draw(base, (W - base:getWidth()) / 2, H - base:getHeight())
	love.graphics.draw(kind.pad, 0, -out)

	love.graphics.pop()
end


function springs:drawdebug(spring, i)
	entities:debugbox(spring.x, spring.y, spring.w, spring.h, { 1, 0.60, 0.21, 0.78 })
end
