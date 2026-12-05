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
	fall: long falls land on thin platforms, crates and logs at any frame
	rate (issue #79), and falls are capped at physics.maxfall
--]]

-- drop the player from a height onto something 20px tall
local function drop(name, add, fps, height)
	T.job(("%s from %d at %dfps"):format(name, height, fps), {
		seconds = 30,
		dt = function() return 1/fps end,
		setup = function(job)
			T.loadmap("newmap.lua", "game")
			for _, group in pairs(world.entities) do
				for i = #group, 1, -1 do table.remove(group, i) end
			end
			world.deadzone = 100000
			job.top = add(0, 0)
			player.x, player.y = 10, -height - player.h
			player.newX, player.newY = player.x, player.y
			player.xvel, player.yvel = 0, 0
		end,
		each = function(job)
			job.fastest = math.max(job.fastest or 0, -player.yvel)
			if player.y > job.top + 200 then
				T.fail("went through: %s from %d at %dfps", name, height, fps)
				job.through = true
				job.frames = job.frame -- stop here
				job.seconds = nil
			elseif player.carried and player.yvel == 0 then
				job.seconds = nil
				job.frames = job.frame
			end
		end,
		finish = function(job)
			if not T.check(physics.maxfall, "physics.maxfall is not set") then return end
			if job.fastest > physics.maxfall then
				T.fail("fell at %d px/s, more than physics.maxfall (%d)", job.fastest, physics.maxfall)
			end
			if job.through then return end
			if not (player.carried and player.y + player.h <= job.top + 1) then
				T.fail("did not land on the %s (%s from %d at %dfps)", name, name, height, fps)
			end
		end,
	})
end

local things = {
	platform = function(x, y)
		platforms:add(x, y, 200, 20, false, false, false, 0, 0, false, 0, 1)
		return y
	end,
	["clip platform"] = function(x, y)
		platforms:add(x, y, 200, 20, true, false, false, 0, 0, false, 0, 1)
		return y
	end,
	crate = function(x, y)
		crates:add(x, y, "gem")
		return y
	end,
	log = function(x, y)
		traps:add(x, y, "log")
		return y
	end,
}

for _, name in ipairs({ "platform", "clip platform", "crate", "log" }) do
	for _, fps in ipairs({ 144, 60, 30, 10 }) do
		drop(name, things[name], fps, 20000)
	end
end
drop("platform", things.platform, 60, 300)
