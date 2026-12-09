-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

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

-- known, not fixed
local known = {}

-- New Map as it is: the player on its one platform, with a wall either
-- side standing on it (through one, the player runs off its end)
local function build(wall)
	T.loadmap(mapio.newmap, "game")

	local fy = player.y + player.h
	for _, wx in ipairs({ player.x + 200, player.x - 260 }) do
		if wall == "solid" then
			platforms:add({ x = wx, y = fy - 300, w = 60, h = 300, clip = true })
		elseif wall == "stacked" then
			for y = fy - 300, fy - 20, 20 do
				platforms:add({ x = wx, y = y, w = 60, h = 20, clip = true })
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


--[[
	sliding backwards (toward a wall while facing away from it): the slide
	widens the player behind them, toward the wall, which mustn't take
	them into it, or through it. Walls on the floor, sunk into it, and a
	shaped one; a slide started near the wall, and with the back to it
	(toward it, and away)
--]]

-- New Map with one wall on the given side of the player
local function slidewall(kind, side)
	T.loadmap(mapio.newmap, "game")
	local fy = player.y + player.h
	local wx = side == "left" and player.x - 220 or player.x + player.w + 160
	local f = { x = wx, y = fy - 300, w = 60, h = 300, clip = true }
	if kind == "sunk" then
		f.h = 340
	elseif kind == "shaped" then
		f.points = { 0,0, 60,0, 60,300, 0,300 }
	end
	platforms:add(f)
	collision:rebuild()
	return world.entities.platform[#world.entities.platform]
end

for _, rate in ipairs(rates) do
	for _, kind in ipairs({ "solid", "sunk", "shaped" }) do
		for _, side in ipairs({ "left", "right" }) do
			-- gap: how far from the wall the slide starts; dir: moving
			-- toward the wall (backwards) or away from it, back to it
			for _, start in ipairs({ { 20, "toward" }, { 5, "toward" }, { 0, "toward" }, { 0, "away" } }) do
				local gap, dir = start[1], start[2]
				local label = ("%s slide %s a %s wall, %s, from %dpx"):format(rate[1],
					dir == "toward" and "back into" or "away from", kind, side, gap)
				T.job(label, {
					seconds = 2,
					dt = rate[2],
					setup = function(job)
						job.wall = slidewall(kind, side)
					end,
					each = function(job)
						local w = job.wall
						-- once standing on the floor: facing away from the
						-- wall, at running speed toward it (or away), slide
						if job.frame == 5 then
							local s = side == "left" and -1 or 1
							player.x = side == "left" and w.x + w.w + gap or w.x - player.w - gap
							player.xvel = (dir == "toward" and s or -s) * player.speed
							player.dir, player.lastdir = -s, -s
							T.hold(binds.slide)
						elseif job.frame > 5 and player.sliding then
							job.slid = true
						end
						-- in a plain wall at all (a shaped one's walls allow
						-- for some overlap: physics.edgetolerance)
						if job.frame > 5 and kind ~= "shaped" and not job.inside and collision:overlaps(player, w) then
							job.inside = ("at %.2fs, x %.1f, w %d"):format(job.t, player.x, player.w)
						end
					end,
					finish = function(job)
						local w = job.wall
						local through = side == "left" and player.x + player.w <= w.x + w.w / 2
							or side == "right" and player.x >= w.x + w.w / 2
						T.check(job.slid, "%s: never slid", label)
						T.check(not through, "%s: through the wall (x %.1f, y %.1f)", label, player.x, player.y)
						T.check(not job.inside, "%s: inside the wall %s", label, job.inside or "")
					end,
				})
			end
		end
	end
end
