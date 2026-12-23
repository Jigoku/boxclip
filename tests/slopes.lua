-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team


--[[
	slopes: shaped platforms (debug_slopes.lua) at any frame rate: stood
	on, walked up and over, landed on from a long fall; their steep walls
	and ceilings stop the player; a one-way shape is jumped through; a
	slide speeds up downhill; the end of a slope launches; an outline saves
	and loads; and debug_slopes2 can be run through to its goal, walking
	off each ramp or jumping from it

	covers: shaped platforms in play (walking, landing, walls, ceilings, one-way, slides), at any frame rate; outlines saved and loaded
	run for: src/entities/platforms.lua src/game/physics.lua src/game/collision.lua src/maps/debug_slopes.lua src/maps/debug_slopes2.lua | `physics:shaped`, polygon tests
--]]

-- the player put at x, y (top left), still
local function put(x, y)
	player.x, player.y, player.newX, player.newY = x, y, x, y
	player.xvel, player.yvel, player.jumping, player.sliding = 0, 0, false, false
	player.ground = nil
	camera.x, camera.y = x, y
end

-- the floor of platform p under world x (the topmost)
local function floorat(p, x)
	return collision.edgeat(p, "floor", x, -math.huge)
end

-- debug_slopes's shaped platforms, in the order the map adds them
local function shape(n)
	local i = 0
	for _, p in ipairs(world.entities.platform) do
		if p.points then
			i = i + 1
			if i == n then return p end
		end
	end
end
local HILL, HEX, VALLEY, OVERHANG, STEEP = 1, 2, 3, 4, 5

-- true if the player's box, less its bottom physics.stepup (which steps
-- up into a floor), is inside shaped platform p: a corner or its middle
local function insideshape(p)
	local x, y, w, h = player.x, player.y, player.w, player.h - physics.stepup
	return collision.inpoly(p, x + 2, y + 2) or collision.inpoly(p, x + w - 2, y + 2)
		or collision.inpoly(p, x + 2, y + h) or collision.inpoly(p, x + w - 2, y + h)
		or collision.inpoly(p, x + w / 2, y + h / 2)
end

