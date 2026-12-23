-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team


--[[
	fall: long falls land on thin platforms, crates and logs at any frame
	rate (issue #79), and falls are capped at physics.maxfall

	covers: long falls land on thin things within `physics.maxfall`, at any frame rate
	run for: src/game/physics.lua src/game/collision.lua src/game/player.lua
--]]

-- drop the player from a height onto something 20px tall
local function drop(name, add, fps, height)
	T.job(("%s from %d at %dfps"):format(name, height, fps), {
		seconds = 30,
		dt = function() return 1/fps end,
		setup = function(job)
			T.loadmap(mapio.newmap, "game")
			for _, group in pairs(world.entities) do
				for i = #group, 1, -1 do table.remove(group, i) end
			end
			world.deadzone = 100000
			job.top = add(0, 0)
			player.x, player.y = 10, -height - player.h
			player.newX, player.newY = player.x, player.y
			player.xvel, player.yvel = 0, 0
		end,
		each = function(job)
			job.fastest = math.max(job.fastest or 0, -player.yvel)
			if player.y > job.top + 200 then
				T.fail("went through: %s from %d at %dfps", name, height, fps)
				job.through = true
				job.frames = job.frame -- stop here
				job.seconds = nil
			elseif player.carried and player.yvel == 0 then
				job.seconds = nil
				job.frames = job.frame
			end
		end,
		finish = function(job)
			if not T.check(physics.maxfall, "physics.maxfall is not set") then return end
			if job.fastest > physics.maxfall then
				T.fail("fell at %d px/s, more than physics.maxfall (%d)", job.fastest, physics.maxfall)
			end
			if job.through then return end
			if not (player.carried and player.y + player.h <= job.top + 1) then
				T.fail("did not land on the %s (%s from %d at %dfps)", name, name, height, fps)
			end
		end,
	})
end

local things = {
	platform = function(x, y)
		platforms:add({ x = x, y = y, w = 200, h = 20 })
		return y
	end,
	["clip platform"] = function(x, y)
		platforms:add({ x = x, y = y, w = 200, h = 20, clip = true })
		return y
	end,
	crate = function(x, y)
		crates:add(x, y, "gem")
		return y
	end,
	log = function(x, y)
		traps:add(x, y, "log")
		return y
	end,
}

for _, name in ipairs({ "platform", "clip platform", "crate", "log" }) do
	for _, fps in ipairs({ 144, 60, 30, 10 }) do
		drop(name, things[name], fps, 20000)
	end
end
drop("platform", things.platform, 60, 300)



-- gravity is exact at any frame rate: something thrown up at jumpheight
-- is where v*t - g*t^2/2 puts it after every update, so a jump is as high
-- at any frame rate (the player's own height in the air also moves with
-- the animation, so this uses a plain box)
T.job("a jump's height at any frame rate", {
	setup = function()
		local v, g = player.jumpheight, world.gravity
		for _, fps in ipairs({ 240, 144, 60, 30, 20, 10 }) do
			local dt = 1 / fps
			local box = { x = 0, y = 0, w = 10, h = 10, yvel = v }
			local worst, top = 0, 0
			for n = 1, math.floor(2 * v / g * fps) do
				physics:applyGravity(box, dt)
				physics:update(box)
				local t = n * dt
				worst = math.max(worst, math.abs(-box.y - (v * t - g * t * t / 2)))
				top = math.max(top, -box.y)
			end
			T.check(worst < 0.001, "%dfps: up to %.3fpx off the exact path", fps, worst)
			T.check(math.abs(top - v * v / 2 / g) < g * dt * dt / 8 + 0.001,
				"%dfps: %.1fpx high, want %.1f", fps, top, v * v / 2 / g)
		end
	end,
})



-- and the player's feet rise as high at any frame rate, though the sprite
-- (and box) changes height from jump to fall near the top
for _, fps in ipairs({ 144, 60, 30, 20 }) do
	T.job(("the player's jump at %dfps"):format(fps), {
		seconds = 3,
		dt = function() return 1/fps end,
		setup = function(job)
			T.loadmap(mapio.newmap, "game")
			for _, group in pairs(world.entities) do
				for i = #group, 1, -1 do table.remove(group, i) end
			end
			world.deadzone = 100000
			platforms:add({ x = 0, y = 0, w = 400, h = 40, clip = true })
			player.x, player.y = 20, -player.h - 10
			player.newX, player.newY = player.x, player.y
			player.xvel, player.yvel = 0, 0
		end,
		each = function(job)
			local feet = player.y + player.h
			if not job.from then
				if player.carried and player.yvel == 0 then
					job.from, job.top = feet, feet
					player.yvel, player.jumping = player.jumpheight, true
				end
				return
			end
			job.top = math.min(job.top, feet)
			if player.yvel < 0 and player.carried then job.seconds, job.frames = nil, job.frame end
		end,
		finish = function(job)
			if not T.check(job.from, "the player never landed to jump (%dfps)", fps) then return end
			local want = player.jumpheight ^ 2 / 2 / world.gravity
			local got = job.from - job.top
			-- (sampled once a frame, the highest frame can miss the top by
			-- up to g*dt^2/2)
			T.check(got <= want + 0.1 and got > want - world.gravity / fps ^ 2 / 2 - 0.1,
				"the feet rose %.1fpx at %dfps, want %.1f", got, fps, want)
		end,
	})
end


-- running (or sliding) off a platform's edge: the player shows the fall
-- animation soon after leaving it, as after a jump, and never while on it
local function offedge(fps, slide)
	local name = ("%s off an edge at %dfps"):format(slide and "sliding" or "running", fps)
	T.job(name, {
		seconds = 3,
		dt = function() return 1/fps end,
		setup = function(job)
			T.loadmap(mapio.newmap, "game")
			for _, group in pairs(world.entities) do
				for i = #group, 1, -1 do table.remove(group, i) end
			end
			world.deadzone = 100000
			platforms:add({ x = 0, y = 0, w = 400, h = 40, clip = true })
			player.x, player.y = 20, -player.h
			player.newX, player.newY = player.x, player.y
			player.xvel, player.yvel = 0, 0
		end,
		each = function(job)
			-- a slide slows down, so it starts near the edge
			input.override = { right = true, slide = slide and player.x > 200 or nil }
			if player.carried and player.state == "fall" then job.fellonground = true end
			if not job.left and not player.carried and player.x > 400 then job.left = player.y end
			if job.left and player.state == "fall" and not job.falling then job.falling = player.y - job.left end
			if job.falling then job.seconds, job.frames = nil, job.frame end
		end,
		finish = function(job)
			input.override = nil
			T.check(not job.fellonground, "the fall animation showed on the platform (%s)", name)
			T.check(job.left, "the player didn't run off the edge (%s)", name)
			T.check(job.falling and job.falling < 60, "%s: no fall animation within 60px of the edge (%s)",
				name, tostring(job.falling))
		end,
	})
end

for _, fps in ipairs({ 144, 60, 20 }) do offedge(fps) end
offedge(60, true)


-- motion lines: none on the ground or early in a fall, then above the
-- player once it falls fast, stronger the faster it goes
T.job("motion lines on a fast fall", {
	seconds = 3,
	dt = function() return 1/60 end,
	setup = function(job)
		T.loadmap(mapio.newmap, "game")
		for _, group in pairs(world.entities) do
			for i = #group, 1, -1 do table.remove(group, i) end
		end
		world.deadzone = 100000
		platforms:add({ x = -200, y = 0, w = 400, h = 40, clip = true })
		player.x, player.y = 0, -player.h
		player.newX, player.newY = player.x, player.y
		player.xvel, player.yvel = 0, 0
		job.strongest = 0
	end,
	each = function(job)
		local lines, k = player:falllines()
		if job.frame == 30 then
			T.check(#lines == 0, "lines on the ground: %d", #lines)
			-- off the edge, into a long fall, drifting sideways
			player.x, player.newX = 400, 400
			player.xvel = 400
		end
		if job.frame > 30 then
			if -player.yvel < player.linesfrom and #lines > 0 then job.early = true end
			if k > job.strongest then
				job.strongest = k
				for _, l in ipairs(lines) do
					for j = 2, #l, 2 do
						if l[j] > player.y then job.below = true end
					end
					-- a bend: the line's direction changes along it
					if #l >= 6 then
						local a = math.atan2(l[4] - l[2], l[3] - l[1])
						local b = math.atan2(l[#l] - l[#l - 2], l[#l - 1] - l[#l - 3])
						if math.abs(a - b) > 0.01 then job.curved = true end
					end
				end
			end
		end
	end,
	finish = function(job)
		T.check(not job.early, "lines before falling at %d px/s", player.linesfrom)
		T.check(job.strongest > 0.9, "the lines never got strong: %.2f", job.strongest)
		T.check(not job.below, "a line wasn't above the player")
		T.check(job.curved, "the lines never curved with the drift")
	end,
})
