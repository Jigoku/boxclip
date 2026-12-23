-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team


--[[
	traps: a log or bridge that fell comes back once its spot is out of
	view, so backtracking never leaves a gap (issue #71); bricks stay broken.
	falling platforms (issue #77): shake, sink with the player on, are
	caught by a platform below, float back up, and come back from out of
	view. A death puts the world back as it was at the checkpoint

	covers: logs, bridges, bricks, falling platforms, log variations, riding platforms moving up and down at any frame rate; a death puts the world back as at the checkpoint
	run for: src/entities/traps.lua src/entities/platforms.lua src/game/world.lua | falling and moving platforms, `physics:carry`, `world:savestate` and `loadstate`
--]]

local function setup(kind)
	T.loadmap(mapio.newmap, "game")
	world.deadzone = 100000
	local p = world.entities.platform[1]
	traps:add(p.x + p.w + 40, p.y, kind)
	local trap = world.entities.trap[#world.entities.trap]
	-- drop the player onto it
	player.x, player.y = trap.x + 5, trap.y - player.h - 100
	player.newX, player.newY, player.xvel, player.yvel = player.x, player.y, 0, 0
	return trap
end

for _, kind in ipairs({ "log", "bridge" }) do
	T.job(kind .. " comes back", {
		seconds = 12,
		setup = function(job)
			job.trap = setup(kind)
			job.x, job.y = job.trap.x, job.trap.y
		end,
		each = function(job)
			local trap = job.trap
			if not job.fell then
				-- the player stands on it until it falls away, then is
				-- carried back to the platform so the spot stays in view
				if trap.falling and not trap.active then
					job.fell = job.frame
					player.x, player.y = job.x - 200, job.y - player.h - 400
					player.xvel, player.yvel = 0, 0
				end
			elseif not job.away then
				if job.frame == job.fell + 60 then
					T.check(not trap.active, "%s came back while its spot was in view", kind)
					-- walk away: far enough that the spot leaves the view
					player.x = job.x + 4000
					player.xvel, player.yvel = 0, 0
					job.away = job.frame
				end
			elseif job.frame == job.away + 120 then
				T.check(trap.active and not trap.falling, "%s did not come back (active=%s falling=%s)",
					kind, tostring(trap.active), tostring(trap.falling))
				T.check(trap.x == job.x and trap.y == job.y, "%s came back at %d,%d, not %d,%d",
					kind, trap.x, trap.y, job.x, job.y)
				job.seconds = nil
				job.frames = job.frame
			end
		end,
		finish = function(job)
			T.check(job.fell, "the %s never fell", kind)
		end,
	})
end

-- a brick knocked out from below gives its score once, and stays broken
T.job("brick stays broken", {
	seconds = 8,
	setup = function(job)
		T.loadmap(mapio.newmap, "game")
		world.deadzone = 100000
		local p = world.entities.platform[1]
		traps:add(p.x + 40, p.y - 300, "brick")
		job.trap = world.entities.trap[#world.entities.trap]
		job.trap.falling, job.trap.yvel = true, 500
	end,
	each = function(job)
		if not job.trap.active and not job.away then
			player.x = player.x + 4000
			job.away = job.frame
		elseif job.away and job.frame == job.away + 120 then
			T.check(not job.trap.active, "a broken brick came back")
			job.seconds = nil
			job.frames = job.frame
		end
	end,
	finish = function(job)
		T.check(job.away, "the brick never fell away")
	end,
})


-- a brick knocked out is sent to the front (the end of its list, drawn
-- last); sendtofront put it second to last
T.job("send to front and back", {
	setup = function()
		local a, b, c = { group = "a" }, { group = "b" }, { group = "c" }
		local t = { a, b, c }
		world:sendtofront(t, 1)
		T.check(t[1] == b and t[2] == c and t[3] == a, "to front: %s %s %s", t[1].group, t[2].group, t[3].group)
		world:sendtoback(t, 3)
		T.check(t[1] == a and t[2] == b and t[3] == c, "to back: %s %s %s", t[1].group, t[2].group, t[3].group)
	end,
})


-- a map with only what a job adds; the player starts above x, y
local function emptymap(x, y)
	T.loadmap(mapio.newmap, "game")
	for _, group in pairs(world.entities) do
		for i = #group, 1, -1 do table.remove(group, i) end
	end
	world.deadzone = 100000
	player.x, player.y = x, y - player.h - 40
	player.newX, player.newY, player.xvel, player.yvel = player.x, player.y, 0, 0
end

for _, fps in ipairs({ 144, 60, 30 }) do
	T.job("falling platform at " .. fps .. "fps", {
		seconds = 12,
		dt = function() return 1 / fps end,
		setup = function(job)
			emptymap(100, 0)
			platforms:add({ x = 0, y = 0, w = 300, h = 40, clip = true, fall = true })
			platforms:add({ x = -300, y = 300, w = 700, h = 40, clip = true })
			job.f, job.catcher = world.entities.platform[1], world.entities.platform[2]
			job.offs = 0
		end,
		each = function(job)
			local f, t = job.f, job.t
			if not job.landed then
				if player.carried then job.landed = t end
			elseif not job.sank then
				if f.sink > 0 then
					job.sank = t
					local delay = t - job.landed
					T.check(delay >= platforms.falldelay - 0.02 and delay <= platforms.falldelay + 2 / fps + 0.02,
						"sank %.3fs after landing, want %.2fs", delay, platforms.falldelay)
				else
					T.check(f.y == 0, "moved before the delay: y=%.1f", f.y)
				end
			elseif not job.caught then
				-- riding it down: the player stays on it every frame
				if not player.carried then job.offs = job.offs + 1 end
				T.check(math.abs(player.y + player.h - f.y) < 2,
					"player %.1fpx from the top while riding", player.y + player.h - f.y)
				if f.y == job.catcher.y - f.h then
					job.caught = t
					T.check(job.offs == 0, "the player came off it on %d frames while it sank", job.offs)
				end
				T.check(t - job.sank < 3, "never caught (y=%.1f)", f.y)
			elseif not job.left then
				T.check(f.y == job.catcher.y - f.h and f.sink == 0, "did not stay on the catcher: y=%.1f", f.y)
				if t - job.caught > 0.5 then
					-- step off onto the catcher, still in view
					player.x = job.catcher.x + 20
					player.newX = player.x
					job.left = t
					job.lefty = f.y
				end
			elseif not job.home then
				if f.y == f.yorigin then
					job.home = t
					local want = job.lefty / platforms.risespeed
					T.check(t - job.left > want * 0.8, "back in %.2fs, too fast to be floating (want ~%.1fs)", t - job.left, want)
					job.seconds = nil
					job.frames = job.frame
				end
			end
		end,
		finish = function(job)
			T.check(job.landed, "the player never landed on it")
			T.check(job.sank, "it never sank")
			T.check(job.caught, "the catcher never caught it")
			T.check(job.home, "it did not float back up (y=%.1f)", job.f.y)
		end,
	})
end

-- a platform moving up and down carries the player standing on it, turns
-- included, at any frame rate
for _, ride in ipairs({ { 144, 100 }, { 60, 100 }, { 30, 100 }, { 20, 100 }, { 60, 400 } }) do
	local fps, speed = ride[1], ride[2]
	T.job("riding a platform moving up and down at " .. speed .. "px/s, " .. fps .. "fps", {
		seconds = 6,
		dt = function() return 1 / fps end,
		setup = function(job)
			emptymap(100, 0)
			platforms:add({ x = 0, y = 0, w = 300, h = 40, clip = true, movey = true, movespeed = speed, movedist = 200 })
			job.p = world.entities.platform[1]
			job.offs, job.worst = 0, 0
		end,
		each = function(job)
			local p = job.p
			if not job.landed then
				if player.carried then job.landed = job.t end
				return
			end
			if not player.carried then job.offs = job.offs + 1 end
			local gap = player.y + player.h - p.y
			if math.abs(gap) > math.abs(job.worst) then job.worst = gap end
			if p.movespeed < 0 then job.up = true end
		end,
		finish = function(job)
			T.check(job.landed, "the player never landed on it")
			T.check(job.up, "it never turned to go up")
			T.check(job.offs == 0, "the player came off it on %d frames", job.offs)
			T.check(math.abs(job.worst) < 2, "the player was %.1fpx from its top", job.worst)
		end,
	})
end

-- a platform moving side to side carries the player standing on it as far
-- as it moves, so they don't slide along it at its turns (170px/s: its
-- steps don't divide 100px at these rates, so it overshoots its ends)
for _, fps in ipairs({ 144, 60, 30 }) do
	T.job("riding a platform moving side to side at " .. fps .. "fps", {
		seconds = 1.5,
		dt = function() return 1 / fps end,
		setup = function(job)
			emptymap(100, 0)
			platforms:add({ x = 0, y = 0, w = 300, h = 40, clip = true, movex = true, movespeed = 170, movedist = 100 })
			job.p = world.entities.platform[1]
			job.turns = 0
		end,
		each = function(job)
			local p = job.p
			if not job.on then
				if player.carried then job.on, job.offset = true, player.x - p.x end
				return
			end
			if job.speed and job.speed ~= p.movespeed then job.turns = job.turns + 1 end
			job.speed = p.movespeed
			job.worst = math.max(job.worst or 0, math.abs(player.x - p.x - job.offset))
		end,
		finish = function(job)
			T.check(job.on, "the player never landed on it")
			T.check(job.turns >= 2, "it turned %d times, want 2", job.turns)
			T.check(job.worst and job.worst < 0.01, "the player slid %.2fpx along it", job.worst or -1)
		end,
	})
end

-- platforms moving side to side, up and down, and swinging turn at their
-- ends within the update: each is where its speed puts it, bouncing between
-- its ends, at any frame rate (170px/s doesn't divide 100px into steps)
local function zigzag(d, span)
	d = d % (2 * span)
	return d <= span and d or 2 * span - d
end
for _, fps in ipairs({ 144, 60, 30 }) do
	T.job("movers' turns at " .. fps .. "fps", {
		seconds = 2,
		dt = function() return 1 / fps end,
		setup = function(job)
			emptymap(-3000, 0)
			platforms:add({ x = 0, y = 0, w = 100, h = 20, movex = true, movespeed = 170, movedist = 100 })
			platforms:add({ x = 300, y = 0, w = 100, h = 20, movey = true, movespeed = 170, movedist = 100 })
			platforms:add({ x = 600, y = 0, w = 100, h = 20, swing = true, movespeed = 1.5, movedist = 0, angleorigin = 0 })
			job.mx, job.my, job.sw = unpack(world.entities.platform)
			job.worst = { 0, 0, 0 }
		end,
		each = function(job)
			local t, w = job.t, job.worst
			w[1] = math.max(w[1], math.abs(job.mx.x - zigzag(170 * t, 100)))
			w[2] = math.max(w[2], math.abs(job.my.y - zigzag(170 * t, 100)))
			w[3] = math.max(w[3], math.abs(job.sw.angle - zigzag(1.5 * t, math.pi)))
		end,
		finish = function(job)
			local w = job.worst
			T.check(w[1] < 0.001, "side to side: up to %.3fpx off its path at %dfps", w[1], fps)
			T.check(w[2] < 0.001, "up and down: up to %.3fpx off its path at %dfps", w[2], fps)
			T.check(w[3] < 0.0001, "swinging: up to %.4f rad off its path at %dfps", w[3], fps)
		end,
	})
end

-- ridden out of view, it is back at its start once the player is far away
T.job("falling platform comes back", {
	seconds = 8,
	setup = function(job)
		emptymap(100, 0)
		platforms:add({ x = 0, y = 0, w = 300, h = 40, fall = true })
		job.f = world.entities.platform[1]
	end,
	each = function(job)
		local f = job.f
		if not job.away and f.y > 1500 then
			-- jump off far away, with nothing below
			player.x, player.y = player.x + 6000, player.y - 400
			player.newX, player.newY, player.yvel = player.x, player.y, 0
			job.away = job.frame
		elseif job.away and job.frame == job.away + 10 then
			T.check(f.y == f.yorigin, "not back at its start: y=%.1f", f.y)
			job.seconds = nil
			job.frames = job.frame
		end
	end,
	finish = function(job)
		T.check(job.away, "never sank out of view (y=%.1f)", job.f.y)
	end,
})

-- only the player sets it off
T.job("falling platform ignores others", {
	seconds = 2,
	setup = function(job)
		emptymap(-3000, 0)
		platforms:add({ x = 0, y = 0, w = 300, h = 40, clip = true, fall = true })
		job.f = world.entities.platform[1]
		crates:add(100, -200, "gem")
		coins:add(200, -100)
	end,
	finish = function(job)
		T.check(job.f.y == 0 and job.f.shaking == 0, "set off without the player: y=%.1f", job.f.y)
	end,
})


-- debug_platform_f.lua can be finished: a scripted player steers across
-- the sinking platforms over the pit, rides one down the shaft until the
-- floor catches it, climbs the sinking steps and reaches the goal
local function steer(target)
	-- toward the target x, braking as it gets near
	local cx = player.x + player.w / 2
	if cx < target - 20 then
		if player.xvel > 0 and target - cx < player.xvel * 0.25 then return { left = true } end
		return { right = true }
	elseif cx > target + 20 then
		return { left = true }
	end
	return {}
end

local route = {}
local function walk(x)
	route[#route + 1] = {
		hold = function() return steer(x) end,
		done = function() return player.carried and math.abs(player.x + player.w / 2 - x) < 25 end,
	}
end
local function hop(x)
	route[#route + 1] = { hold = function() local h = steer(x); h.jump = true; return h end, seconds = 0.12 }
	route[#route + 1] = { hold = function() return steer(x) end, done = function() return player.carried and not player.jumping end }
end
local function wait(done) route[#route + 1] = { hold = function() return {} end, done = done } end

wait(function() return player.carried end)
walk(520)
hop(800); hop(1080); hop(1360); hop(1700)
walk(2320)
wait(function() return player.carried and player.y > 700 end) -- the floor caught it
walk(2820)
hop(3080); hop(3320); hop(3560); hop(3900)
walk(4130)

T.job("debug_platform_f.lua can be finished", {
	seconds = 60,
	setup = function(job)
		T.loadmap("debug_platform_f.lua", "game")
		job.step, job.start = 1, 0
	end,
	each = function(job)
		T.check(player.alive, "died at step %d (x=%d y=%d)", job.step, player.x, player.y)
		local step = route[job.step]
		if world.complete or not step or not player.alive then
			input.override = nil
			job.seconds = nil
			job.frames = job.frame
			return
		end
		input.override = step.hold()
		local elapsed = job.t - job.start
		if (step.seconds and elapsed >= step.seconds) or (step.done and step.done()) then
			job.step, job.start = job.step + 1, job.t
		elseif elapsed > 8 then
			T.fail("stuck at step %d (x=%d y=%d)", job.step, player.x, player.y)
			input.override = nil
			job.seconds = nil
			job.frames = job.frame
		end
	end,
	finish = function()
		input.override = nil
		T.check(world.complete, "the goal was not reached")
	end,
})


-- log variations: the editor picks one for each log it places or pastes
-- (a pasted log isn't stuck with its original's), and saving keeps them
local saved

local function chooselog()
	for i, ent in ipairs(editor.entities) do
		if ent[1] == "log" then editor.entsel = i return end
	end
	T.fail("no log in the entity menu")
end

local function variations(logs)
	local seen, n = {}, 0
	for _, t in ipairs(logs) do
		if not seen[t.variant] then seen[t.variant], n = true, n + 1 end
	end
	return n
end

T.job("log variations on placing and pasting", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		chooselog()
		-- placed in one spot: the variation can't come from where it is
		local placed = {}
		for _ = 1, 24 do
			editor:place(300, -300)
			placed[#placed + 1] = world.entities.trap[#world.entities.trap]
		end
		T.check(variations(placed) > 1, "24 logs placed all drew variation %s", tostring(placed[1].variant))

		local pasted = {}
		editor:clearsel()
		editor.clipboard, editor.clipboardlist = placed[1], "trap"
		for i = 1, 24 do
			editor.mouse.x, editor.mouse.y = 400 + i * 30, -300
			editor:paste()
			pasted[#pasted + 1] = world.entities.trap[#world.entities.trap]
		end
		T.check(variations(pasted) > 1, "24 pasted logs all drew variation %s", tostring(pasted[1].variant))

		for _, t in ipairs(world.entities.trap) do
			T.check(traps.logs[t.variant], "a log has no variation (%s)", tostring(t.variant))
		end
		saved = {}
		for i, t in ipairs(world.entities.trap) do saved[i] = t.variant end
		mapio:savemap("test_logs.lua")
	end,
})

T.job("log variations kept on save and reload", {
	frames = 2,
	setup = function()
		T.check(T.loadmap("test_logs.lua", "editing"), "saved map did not load")
		local logs = world.entities.trap
		T.check(#logs == #saved, "%d logs after reload, saved %d", #logs, #saved)
		for i, t in ipairs(logs) do
			if t.variant ~= saved[i] then
				T.fail("log %d drew variation %s after reload, saved %s", i, tostring(t.variant), tostring(saved[i]))
				break
			end
		end
	end,
})


-- a death goes back to the world as it was at the checkpoint: a crate
-- broken since is whole again, and the score what it was, each time
T.job("a checkpoint keeps the world as it was", {
	seconds = 10,
	setup = function(job)
		T.loadmap(mapio.newmap, "game")
		player.lives = 3
		crates:add(player.x + 150, player.y - 100, "gem")
		job.crate = world.entities.crate[#world.entities.crate]
		checkpoints:add(player.x, player.y)
		collision:rebuild()
		job.deaths = 0
	end,
	each = function(job)
		if not job.saved then
			job.saved = world.entities.checkpoint[1].activated and job.frame
			job.score = player.score
		elseif not job.dead and player.alive and job.frame > job.saved + 10 then
			-- break the crate as landing on it does, then die
			local crate = world.entities.crate[1]
			crate.destroyed = true
			collision:removeShape(crate)
			player.score = player.score + crate.score
			player:die()
			job.dead = job.frame
		elseif job.dead and player.alive and job.frame > job.dead + 10 then
			local crate = world.entities.crate[1]
			T.check(crate and not crate.destroyed, "death %d: the crate broken past the checkpoint stayed broken", job.deaths + 1)
			T.check(crate and crate.shape, "death %d: the crate came back without a shape", job.deaths + 1)
			T.check(player.score == job.score, "death %d: score %d, not %d as at the checkpoint", job.deaths + 1, player.score, job.score)
			job.deaths = job.deaths + 1
			job.dead = nil
			if job.deaths == 2 then
				job.seconds = nil
				job.frames = job.frame
			end
		end
	end,
	finish = function(job)
		T.check(job.saved, "the checkpoint was never reached")
		T.check(job.deaths == 2, "%d of 2 respawns seen", job.deaths)
	end,
})
