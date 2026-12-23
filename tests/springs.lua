-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

--[[
	springs: each kind throws the player the way it faces, as hard as it
	should; it fires, its pad shoots out and wobbles back, and settles, at
	any frame rate; it stays still in the editor. The kinds are in the
	palette in order

	covers: each kind's throw, its pad, still in the editor, at any frame rate
	run for: src/entities/springs.lua
--]]

-- a spring of kind facing dir, with the player overlapping it, updated
-- once; returns it
local function touch(kind, dir)
	T.loadmap(mapio.newmap, "game")
	world.splash.opacity = 0
	springs:add(player.x, player.y - 400, dir, kind)
	local s = world.entities.spring[#world.entities.spring]
	player.x, player.y = s.x + s.w / 2 - player.w / 2, s.y + s.h / 2 - player.h / 2
	player.xvel, player.yvel = 0, 0
	springs:update(1 / 60)
	return s
end

T.job("springs throw the way they face", {
	frames = 2,
	setup = function()
		for _, kind in ipairs(springs.kinds) do
			local v = kind.vel
			local want = { { 0, v }, { v, 0 }, { 0, -v }, { -v, 0 } }
			for dir = 0, 3 do
				local s = touch(kind.name, dir)
				local wx, wy = want[dir + 1][1], want[dir + 1][2]
				T.check((wx == 0 or player.xvel == wx) and (wy == 0 or player.yvel == wy) and s.fired == 0,
					"%s facing %d: xvel %s yvel %s fired %s", kind.name, dir, player.xvel, player.yvel, tostring(s.fired))
			end
		end
	end,
})

T.job("a spring doesn't throw a dead player", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "game")
		world.splash.opacity = 0
		springs:add(player.x, player.y - 400, 0, "spring_s")
		local s = world.entities.spring[#world.entities.spring]
		player.x, player.y = s.x + s.w / 2 - player.w / 2, s.y + s.h / 2 - player.h / 2
		player.xvel, player.yvel = 0, 0
		player.alive = false
		springs:update(1 / 60)
		T.check(player.yvel == 0 and s.fired == nil, "thrown: yvel %s fired %s", player.yvel, tostring(s.fired))
		player.alive = true
	end,
})

for _, fps in ipairs({ 144, 60, 20 }) do
	T.job(("a fired spring stretches and settles at %dfps"):format(fps), {
		seconds = 1,
		dt = function() return 1 / fps end,
		setup = function(job)
			job.s = touch("spring_l", 0)
			job.most, job.least = 0, 0
			-- the player out of the way, so it fires once
			player.x = player.x + 2000
		end,
		each = function(job)
			local out = springs:stretch(job.s)
			job.most, job.least = math.max(job.most, out), math.min(job.least, out)
		end,
		finish = function(job)
			local reach = job.s.vel * springs.reach
			T.check(job.most > reach * 0.6, "the pad went out %.1f px, want about %.1f", job.most, reach)
			T.check(job.least < 0, "the pad didn't wobble back past rest")
			T.check(job.s.fired == nil and springs:stretch(job.s) == 0, "the spring didn't settle")
		end,
	})
end

