-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

--[[
	crusher: at any frame rate it kills a player standing beneath it,
	pushes a player partly under its edge out to that side, stops a
	player walking into its side (they don't walk in and die), plays its
	crush once per landing however many platforms it lands on, and
	doesn't move while selected in the editor

	covers: the crusher: a kill beneath it, a push out from under its edge, its side a wall, its sound, at any frame rate
	run for: src/entities/enemies/crusher.lua
--]]

local GROUND = 0 -- newmap's platform top

-- a crusher whose box's left edge is at x, landing on the ground after
-- drop px (0: resting on it), speed given; returns it
local function crusher(x, drop, speed)
	local h = enemies.textures.crusher[1]:getHeight()
	enemies:add(x - 5, GROUND - h - drop, speed or 100, drop, 0, "crusher")
	return world.entities.enemy[#world.entities.enemy]
end

-- the crusher's hurting box (inset 5 px, as crusher.lua has it)
local function box(c) return c.x + 5, c.x + c.w - 5 end

local function watch(label, fps, opts)
	T.job(label, {
		seconds = opts.seconds or 3,
		dt = function() return 1 / fps end,
		setup = function(job)
			T.loadmap(mapio.newmap, opts.editing and "editing" or "game")
			world.splash.opacity = 0
			input.override = nil
			job.deaths = 0
			if opts.setup then opts.setup(job) end
		end,
		each = function(job)
			-- let the player land first
			if job.frame == 20 then job.c = opts.place(job) end
			if not job.c then return end
			if not player.alive and not job.dead then
				job.dead, job.deaths = true, job.deaths + 1
			end
			if opts.each then opts.each(job) end
		end,
		finish = function(job)
			T.releaseall()
			if opts.finish then opts.finish(job) end
			opts.check(job)
		end,
	})
end

for _, fps in ipairs({ 165, 60, 20 }) do
	watch(("a crusher kills a player beneath it at %dfps"):format(fps), fps, {
		place = function()
			return crusher(player.x + player.w / 2 - 65, 200)
		end,
		check = function(job)
			T.check(job.dead, "the player under it lived")
		end,
	})

	watch(("a crusher pushes a player partly under it aside at %dfps"):format(fps), fps, {
		place = function()
			-- the player's right 20 px under its left edge
			return crusher(player.x + player.w - 20, 200)
		end,
		each = function(job)
			job.overlap = math.max(job.overlap or 0, player.x + player.w - box(job.c))
		end,
		check = function(job)
			T.check(not job.dead, "the player at its edge was killed")
			T.check(player.x + player.w <= box(job.c) + 0.5,
				"the player was left under its edge: right %.1f, its left %.1f",
				player.x + player.w, box(job.c))
		end,
	})

	watch(("a player walking into a crusher's side is stopped at %dfps"):format(fps), fps, {
		place = function(job)
			job.walking = true
			-- resting on the ground, still
			return crusher(player.x + player.w + 60, 0, 0)
		end,
		each = function(job)
			if job.walking then T.hold(binds.right) end
			job.far = math.max(job.far or -math.huge, player.x + player.w - box(job.c))
		end,
		check = function(job)
			T.check(not job.dead, "the player walked into its side and died")
			T.check(job.far <= 0.5, "the player got %.1f px into its side", job.far)
		end,
	})

	watch(("a crusher plays its crush once a landing at %dfps"):format(fps), fps, {
		seconds = 2,
		setup = function(job)
			job.crushes, job.play = 0, sound.play
			sound.play = function(s, fx, ...)
				if fx == sound.effects["crush"] then job.crushes = job.crushes + 1 end
				return job.play(s, fx, ...)
			end
		end,
		place = function(job)
			-- a second platform level with the ground, under it too
			platforms:add({ x = -300, y = GROUND, w = 600, h = 20, texture = 1 })
			collision:rebuild()
			-- away from the player, landing in about a third of a second
			return crusher(player.x + 150, 200)
		end,
		each = function(job)
			local c = job.c
			local down = c.y >= c.yorigin + c.movedist - 0.01
			if down and not job.down then job.landings = (job.landings or 0) + 1 end
			job.down = down
		end,
		finish = function(job) sound.play = job.play end,
		check = function(job)
			T.check((job.landings or 0) > 0, "it never landed")
			T.check(job.crushes == (job.landings or 0), "%d crushes for %d landings",
				job.crushes, job.landings or 0)
		end,
	})
end

watch("a crusher selected in the editor stays put", 60, {
	editing = true,
	place = function(job)
		return crusher(player.x + 300, 200)
	end,
	each = function(job)
		-- the pointer on it: the editor selects it after the world updates
		local c = job.c
		editor.mouse.x, editor.mouse.y = c.x + c.w / 2, c.y + c.h / 2
		editor.mouse.rawx, editor.mouse.rawy = editor.mouse.x, editor.mouse.y
		if c.selected and not job.y then job.y = c.y end
	end,
	check = function(job)
		T.check(job.y, "it was never selected")
		T.check(job.c.y == job.y, "it moved from %.1f to %.1f while selected", job.y or 0, job.c.y)
	end,
})
