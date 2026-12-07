-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2020 - 2026 Ricky K. Thomson and the Boxclip development team

particles = {}

particles.invincible = love.graphics.newParticleSystem(pickups.textures[5], 32)
particles.invincible:setParticleLifetime(2, 2) -- particle lifetime
particles.invincible:setEmissionRate(10)
particles.invincible:setSizeVariation(1)
particles.invincible:setLinearAcceleration(-400, -400, 400, 400) -- Random movement in all directions.
particles.invincible:setColors(1, 1, 1, 1, 1, 1, 1, 0) -- Fade to transparency.
particles.invincible:setSpin( 1, 5 )


--[[
	Sliding along the ground kicks up dust (soft puffs that grow and fade)
	and grit (specks thrown back that fall). Both are emitted in world
	coordinates at the player's feet (setPosition) and drawn at 0, 0, so
	what is thrown stays where it was, behind the player
--]]

-- a soft round puff, white, brightest in the middle
local function puff(size, hardness)
	local data = love.image.newImageData(size, size)
	data:mapPixel(function(x, y)
		local dx, dy = (x + 0.5) / size * 2 - 1, (y + 0.5) / size * 2 - 1
		local d = math.min(1, math.sqrt(dx * dx + dy * dy))
		return 1, 1, 1, (1 - d) ^ hardness
	end)
	return love.graphics.newImage(data)
end

particles.dust = love.graphics.newParticleSystem(puff(32, 1.6), 160)
particles.dust:setParticleLifetime(0.4, 0.8)
particles.dust:setSizes(0.4, 0.9, 1.3)
particles.dust:setSizeVariation(0.6)
particles.dust:setSpin(-2, 2)
particles.dust:setLinearDamping(3, 5)
particles.dust:setLinearAcceleration(0, -60, 0, -20)
particles.dust:setEmissionArea("uniform", 10, 2)

particles.grit = love.graphics.newParticleSystem(puff(6, 0.4), 120)
particles.grit:setParticleLifetime(0.25, 0.5)
particles.grit:setSizes(1, 0.7)
particles.grit:setSizeVariation(0.8)
particles.grit:setLinearAcceleration(0, 900, 0, 1100)
particles.grit:setEmissionArea("uniform", 8, 1)

-- most dust and grit a second, at full speed
particles.dustrate = 90
particles.gritrate = 80


-- emit behind a slide at x, y (the feet) going xvel, out of fast (its
-- full speed), or stop emitting if xvel is 0; the colour is the theme's
-- platform, so it suits the ground
function particles:slide(x, y, xvel, fast, dt)
	local speed = math.min(1, math.abs(xvel) / fast)
	local back = xvel > 0 and math.pi or 0
	-- thrown back and up (up is -y)
	local up = xvel > 0 and 0.35 or -0.35

	self.dust:setPosition(x, y)
	self.dust:setEmissionRate(self.dustrate * speed)
	self.dust:setDirection(back + up)
	self.dust:setSpread(0.7)
	self.dust:setSpeed(40 + 120 * speed, 80 + 200 * speed)
	local r, g, b = platform_top_r or 0.8, platform_top_g or 0.75, platform_top_b or 0.65
	-- light, a little of the ground's colour, fading out
	local lr, lg, lb = 0.75 + r * 0.25, 0.72 + g * 0.25, 0.68 + b * 0.25
	self.dust:setColors(lr, lg, lb, 0.8, lr, lg, lb, 0.45, lr, lg, lb, 0)

	self.grit:setPosition(x, y)
	self.grit:setEmissionRate(self.gritrate * speed)
	self.grit:setDirection(back + up * 2)
	self.grit:setSpread(0.6)
	self.grit:setSpeed(120 + 200 * speed, 200 + 300 * speed)
	local pr, pg, pb = platform_r or 0.5, platform_g or 0.4, platform_b or 0.3
	self.grit:setColors(pr * 0.6, pg * 0.6, pb * 0.6, 1, pr * 0.5, pg * 0.5, pb * 0.5, 0)

	self.dust:update(dt)
	self.grit:update(dt)
end


-- the slide's dust and grit, where they were thrown
function particles:drawslide()
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(self.grit, 0, 0)
	love.graphics.draw(self.dust, 0, 0)
end


-- none left, eg; on a new map
function particles:clearslide()
	self.dust:reset()
	self.grit:reset()
end

return particles