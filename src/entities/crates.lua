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

crates = {}

crates.textures = textures:load("data/images/crates/")


entities:register("crate", crates, {
	draworder = 70, updateorder = 90, saveorder = 50,
	tab = "Pickups",
	mmap = {0, 1, 1, 1},
	-- a broken crate's pieces go with the map
	reset = function() crates:cleardebris() end,
	save = function(e)
		return "crates:add("..math.round(e.x)..","..math.round(e.y)..","..mapio.quote(e.type)..")"
	end,
})
entities:palette("crate", "crate", { place = function(x, y) crates:add(x, y, "gem") end })


-- a number from 0 to 1 for a place, the same every time
local function hash(a, b)
	local h = math.sin(a * 12.9898 + b * 78.233) * 43758.5453
	return h - math.floor(h)
end


function crates:add(x,y,type)
	x, y = x or 0, y or 0
	table.insert(world.entities.crate, {
		x = x,
		y = y,
		w = self.textures[1]:getWidth(),
		h = self.textures[1]:getHeight(),
		texture = self:texturefor(x, y),
		group = "crate",
		type = type,
		destroyed = false,
		score = 50,
		yvel = 0,
	})
	collision:newShape(world.entities.crate[#world.entities.crate], "crate")
end




-- the texture for a crate at x, y: the same every time the map loads
function crates:texturefor(x, y)
	return self.textures[math.floor(hash(x - 41.3, y + 7.9) * #self.textures) + 1]
end


-- a slight variation in colour for a crate at x, y: a little lighter or
-- darker, and a touch warmer or cooler; the same every time the map loads
function crates:variation(x, y)
	local light = 0.76 + 0.32 * hash(x, y)
	local warm = (hash(y + 17.1, x - 3.7) - 0.5) * 0.18
	return light * (1 + warm), light, light * (1 - warm)
end


-- the crate's colour: the theme's, varied by where it is; its texture
-- goes with its place too (both worked out again only when it moves, in
-- the editor)
function crates:colour(crate)
	if crate.tintx ~= crate.x or crate.tinty ~= crate.y then
		crate.tintx, crate.tinty = crate.x, crate.y
		crate.tint_r, crate.tint_g, crate.tint_b = self:variation(crate.x, crate.y)
		crate.texture = self:texturefor(crate.x, crate.y)
	end
	return crate_r * crate.tint_r, crate_g * crate.tint_g, crate_b * crate.tint_b
end


function crates:draw()
	local count = 0

	local i, crate
	for i, crate in ipairs(world.entities.crate) do
		if world:inview(crate) and not crate.destroyed then
			count = count + 1

			local r, g, b = self:colour(crate)
			love.graphics.setColor(r, g, b, 1)
			love.graphics.draw(crate.texture,crate.x, crate.y, 0, 1, 1)

			if editing or debug then
				self:drawdebug(crate, i)
			end
		end
	end
	world.crates = count

	self:drawdebris()
end


--[[
	debris: a broken crate bursts into pieces cut from its own texture.
	They fall, land on what is solid (platforms, crates, traps), settle
	flat, and fade out soon after. Not part of the map: kept here, and
	cleared when the world resets
--]]
crates.debris = {}
crates.debriscells = 5        -- the texture is cut into this many cells a side
crates.debrispieces = 14
crates.debrislife = 2.5       -- seconds before a piece has faded out
crates.debrisfade = 0.6       -- the last seconds of that, fading
crates.debrisgravity = 1600
crates.debrisbounce = 0.3


function crates:cleardebris()
	self.debris = {}
end


-- break crate into pieces, flying out from its middle
function crates:shatter(crate)
	local r, g, b = self:colour(crate)
	local texture = crate.texture
	local tw, th = texture:getDimensions()
	local n = self.debriscells
	local cw, ch = tw / n, th / n
	-- the cells, in a random order; a piece takes one, or two side by side
	local cells = {}
	for i = 0, n * n - 1 do cells[#cells + 1] = i end
	for i = #cells, 2, -1 do
		local j = love.math.random(i)
		cells[i], cells[j] = cells[j], cells[i]
	end
	local cx, cy = crate.x + crate.w / 2, crate.y + crate.h / 2
	for k = 1, math.min(self.debrispieces, #cells) do
		local col, row = cells[k] % n, math.floor(cells[k] / n)
		local w = (col < n - 1 and love.math.random() < 0.4) and cw * 2 or cw
		local qx, qy = col * cw, row * ch
		-- where the piece was in the crate, in the world
		local x = crate.x + (qx + w / 2) * crate.w / tw
		local y = crate.y + (qy + ch / 2) * crate.h / th
		local out = (x - cx) / (crate.w / 2)
		table.insert(self.debris, {
			texture = texture,
			quad = love.graphics.newQuad(qx, qy, w, ch, tw, th),
			x = x, y = y, w = w, h = ch,
			xvel = out * 160 + (love.math.random() - 0.5) * 120,
			yvel = -280 - love.math.random() * 260 + (y - cy) * 2,
			angle = love.math.random() * math.pi * 2,
			spin = (love.math.random() - 0.5) * 18,
			-- the crate's colour, each piece a little darker or not
			r = r, g = g, b = b,
			shade = 0.75 + love.math.random() * 0.25,
			time = 0,
			resting = nil,
		})
	end
end


-- the top of something solid under a piece at x whose bottom went from
-- y1 to y2 this frame, or nil
local function landing(x, y1, y2)
	local best
	local function check(e)
		if x >= e.x and x <= e.x + e.w and y1 <= e.y + 1 and y2 >= e.y then
			if not best or e.y < best then best = e.y end
		end
	end
	for _, p in ipairs(world.entities.platform) do
		if p.clip then check(p) end
	end
	for _, c in ipairs(world.entities.crate) do
		if not c.destroyed then check(c) end
	end
	for _, t in ipairs(world.entities.trap) do
		if t.active and not t.falling then check(t) end
	end
	return best
end


function crates:update(dt)
	local debris = self.debris
	local i = 1
	while i <= #debris do
		local d = debris[i]
		d.time = d.time + dt
		if d.time >= self.debrislife then
			table.remove(debris, i)
		else
			-- a piece lies across its long side when it settles
			local half = math.min(d.w, d.h) / 2
			if d.resting then
				-- still held up? (what it was on may move or go)
				if not landing(d.x, d.y + half - 2, d.y + half + 2) then
					d.resting = nil
				else
					d.xvel = d.xvel * math.max(0, 1 - 10 * dt)
					d.x = d.x + d.xvel * dt
					-- turn to lie flat
					local flat = math.floor(d.angle / math.pi + 0.5) * math.pi
					d.angle = d.angle + (flat - d.angle) * math.min(1, 12 * dt)
				end
			end
			if not d.resting then
				d.yvel = math.min(physics.maxfall or 2000, d.yvel + self.debrisgravity * dt)
				local y1 = d.y + half
				d.x = d.x + d.xvel * dt
				d.y = d.y + d.yvel * dt
				d.angle = d.angle + d.spin * dt
				local top = d.yvel > 0 and landing(d.x, y1, d.y + half)
				if top then
					d.y = top - half
					if d.yvel > 220 then
						-- a small bounce, then it settles
						d.yvel = -d.yvel * self.debrisbounce
						d.spin = d.spin * 0.5
					else
						d.yvel, d.spin = 0, 0
						d.resting = true
					end
				end
			end
			i = i + 1
		end
	end
end


function crates:drawdebris()
	for _, d in ipairs(self.debris) do
		local alpha = math.min(1, (self.debrislife - d.time) / self.debrisfade)
		love.graphics.setColor(d.r * d.shade, d.g * d.shade, d.b * d.shade, alpha)
		love.graphics.draw(d.texture, d.quad, d.x, d.y, d.angle, 1, 1, d.w / 2, d.h / 2)
	end
end

function crates:drawdebug(crate, i)
	love.graphics.setColor(0,1,1,0.39)
	love.graphics.rectangle("line", crate.x, crate.y, crate.w, crate.h)
end
