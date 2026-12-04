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
	wall: holding a direction into a wall, the player must stay idle,
	not flicker to the run animation, at any frame rate
	(walls of platforms, stacked platform blocks, and crates)
--]]

local rates = {
	{ "30fps",  function() return 1/30 end },
	{ "60fps",  function() return 1/60 end },
	{ "144fps", function() return 1/144 end },
	{ "240fps", function() return 1/240 end },
	-- uneven frame times, as in a real run
	{ "jitter", function() return love.math.random(4, 34) / 1000 end },
}

-- known, not fixed: the player passes through a crate wall
local known = {
	["30fps crate left"] = "player passes through a crate wall moving left at 30fps",
}

local function build(wall)
	T.loadmap("newmap.lua", "game")
	world.entities.enemy = {}

	-- a floor under the player, and a wall either side
	local fy = player.y + player.h + 2
	platforms:add(player.x - 400, fy, 1200, 40, true, false, false, 0, 0, false, 0, 1)
	for _, wx in ipairs({ player.x + 200, player.x - 260 }) do
		if wall == "solid" then
			platforms:add(wx, fy - 300, 60, 300, true, false, false, 0, 0, false, 0, 1)
		elseif wall == "stacked" then
			for y = fy - 300, fy - 20, 20 do
				platforms:add(wx, y, 60, 20, true, false, false, 0, 0, false, 0, 1)
			end
		elseif wall == "crate" then
			local h = crates.textures[1]:getHeight()
			for i = 1, 4 do crates:add(wx, fy - i*h, "gem") end
		end
	end
	collision:rebuild()
end

for _, rate in ipairs(rates) do
	for _, wall in ipairs({ "solid", "stacked", "crate" }) do
		for _, dir in ipairs({ "right", "left" }) do
			local label = rate[1] .. " " .. wall .. " " .. dir
			T.job(label, {
				seconds = 3,
				dt = rate[2],
				setup = function(job)
					build(wall)
					T.hold(binds[dir])
					job.states, job.changes = {}, 0
				end,
				-- the player reaches the wall within 2s; check the last second
				each = function(job)
					if job.t < 2 then return end
					job.states[player.state] = (job.states[player.state] or 0) + 1
					if job.last and job.last ~= player.state then job.changes = job.changes + 1 end
					job.last = player.state
				end,
				finish = function(job)
					local s = {}
					for k, v in pairs(job.states) do s[#s+1] = k .. "=" .. v end
					table.sort(s)
					local ok = job.changes == 0 and next(job.states) == "idle" and not next(job.states, "idle")
					if ok then return end
					if known[label] then
						T.knownfail("%s: %s (%s)", label, known[label], T.join(s, " "))
					else
						T.fail("%s: not steady idle against the wall (%s, %d changes)", label, T.join(s, " "), job.changes)
					end
				end,
			})
		end
	end
end
