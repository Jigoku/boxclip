-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

--[[
	checkpoint: touching one switches it on once, sets the spawn and saves
	the world; after a death the player respawns at it, still on (not
	switched on a second time), and it plays its respawn effect; touched
	mid-slide, the respawn still stands on the ground. Each
	style, saved and loaded with it; the wheel changes it keeping the
	bottom middle in place; its animation is the same at any frame rate

	covers: switching on once, the spawn, respawning at one still on and its effect, each style saved and changed with the wheel, at any frame rate
	run for: src/entities/checkpoints.lua | `player:respawn`
--]]

-- the styles, in order (the test file loads before the entities do)
local styles = { "pad", "beacon", "gyro" }

T.job("the styles are the ones tested", {
	setup = function()
		T.check(T.join(checkpoints.styles, ",") == T.join(styles, ","), "styles: %s", T.join(checkpoints.styles, ","))
	end,
})

T.job("checkpoints save and load with their style", {
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		local def = entities.lists.checkpoint
		local one, two = checkpoints:add(10, -400, 1), checkpoints:add(80, -400, 3)
		T.check(def.save(one) == "checkpoints:add(10,-400,1)", "style 1 saved as %s", def.save(one))
		T.check(def.save(two) == "checkpoints:add(80,-400,3)", "style 3 saved as %s", def.save(two))
		world.entities.checkpoint = {}
		assert(loadstring(def.save(one) .. "\n" .. def.save(two)))()
		local list = world.entities.checkpoint
		T.check(#list == 2 and list[1].style == 1 and list[1].x == 10 and list[2].style == 3 and list[2].x == 80,
			"loaded back: %d checkpoints, styles %s and %s", #list, list[1] and list[1].style, list[2] and list[2].style)
		T.check(checkpoints:add(0, 0, 99).style == #styles and checkpoints:add(0, 0, "x").style == 1,
			"a bad style isn't kept in range")
	end,
})

-- a map from before the devices: its checkpoint, a crystal 90x100 with
-- its top left at x, y, is a pad standing where the crystal stood
T.job("an old map's checkpoint is a pad where its crystal stood", {
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		local e = checkpoints:add(10, -400)
		T.check(e.style == 1, "style %d, not the pad", e.style)
		T.check(math.abs(e.x + e.w / 2 - 55) <= 0.5 and e.y + e.h == -300,
			"its bottom middle at %.1f,%.1f, not the crystal's 55,-300", e.x + e.w / 2, e.y + e.h)
	end,
})

T.job("the texture wheel steps a checkpoint's style, its bottom middle kept", {
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		local e = checkpoints:add(0, -400)
		local def = entities.lists.checkpoint
		local bx, by = e.x + e.w / 2, e.y + e.h
		for s = 2, #styles do
			def.texture(e, -1)
			T.check(e.style == s and checkpoints.style == s, "wheel down: style %d, not %d", e.style, s)
			T.check(math.abs(e.x + e.w / 2 - bx) <= 0.5 and e.y + e.h == by,
				"%s: bottom middle at %.1f,%.1f, not %.1f,%.1f", styles[s], e.x + e.w / 2, e.y + e.h, bx, by)
		end
		def.texture(e, -5)
		T.check(e.style == #styles, "past the last: style %d", e.style)
		def.texture(e, 9)
		T.check(e.style == 1, "past the first: style %d", e.style)
	end,
})

-- touch it, die, and respawn at it
for s, name in ipairs(styles) do
	T.job(("%s: switched on once, respawned at, its effect played"):format(name), {
		seconds = 5,
		setup = function(job)
			T.loadmap(mapio.newmap, "game")
			world.splash.opacity = 0
			player.lives = 3
			local e = checkpoints:add(player.x + 120, 0, s)
			e.y = -e.h
			collision:rebuild()
			job.on = 0
			job.activate = checkpoints.activate
			checkpoints.activate = function(self, c)
				job.on = job.on + 1
				return job.activate(self, c)
			end
			-- walk into it
			player.x = e.x + e.w / 2 - player.w / 2
		end,
		each = function(job)
			local e = world.entities.checkpoint[1]
			if not job.saved and e.activated then
				job.saved = job.frame
				T.check(math.abs(player.spawnX - (e.x + e.w / 2 - player.w / 2)) < 1, "the spawn isn't at it")
			elseif job.saved and not job.dead and job.frame == job.saved + 60 then
				T.check(e.t and e.t >= checkpoints.ontime, "not switched on a second in (t %s)", tostring(e.t))
				player:die()
				job.dead = job.frame
			elseif job.dead and player.alive and not job.back then
				job.back = job.frame
				T.check(e.activated and e.current, "dormant again after the respawn")
				T.check(e.respawn, "no respawn effect")
				if name == "pad" then T.check(player.opacity < 0.2, "the player didn't fade in (%.2f)", player.opacity) end
			end
		end,
		finish = function(job)
			checkpoints.activate = job.activate
			local e = world.entities.checkpoint[1]
			T.check(job.saved, "never switched on")
			T.check(job.back, "never respawned")
			T.check(job.on == 1, "switched on %d times", job.on)
			T.check(e and not e.respawn, "the respawn effect didn't end")
			T.check(player.opacity == 1, "the player left at opacity %.2f", player.opacity)
		end,
	})
end

-- touched mid-slide (the player shorter and wider), the spawn is still
-- for standing on it: after a death the player lands on the ground, not
-- in it and through it
T.job("touched mid-slide, the respawn stands on the ground", {
	seconds = 6,
	setup = function(job)
		T.loadmap(mapio.newmap, "game")
		world.splash.opacity = 0
		player.lives = 3
		local e = checkpoints:add(player.x + 120, 0, 1)
		e.y = -e.h
		collision:rebuild()
		local slide = player.sprite.slide[1]
		player.w, player.h = slide:getWidth(), slide:getHeight()
		checkpoints:activate(e)
		job.stand = player.sprite.idle[1]:getHeight()
		T.check(player.spawnY == -job.stand, "spawn y %s, not %d (standing on the ground)", tostring(player.spawnY), -job.stand)
		player:die("test")
	end,
	finish = function(job)
		T.check(player.alive, "never respawned")
		local feet = player.y + player.h
		T.check(math.abs(feet) < 1, "the player's feet are at %.1f after the respawn, not on the ground at 0", feet)
	end,
})


-- the same seconds switched on at different frame rates move it as far
T.job("the animation is the same at any frame rate", {
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		local at = {}
		for _, fps in ipairs({ 20, 60, 165 }) do
			world.entities.checkpoint = {}
			local b, g = checkpoints:add(0, -400, 2), checkpoints:add(200, -400, 3)
			b.activated, b.t, g.activated, g.t = true, 0, true, 0
			for _ = 1, fps * 2 do checkpoints:update(1 / fps) end
			at[fps] = { b.sweep, g.phase }
		end
		for _, fps in ipairs({ 20, 165 }) do
			T.check(math.abs(at[fps][1] - at[60][1]) < 0.05 and math.abs(at[fps][2] - at[60][2]) < 0.05,
				"at %dfps: beam %.3f, rings %.3f; at 60fps %.3f, %.3f", fps, at[fps][1], at[fps][2], at[60][1], at[60][2])
		end
	end,
})
