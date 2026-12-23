-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team


--[[
	enemies: sliding down a slope into one that a slide kills kills it, and
	the slide carries on down the slope: no bounce up, as a jump onto it
	gives (lower down the slope, its top is below the player's). Falling
	onto one still sliding (eg; off an edge) bounces, as a jump does. A slide
	hits one taller than twice its own height (a blob) too

	covers: a slide kill down a slope carries on, with no bounce (walker, goblin, shadow)
	run for: src/entities/enemies.lua src/entities/enemies/ | enemy kill checks
--]]

for _, name in ipairs({ "walker", "goblin", "shadow" }) do
	T.job(("sliding into a %s"):format(name), {
		seconds = 1.2,
		setup = function(job)
			T.loadmap(mapio.newmap, "game")
			for _, group in pairs(world.entities) do
				for i = #group, 1, -1 do table.remove(group, i) end
			end
			world.deadzone = 100000
			-- a ramp down to the right, 1 in 2
			platforms:add({ x = 0, y = 0, w = 800, h = 440, clip = true,
				points = { 0, 0, 800, 400, 800, 440, 0, 440 } })
			collision:rebuild()
			-- it drops onto the ramp before the slide reaches it
			enemies:add(500, 0, 0, 0, 0, name)
			job.e = world.entities.enemy[#world.entities.enemy]
			player.x, player.y = 20, 25 - player.h
			player.newX, player.newY = player.x, player.y
			player.xvel, player.yvel = 0, 0
		end,
		each = function(job)
			if job.t >= 0.4 and not job.slid and player.carried then
				player.xvel, player.sliding, player.lastdir, player.dir = 700, true, 1, 0
				job.slid = true
			elseif job.slid then
				job.highest = math.max(job.highest or 0, player.yvel)
			end
		end,
		finish = function(job)
			T.check(job.slid, "the slide never started (%s)", name)
			T.check(not job.e.alive, "the slide didn't kill the %s", name)
			T.check((job.highest or 0) <= 0, "sliding into the %s threw the player up at %.0f px/s (its h %d, the slide's %d)",
				name, job.highest or 0, job.e.h, player.h)
		end,
	})
end


T.job("falling onto a walker still sliding", {
	seconds = 1.2,
	setup = function(job)
		T.loadmap(mapio.newmap, "game")
		for _, group in pairs(world.entities) do
			for i = #group, 1, -1 do table.remove(group, i) end
		end
		world.deadzone = 100000
		platforms:add({ x = -500, y = 0, w = 2000, h = 40, clip = true })
		collision:rebuild()
		enemies:add(400, -150, 0, 0, 0, "walker")
		job.e = world.entities.enemy[#world.entities.enemy]
		player.x, player.y = 0, -player.h
		player.newX, player.newY = player.x, player.y
		player.xvel, player.yvel = 0, 0
	end,
	each = function(job)
		local e = job.e
		if job.t >= 0.4 and not job.dropped then
			-- a little above it, sliding, falling (fast enough that the
			-- slide lasts the fall, which drifts it ~35px)
			player.x, player.y = e.x + e.w / 2 - player.w / 2 - 35, e.y - player.h - 60
			player.newX, player.newY = player.x, player.y
			player.xvel, player.yvel, player.sliding, player.jumping = 150, 0, true, false
			player.lastdir, player.dir = 1, 0
			job.dropped = true
		elseif job.dropped and not e.alive and not job.after then
			job.after = player.yvel
		end
	end,
	finish = function(job)
		T.check(not job.e.alive, "falling onto the walker didn't kill it")
		T.check(job.after and job.after > 0, "falling onto the walker sliding didn't bounce (yvel %s)", tostring(job.after))
	end,
})


T.job("sliding into a blob", {
	seconds = 1.2,
	setup = function(job)
		T.loadmap(mapio.newmap, "game")
		for _, group in pairs(world.entities) do
			for i = #group, 1, -1 do table.remove(group, i) end
		end
		world.deadzone = 100000
		platforms:add({ x = -500, y = 0, w = 2000, h = 40, clip = true })
		collision:rebuild()
		enemies:add(400, -150, 0, 0, 0, "blob")
		job.e = world.entities.enemy[#world.entities.enemy]
		player.x, player.y = 0, -player.h
		player.newX, player.newY = player.x, player.y
		player.xvel, player.yvel = 0, 0
	end,
	each = function(job)
		if job.t >= 0.4 and not job.slid and player.carried then
			player.xvel, player.sliding, player.lastdir, player.dir = 700, true, 1, 0
			job.slid = true
		elseif job.slid then
			job.highest = math.max(job.highest or 0, player.yvel)
		end
	end,
	finish = function(job)
		T.check(job.e.h > 2 * 50, "the blob is %dpx, no taller than twice a slide", job.e.h)
		T.check(not job.e.alive, "the slide passed through the blob (%dpx tall)", job.e.h)
		T.check(player.alive, "the slide into the blob killed the player")
		T.check((job.highest or 0) <= 0, "sliding into the blob threw the player up at %.0f px/s", job.highest or 0)
	end,
})
