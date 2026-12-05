--[[
 * Copyright (C) 2015 - 2022 Ricky K. Thomson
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

springs = {}

--[[
	Springs: a pad on a coil, standing on a surface, facing dir (0,1,2,3:
	up, right, down, left). The player touching one is thrown the way it
	faces, and the pad shoots out, stretching the coil, then wobbles back.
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
	mmap = {1, 0.11, 1, 1},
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
			if collision:check(player.x,player.y,player.w,player.h,
				spring.x, spring.y,spring.w,spring.h) then
				player.jumping = true
				spring.fired = 0
				joystick:vibrate(1,1,0.25)
				sound:play(sound.effects["spring"])
				if spring.dir == 0 then
					player.sliding = false
					player.carried = false
					player.y = spring.y-player.h -1 *dt
					player.yvel =  spring.vel
				elseif spring.dir == 2 then
					player.sliding = false
					player.carried = false
					player.y = spring.y +spring.h +1 *dt
					player.yvel = -spring.vel
				elseif spring.dir == 1 then
					player.x = spring.x +spring.w +1 *dt
					player.xvel = spring.vel
				elseif spring.dir == 3 then
					player.x = spring.x -player.w -1 *dt
					player.xvel = -spring.vel
				end
			end
		end
	end
end


function springs:draw()
	local count = 0

	for i, spring in ipairs(world.entities.spring) do
		if world:inview(spring) then
			count = count +1
			self:drawspring(spring)

			if editing or debug then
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

	love.graphics.setColor(1,0.60,0.21,0.78)
	love.graphics.rectangle(
		"line",
		spring.x,
		spring.y,
		spring.w,
		spring.h
	)
	love.graphics.setColor(0.60,1,0.21,0.78)

	--offset for smaller collision, but unimplemented: TODO
	love.graphics.rectangle(
		"line",
		spring.x+10,
		spring.y+10,
		spring.w-20,
		spring.h-20
	)

end
