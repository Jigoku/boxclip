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
	weather: snow or rain over the map, chosen by world.weather ("none",
	"snow" or "rain"), or by the theme when the map leaves it out
	(weather.themes). None in the editor, but while the map settings
	form is open, to see it.

	A fixed set of particles, each kept as a place in the view (0 - 1
	across and down), so they wrap around its edges as they fall and stay
	spread evenly, whatever the zoom. Each has a depth: near ones are
	bigger, brighter and faster, and move more with the camera than far
	ones. The nearest raindrops splash on the tops of platforms in view
--]]

weather = {}
weather.kinds = { "none", "snow", "rain" }
-- a theme's weather, for a map that doesn't choose one
weather.themes = { frost = "snow" }
weather.particles = {}
weather.kind = "none"
weather.wind = { snow = -30, rain = -140 }
weather.count = { snow = 300, rain = 260 }
-- seconds the weather takes to fade in
weather.fadetime = 1.5
weather.fade = 0
weather.time = 0
-- raindrops nearer than this splash on platforms
weather.splashdepth = 0.75
weather.splashtime = 0.28
weather.splashes = {}
for i = 1, 48 do weather.splashes[i] = { t = 1, x = 0, y = 0, size = 1 } end
weather.nextsplash = 1
-- platform tops in view this frame, kept to save making tables
weather.tops = {}


-- the part of the world in view: left, top, width, height
function weather:view()
	local w = love.graphics.getWidth() / camera.scale
	local h = love.graphics.getHeight() / camera.scale
	return camera.x - w / 2, camera.y - h / 2, w, h
end


-- the weather now: "none", "snow" or "rain"
function weather:current()
	-- in the editor, only while the map settings form shows it
	if editing and not editor.settings then return "none" end
	return world.weather or self.themes[world.theme] or "none"
end


function weather:newparticle(kind)
	local z = 0.3 + love.math.random() * 0.7
	local wind = self.wind[kind]
	local p = {
		u = love.math.random(),
		v = love.math.random(),
		z = z,
	}
	if kind == "snow" then
		local shade = 0.85 + love.math.random() * 0.15
		p.radius = 1 + z * 2.2
		p.yvel = 30 + z * 70 + love.math.random() * 20
		p.xvel = wind * (0.5 + z * 0.5) + (love.math.random() - 0.5) * 20
		p.sway = 4 + z * 10
		p.swayrate = 0.6 + love.math.random() * 1.2
		p.phase = love.math.random() * math.pi * 2
		p.o = 0.35 + z * 0.55
		p.r, p.g, p.b = shade, shade, math.min(1, shade + 0.05)
	else
		p.yvel = 650 + z * 550 + love.math.random() * 100
		p.xvel = wind * (0.6 + z * 0.4)
		-- the streak: how far back along its fall it is drawn
		p.length = 10 + z * 18
		p.width = 1 + z * 0.8
		p.o = 0.16 + z * 0.4
	end
	return p
end


function weather:populate(kind)
	self.particles = {}
	self.kind = kind
	if kind ~= "none" then
		for i = 1, self.count[kind] do self.particles[i] = self:newparticle(kind) end
	end
	for _, s in ipairs(self.splashes) do s.t = 1 end
	self.fade = 0
	self.camx, self.camy = camera.x, camera.y
end


function weather:splash(x, y, z)
	local s = self.splashes[self.nextsplash]
	self.nextsplash = self.nextsplash % #self.splashes + 1
	s.t, s.x, s.y, s.size = 0, x, y, 0.6 + z * 0.6
end


-- the tops of the platforms in view, as x, right, y in self.tops; the
-- count is returned
function weather:findtops(left, top, w, h)
	local tops, n = self.tops, 0
	for _, p in ipairs(world.entities.platform) do
		if p.x < left + w and p.x + p.w > left and p.y > top and p.y < top + h then
			n = n + 3
			tops[n - 2], tops[n - 1], tops[n] = p.x, p.x + p.w, p.y
		end
	end
	return n
