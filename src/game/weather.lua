-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team


--[[
	weather: snow, rain or wisps over the map, chosen by world.weather
	("none", "snow", "rain" or "wisps"), or by the theme when the map
	leaves it out
	(weather.themes). None in the editor, but while the map settings
	form is open, to see it.

	A fixed set of particles, each kept as a place in the view (0 - 1
	across and down), so they wrap around its edges as they fall and stay
	spread evenly, whatever the zoom. Each has a depth: near ones are
	bigger, brighter and faster, and move more with the camera than far
	ones. The nearest raindrops splash on the tops of platforms in view.
	Wisps are a few glowing orbs that wander slowly with faint tails, as
	in a magical forest
--]]

weather = {}
weather.kinds = { "none", "snow", "rain", "wisps" }
-- a theme's weather, for a map that doesn't choose one
weather.themes = { frost = "snow" }
weather.particles = {}
weather.kind = "none"
weather.wind = { snow = -30, rain = -140, wisps = 0 }
weather.count = { snow = 300, rain = 260, wisps = 22 }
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
-- platform tops in view this frame (x, right, y, draw order, solid,
-- shaped each), and the platforms over the view (x, y, w, h, draw order,
-- shaped each), kept to save making tables. shaped is the platform if it
-- has an outline (its floor is where drops land, and it covers only what
-- is inside it), or false
weather.tops = {}
weather.solids = {}

-- the wisps' colours, and how many points their tails have
weather.wispcolours = {
	{ 0.72, 1, 0.5 }, { 0.5, 1, 0.82 }, { 1, 0.92, 0.55 }, { 0.68, 0.84, 1 },
}
weather.tail = 12
-- seconds between a tail's points
weather.tailstep = 0.05

