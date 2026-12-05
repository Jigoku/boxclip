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
	roamer: walks with no fixed range, turns around at walls (clipping
	platforms, crates), never turns on open floor (even across seams
	between platforms), stays put in the editor, and keeps its starting
	direction through map save and reload
--]]

-- an arena well away from the spawn: a floor of several platforms,
-- a wall on the left and either a wall or a crate on the right
local ax, ay = 6000, -400

local function arena(rightcrate)
	world.deadzone = 4000
	for i = 0, 5 do
		platforms:add(ax + i*100, ay, 100, 40, true, false, false, 0, 0, false, 0, 1)
	end
	platforms:add(ax - 40, ay - 200, 40, 240, true, false, false, 0, 0, false, 0, 1)
	if rightcrate then
		crates:add(ax + 500, ay - 50, "gem")
	else
		platforms:add(ax + 600, ay - 200, 40, 240, true, false, false, 0, 0, false, 0, 1)
	end
end

local function roamers()
	local list = {}
	for _, e in ipairs(world.entities.enemy) do
		if e.type == "roamer" then list[#list+1] = e end
	end
	return list
end

-- run a roamer between two walls; count turns, check it stays inside
local function bounce(label, rightcrate, startdir, fps)
	T.job(label, {
		seconds = 12,
		dt = function() return 1/fps end,
		setup = function(job)
			T.loadmap("newmap.lua", "game")
			arena(rightcrate)
			enemies:add(ax + 250, ay - 60, 100, 100, startdir, "roamer")
			job.e = roamers()[1]
			job.turns = 0
			job.last = job.e.movespeed
			job.right = rightcrate and (ax + 500) or (ax + 600)
		end,
		each = function(job)
			local e = job.e
			if e.movespeed ~= job.last then
				job.turns = job.turns + 1
				job.last = e.movespeed
			end
			if e.x < ax - 1 or e.x + e.w > job.right + 1 then
				T.fail("%s: roamer left the arena at x=%.1f", label, e.x)
				e.x = ax + 250 -- report once
			end
		end,
		finish = function(job)
			local e = job.e
			T.check(e.alive, "%s: roamer died", label)
			-- ~450px of floor at 100px/s over 12s: about 2.7 crossings
			T.check(job.turns >= 2 and job.turns <= 4,
				"%s: expected 2-4 turns, got %d", label, job.turns)
			T.check(math.abs(e.y - (ay - e.h)) < 2, "%s: not on the floor (y=%.1f)", label, e.y)
			T.log("%s: %d turns", label, job.turns)
		end,
	})
end

bounce("walls, start left, 60fps", false, 3, 60)
bounce("walls, start right, 60fps", false, 1, 60)
bounce("walls, 144fps", false, 1, 144)
bounce("walls, 30fps", false, 3, 30)
bounce("crate on the right", true, 1, 60)


-- open floor with no walls: walks straight off the end without turning
T.job("walks off ledges", {
	seconds = 8,
	setup = function(job)
		T.loadmap("newmap.lua", "game")
		world.deadzone = 4000
		for i = 0, 5 do
			platforms:add(ax + i*100, ay, 100, 40, true, false, false, 0, 0, false, 0, 1)
		end
		enemies:add(ax + 250, ay - 60, 100, 100, 1, "roamer")
		job.e = roamers()[1]
	end,
	finish = function(job)
		T.check(job.e.movespeed > 0, "roamer turned with nothing in its way")
		T.check(not job.e.alive or job.e.y > ay, "roamer did not fall off the ledge")
	end,
})


-- in the editor it stays where it was placed
T.job("still in the editor", {
	frames = 120,
	setup = function(job)
		T.loadmap("newmap.lua", "editing")
		arena(false)
		enemies:add(ax + 250, ay - 60, 100, 100, 1, "roamer")
		job.e = roamers()[1]
	end,
	finish = function(job)
		T.check(job.e.x == ax + 250, "roamer moved in the editor: x=%.1f", job.e.x)
	end,
})


-- starting direction and position survive save and reload, even after
-- it has turned around in a play test
T.job("save roamers", {
	seconds = 6,
	setup = function()
		T.loadmap("newmap.lua", "game")
		arena(false)
		enemies:add(ax + 100, ay - 60, 100, 100, 3, "roamer")
		enemies:add(ax + 400, ay - 60, 100, 100, 1, "roamer")
	end,
	finish = function()
		mapio:savemap("test_roamer.lua")
	end,
})
T.job("reload roamers", {
	frames = 2,
	setup = function()
		T.check(T.loadmap("test_roamer.lua", "editing"), "saved map did not load")
		local r = roamers()
		T.check(#r == 2, "expected 2 roamers, got %d", #r)
		if #r == 2 then
			table.sort(r, function(a, b) return a.xorigin < b.xorigin end)
			T.check(r[1].xorigin == ax + 100 and r[1].dir == 3 and r[1].movespeed < 0,
				"first roamer: x=%s dir=%s speed=%s", r[1].xorigin, r[1].dir, r[1].movespeed)
			T.check(r[2].xorigin == ax + 400 and r[2].dir == 1 and r[2].movespeed > 0,
				"second roamer: x=%s dir=%s speed=%s", r[2].xorigin, r[2].dir, r[2].movespeed)
		end
	end,
})
