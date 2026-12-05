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
	traps: a log or bridge that fell comes back once its spot is out of
	view, so backtracking never leaves a gap (issue #71); bricks stay broken
--]]

local function setup(kind)
	T.loadmap("newmap.lua", "game")
	world.deadzone = 100000
	local p = world.entities.platform[1]
	traps:add(p.x + p.w + 40, p.y, kind)
	local trap = world.entities.trap[#world.entities.trap]
	-- drop the player onto it
	player.x, player.y = trap.x + 5, trap.y - player.h - 100
	player.newX, player.newY, player.xvel, player.yvel = player.x, player.y, 0, 0
	return trap
end

for _, kind in ipairs({ "log", "bridge" }) do
	T.job(kind .. " comes back", {
		seconds = 12,
		setup = function(job)
			job.trap = setup(kind)
			job.x, job.y = job.trap.x, job.trap.y
		end,
		each = function(job)
			local trap = job.trap
			if not job.fell then
				-- the player stands on it until it falls away, then is
				-- carried back to the platform so the spot stays in view
				if trap.falling and not trap.active then
					job.fell = job.frame
					player.x, player.y = job.x - 200, job.y - player.h - 400
					player.xvel, player.yvel = 0, 0
				end
			elseif not job.away then
				if job.frame == job.fell + 60 then
					T.check(not trap.active, "%s came back while its spot was in view", kind)
					-- walk away: far enough that the spot leaves the view
					player.x = job.x + 4000
					player.xvel, player.yvel = 0, 0
					job.away = job.frame
				end
			elseif job.frame == job.away + 120 then
				T.check(trap.active and not trap.falling, "%s did not come back (active=%s falling=%s)",
					kind, tostring(trap.active), tostring(trap.falling))
				T.check(trap.x == job.x and trap.y == job.y, "%s came back at %d,%d, not %d,%d",
					kind, trap.x, trap.y, job.x, job.y)
				job.seconds = nil
				job.frames = job.frame
			end
		end,
		finish = function(job)
			T.check(job.fell, "the %s never fell", kind)
		end,
	})
end

-- a brick knocked out from below gives its score once, and stays broken
T.job("brick stays broken", {
	seconds = 8,
	setup = function(job)
		T.loadmap("newmap.lua", "game")
		world.deadzone = 100000
		local p = world.entities.platform[1]
		traps:add(p.x + 40, p.y - 300, "brick")
		job.trap = world.entities.trap[#world.entities.trap]
		job.trap.falling, job.trap.yvel = true, 500
	end,
	each = function(job)
		if not job.trap.active and not job.away then
			player.x = player.x + 4000
			job.away = job.frame
		elseif job.away and job.frame == job.away + 120 then
			T.check(not job.trap.active, "a broken brick came back")
			job.seconds = nil
			job.frames = job.frame
		end
	end,
	finish = function(job)
		T.check(job.away, "the brick never fell away")
	end,
})
