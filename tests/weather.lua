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
	weather: snow on the frost theme keeps the same flakes, all in view and
	spread over it, at any frame rate and as the camera moves; other themes
	and the editor have none
--]]

-- how many flakes are in each quarter of the view
local function quarters()
	local left, top, w, h = weather:view()
	local q = { 0, 0, 0, 0 }
	for _, f in ipairs(weather.particles) do
		local x, y = left + f.u * w, top + f.v * h
		local k = (x < left + w / 2 and 1 or 2) + (y < top + h / 2 and 0 or 2)
		q[k] = q[k] + 1
	end
	return q
end

for _, fps in ipairs({ 144, 60, 20 }) do
	T.job(("snow at %dfps"):format(fps), {
		seconds = 3,
		dt = function() return 1 / fps end,
		setup = function(job)
			T.loadmap("newmap.lua", "game")
			world:settheme("frost")
			weather.particles = {}
			job.first = nil
		end,
		each = function(job)
			-- the player runs and jumps, so the camera moves
			player.xvel = 400
			if job.frame % 40 == 0 then player.yvel = -800 end
			local n = #weather.particles
			if n ~= weather.maxparticles then
				T.fail("%d flakes, want %d", n, weather.maxparticles)
				job.frames, job.seconds = job.frame, nil
				return
			end
			job.first = job.first or weather.particles[1]
			for _, f in ipairs(weather.particles) do
				if not (f.u >= 0 and f.u < 1 and f.v >= 0 and f.v < 1) then
					T.fail("a flake left the view (%.3f, %.3f)", f.u, f.v)
					job.frames, job.seconds = job.frame, nil
					return
				end
			end
		end,
		finish = function(job)
			T.check(weather.particles[1] == job.first, "flakes were made again while it snowed")
			local q = quarters()
			for k = 1, 4 do
				T.check(q[k] > weather.maxparticles * 0.15, "snow not spread over the view: %s",
					T.join(q, " "))
			end
		end,
	})
end

T.job("no snow on other themes or in the editor", {
	frames = 10,
	setup = function()
		T.loadmap("newmap.lua", "game")
		world:settheme("sunny")
	end,
	each = function(job)
		if #weather.particles ~= 0 then
			T.fail("%d flakes on the sunny theme", #weather.particles)
			job.frames = job.frame
		end
	end,
	finish = function()
		T.loadmap("newmap.lua", "editing")
		world:settheme("frost")
		weather:update(1 / 60)
		T.check(#weather.particles == 0, "%d flakes in the editor", #weather.particles)
	end,
})
