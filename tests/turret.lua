-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

--[[
	turret: stays where it is placed, sweeps idle, and when the player
	comes close it tracks them and fires shots that kill them, at any
	frame rate; not through a platform, not behind it, not out of range,
	not in the editor. A jump on it breaks it, bouncing the player up.
	Its direction is kept on save and reload

	covers: the turret: its sweep, tracking and shots, a jump on it, its direction saved, at any frame rate
	run for: src/entities/enemies/turret.lua
--]]

-- the widest solid platform the player stands over
local function ground()
	local best
	for _, p in ipairs(world.entities.platform) do
		if p.clip and p.y >= player.y and player.x >= p.x and player.x <= p.x + p.w
		and (not best or p.y < best.y) then
			best = p
		end
	end
	return best
end

-- a turret dx from the player, standing on their platform (or at dy from
-- it), facing dir; returns it
local function place(dx, dir, dy)
	local p = ground()
	enemies:add(player.x + dx, (p and p.y or player.y + player.h) - 32 + (dy or 0), 0, 0, dir or 0, "turret")
	return world.entities.enemy[#world.entities.enemy]
end

-- run a turret for a few seconds; setup places it, check gets the job
local function watch(label, fps, setup, check, editing)
	T.job(label, {
		seconds = 3,
		dt = function() return 1 / fps end,
		setup = function(job)
			T.loadmap(mapio.newmap, editing and "editing" or "game")
			world.splash.opacity = 0
			job.turret = setup(job)
			job.x, job.y = job.turret.x, job.turret.y
			job.fired, job.tracked, job.aims, job.alarm = 0, false, {}, 0
			local fire = enemies.types.turret.fire
			job.fire = fire
			enemies.types.turret.fire = function(self, e, ...)
				job.fired = job.fired + 1
				return fire(self, e, ...)
			end
		end,
		each = function(job)
			-- the player stands still
			player.xvel = 0
			job.tracked = job.tracked or job.turret.tracking
			job.aims[#job.aims + 1] = job.turret.aim
			job.alarm = math.max(job.alarm, job.turret.alarm)
		end,
		finish = function(job)
			enemies.types.turret.fire = job.fire
			T.check(job.turret.x == job.x and job.turret.y == job.y, "the turret moved from %d,%d to %d,%d",
				job.x, job.y, job.turret.x, job.turret.y)
			check(job)
		end,
	})
end

for _, fps in ipairs({ 144, 60, 20 }) do
	watch(("a turret shoots the player close by at %dfps"):format(fps), fps, function()
		return place(220)
	end, function(job)
		T.check(job.tracked, "the turret didn't track the player")
		T.check(job.fired > 0, "the turret didn't fire")
		T.check(not player.alive, "the turret's shots didn't kill the player")
		T.check(job.alarm == 1, "the alarm light didn't come on (%.2f)", job.alarm)
	end)
end

watch("a turret tracks but doesn't fire from far", 60, function()
	return place(450)
end, function(job)
	T.check(job.tracked, "the turret didn't track the player in range")
	T.check(job.fired == 0, "the turret fired %d times from beyond its fire range", job.fired)
	-- it turned toward them, to its left
	local last = job.aims[#job.aims]
	T.check(math.cos(last) < -0.5, "the turret aims at %.2f, not left toward the player", last)
	T.check(player.alive, "the player died")
end)

watch("a turret ignores the player out of range", 60, function()
	return place(900)
end, function(job)
	T.check(not job.tracked and job.fired == 0, "the turret tracked (%s) or fired (%d) out of range",
		tostring(job.tracked), job.fired)
	-- but its head sweeps
	local lo, hi = math.huge, -math.huge
	for _, a in ipairs(job.aims) do lo, hi = math.min(lo, a), math.max(hi, a) end
	T.check(hi - lo > 0.3, "the idle turret didn't sweep (%.2f)", hi - lo)
end)

watch("a turret doesn't see through a platform", 60, function()
	local t = place(220)
	-- a wall between them
	platforms:add({ x = player.x + 110, y = t.y - 200, w = 40, h = 240, clip = true })
	return t
end, function(job)
	T.check(not job.tracked and job.fired == 0, "the turret saw through a wall: tracked %s, fired %d",
		tostring(job.tracked), job.fired)
	T.check(player.alive, "the player died behind a wall")
end)

watch("a turret doesn't see behind it", 60, function()
	-- facing up, in the air over the player's head
	return place(40, 0, -240)
end, function(job)
	T.check(not job.tracked and job.fired == 0, "the turret saw behind itself: tracked %s, fired %d",
		tostring(job.tracked), job.fired)
end)

watch("a turret doesn't fire in the editor", 60, function()
	return place(220)
end, function(job)
	T.check(not job.tracked and job.fired == 0, "the turret tracked (%s) or fired (%d) in the editor",
		tostring(job.tracked), job.fired)
end, true)

T.job("a jump on a turret breaks it", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "game")
		local t = place(300)
		player.x, player.y = t.x + 6, t.y - player.h - 2
		player.newX, player.newY = player.x, t.y - player.h + 6
		player.jumping = true
		local score = player.score
		enemies.types.turret:checkCollision(t, 1 / 60)
		T.check(not t.alive, "a jump on the turret didn't break it")
		T.check(player.score > score, "breaking the turret scored nothing")
		T.check(player.alive, "the player died breaking it")
		-- up is positive yvel
		T.check(player.yvel == player.jumpheight, "the player didn't bounce up off it (yvel %d)", player.yvel)
	end,
})

T.job("a turret's direction kept on save and reload", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		for dir = 0, 3 do enemies:add(100 + dir * 100, 100, 0, 0, dir, "turret") end
		mapio:savemap("test_turret.lua")
		T.check(T.loadmap("test_turret.lua", "game"), "saved map did not load")
		local dirs = {}
		for _, e in ipairs(world.entities.enemy) do
			if e.type == "turret" then dirs[#dirs + 1] = e.dir end
		end
		T.check(T.join(dirs, " ") == "0 1 2 3", "directions after reload: %s", T.join(dirs, " "))
		local side = world.entities.enemy[#world.entities.enemy]
		T.check(side.w == 32 and side.h == 44, "a turret on its side is %dx%d", side.w, side.h)
	end,
})


-- an icicle falling on a turret breaks it, and its shots go with it
T.job("an icicle breaks a turret and its shots", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "game")
		local t = place(300)
		t.shots = { { x = t.x, y = t.y, vx = 100, vy = 0, t = 0 } }
		enemies:add(t.x, t.y - 40, 0, 0, 0, "icicle")
		local ice = world.entities.enemy[#world.entities.enemy]
		ice.falling, ice.newY = true, t.y
		enemies.types.icicle:checkCollision(ice, 1 / 60)
		T.check(not t.alive, "the icicle didn't break the turret")
		T.check(#t.shots == 0, "%d shots left after the turret broke", #t.shots)
	end,
})

T.job("an icicle lands on a shaped platform's outline", {
	seconds = 2,
	setup = function()
		T.loadmap(mapio.newmap, "game")
		platforms:add({ x = 1000, y = 1000, w = 300, h = 150, clip = true,
			points = { 0, 150, 300, 0, 300, 150 } })
		job.platform = world.entities.platform[#world.entities.platform]
		enemies:add(1000, 800, 0, 0, 0, "icicle")
		job.ice = world.entities.enemy[#world.entities.enemy]
		job.ice.falling = true
	end,
	finish = function(job)
		local floor = collision.edgeat(job.platform, "floor", job.ice.x + job.ice.w / 2, -math.huge)
		T.check(job.ice.landed, "the icicle did not land")
		T.check(floor and math.abs(job.ice.y + job.ice.h - floor) < 1,
			"the icicle landed at %.1f, not on the outline at %s",
			job.ice.y + job.ice.h, tostring(floor))
	end,
})
