-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

--[[
	claw: warns, then drops on the player passing beneath, grabs them,
	reels them up lying down, hurts them at the top and lets go, at any
	frame rate; a shield takes the hurt. Jump pressed quickly breaks free
	(and it waits longer before another drop); pressed slowly it doesn't.
	It doesn't drop on a player out of reach, to the side or behind a
	platform, or in the editor. Its reach is set with [ / ] and kept on
	save and reload

	covers: the claw: its drop, grab and reeling up, breaking free, its reach saved, at any frame rate
	run for: src/entities/enemies/claw.lua | `player.grabbed`
--]]

-- a claw hanging above the player (by above px, mount to feet), reach
-- given; returns it
local function hang(above, reach, dx)
	local cx = player.x + player.w / 2 + (dx or 0)
	enemies:add(cx - enemies.types.claw.cablex, player.y + player.h - above, 0, reach or 320, 0, "claw")
	return world.entities.enemy[#world.entities.enemy]
end

-- watch a claw for a few seconds; place makes it, check gets the job
local function watch(label, fps, place, check, opts)
	T.job(label, {
		seconds = opts and opts.seconds or 4,
		dt = function() return 1 / fps end,
		setup = function(job)
			T.loadmap(mapio.newmap, opts and opts.editing and "editing" or "game")
			world.splash.opacity = 0
			job.ready = false
			job.states, job.seen = {}, {}
			job.grabs = 0
			input.override = nil
		end,
		each = function(job)
			-- let the player land first
			if job.frame == 20 then
				job.s = place(job)
				job.ox, job.oy = job.s.xorigin, job.s.yorigin
				job.ready = true
			end
			if not job.ready then return end
			player.xvel = 0
			local s = job.s
			if opts and opts.each then opts.each(job) end
			if not job.seen[s.state] then
				job.seen[s.state] = true
				job.states[#job.states + 1] = s.state
			end
			if job.held and not player.alive and not job.died then
				-- hurt: note whether it let go
				job.died, job.released = true, player.grabbed == nil
			end
			if player.grabbed == s and not job.washeld then job.grabs = job.grabs + 1 end
			job.washeld = player.grabbed == s
			if player.grabbed == s then
				job.held = true
				job.lying = job.lying or player.state == "slide"
				job.highest = math.min(job.highest or math.huge, player.y)
				job.start = job.start or player.y
				if math.abs(player.x + player.w / 2 - (s.x + s.w / 2)) > 1 then job.offcentre = true end
			end
		end,
		finish = function(job)
			input.override = nil
			T.check(job.s.xorigin == job.ox and job.s.yorigin == job.oy, "the claw's mount moved")
			check(job)
		end,
	})
end

for _, fps in ipairs({ 144, 60, 20 }) do
	watch(("a claw grabs, reels in and hurts the player at %dfps"):format(fps), fps, function()
		return hang(300)
	end, function(job)
		T.check(T.join(job.states, " "):find("rest warn drop reel", 1, true), "states: %s", T.join(job.states, " "))
		T.check(job.held and job.lying, "held %s, lying down %s", tostring(job.held), tostring(job.lying))
		T.check(job.highest and job.highest < job.start - 100, "the player wasn't pulled up (%s to %s)",
			tostring(job.start), tostring(job.highest))
		T.check(not job.offcentre, "the player slipped out of the pincers")
		T.check(job.died and job.released, "after the pull: hurt %s, let go %s",
			tostring(job.died), tostring(job.released))
	end)
end

watch("a shield takes the claw's hurt", 60, function()
	player.hasshield = true
	return hang(300)
end, function(job)
	T.check(job.held, "the claw didn't grab the player")
	T.check(player.alive and not player.hasshield and player.grabbed == nil,
		"after the pull: alive %s, shield %s, grabbed %s", tostring(player.alive), tostring(player.hasshield),
		tostring(player.grabbed))
end, { seconds = 3 })

-- press jump rate times a second, from the grab on
local function mash(rate)
	return function(job)
		if player.grabbed == job.s then
			job.mashed = job.mashed or job.frame
			local t = (job.frame - job.mashed) * job.dt()
			input.override = { jump = (t * rate) % 1 < 0.5 }
		else
			input.override = nil
		end
	end
end

for _, fps in ipairs({ 144, 60, 20 }) do
	watch(("quick jump presses break free of a claw at %dfps"):format(fps), fps, function()
		return hang(300)
	end, function(job)
		T.check(job.held, "the claw didn't grab the player")
		T.check(player.alive and player.grabbed == nil, "alive %s, grabbed %s", tostring(player.alive),
			tostring(player.grabbed))
		T.check(job.grabs == 1, "grabbed %d times: it should wait after the player breaks free", job.grabs)
		T.check(job.highest > job.start - 150, "pulled up too far before breaking free (%s to %s)",
			tostring(job.start), tostring(job.highest))
	end, { seconds = 2.5, each = mash(6) })
end

watch("slow jump presses don't break free of a claw", 60, function()
	return hang(300)
end, function(job)
	T.check(job.held and job.died, "held %s, hurt %s", tostring(job.held), tostring(job.died))
end, { seconds = 3, each = mash(1.5) })

watch("a claw doesn't drop out of reach", 60, function()
	return hang(500, 100)
end, function(job)
	T.check(not job.seen.warn, "it dropped on a player out of reach")
end, { seconds = 2 })

watch("a claw doesn't drop on a player to the side", 60, function()
	return hang(300, 320, 200)
end, function(job)
	T.check(not job.seen.warn, "it dropped on a player beside it")
end, { seconds = 2 })

watch("a claw doesn't drop through a platform", 60, function()
	local s = hang(300)
	platforms:add({ x = player.x - 100, y = player.y - 150, w = 300, h = 30, clip = true })
	return s
end, function(job)
	T.check(not job.seen.warn, "it dropped through a platform")
	T.check(player.alive, "the player died behind a platform")
end, { seconds = 2 })

watch("a claw misses and climbs back", 60, function()
	return hang(300)
end, function(job)
	T.check(T.join(job.states, " ") == "rest warn drop miss climb" and job.s.state == "rest", "states: %s, now %s",
		T.join(job.states, " "), job.s.state)
	T.check(not job.held and player.alive, "held %s, alive %s", tostring(job.held), tostring(player.alive))
	T.check(job.s.length == enemies.types.claw.rest, "not back up: cable %s", job.s.length)
end, { seconds = 3, each = function(job)
	-- the player steps aside as it drops
	if job.s.state == "drop" and not job.moved then
		job.moved = true
		player.x = player.x + 200
		player.newX = player.x
		collision:updateShape(player)
	end
end })

watch("a claw stays still in the editor", 60, function()
	return hang(300)
end, function(job)
	T.check(T.join(job.states, " ") == "rest", "states in the editor: %s", T.join(job.states, " "))
end, { seconds = 1, editing = true })

T.job("a claw's reach is set and kept", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		enemies:add(100, -2000, 0, 320, 0, "claw")
		local s = world.entities.enemy[#world.entities.enemy]
		local def = entities:owner(s)
		-- a second of ]
		for _ = 1, 60 do def.attribute(s, 1, 1 / 60) end
		T.check(s.movedist == 620, "reach after a second of ]: %s", s.movedist)
		mapio:savemap("test_claw.lua")
		T.check(T.loadmap("test_claw.lua", "game"), "saved map did not load")
		local found
		for _, e in ipairs(world.entities.enemy) do
			if e.type == "claw" then found = e end
		end
		T.check(found and found.reach == 620, "reach after reload: %s", tostring(found and found.reach))
	end,
})


-- an icicle falling on a claw holding the player breaks it, and it lets go
T.job("a claw broken by an icicle lets go", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "game")
		local c = hang(200)
		player.grabbed, c.state = c, "reel"
		enemies:add(c.x, c.y - 40, 0, 0, 0, "icicle")
		local ice = world.entities.enemy[#world.entities.enemy]
		ice.falling, ice.newY = true, c.y
		enemies.types.icicle:checkCollision(ice, 1 / 60)
		T.check(not c.alive, "the icicle didn't break the claw")
		T.check(player.grabbed == nil, "the broken claw still holds the player")
	end,
})
