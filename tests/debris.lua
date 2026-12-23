-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

--[[
	debris: a broken crate leaves what it held centred where it was, and
	bursts into pieces of its texture, which land
	on the platform under it (or a crate) at any frame rate, settle, and
	fade out; none fall through, and a new map has none

	covers: crate debris and slide dust, at any frame rate
	run for: src/entities/crates.lua src/game/particles.lua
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

for _, fps in ipairs({ 144, 60, 20 }) do
	T.job(("crate debris at %dfps"):format(fps), {
		seconds = 3,
		dt = function() return 1 / fps end,
		setup = function(job)
			T.loadmap(mapio.newmap, "game")
			world.splash.opacity = 0
			local p = ground()
			if not p then
				T.fail("no platform under the player")
				return
			end
			job.p = p
			-- a crate on the platform, away from the player, broken by a
			-- jump into it
			local x = player.x + 200
			if x + 60 > p.x + p.w then x = player.x - 260 end
			-- holding a star (not the first pickup, so a different size)
			crates:add(x, p.y - 50, "star")
			local crate = world.entities.crate[#world.entities.crate]
			-- a crate beside it, for pieces to land on
			crates:add(x + 50, p.y - 50, "gem")
			local hit = { x = crate.x, y = crate.y - 10, w = 20, h = 20, jumping = true }
			hit.newX, hit.newY = hit.x, crate.y + 5
			physics:crates(hit, 1 / fps)
			T.check(crate.destroyed, "a jump into the crate didn't break it")
			-- what it held, centred on it
			local star = world.entities.pickup[#world.entities.pickup]
			T.check(star and star.type == "star"
				and math.abs(star.x + star.w / 2 - (crate.x + crate.w / 2)) < 0.5
				and math.abs(star.y + star.h / 2 - (crate.y + crate.h / 2)) < 0.5,
				"the crate's star isn't centred on it: %s", star and (star.type .. " at " .. star.x .. "," .. star.y) or "none")
			T.check(star and star.score == pickups.scores.star and star.score == 2500,
				"the star scores %s", star and tostring(star.score))
			job.pieces = #crates.debris
			T.check(job.pieces > 0, "a broken crate left no debris")
			job.rested, job.through = 0, 0
		end,
		each = function(job)
			if not job.p then return end
			-- the player stands still, away from the debris
			player.xvel = 0
			local p = job.p
			for _, d in ipairs(crates.debris) do
				local half = math.min(d.w, d.h) / 2
				if d.x > p.x and d.x < p.x + p.w and d.y + half > p.y + 2 then
					job.through = job.through + 1
				end
			end
			if job.t >= 2 and job.rested == 0 then
				for _, d in ipairs(crates.debris) do
					if d.resting then job.rested = job.rested + 1 end
				end
			end
		end,
		finish = function(job)
			if not job.p then return end
			T.check(job.through == 0, "debris was below the platform's top %d times", job.through)
			T.check(job.rested > 0, "no debris was resting after 2 seconds")
			T.check(#crates.debris == 0, "%d pieces of debris left after 3 seconds", #crates.debris)
		end,
	})
end

-- over a shaped platform (a slope rising to the right, inside its box),
-- pieces land on the outline: none rest above it, at the box's top or
-- in the air, and none fall through it
T.job("crate debris on a shaped platform's outline", {
	seconds = 2.2,
	setup = function(job)
		T.loadmap(mapio.newmap, "game")
		world.splash.opacity = 0
		local x, y = player.x + 3000, player.y - 2000
		platforms:add({ x = x, y = y, w = 300, h = 150, clip = true, surface = 0, points = { 0, 150, 300, 0, 300, 150 } })
		job.p = world.entities.platform[#world.entities.platform]
		-- a crate inside the box, above the low end of the slope, broken
		-- (gone, as a jump into it leaves it, so pieces don't land on it)
		crates:add(x + 40, y + 30, "gem")
		local crate = world.entities.crate[#world.entities.crate]
		crate.destroyed = true
		collision:removeShape(crate)
		crates:shatter(crate)
		T.check(#crates.debris > 0, "the crate left no debris")
		job.rested, job.off, job.through = 0, 0, 0
	end,
	each = function(job)
		local p = job.p
		player.xvel = 0
		for _, d in ipairs(crates.debris) do
			if d.x > p.x + 2 and d.x < p.x + p.w - 2 then
				local half = math.min(d.w, d.h) / 2
				local floor = collision.edgeat(p, "floor", d.x, p.y - 10)
				if floor and d.y + half > floor + 4 then job.through = job.through + 1 end
				if d.resting then
					job.rested = job.rested + 1
					if floor and math.abs(d.y + half - floor) > 3 then job.off = job.off + 1 end
				end
			end
		end
	end,
	finish = function(job)
		T.check(job.through == 0, "debris went below the outline %d times", job.through)
		T.check(job.off == 0, "debris rested off the outline %d times", job.off)
		T.check(job.rested > 0, "no debris came to rest on the slope")
	end,
})

T.job("no debris in a new map", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "game")
		crates:add(player.x, player.y - 200, "gem")
		crates:shatter(world.entities.crate[#world.entities.crate])
		T.loadmap(mapio.newmap, "game")
		T.check(#crates.debris == 0, "%d pieces of debris carried into a new map", #crates.debris)
	end,
})


-- crates vary a little in colour, and in texture, by where they are: the
-- same spot gives the same, a move gives another, and the debris takes it
T.job("crate colours vary by place", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "game")
		local seen, n = {}, 0
		for i = 0, 11 do
			crates:add(player.x + i * 50, player.y - 300, "gem")
			local r, g, b = crates:colour(world.entities.crate[#world.entities.crate])
			local key = ("%.3f %.3f %.3f"):format(r, g, b)
			if not seen[key] then seen[key], n = true, n + 1 end
		end
		T.check(n >= 6, "12 crates in a row had only %d colours", n)

		local crate = world.entities.crate[1]
		local r1 = crates:colour(crate)
		crates:add(crate.x, crate.y, "gem")
		T.check(crates:colour(world.entities.crate[#world.entities.crate]) == r1,
			"a crate in the same place got another colour")
		crate.x = crate.x + 10
		T.check(crates:colour(crate) ~= r1, "a moved crate kept its colour")

		-- the texture goes with the place too
		local textures = {}
		for _, c in ipairs(world.entities.crate) do textures[c.texture] = true end
		local kinds = 0
		for _ in pairs(textures) do kinds = kinds + 1 end
		T.check(kinds == #crates.textures, "crates in a row used %d of %d textures", kinds, #crates.textures)
		local first = world.entities.crate[1]
		crates:add(first.x, first.y, "gem")
		T.check(world.entities.crate[#world.entities.crate].texture == crates:texturefor(first.x, first.y),
			"a crate didn't take its place's texture")
		crates:colour(crate)
		T.check(crate.texture == crates:texturefor(crate.x, crate.y), "a moved crate kept its old texture")

		crates:shatter(crate)
		local d = crates.debris[1]
		T.check(d and d.r == crates:colour(crate), "the debris doesn't take its crate's colour")
	end,
})


-- sliding along the ground kicks up dust and grit, which fade once the
-- slide ends; none in the air, none left on a new map
T.job("slide dust", {
	frames = 260,
	dt = function() return 1 / 60 end,
	setup = function(job)
		T.loadmap(mapio.newmap, "game")
		world.splash.opacity = 0
	end,
	each = function(job)
		local p = player.particles
		if job.frame == 30 then
			T.check(p.dust:getCount() == 0 and p.grit:getCount() == 0, "dust before sliding")
			player.sliding, player.xvel = true, 300
		elseif job.frame == 45 then
			T.check(p.dust:getCount() > 0 and p.grit:getCount() > 0, "sliding threw %d dust, %d grit",
				p.dust:getCount(), p.grit:getCount())
		elseif job.frame > 45 and not player.sliding and not job.ended then
			job.ended = job.frame
		elseif job.ended and job.frame == job.ended + 70 then
			T.check(p.dust:getCount() == 0 and p.grit:getCount() == 0, "%d dust, %d grit left after the slide",
				p.dust:getCount(), p.grit:getCount())
			-- in the air: none
			player.sliding, player.xvel, player.yvel, player.carried = true, 300, 800, false
			player.y = player.y - 200
			job.air = job.frame
		elseif job.air and job.frame == job.air + 3 then
			T.check(p.dust:getCount() == 0, "%d dust in the air", p.dust:getCount())
			player.y = player.y + 200
		end
	end,
	finish = function(job)
		T.check(job.ended, "the slide didn't end")
		local p = player.particles
		player.sliding, player.carried, player.xvel = true, true, 300
		p:slide(player.x, player.y, 300, player.speed, 0.2)
		T.loadmap(mapio.newmap, "game")
		T.check(p.dust:getCount() == 0 and p.grit:getCount() == 0, "dust carried into a new map")
	end,
})