-- a soft round glow, white, brightest in the middle
weather.glow = (function()
	local size = 64
	local data = love.image.newImageData(size, size)
	data:mapPixel(function(x, y)
		local dx, dy = (x + 0.5) / size * 2 - 1, (y + 0.5) / size * 2 - 1
		local d = math.min(1, math.sqrt(dx * dx + dy * dy))
		local a = (1 - d) ^ 2.2
		return 1, 1, 1, a
	end)
	return love.graphics.newImage(data)
end)()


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
	elseif kind == "wisps" then
		local c = self.wispcolours[love.math.random(#self.wispcolours)]
		p.r, p.g, p.b = c[1], c[2], c[3]
		p.radius = 2.4 + z * 2.6
		p.glow = 44 + z * 70
		p.o = 0.45 + z * 0.55
		-- wandering: two slow waves each way, and a slight rise
		p.ax, p.bx = 14 + love.math.random() * 22, 6 + love.math.random() * 12
		p.ay, p.by = 10 + love.math.random() * 16, 4 + love.math.random() * 10
		p.fx, p.gx = 0.15 + love.math.random() * 0.25, 0.5 + love.math.random() * 0.5
		p.fy, p.gy = 0.2 + love.math.random() * 0.3, 0.6 + love.math.random() * 0.6
		p.phase = love.math.random() * math.pi * 2
		p.rise = -(3 + love.math.random() * 6) * z
		p.pulserate = 0.8 + love.math.random() * 1.4
		-- the tail: places in the view, newest first
		p.tu, p.tv = {}, {}
		for i = 1, self.tail do p.tu[i], p.tv[i] = p.u, p.v end
		p.tailtime = 0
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


-- the tops of the platforms in view in self.tops, and every platform
-- over the view in self.solids, each with its place in the drawing order
-- (platforms draw in list order); the count of numbers in each is
-- returned
function weather:findtops(left, top, w, h)
	local tops, solids, n, m = self.tops, self.solids, 0, 0
	for i, p in ipairs(world.entities.platform) do
		if p.x < left + w and p.x + p.w > left then
			local shaped = p.points and p or false
			-- a shaped platform's floor may be anywhere in its box
			if (p.y > top or shaped and p.y + p.h > top) and p.y < top + h then
				n = n + 6
				tops[n - 5], tops[n - 4], tops[n - 3], tops[n - 2] = p.x, p.x + p.w, p.y, i
				tops[n - 1], tops[n] = p.clip and true or false, shaped
			end
			if p.y < top + h and p.y + p.h > top then
				m = m + 6
				solids[m - 5], solids[m - 4], solids[m - 3], solids[m - 2], solids[m - 1] = p.x, p.y, p.w, p.h, i
				solids[m] = shaped
			end
		end
	end
	return n, m
end


-- true if a platform drawn over the one at order covers x, y on its top:
-- y is inside it, or on its bottom edge (one stacked on the top). One
-- drawn before it, beside it, or with its top level with y, doesn't (a
-- small platform placed on a big one shows its top, and gets rain). A
-- shaped one covers what's inside its outline (or just under its edge)
function weather:covered(x, y, order, nsolids)
	local solids = self.solids
	for i = 1, nsolids, 6 do
		local sx, sy = solids[i], solids[i + 1]
		if solids[i + 4] > order and x > sx and x < sx + solids[i + 2]
		and y > sy and y <= sy + solids[i + 3]
		and (not solids[i + 5] or collision.inpoly(solids[i + 5], x, y - 0.5)) then
			return true
		end
	end
	return false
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

	local ntops, nsolids = 0, 0
	if kind == "rain" then ntops, nsolids = self:findtops(left, top, w, h) end
	local tops = self.tops

	if kind == "wisps" then
		self:updatewisps(dt, dx, dy, w, h)
		return
	end

	for _, p in ipairs(self.particles) do
		local fall = p.yvel * dt
		-- a far particle moves less with the camera than the world does
		local u = p.u + (p.xvel * dt - dx * p.z) / w
		local v = p.v + (fall - dy * p.z) / h

		-- a near raindrop that crosses a platform's top splashes there,
		-- but not where a platform drawn over it covers the top. A solid
		-- platform stops it, and it falls again from the top of the view;
		-- it falls on in front of a background one (platform_b), to splash
		-- on what is drawn over it lower down
		if ntops > 0 and p.z > self.splashdepth then
			local x = left + (u % 1) * w
			local y1, y2 = top + v * h - fall, top + v * h
			for i = 1, ntops, 6 do
				local ty = tops[i + 2]
				-- a shaped platform's top is its outline's floor under x
				local shaped = tops[i + 5]
				if shaped and x >= tops[i] and x <= tops[i + 1] then
					ty = collision.edgeat(shaped, "floor", x, y1) or math.huge
				end
				if x >= tops[i] and x <= tops[i + 1] and y1 < ty and y2 >= ty
				and not self:covered(x, ty, tops[i + 3], nsolids) then
					self:splash(x, ty, p.z)
					if tops[i + 4] then
						u, v = love.math.random(), 0
						break
					end
				end
			end
		end

		p.u, p.v = u % 1, v % 1
	end

	for _, s in ipairs(self.splashes) do
		if s.t < 1 then s.t = math.min(1, s.t + dt / self.splashtime) end
	end
end


function weather:updatewisps(dt, dx, dy, w, h)
	local t = self.time
	for _, p in ipairs(self.particles) do
		local ph = p.phase
		local xvel = p.ax * math.sin(t * p.fx + ph) + p.bx * math.sin(t * p.gx + ph * 2.3)
		local yvel = p.ay * math.cos(t * p.fy + ph * 1.7) + p.by * math.sin(t * p.gy + ph * 0.6) + p.rise
		local mu = (xvel * p.z * dt - dx * p.z) / w
		local mv = (yvel * p.z * dt - dy * p.z) / h
		p.u, p.v = (p.u + mu) % 1, (p.v + mv) % 1

		-- the tail moves with the camera, and drops a point now and then
		local tu, tv = p.tu, p.tv
		local cu, cv = -dx * p.z / w, -dy * p.z / h
		for i = 1, self.tail do tu[i], tv[i] = tu[i] + cu, tv[i] + cv end
		p.tailtime = p.tailtime + dt
		if p.tailtime >= self.tailstep then
			p.tailtime = p.tailtime - self.tailstep
			for i = self.tail, 2, -1 do tu[i], tv[i] = tu[i - 1], tv[i - 1] end
			tu[1], tv[1] = p.u, p.v
		end
	end
end


-- 0 at the view's edge, rising to 1 a little way in, so wisps that wrap
-- around fade rather than pop
local function edgefade(u, v)
	local e = math.min(u, 1 - u, v, 1 - v)
	return math.max(0, math.min(1, e / 0.08))
end


function weather:drawwisps(left, top, w, h)
	love.graphics.setBlendMode("add")
	local gw = self.glow:getWidth()
	for _, p in ipairs(self.particles) do
		local fade = edgefade(p.u, p.v) * self.fade
		if fade > 0 then
			local pulse = 0.75 + 0.25 * math.sin(self.time * p.pulserate + p.phase)
			local x, y = left + p.u * w, top + p.v * h

			-- the tail: fainter and smaller points behind; a point from
			-- before a wrap is on the other side, so it is skipped
			for i = 1, self.tail do
				local du, dv = p.tu[i] - p.u, p.tv[i] - p.v
				if math.abs(du) < 0.2 and math.abs(dv) < 0.2 then
					local k = 1 - i / (self.tail + 1)
					local tx, ty = left + p.tu[i] * w, top + p.tv[i] * h
					local ts = p.glow * 0.35 * k / gw
					love.graphics.setColor(p.r, p.g, p.b, 0.22 * k * p.o * fade)
					love.graphics.draw(self.glow, tx, ty, 0, ts, ts, gw / 2, gw / 2)
					love.graphics.setColor(p.r, p.g, p.b, 0.4 * k * p.o * fade)
					love.graphics.circle("fill", tx, ty, p.radius * (0.3 + 0.5 * k), 10)
				end
			end

			local s = p.glow * (0.85 + 0.3 * pulse) / gw
			love.graphics.setColor(p.r, p.g, p.b, 0.75 * pulse * p.o * fade)
			love.graphics.draw(self.glow, x, y, 0, s, s, gw / 2, gw / 2)
			love.graphics.setColor(p.r, p.g, p.b, 0.9 * p.o * fade)
			love.graphics.circle("fill", x, y, p.radius, 12)
			love.graphics.setColor(1, 1, 1, 0.8 * pulse * p.o * fade)
			love.graphics.circle("fill", x, y, p.radius * 0.5, 10)
		end
	end
end


function weather:draw()
	if self.kind == "none" or self:current() ~= self.kind then return end

	local left, top, w, h = self:view()
	love.graphics.push("all")
	if self.kind == "wisps" then
		self:drawwisps(left, top, w, h)
	elseif self.kind == "snow" then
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
