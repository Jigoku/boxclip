-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

--[[
	gate: shut, it stops the player walking into it from either side and
	thrown fast at it at 10fps, a walker, and a boulder; it opens when the
	brutes it waits for are beaten (linked, or every brute without a
	link), not for another's; a death after the checkpoint brings the
	brute back and shuts it again; it's saved and loaded with its link
--]]

-- New Map with a wide floor at y 0 and nothing else, the player on it at
-- x 0, and a gate at x from the floor up h px (link: its link id)
local function arena(x, h, link)
	T.loadmap(mapio.newmap, "game")
	world.splash.opacity = 0
	world.entities.platform = {}
	platforms:add({ x = -1500, y = 0, w = 4000, h = 80, clip = true })
	player.x, player.y = 0, -player.h - 1
	player.newX, player.newY = player.x, player.y
	player.xvel, player.yvel = 0, 0
	local g = gates:add(x, -(h or 300), h or 300, link)
	collision:rebuild()
	return g
end

-- a brute far from the player (so it doesn't fight), its link id link
local function brute(x, link)
	enemies:add(x, -113, link or 0, 3, 0, "brute")
	local e = world.entities.enemy[#world.entities.enemy]
	collision:newShape(e)
	return e
end

-- a brute far away, so a gate with no link stays shut
local function keepshut()
	brute(3000, 99)
end


-- the player walks into the gate holding key, from x, for two seconds
local function walk(label, from, key)
	T.job(label, {
		seconds = 2,
		setup = function(job)
			job.gate = arena(200)
			keepshut()
			player.x, player.newX = from, from
			T.hold(binds[key])
		end,
		each = function(job)
			local g = job.gate
			if from < g.x and player.x + player.w > g.x + 0.01 then
				T.fail("the player went into the gate from the left: x %.2f", player.x)
				job.frames = job.frame
			elseif from > g.x and player.x < g.x + g.w - 0.01 then
				T.fail("the player went into the gate from the right: x %.2f", player.x)
				job.frames = job.frame
			end
		end,
		finish = function(job)
			local g = job.gate
			local gap = from < g.x and g.x - (player.x + player.w) or player.x - (g.x + g.w)
			T.check(gap < 1, "the player stopped %.2fpx short of the gate", gap)
		end,
	})
end

walk("a shut gate stops the player walking into it from the left", 0, "right")
walk("a shut gate stops the player walking into it from the right", 400, "left")


T.job("a shut gate stops the player thrown fast at it at 10fps", {
	frames = 10,
	dt = function() return 1 / 10 end,
	setup = function(job)
		job.gate = arena(400)
		keepshut()
		player.xvel = 3000
	end,
	each = function(job)
		if player.x + player.w > job.gate.x + 0.01 then
			T.fail("the player passed into or through the gate: x %.2f", player.x)
			job.frames = job.frame
		end
	end,
})


T.job("a shut gate stops a walker", {
	seconds = 4,
	setup = function(job)
		job.gate = arena(-200)
		keepshut()
		player.x, player.newX = 600, 600
		enemies:add(-500, -51, 200, 600, 0, "walker")
		local w = world.entities.enemy[#world.entities.enemy]
		w.x = w.xorigin
		job.walker = w
		collision:rebuild()
	end,
	each = function(job)
		local w, g = job.walker, job.gate
		if w.x + w.w > g.x + 0.01 then
			T.fail("the walker went into the gate: x %.2f", w.x)
			job.frames = job.frame
		end
	end,
	finish = function(job)
		T.check(job.walker.x + job.walker.w > job.gate.x - 1, "the walker never reached the gate: x %.2f", job.walker.x)
	end,
})


T.job("a shut gate breaks a boulder", {
	seconds = 3,
	setup = function(job)
		job.gate = arena(250, 900)
		job.brute = brute(450)
	end,
	each = function() player.xvel = 0 end,
	finish = function(job)
		T.check(job.brute.fighting, "the brute didn't fight")
		T.check(player.alive, "a boulder went through the gate")
		local g = job.gate
		for _, s in ipairs(job.brute.shots) do
			T.check(s.x > g.x, "a boulder is past the gate at %.1f", s.x)
		end
	end,
})


-- linked and unlinked gates, and when they open
T.job("a gate opens when its brutes are beaten, not another's", {
	seconds = 5,
	setup = function(job)
		job.linked = arena(-300, 300, 1)
		job.any = gates:add(-400, -300, 300)
		job.one = brute(2000, 1)
		job.two = brute(2300, 2)
		collision:rebuild()
	end,
	each = function(job)
		player.xvel = 0
		if job.t >= 1 and not job.killedtwo then
			T.check(job.linked.open == 0 and job.any.open == 0, "gates opened with every brute alive: %.2f, %.2f",
				job.linked.open, job.any.open)
			enemies:kill(job.two)
			job.killedtwo = true
		elseif job.t >= 2.5 and not job.killedone then
			T.check(job.linked.open == 0, "the linked gate opened for another brute: %.2f", job.linked.open)
			T.check(job.any.open == 0, "the unlinked gate opened with a brute alive: %.2f", job.any.open)
			enemies:kill(job.one)
			job.killedone = true
		end
	end,
	finish = function(job)
		T.check(job.linked.open == 1, "the linked gate isn't open after its brute was beaten: %.2f", job.linked.open)
		T.check(job.any.open == 1, "the unlinked gate isn't open after every brute was beaten: %.2f", job.any.open)
		T.check(gates:solid(job.linked) == nil, "an open gate is still solid")
	end,
})


T.job("a gate stays shut in the editor", {
	seconds = 2,
	setup = function(job)
		T.loadmap(mapio.newmap, "editing")
		job.edited = gates:add(-300, -300, 300)
	end,
	finish = function(job)
		T.check(job.edited.open == 0, "a gate opened in the editor: %.2f", job.edited.open)
	end,
})

T.job("a gate with no brute to wait for opens in the game", {
	seconds = 2,
	setup = function(job) job.gate = arena(-300) end,
	finish = function(job)
		T.check(job.gate.open == 1, "a gate with no brutes isn't open: %.2f", job.gate.open)
	end,
})


T.job("a death after the checkpoint brings the brute back and shuts the gate", {
	seconds = 4,
	setup = function()
		arena(-300, 300, 1)
		brute(2000, 1)
		world:savestate()
		enemies:kill(world.entities.enemy[#world.entities.enemy])
	end,
	each = function(job)
		player.xvel = 0
		local g = world.entities.gate[1]
		if job.t >= 2 and not job.died then
			T.check(g.open == 1, "the gate didn't open: %.2f", g.open)
			player:die("test")
			player:respawn()
			job.died = true
		end
	end,
	finish = function()
		local g = world.entities.gate[1]
		local b = world.entities.enemy[#world.entities.enemy]
		T.check(b.alive, "the brute isn't back after a death")
		T.check(g.open == 0, "the gate isn't shut again after a death: %.2f", g.open)
	end,
})


T.job("a gate is saved and loaded with its link", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		gates:add(100, -300, 200, 3)
		gates:add(300, -300, 150)
		mapio:savemap("test_gate.lua")
		T.check(T.loadmap("test_gate.lua", "editing"), "saved map did not load")
		local g = world.entities.gate
		T.check(#g == 2, "%d gates after reload, not 2", #g)
		if #g ~= 2 then return end
		T.check(g[1].x == 100 and g[1].y == -300 and g[1].h == 200 and g[1].link == 3,
			"first gate: %d,%d h %d link %s", g[1].x, g[1].y, g[1].h, tostring(g[1].link))
		T.check(g[2].h == 150 and g[2].link == nil, "second gate: h %d link %s", g[2].h, tostring(g[2].link))
	end,
})
