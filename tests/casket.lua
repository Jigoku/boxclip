-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

--[[
	casket: landing on one opens it, and it throws out its five gems one
	by one, each within the cone either side of up, none collectable at
	once; the player hops off and can stand on it, open. It's solid only
	from above: the player walks past it, and walking past or jumping up
	into it doesn't open it. It falls and lands
	on the ground or a crate, dropping when the crate breaks, and tilts to
	a slope it lands on, throwing along its tilt. Saved and loaded with
	its style. At any frame rate

	covers: opening by landing, passing and standing on one, falling and tilting to slopes, its gems, saving its style, at any frame rate
	run for: src/entities/caskets.lua | `physics:crates` and `solidbox`, thrown pickups
--]]

-- a casket on New Map's ground, a little right of the spawn
local function setup()
	T.loadmap(mapio.newmap, "game")
	world.splash.opacity = 0
	local e = caskets:add(player.x + 150, 0, 1)
	e.y = -e.h
	collision:newShape(e, "casket")
	return e
end

for _, fps in ipairs({ 144, 60, 20 }) do
	T.job(("landing on a casket opens it, at %dfps"):format(fps), {
		seconds = 2.5,
		dt = function() return 1 / fps end,
		setup = function(job)
			local e = setup()
			job.e = e
			-- the player falls onto its middle
			player.x, player.y = e.x + e.w / 2 - player.w / 2, e.y - 200
			player.xvel, player.yvel = 0, 0
			-- note each gem as it's thrown
			job.gems, job.throw = {}, caskets.throw
			caskets.throw = function(self, c)
				local before = #world.entities.pickup
				job.throw(self, c)
				local g = world.entities.pickup[#world.entities.pickup]
				if #world.entities.pickup > before then
					table.insert(job.gems, { e = g, t = job.t or 0, xvel = g.xvel, yvel = g.yvel })
				end
			end
			job.early, job.through = 0, 0
		end,
		each = function(job)
			local e = job.e
			player.xvel = 0
			if e.opened and not job.opened then job.opened = job.t end
			for _, g in ipairs(job.gems) do
				if g.e.collected and job.t - g.t < caskets.wait - 0.01 then job.early = job.early + 1 end
			end
			-- once open, the player isn't inside its box
			if e.opened then
				local b = caskets:solid(e)
				if collision:check(player.x, player.y, player.w, player.h, b.x + 1, b.y + 1, b.w - 2, b.h - 2) then
					job.through = job.through + 1
				end
			end
		end,
		finish = function(job)
			caskets.throw = job.throw
			local e = job.e
			T.check(e.opened, "landing on the casket didn't open it")
			T.check(#job.gems == caskets.gems, "%d gems thrown, not %d", #job.gems, caskets.gems)
			for i, g in ipairs(job.gems) do
				local deg = math.deg(math.atan2(g.xvel, g.yvel) - e.angle)
				T.check(math.abs(deg) <= caskets.cone + 0.01, "gem %d thrown %.1f degrees from up", i, deg)
				T.check(g.e.type == "gem" and g.e.gem, "thrown pickup %d isn't a gem", i)
				if i > 1 then
					local gap = g.t - job.gems[i - 1].t
					T.check(gap > 0 and gap < caskets.gap * 2 + 1 / fps, "gems %d and %d %.3fs apart", i - 1, i, gap)
				end
			end
			local spread = 0
			for _, g in ipairs(job.gems) do spread = spread + math.abs(g.xvel) end
			T.check(spread > 0, "every gem went straight up")
			T.check(job.early == 0, "a gem was collected %d times before it could be", job.early)
			T.check(job.through == 0, "the player was inside the open casket %d frames", job.through)
			local b = caskets:solid(e)
			T.check(math.abs(player.y + player.h - b.y) < 3 or player.y + player.h <= b.y,
				"the player isn't on or above the open casket: feet at %.1f, its top %.1f", player.y + player.h, b.y)
		end,
	})
end

T.job("the player walks past a casket, and it doesn't open", {
	seconds = 2,
	setup = function(job)
		job.e = setup()
		player.x = job.e.x - player.w - 60
		job.ground = player.y
	end,
	each = function(job)
		local e = job.e
		if player.x > e.x + e.w + 10 then
			job.past = true
			T.releaseall()
			player.xvel = 0
		elseif not job.past then
			T.hold(binds.right)
		end
		if math.abs(player.y - job.ground) > 1 then job.climbed = true end
	end,
	finish = function(job)
		local e = job.e
		T.check(job.past, "the player didn't get past it: right edge %.1f, its right %.1f", player.x + player.w, e.x + e.w)
		T.check(not job.climbed, "the player left the ground walking past it")
		T.check(not e.opened, "walking past opened it")
	end,
})

-- rising into it from below: it isn't a ceiling, and doesn't open
T.job("jumping up into a casket goes through it, and doesn't open it", {
	frames = 15,
	setup = function(job)
		job.e = setup()
		local e = job.e
		-- in the air, the player beneath it moving up
		e.y = -300
		collision:newShape(e, "casket")
		player.x, player.y = e.x + e.w / 2 - player.w / 2, e.y + e.h + 20
		player.yvel, player.jumping = player.jumpheight, true
	end,
	-- held in the air (they fall)
	each = function(job) job.e.y, job.e.yvel = -300, 0 end,
	finish = function(job)
		local e = job.e
		T.check(player.yvel > 0, "the player isn't still rising (yvel %.1f)", player.yvel)
		T.check(player.y < e.y + e.h, "the player was stopped under it: top %.1f, its bottom %.1f", player.y, e.y + e.h)
		T.check(not e.opened, "a jump up into it opened it")
	end,
})

for _, fps in ipairs({ 144, 60, 20 }) do
	T.job(("a casket falls and lands on the ground, at %dfps"):format(fps), {
		seconds = 1.5,
		dt = function() return 1 / fps end,
		setup = function(job)
			job.e = setup()
			job.e.y = -400
		end,
		each = function(job)
			player.xvel = 0
			if job.e.y + job.e.h > 0.5 then job.below = (job.below or 0) + 1 end
		end,
		finish = function(job)
			local e = job.e
			T.check(math.abs(e.y + e.h) < 1, "it came to rest with its bottom at %.2f, not on the ground (0)", e.y + e.h)
			T.check(not job.below, "it was below the ground's top %d frames", job.below or 0)
			T.check(e.yvel == 0, "it rests with yvel %.2f", e.yvel)
			T.check(math.abs(e.angle) < 0.001, "on flat ground it's tilted %.2f degrees", math.deg(e.angle))
			T.check(not e.opened, "falling opened it")
		end,
	})
end

-- a slope rising to the right, 30 degrees, in place of New Map's ground
local function slope()
	world.entities.platform = {}
	platforms:add({ x = -400, y = -300, w = 800, h = 600, clip = true,
		points = { 0, 600, 0, 461.9, 800, 0, 800, 600 } })
	collision:rebuild()
	return -math.atan(461.9 / 800)
end

for _, fps in ipairs({ 144, 60, 20 }) do
	T.job(("a casket landing on a slope tilts to it, and throws along its tilt, at %dfps"):format(fps), {
		seconds = 2.5,
		dt = function() return 1 / fps end,
		setup = function(job)
			T.loadmap(mapio.newmap, "game")
			world.splash.opacity = 0
			job.angle = slope()
			local e = caskets:add(-25, -600)
			job.e = e
			-- the player far off, out of the way
			player.x, player.y, player.xvel, player.yvel = 600, -900, 0, 0
			job.gems, job.throw = {}, caskets.throw
			caskets.throw = function(self, c)
				local before = #world.entities.pickup
				job.throw(self, c)
				local g = world.entities.pickup[#world.entities.pickup]
				if #world.entities.pickup > before then table.insert(job.gems, { xvel = g.xvel, yvel = g.yvel }) end
			end
		end,
		each = function(job)
			player.x, player.y, player.xvel, player.yvel = 600, -900, 0, 0
			if job.t >= 1.2 and not job.e.opened then caskets:open(job.e) end
		end,
		finish = function(job)
			caskets.throw = job.throw
			local e = job.e
			T.check(math.abs(e.angle - job.angle) < math.rad(0.5), "on a %.1f degree slope it's at %.1f degrees",
				math.deg(job.angle), math.deg(e.angle))
			-- its bottom middle on the slope
			local floor = collision.edgeat(world.entities.platform[1], "floor", e.x + e.w / 2, e.y)
			T.check(floor and math.abs(e.y + e.h - floor) < 2, "its bottom middle isn't on the slope: %.1f, the slope %s",
				e.y + e.h, tostring(floor))
			T.check(#job.gems == caskets.gems, "%d gems thrown, not %d", #job.gems, caskets.gems)
			for i, g in ipairs(job.gems) do
				local off = math.deg(math.atan2(g.xvel, g.yvel) - e.angle)
				T.check(math.abs(off) <= caskets.cone + 0.01, "gem %d thrown %.1f degrees from the casket's up", i, off)
			end
		end,
	})
end

-- an open, empty casket already resting on the 30 degree slope, tilted
-- to it
local function tilted()
	T.loadmap(mapio.newmap, "game")
	world.splash.opacity = 0
	local angle = slope()
	local e = caskets:add(-25, -600)
	e.opened, e.time, e.thrown = true, 1, caskets.gems
	e.angle = angle
	e.y = collision.edgeat(world.entities.platform[1], "floor", e.x + e.w / 2, -1000) - e.h
	collision:updateShape(e)
	return e
end

-- the player's feet against casket e's top under their middle: how far
-- off it, or nil past its ends
local function offtop(e)
	local mid = player.x + player.w / 2
	local top, x1, x2 = caskets:top(e, mid)
	if mid < x1 or mid > x2 then return nil end
	return player.y + player.h - top
end

for _, fps in ipairs({ 60, 10 }) do
	for _, side in ipairs({ "uphill", "downhill" }) do
		T.job(("dropped on the %s end of a tilted casket, the player stands on its top, at %dfps"):format(side, fps), {
			seconds = 1.5,
			dt = function() return 1 / fps end,
			setup = function(job)
				local e = tilted()
				job.e = e
				local top, x1, x2 = caskets:top(e, 0)
				-- the slope rises to the right: uphill is the left end
				local mid = side == "uphill" and x1 + 6 or x2 - 6
				player.x, player.y = mid - player.w / 2, caskets:top(e, mid) - player.h - 150
				player.xvel, player.yvel = 0, 0
			end,
			each = function() player.xvel = 0 end,
			finish = function(job)
				local off = offtop(job.e)
				T.check(off and math.abs(off) < 2, "the player's feet are %s px off its top",
					off and ("%.1f"):format(off) or "(past its ends)")
				T.check(player.oncasket == job.e, "the player isn't standing on it")
			end,
		})
	end

	for _, dir in ipairs({ "left", "right" }) do
		T.job(("walking %s across a tilted casket stays on its top, at %dfps"):format(dir, fps), {
			seconds = 3,
			dt = function() return 1 / fps end,
			setup = function(job)
				local e = tilted()
				job.e = e
				local _, x1, x2 = caskets:top(e, 0)
				-- from the end it walks away from
				local mid = dir == "left" and x2 - 2 or x1 + 2
				player.x, player.y = mid - player.w / 2, caskets:top(e, mid) - player.h
				player.xvel, player.yvel = 0, 0
				job.off, job.on, job.worst = 0, 0, 0
			end,
			each = function(job)
				if job.across then player.xvel = 0 return end
				local off = offtop(job.e)
				if off then
					job.on = job.on + 1
					if math.abs(off) > 2 then job.off = job.off + 1 end
					if math.abs(off) > math.abs(job.worst) then job.worst = off end
					T.hold(binds[dir])
				else
					job.across = true
					T.releaseall()
				end
			end,
			finish = function(job)
				T.check(job.across, "the player didn't get across it")
				T.check(job.on > 1, "the player was on it for %d frames", job.on)
				T.check(job.off == 0, "the player's feet were off its top %d of %d frames (worst %.1f px)",
					job.off, job.on, job.worst)
			end,
		})
	end
end

T.job("a casket on a crate drops when the crate breaks", {
	seconds = 1.5,
	setup = function(job)
		local e = setup()
		crates:add(e.x, -50, "gem")
		job.crate = world.entities.crate[#world.entities.crate]
		e.y = -50 - e.h
		job.e = e
	end,
	each = function(job)
		player.xvel = 0
		if job.t >= 0.5 and not job.crate.destroyed then
			T.check(math.abs(job.e.y + job.e.h + 50) < 1, "it isn't resting on the crate: bottom at %.2f", job.e.y + job.e.h)
			local hit = { x = job.crate.x, y = job.crate.y + 10, w = 20, h = 20, jumping = true }
			hit.newX, hit.newY = hit.x, hit.y
			physics:crates(hit, 1 / 60)
			T.check(job.crate.destroyed, "the crate didn't break")
		end
	end,
	finish = function(job)
		local e = job.e
		T.check(math.abs(e.y + e.h) < 1, "it didn't drop to the ground: bottom at %.2f", e.y + e.h)
		-- what the crate dropped, and a gem thrown, aren't saved with the map
		caskets:throw(e)
		T.check(#world.entities.pickup == 2, "%d pickups dropped, not 2", #world.entities.pickup)
		T.check(not mapio:maptext():find("pickups:add", 1, true), "a dropped pickup was saved")
	end,
})

T.job("caskets save and load with their style", {
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		local def = entities.lists.casket
		local one, two = caskets:add(10, -400), caskets:add(80, -400, 3)
		T.check(def.save(one) == "caskets:add(10,-400)", "style 1 saved as %s", def.save(one))
		T.check(def.save(two) == "caskets:add(80,-400,3)", "style 3 saved as %s", def.save(two))
		world.entities.casket = {}
		assert(loadstring(def.save(one) .. "\n" .. def.save(two)))()
		local list = world.entities.casket
		T.check(#list == 2 and list[1].style == 1 and list[2].style == 3 and list[2].x == 80,
			"loaded back: %d caskets, styles %s and %s", #list, list[1] and list[1].style, list[2] and list[2].style)
		T.check(caskets:add(0, 0, 9).style == 3 and caskets:add(0, 0, "x").style == 1, "a bad style isn't kept in range")
	end,
})

-- a paste has its own solid box, and one copied from a slope lies level
-- on flat ground (it doesn't turn back to the slope it was copied from)
T.job("a pasted casket has its own solid box, and lies level on the flat", {
	seconds = 4,
	setup = function(job)
		T.loadmap(mapio.newmap, "game")
		platforms:add({ x = 400, y = -300, w = 300, h = 200, clip = true, points = { 0, 200, 300, 0, 300, 200 } })
		collision:rebuild()
		job.e = caskets:add(520, -500)
	end,
	each = function(job)
		if job.frame == 120 then
			local e = job.e
			T.check(math.abs(e.angle) > 0.3, "it didn't tilt to the slope (%.2f)", e.angle)
			local p = table.deepcopy(e)
			p.shape, p.x, p.y = nil, 0, -200
			entities.lists.casket.paste(p)
			T.check(p.box ~= e.box, "the paste shares the original's solid box")
			T.check(p.angle == 0, "the paste kept the original's tilt (%.2f)", p.angle)
			table.insert(world.entities.casket, p)
			collision:newShape(p, "casket")
			job.p = p
		end
	end,
	finish = function(job)
		T.check(job.p and job.p.carried and math.abs(job.p.angle) < 0.001,
			"the paste on flat ground lies at %.3f", job.p and job.p.angle or 0/0)
	end,
})

T.job("the texture wheel steps a casket's style", {
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		local e = caskets:add(0, -400)
		local def = entities.lists.casket
		def.texture(e, -1)
		T.check(e.style == 2 and caskets.style == 2, "wheel down: style %d", e.style)
		def.texture(e, -5)
		T.check(e.style == 3, "past the last: style %d", e.style)
		def.texture(e, 5)
		T.check(e.style == 1, "past the first: style %d", e.style)
	end,
})