local function slopes(fps)
	local dt = function() return 1 / fps end

	T.job(("stand on a slope at %dfps"):format(fps), {
		seconds = 2, dt = dt,
		setup = function(job)
			T.loadmap("debug_slopes.lua", "game")
			put(470, -400)
		end,
		each = function(job)
			if job.t > 1 and not job.x then job.x = player.x end
		end,
		finish = function(job)
			local floor = floorat(shape(HILL), player.x + player.w / 2)
			T.check(player.carried, "not standing on the slope")
			T.check(math.abs(player.x - job.x) < 1, "slid %.1fpx on the slope", player.x - job.x)
			T.check(floor and math.abs(player.y + player.h - floor) < 2, "feet at %.1f, the slope at %s",
				player.y + player.h, tostring(floor))
		end,
	})

	T.job(("walk over the hill at %dfps"):format(fps), {
		seconds = 3.2, dt = dt,
		setup = function(job)
			T.loadmap("debug_slopes.lua", "game")
			put(150, -80)
			job.air, job.over = 0, false
		end,
		each = function(job)
			if job.t > 0.3 then T.hold(binds.right) end
			local cx = player.x + player.w / 2
			if cx > 420 and cx < 1180 then
				job.over = true
				if not player.carried then job.air = job.air + 1 end
			end
		end,
		finish = function(job)
			T.check(job.over, "never reached the hill: x %.0f", player.x)
			T.check(job.air <= 2, "off the ground %d frames walking over the hill", job.air)
			T.check(player.x > 1250, "didn't get over the hill: x %.0f", player.x)
		end,
	})

	T.job(("land on a peak at %dfps"):format(fps), {
		seconds = 2.5, dt = dt,
		setup = function(job)
			T.loadmap("debug_slopes.lua", "game")
			put(1570, -2500)
		end,
		finish = function(job)
			T.check(player.carried and math.abs(player.y + player.h - shape(HEX).y) < 2,
				"not on the hexagon's top: feet at %.1f, its top at %d", player.y + player.h, shape(HEX).y)
		end,
	})

	T.job(("a steep wall stops at %dfps"):format(fps), {
		seconds = 1.5, dt = dt,
		setup = function(job)
			T.loadmap("debug_slopes.lua", "game")
			put(3150, -80)
			T.hold(binds.right)
		end,
		finish = function(job)
			local p = shape(STEEP)
			T.check(player.x + player.w < p.x + 40, "went through the steep wall: x %.0f", player.x)
			T.check(math.abs(player.y + player.h) < 2, "climbed the steep wall: feet at %.1f", player.y + player.h)
		end,
	})

	-- the steep side, the hexagon's angled sides and the overhang's sloped
	-- underside keep the player out, however they're met: falling or
	-- jumping into them went through (the walls were tested by x alone)
	local function staysout(name, n, x, y, keys, check)
		T.job(("%s at %dfps"):format(name, fps), {
			seconds = 2, dt = dt,
			setup = function(job)
				T.loadmap("debug_slopes.lua", "game")
				put(x, y)
			end,
			each = function(job)
				for frame, held in pairs(keys) do
					if job.frame == frame then T.releaseall(); for _, k in ipairs(held) do T.hold(binds[k]) end end
				end
				if not job.inside and insideshape(shape(n)) then
					job.inside = ("x %.0f y %.0f at %.2fs"):format(player.x, player.y, job.t)
				end
			end,
			finish = function(job)
				T.check(not job.inside, "%s: inside the shape, %s", name, tostring(job.inside))
				if check then check(job, shape(n)) end
			end,
		})
	end
	-- at the steep side's foot, on the ground, not past the shape
	local function atfoot(job, p)
		T.check(player.x + player.w < p.x + 20, "not at the steep side's foot: x %.0f", player.x)
		T.check(math.abs(player.y + player.h) < 2, "not on the ground: feet at %.1f", player.y + player.h)
	end
	staysout("fall onto a steep side", STEEP, 3330, -500, {}, atfoot)
	staysout("fall onto a steep side moving right", STEEP, 3280, -500, { [1] = { "right" } }, atfoot)
	staysout("jump into a steep side", STEEP, 3150, -80, { [1] = { "right" }, [5] = { "right", "jump" } }, atfoot)
	staysout("slide into a steep side from against it", STEEP, 3150, -80,
		{ [1] = { "right" }, [math.floor(fps)] = { "right", "slide" } }, atfoot)
	staysout("jump right into the hexagon's side", HEX, 1380, -80, { [1] = { "right" }, [3] = { "right", "jump" } })
	staysout("jump left into the hexagon's side", HEX, 1760, -80, { [1] = { "left" }, [3] = { "left", "jump" } })
	staysout("jump into the overhang's underside", OVERHANG, 2900, -80, { [5] = { "jump" } })

	-- held into a steep side rising from the same shape's ground: stopped
	-- at its foot, steady (it was pushed back too far every other update,
	-- by the feet a little into the ground, so ran and stood by turns)
	T.job(("held steady against a steep side at %dfps"):format(fps), {
		seconds = 1.5, dt = dt,
		setup = function(job)
			T.loadmap(mapio.newmap, "game")
			-- (only this shape: the blank map's ground would hold the player too)
			world.entities.platform = {}
			platforms:add({ x = -300, y = -160, w = 600, h = 240, clip = true,
				points = {0,160,300,160,380,0,460,0,525,160,600,160,600,240,0,240} })
			collision:rebuild()
			put(-270, -80)
			T.hold(binds.right)
			job.changes = 0
		end,
		each = function(job)
			if job.t > 1 and job.state and player.state ~= job.state then job.changes = job.changes + 1 end
			job.state = player.state
		end,
		finish = function(job)
			T.check(job.changes == 0, "the state changed %d times in 0.5s against the steep side", job.changes)
			T.check(math.abs(player.x + player.w) < 2, "not at the steep side's foot (x 0): right side at %.2f", player.x + player.w)
		end,
	})

	T.job(("a ceiling stops a jump at %dfps"):format(fps), {
		seconds = 1.2, dt = dt,
		setup = function(job)
			T.loadmap("debug_slopes.lua", "game")
			put(2850, -80)
		end,
		each = function(job)
			if job.frame == 5 then T.hold(binds.jump) end
			local p = shape(OVERHANG)
			local ceil = collision.edgeat(p, "ceil", player.x + player.w / 2, math.huge)
			if ceil and player.y < ceil - 1 then job.through = player.y end
			job.top = math.min(job.top or 0, player.y)
		end,
		finish = function(job)
			T.check(not job.through, "the head went through the overhang, to %.1f", job.through or 0)
			T.check(job.top < -100, "didn't jump: top at %.1f", job.top)
		end,
	})

	T.job(("jump through a one-way shape at %dfps"):format(fps), {
		seconds = 1.5, dt = dt,
		setup = function(job)
			T.loadmap("debug_slopes.lua", "game")
			platforms:add({ x = -200, y = -120, w = 200, h = 30, points = {0,0,200,0,170,30,30,30} })
			job.p = world.entities.platform[#world.entities.platform]
			put(-130, -80)
		end,
		each = function(job)
			if job.frame == 5 then T.hold(binds.jump) end
		end,
		finish = function(job)
			T.check(player.carried and math.abs(player.y + player.h - job.p.y) < 2,
				"not on the one-way shape: feet at %.1f, its top at %d", player.y + player.h, job.p.y)
		end,
	})

	-- (the gain counts from when it's on the slope, however the start
	-- leaves it)
	T.job(("a slide speeds up downhill at %dfps"):format(fps), {
		seconds = 0.8, dt = dt,
		setup = function(job)
			T.loadmap("debug_slopes.lua", "game")
			-- on the hill's way down
			local p = shape(HILL)
			local x = p.x + 560
			put(x, floorat(p, x + player.w / 2) - player.h)
			player.xvel, player.sliding, player.lastdir = 300, true, 1
			player.dir = 0
		end,
		each = function(job)
			if not job.landed then
				if player.carried then job.landed = player.xvel end
				return
			end
			job.fastest = math.max(job.fastest or 0, player.xvel)
		end,
		finish = function(job)
			if not T.check(job.landed, "the slide never landed on the slope") then return end
			T.check(job.fastest > job.landed + 100, "the slide didn't speed up downhill: %.0f px/s landing, at most %.0f",
				job.landed, job.fastest or 0)
		end,
	})

	T.job(("a sideways spring doesn't suppress a ramp launch at %dfps"):format(fps), {
		frames = 2, dt = dt,
		setup = function()
			T.loadmap(mapio.newmap, "game")
			world.splash.opacity = 0
			world.entities.platform = {}
			platforms:add({ x = 0, y = -200, w = 600, h = 300, clip = true,
				points = {0,200,300,200,400,100,500,0,500,60,600,60,600,300,0,300} })
			collision:rebuild()
			local p = world.entities.platform[1]
			local floor, edge = collision.edgeat(p, "floor", 475, -math.huge)
			player.x, player.y = 445, floor - player.h
			springs:add(470, player.y + 10, 1, "spring_m")
			player.newX, player.newY = player.x, player.y
			player.xvel, player.yvel = 300, 0
			player.sliding, player.jumping, player.carried = true, false, true
			player.lastdir, player.dir = 1, 0
			player.ground, player.slope = p, edge
			camera.x, camera.y = player.x + player.w / 2, player.y + player.h / 2
		end,
		finish = function()
			T.check(player.yvel > 0 and player.ground == nil,
				"the sideways spring left the player at yvel %.1f, ground %s", player.yvel,
				tostring(player.ground ~= nil))
		end,
	})
end

for _, fps in ipairs({ 20, 60, 144 }) do slopes(fps) end


-- debug_slopes2 from spawn to goal, holding right (its walkers taken out):
-- every ramp's launch clears its gap walking, or jumping at its lip
local lips = { 3000, 5200, 7600, 8350 }
local function runthrough(fps, jumping)
	T.job(("run debug_slopes2 %s at %dfps"):format(jumping and "jumping" or "walking", fps), {
		seconds = 24, dt = function() return 1 / fps end,
		setup = function(job)
			T.loadmap("debug_slopes2.lua", "game")
			for i, e in ripairs(world.entities.enemy) do
				if e.type == "walker" then table.remove(world.entities.enemy, i) end
			end
			job.goal = false
		end,
		each = function(job)
			T.releaseall()
			T.hold(binds.right)
			local feet = player.x + player.w
			if jumping then
				for _, x in ipairs(lips) do
					if feet > x - 40 and feet < x + 10 then T.hold(binds.jump) end
				end
			end
			if not player.alive and not job.died then job.died = player.x end
			for _, p in ipairs(world.entities.portal) do
				if p.type == "goal" and p.activated then job.goal = true end
			end
		end,
		finish = function(job)
			T.releaseall()
			T.check(not job.died, "%s: died at x %.0f", job.label, job.died or 0)
			T.check(job.goal, "%s: didn't reach the goal: x %.0f", job.label, player.x)
		end,
	})
end
for _, fps in ipairs({ 20, 60, 144 }) do
	runthrough(fps, false)
	runthrough(fps, true)
end


T.job("outlines save and load", {
	frames = 1,
	setup = function()
		T.loadmap("debug_slopes.lua", "editing")
		local save = entities.lists.platform.save
		local plain, shaped = world.entities.platform[1], shape(HEX)
		T.check(not save(plain):match("points="), "a plain platform saved points: %s", save(plain))
		local line = save(shaped)
		T.check(line:match("points={[%d,]+}}%)$"), "no outline saved: %s", line)
		local n = #world.entities.platform
		assert(loadstring(line))()
		local copy = world.entities.platform[n + 1]
		T.check(copy and copy.points and #copy.points == #shaped.points, "the outline didn't load back")
		for i, v in ipairs(shaped.points) do
			if copy.points[i] ~= v then
				T.fail("point %d loaded as %s, not %s", i, tostring(copy.points[i]), tostring(v))
				break
			end
		end
		T.check(copy.x == shaped.x and copy.y == shaped.y and copy.w == shaped.w and copy.h == shaped.h,
			"the box loaded as %d,%d %dx%d", copy.x, copy.y, copy.w, copy.h)
	end,
})