end


function weather:update(dt)
	local kind = self:current()
	if kind ~= self.kind or (kind ~= "none" and #self.particles == 0) then
		self:populate(kind)
	end
	if kind == "none" then return end

	local left, top, w, h = self:view()
	-- the camera's move this frame; a jump (a respawn, a doorway) moves
	-- the weather with it rather than sweeping every particle across
	local dx, dy = camera.x - self.camx, camera.y - self.camy
	if math.abs(dx) > w or math.abs(dy) > h then dx, dy = 0, 0 end
	self.camx, self.camy = camera.x, camera.y

	self.time = self.time + dt
	self.fade = math.min(1, self.fade + dt / self.fadetime)

	local ntops = kind == "rain" and self:findtops(left, top, w, h) or 0
	local tops = self.tops

	for _, p in ipairs(self.particles) do
		local fall = p.yvel * dt
		-- a far particle moves less with the camera than the world does
		local u = p.u + (p.xvel * dt - dx * p.z) / w
		local v = p.v + (fall - dy * p.z) / h

		-- a near raindrop that crosses a platform's top splashes there,
		-- and falls again from the top of the view
		if ntops > 0 and p.z > self.splashdepth then
			local x = left + (u % 1) * w
			local y1, y2 = top + v * h - fall, top + v * h
			for i = 1, ntops, 3 do
				local ty = tops[i + 2]
				if x >= tops[i] and x <= tops[i + 1] and y1 < ty and y2 >= ty then
					self:splash(x, ty, p.z)
					u, v = love.math.random(), 0
					break
				end
			end
		end

		p.u, p.v = u % 1, v % 1
	end

	for _, s in ipairs(self.splashes) do
		if s.t < 1 then s.t = math.min(1, s.t + dt / self.splashtime) end
	end
end


function weather:draw()
	if self.kind == "none" or self:current() ~= self.kind then return end

	local left, top, w, h = self:view()
	love.graphics.push("all")
	if self.kind == "snow" then
		for _, p in ipairs(self.particles) do
			local x = left + p.u * w + math.sin(self.time * p.swayrate + p.phase) * p.sway
			local y = top + p.v * h
			love.graphics.setColor(p.r, p.g, p.b, p.o * self.fade)
			love.graphics.circle("fill", x, y, p.radius, 8)
		end
	else
		for _, p in ipairs(self.particles) do
			local x, y = left + p.u * w, top + p.v * h
			local k = p.length / math.sqrt(p.xvel * p.xvel + p.yvel * p.yvel)
			love.graphics.setColor(0.78, 0.85, 0.95, p.o * self.fade)
			love.graphics.setLineWidth(p.width)
			love.graphics.line(x, y, x - p.xvel * k, y - p.yvel * k)
		end
		-- splashes: a few droplets thrown up and out, fading
		love.graphics.setLineWidth(1)
		for _, s in ipairs(self.splashes) do
			if s.t < 1 then
				local t = s.t
				local spread, rise = 7 * s.size * t, 6 * s.size * math.sin(t * math.pi)
				love.graphics.setColor(0.82, 0.88, 0.97, (1 - t) * 0.8 * self.fade)
				love.graphics.circle("fill", s.x - spread, s.y - rise, 1.2 * s.size, 6)
				love.graphics.circle("fill", s.x + spread, s.y - rise, 1.2 * s.size, 6)
				love.graphics.circle("fill", s.x - spread * 0.4, s.y - rise * 1.5, 1 * s.size, 6)
				love.graphics.circle("fill", s.x + spread * 0.4, s.y - rise * 1.5, 1 * s.size, 6)
				love.graphics.ellipse("line", s.x, s.y, 2 + spread, 0.6 + spread * 0.18, 12)
			end
		end
	end
	love.graphics.pop()
end