-- a spring facing dir, in the air in view but clear of the player, with a coin or
-- pickup (thing: "coin" or a pickup type) dx, dy from its top left
local function thinghere(dir, thing, dx, dy)
	-- the blank map: nothing else in the way
	T.loadmap(mapio.newmap, "game")
	world.splash.opacity = 0
	springs:add(player.x + 250, player.y - 150, dir, "spring_s")
	local s = world.entities.spring[#world.entities.spring]
	local e
	if thing == "coin" then
		coins:add(s.x + dx, s.y + dy)
		e = world.entities.coin[#world.entities.coin]
	else
		e = pickups:add(s.x + dx, s.y + dy, thing)
	end
	return s, e
end

-- #125: a coin or gem that fell onto a spring rested inside it, out of reach
T.job("coins and pickups are thrown the way a spring faces", {
	setup = function()
		local v = springs.byname.spring_s.vel
		local want = { { 0, v }, { v, 0 }, { 0, -v }, { -v, 0 } }
		for _, thing in ipairs({ "coin", "gem" }) do
			for dir = 0, 3 do
				local s, e = thinghere(dir, thing, 10, 5)
				springs:update(1 / 60)
				local wx, wy = want[dir + 1][1], want[dir + 1][2]
				T.check((wx == 0 or e.xvel == wx) and (wy == 0 or e.yvel == wy) and s.fired == 0,
					"%s, spring facing %d: xvel %s yvel %s fired %s", thing, dir, e.xvel, e.yvel, tostring(s.fired))
				T.check(not collision:check(e.x, e.y, e.w, e.h, s.x, s.y, s.w, s.h),
					"%s, spring facing %d: still inside the spring", thing, dir)
			end
		end
	end,
})

for _, fps in ipairs({ 144, 60, 30 }) do
	T.job(("a gem dropped on a spring keeps bouncing on it at %dfps"):format(fps), {
		seconds = 4,
		dt = function() return 1 / fps end,
		setup = function(job)
			job.s, job.e = thinghere(0, "gem", 20, -200)
			job.throws, job.top = 0, job.e.y
		end,
		each = function(job)
			local s, e = job.s, job.e
			if s.fired == 0 then job.throws = job.throws + 1 end
			job.top = math.min(job.top, e.y)
			if e.y > s.y + s.h then
				T.fail("the gem fell through the spring: y %.0f, spring %.0f to %.0f", e.y, s.y, s.y + s.h)
				job.frames = job.frame
				job.seconds = job.t
			end
		end,
		finish = function(job)
			T.check(job.throws >= 2, "the spring threw the gem %d times in 4s", job.throws)
			T.check(job.top < job.s.y - 300, "the gem went up to %.0f, the spring is at %.0f", job.top, job.s.y)
		end,
	})
end

T.job("a gem keeps bouncing on a spring out of view", {
	seconds = 4,
	setup = function(job)
		job.s, job.e = thinghere(0, "gem", 20, -200)
		-- the spring and gem far below the player and the camera
		job.s.y, job.e.y = job.s.y + 3000, job.e.y + 3000
		job.throws = 0
	end,
	each = function(job)
		if job.s.fired == 0 then job.throws = job.throws + 1 end
	end,
	finish = function(job)
		T.check(not world:inview(job.s), "the spring was in view")
		T.check(job.throws >= 2, "the spring threw the gem %d times in 4s", job.throws)
		T.check(job.e.y < job.s.y, "the gem ended inside or below the spring: y %.0f, spring %.0f", job.e.y, job.s.y)
	end,
})

T.job("a gem thrown sideways slows to a stop", {
	seconds = 3,
	setup = function(job)
		job.s, job.e = thinghere(1, "gem", 10, 5)
	end,
	finish = function(job)
		T.check(job.e.xvel == 0, "the gem still moves sideways: xvel %.1f", job.e.xvel)
		T.check(job.e.x > job.s.x + job.s.w + 50, "the gem only went to x %.0f", job.e.x)
	end,
})

-- the player moving fast at a spring's face, from 200 px away, in the
-- air (the blank map: nothing else in the way): thrown by it, at any
-- frame rate, even when one frame's step goes right across it
for _, fps in ipairs({ 60, 20, 10 }) do
	for dir = 0, 3 do
		T.job(("the player moving fast at a spring facing %d is thrown, at %dfps"):format(dir, fps), {
			seconds = 1,
			dt = function() return 1 / fps end,
			setup = function(job)
				T.loadmap(mapio.newmap, "game")
				world.splash.opacity = 0
				springs:add(player.x, player.y - 600, dir, "spring_l")
				local s = world.entities.spring[#world.entities.spring]
				job.s = s
				-- the camera on it, as following the player there would be
				-- (a spring out of view throws nothing)
				camera.x, camera.y = s.x + s.w / 2, s.y + s.h / 2
				local cx, cy = s.x + s.w / 2 - player.w / 2, s.y + s.h / 2 - player.h / 2
				-- from beyond its face, moving at it (yvel is upwards)
				local speed = 1500
				local from = {
					[0] = { 0, -1, 0, -speed }, [1] = { 1, 0, -speed, 0 },
					[2] = { 0, 1, 0, speed }, [3] = { -1, 0, speed, 0 },
				}
				local f = from[dir]
				job.x, job.y = cx + f[1] * 200, cy + f[2] * 200
				job.xvel, job.yvel = f[3], f[4]
				player.x, player.y, player.newX, player.newY = job.x, job.y, job.x, job.y
				player.jumping, player.dir = true, 0
				job.steer = function()
					-- held to its line and speed, until thrown
					if dir == 0 or dir == 2 then player.x = job.x else player.y = job.y end
					player.xvel, player.yvel = job.xvel, job.yvel
				end
				job.steer()
			end,
			each = function(job)
				if job.s.fired then job.thrown = true end
				if not job.thrown then job.steer() end
			end,
			finish = function(job)
				T.check(job.thrown, "facing %d at %dfps, the spring didn't throw the player: at %.0f,%.0f, it at %.0f,%.0f",
					dir, fps, player.x, player.y, job.s.x, job.s.y)
			end,
		})
	end
end

T.job("springs stay still in the editor, kinds in palette order", {
	frames = 10,
	setup = function(job)
		T.loadmap(mapio.newmap, "editing")
		springs:add(player.x, player.y, 0, "spring_m")
		job.s = world.entities.spring[#world.entities.spring]
		player.x, player.y = job.s.x, job.s.y
		local order = {}
		for _, e in ipairs(editor.entities) do
			if e[2] == "spring" then order[#order + 1] = e[1] end
		end
		T.check(T.join(order, " ") == "spring_s spring_m spring_l", "palette: %s", T.join(order, " "))
	end,
	each = function(job)
		if job.s.fired then
			T.fail("a spring fired in the editor")
			job.frames = job.frame
		end
	end,
})
