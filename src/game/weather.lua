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
	snow, on themes in weather.snowthemes. A fixed set of flakes, each
	kept as a place in the view (0 - 1 across and down), so they wrap
	around its edges as they fall and stay spread evenly, whatever the
	zoom. Each has a depth: near ones are bigger, brighter and faster,
	and move more with the camera than far ones
--]]

weather = {}
weather.particles = {}
weather.maxparticles = 300
weather.snowthemes = { frost = true }
-- px/s the flakes drift sideways
weather.wind = -30
-- seconds the snow takes to fade in
weather.fadetime = 1.5
weather.fade = 0
weather.time = 0


-- the part of the world in view: left, top, width, height
function weather:view()
	local w = love.graphics.getWidth() / camera.scale
	local h = love.graphics.getHeight() / camera.scale
	return camera.x - w / 2, camera.y - h / 2, w, h
end


function weather:snowing()
	return not editing and self.snowthemes[world.theme] == true
end


function weather:populate()
	self.particles = {}
	for _ = 1, self.maxparticles do
		local z = 0.3 + love.math.random() * 0.7
		local shade = 0.85 + love.math.random() * 0.15
		table.insert(self.particles, {
			u = love.math.random(),
			v = love.math.random(),
			z = z,
			radius = 1 + z * 2.2,
			yvel = 30 + z * 70 + love.math.random() * 20,
			xvel = self.wind * (0.5 + z * 0.5) + (love.math.random() - 0.5) * 20,
			sway = 4 + z * 10,
			swayrate = 0.6 + love.math.random() * 1.2,
			phase = love.math.random() * math.pi * 2,
			o = 0.35 + z * 0.55,
			r = shade, g = shade, b = math.min(1, shade + 0.05),
		})
	end
	self.fade = 0
	self.camx, self.camy = camera.x, camera.y
end


function weather:update(dt)
	if not self:snowing() then
		if #self.particles > 0 then self.particles = {} end
		return
	end
	if #self.particles == 0 then self:populate() end

	local _, _, w, h = self:view()
	-- the camera's move this frame; a jump (a respawn, a doorway) moves
	-- the snow with it rather than sweeping every flake across
	local dx, dy = camera.x - self.camx, camera.y - self.camy
	if math.abs(dx) > w or math.abs(dy) > h then dx, dy = 0, 0 end
	self.camx, self.camy = camera.x, camera.y

	self.time = self.time + dt
	self.fade = math.min(1, self.fade + dt / self.fadetime)

	for _, flake in ipairs(self.particles) do
		-- a far flake moves less with the camera than the world does
		flake.u = (flake.u + (flake.xvel * dt - dx * flake.z) / w) % 1
		flake.v = (flake.v + (flake.yvel * dt - dy * flake.z) / h) % 1
	end
end


function weather:draw()
	if not self:snowing() or #self.particles == 0 then return end

	local left, top, w, h = self:view()
	for _, flake in ipairs(self.particles) do
		local x = left + flake.u * w + math.sin(self.time * flake.swayrate + flake.phase) * flake.sway
		local y = top + flake.v * h
		love.graphics.setColor(flake.r, flake.g, flake.b, flake.o * self.fade)
		love.graphics.circle("fill", x, y, flake.radius, 8)
	end
end
