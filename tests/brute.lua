-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

--[[
	brute: once the player is in range it throws movedist boulders, then
	tires; a jump on it while tired takes one health and bounces the
	player, and at none it's beaten; a touch while it fights kills the
	player, and invincibility doesn't let a jump hurt it then. A boulder
	kills the player, on the same arc at 10, 30 and 144fps

	covers: the boss: throws, then tires; a jump on it while tired, a touch while it fights, beaten at no health; a boulder's arc at any frame rate
	run for: src/entities/enemies/brute.lua | `enemies:drawhud`
--]]

-- the brute's type (the game's modules load after this file)
local B = setmetatable({}, { __index = function(_, k) return enemies.types.brute[k] end,
	__newindex = function(_, k, v) enemies.types.brute[k] = v end })

-- New Map with a wide floor at y 0 and nothing else, the player on it,
-- and a brute dx to their right, standing on it; returns the brute
local function arena(dx, throws)
	T.loadmap(mapio.newmap, "game")
	world.splash.opacity = 0
	world.entities.platform = {}
	platforms:add({ x = -1500, y = 0, w = 4000, h = 80, clip = true })
	player.x, player.y = 0, -player.h - 1
	player.newX, player.newY = player.x, player.y
	enemies:add(player.x + dx, -B.images.idle:getHeight() - 1, 0, throws or 3, 0, "brute")
	collision:rebuild()
	return world.entities.enemy[#world.entities.enemy]
end

-- the player put just above box x, y (its top), coming down onto it
local function dropon(x, y, jumping)
	player.x, player.y = x, y - player.h - 2
	player.newX, player.newY = player.x, y - player.h + 6
	player.yvel = -200
	player.jumping = jumping
end


T.job("a brute throws movedist boulders, then tires", {
	seconds = 5,
	setup = function(job)
		job.brute = arena(400, 3)
		-- boulders don't kill an invincible player
		player.invincible, player.invincible_timer = true, 60
		job.throws, job.tiredafter = 0, nil
		job.throw = B.throw
		B.throw = function(self, e, ...)
			job.throws = job.throws + 1
			return job.throw(self, e, ...)
		end
	end,
	each = function(job)
		player.xvel = 0
		if job.brute.state == "tired" and not job.tiredafter then job.tiredafter = job.throws end
	end,
	finish = function(job)
		B.throw = job.throw
		player.invincible = false
		T.check(job.brute.fighting, "the brute didn't start fighting")
		T.check(job.tiredafter == 3, "the brute tired after %s throws, not 3", tostring(job.tiredafter))
		T.check(job.brute.x == job.brute.xorigin, "the brute moved sideways, to %d", job.brute.x)
	end,
})


T.job("a brute out of range stays idle", {
	seconds = 2,
	setup = function(job) job.brute = arena(1200) end,
	each = function() player.xvel = 0 end,
	finish = function(job)
		T.check(job.brute.state == "idle" and #job.brute.shots == 0, "the brute fought from 1200px: %s", job.brute.state)
		T.check(player.alive, "the player died")
	end,
})


T.job("a jump on a tired brute takes one health", {
	frames = 2,
	setup = function()
		local e = arena(300)
		e.fighting, e.state, e.timer = true, "tired", 2
		local x, y = B:hitbox(e)
		dropon(x + 20, y, true)
		B:touch(e)
		T.check(e.health == B.health - 1, "health %d after a jump on it, not %d", e.health, B.health - 1)
		T.check(e.state == "hurt", "the brute is %s after a hit, not hurt", e.state)
		T.check(player.yvel == player.jumpheight, "the player didn't bounce off (yvel %d)", player.yvel)
		T.check(player.alive, "the player died jumping on a tired brute")
		-- no damage while hurt
		dropon(x + 20, y, true)
		B:touch(e)
		T.check(e.health == B.health - 1, "a hit while hurt took health: %d", e.health)
	end,
})


T.job("a brute at no health is beaten", {
	frames = 2,
	setup = function()
		local e = arena(300)
		e.fighting, e.state, e.timer, e.health = true, "tired", 2, 1
		local score = player.score
		local x, y = B:hitbox(e)
		dropon(x + 20, y, true)
		B:touch(e)
		T.check(not e.alive, "the brute wasn't beaten at no health")
		T.check(player.score == score + B.score, "beating it scored %d, not %d", player.score - score, B.score)
	end,
})


T.job("touching a fighting brute kills the player", {
	frames = 2,
	setup = function()
		local e = arena(300)
		e.fighting, e.state, e.timer = true, "windup", 1
		local x, y = B:hitbox(e)
		player.x, player.y = x + 10, y + 20
		player.newX, player.newY = player.x, player.y
		B:touch(e)
		T.check(not player.alive, "touching a fighting brute didn't kill the player")
	end,
})


T.job("an invincible jump on a fighting brute doesn't hurt it", {
	frames = 2,
	setup = function()
		local e = arena(300)
		e.fighting, e.state, e.timer = true, "windup", 1
		player.invincible = true
		local x, y = B:hitbox(e)
		dropon(x + 20, y, true)
		B:touch(e)
		player.invincible = false
		T.check(e.health == B.health, "a jump on it while it fights took health: %d", e.health)
		T.check(player.alive, "the invincible player died")
	end,
})


-- a boulder thrown at the player kills them, on the same arc and in the
-- same time at any frame rate
local arcs = {}
for _, fps in ipairs({ 10, 30, 144 }) do
	T.job(("a boulder kills the player at %dfps"):format(fps), {
		seconds = 3,
		dt = function() return 1 / fps end,
		setup = function(job)
			job.brute = arena(450)
			job.throwat, job.diedat = nil, nil
		end,
		each = function(job)
			player.xvel = 0
			local s = job.brute.shots[1]
			if s and not job.shot then
				job.shot = { x0 = s.x0, y0 = s.y0, vx = s.vx, vy = s.vy }
				job.throwat = job.t - s.t
			end
			if not player.alive and not job.diedat then job.diedat = job.t end
		end,
		finish = function(job)
			T.check(job.shot, "no boulder thrown")
			T.check(job.diedat, "the boulder didn't kill the player")
			if not (job.shot and job.diedat) then return end
			local flight = job.diedat - job.throwat
			T.check(flight > B.flight * 0.6 and flight < B.flight + 0.15, "the boulder took %.2fs to hit", flight)
			job.shot.flight = flight
			arcs[fps] = job.shot
		end,
	})
end

T.job("a boulder's arc is the same at any frame rate", {
	frames = 1,
	setup = function()
		local a, b, c = arcs[10], arcs[30], arcs[144]
		if not (a and b and c) then T.fail("an arc is missing") return end
		for _, o in ipairs({ a, b }) do
			T.check(math.abs(o.vx - c.vx) < 1e-6 and math.abs(o.vy - c.vy) < 1e-6
				and math.abs(o.x0 - c.x0) < 1e-6 and math.abs(o.y0 - c.y0) < 1e-6,
				"arcs differ: %.3f,%.3f from %.1f,%.1f against %.3f,%.3f from %.1f,%.1f",
				o.vx, o.vy, o.x0, o.y0, c.vx, c.vy, c.x0, c.y0)
			-- hit within one 10fps frame of each other
			T.check(math.abs(o.flight - c.flight) <= 0.1 + 1e-6, "flights differ: %.3f against %.3f", o.flight, c.flight)
		end
	end,
})
