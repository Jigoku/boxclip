-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

--[[
	gate: shut, it stops the player walking into it from either side and
	thrown fast at it at 10fps, a walker, and a boulder; it opens when the
	enemies linked to it are all killed (brutes, or a group of other
	types) and its linked levers all pulled, not for another's; with no link, or no enemy linked, it stays
	shut; an old map's brute (its link in movespeed) still opens its gate;
	a death after the checkpoint brings the brute back and shuts it again;
	it's saved and loaded with its link, and an enemy with its own

	covers: shut, a wall to the player (walking, thrown at 10fps), a walker and boulders; opening for its brutes and levers (linked or not), not another's; shut again by a death after the checkpoint; saved with its link
	run for: src/entities/gates.lua src/entities/levers.lua | `physics:wall`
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
	enemies:add(x, -113, 0, 3, 0, "brute", nil, nil, link)
	local e = world.entities.enemy[#world.entities.enemy]
	collision:newShape(e)
	return e
end

-- an enemy of type name at x, standing on the floor, its link id link
local function enemy(name, x, link)
	enemies:add(x, -200, 100, 100, 0, name, nil, nil, link)
	local e = world.entities.enemy[#world.entities.enemy]
	e.y = -e.h
	collision:newShape(e)
	return e
end


-- the player walks into the gate holding key, from x, for two seconds
local function walk(label, from, key)
	T.job(label, {
		seconds = 2,
		setup = function(job)
			job.gate = arena(200)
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
T.job("a gate opens when its brutes are beaten, not another's, and never unlinked", {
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

			enemies:kill(job.one)
			job.killedone = true
		end
	end,
	finish = function(job)
		T.check(job.linked.open == 1, "the linked gate isn't open after its brute was beaten: %.2f", job.linked.open)
		T.check(job.any.open == 0, "the unlinked gate opened: %.2f", job.any.open)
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

T.job("a gate with no link, or no enemy with its link, stays shut", {
	seconds = 2,
	setup = function(job)
		job.gate = arena(-300)
		job.empty = gates:add(-400, -300, 300, 5)
	end,
	finish = function(job)
		T.check(job.gate.open == 0, "a gate with no link opened: %.2f", job.gate.open)
		T.check(job.empty.open == 0, "a gate with no enemy linked opened: %.2f", job.empty.open)
	end,
})


-- a group: a walker and a goblin (far off, so they don't come near the
-- player), and a spike (not killable, so never linked)
T.job("a gate opens once every enemy in its group is killed", {
	seconds = 4,
	setup = function(job)
		job.gate = arena(-300, 300, 1)
		job.walker = enemy("walker", 1200, 1)
		job.goblin = enemy("goblin", 1600, 1)
		job.spike = enemy("spike", 2000, 1)
		job.other = enemy("walker", 2300, 2)
		collision:rebuild()
	end,
	each = function(job)
		player.xvel = 0
		if job.t >= 1 and not job.killedone then
			T.check(job.spike.link == nil, "a spike took a link: %s", tostring(job.spike.link))
			T.check(#gates:waitlist(job.gate) == 2, "the gate waits for %d enemies, not 2", #gates:waitlist(job.gate))
			T.check(job.gate.open == 0, "the gate opened with its group alive: %.2f", job.gate.open)
			enemies:kill(job.walker)
			job.killedone = true
		elseif job.t >= 2 and not job.killedtwo then
			T.check(job.gate.open == 0, "the gate opened with one of its group alive: %.2f", job.gate.open)
			enemies:kill(job.goblin)
			job.killedtwo = true
		end
	end,
	finish = function(job)
		T.check(job.gate.open == 1, "the gate isn't open with its group killed: %.2f", job.gate.open)
		T.check(job.other.alive, "the other walker died")
	end,
})


-- a map saved before enemies had a link: a brute's link id in movespeed
T.job("an old map's brute still opens its gate", {
	seconds = 3,
	setup = function(job)
		job.gate = arena(-300, 300, 4)
		enemies:add(2000, -113, 4, 3, 0, "brute")
		job.brute = world.entities.enemy[#world.entities.enemy]
		collision:newShape(job.brute)
		T.check(job.brute.link == 4 and job.brute.movespeed == 0, "old brute: link %s, movespeed %s",
			tostring(job.brute.link), tostring(job.brute.movespeed))
	end,
	each = function(job)
		player.xvel = 0
		if job.t >= 1 and not job.killed then
			T.check(job.gate.open == 0, "the gate opened with its brute alive: %.2f", job.gate.open)
			enemies:kill(job.brute)
			job.killed = true
		end
	end,
	finish = function(job)
		T.check(job.gate.open == 1, "the gate isn't open after its old brute was beaten: %.2f", job.gate.open)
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


T.job("touching a linked lever opens its gate and death restores it", {
	seconds = 2,
	setup = function(job)
		T.loadmap(mapio.newmap, "game")
		world.splash.opacity = 0
		world.entities.platform = {}
		platforms:add({ x = -1500, y = 0, w = 4000, h = 80, clip = true })
		player.x, player.y = 0, -player.h
		player.newX, player.newY = player.x, player.y
		player.xvel, player.yvel = 0, 0
		job.gate = gates:add(400, -300, 300)
		job.lever = levers:add(0, -levers.off:getHeight())
		local ok, why = gates:link(job.gate, job.lever)
		T.check(ok, "could not link lever to gate: %s", tostring(why))
		T.check(#gates:links(job.gate) == 1 and gates:links(job.gate)[1] == job.lever,
			"the gate's editor links do not include its lever")
		collision:rebuild()
		world:savestate()
	end,
	each = function(job)
		player.xvel = 0
		if job.t > 1 and not job.checked then
			T.check(job.lever.active, "the player did not pull the touched lever")
			T.check(job.gate.open > 0, "the linked gate did not start opening")
			job.checked = true
		end
	end,
	finish = function(job)
		T.check(job.lever.active, "the lever did not remain pulled")
		T.check(job.gate.open == 1, "the linked gate did not open fully: %.2f", job.gate.open)
		world:loadstate()
		T.check(not world.entities.lever[1].active, "a death state kept the lever pulled")
		T.check(world.entities.gate[1].open == 0, "a death state kept the gate open")
	end,
})


T.job("a gate opens only with every linked enemy killed and every lever pulled", {
	seconds = 5,
	setup = function(job)
		job.gate = arena(-300, 300, 1)
		job.walker = enemy("walker", 1200, 1)
		job.one = levers:add(1600, -levers.off:getHeight(), 1)
		job.two = levers:add(2000, -levers.off:getHeight(), 1)
		job.other = levers:add(2400, -levers.off:getHeight(), 2)
		collision:rebuild()
	end,
	each = function(job)
		player.xvel = 0
		if job.t >= 1 and not job.pulledone then
			T.check(#gates:links(job.gate) == 3, "the gate links %d targets, not 3", #gates:links(job.gate))
			job.one.active = true
			job.other.active = true
			job.pulledone = true
		elseif job.t >= 2 and not job.killed then
			T.check(job.gate.open == 0, "the gate opened with its enemy alive: %.2f", job.gate.open)
			enemies:kill(job.walker)
			job.killed = true
		elseif job.t >= 3 and not job.pulledtwo then
			T.check(job.gate.open == 0, "the gate opened with a lever not pulled: %.2f", job.gate.open)
			job.two.active = true
			job.pulledtwo = true
		end
	end,
	finish = function(job)
		T.check(job.gate.open == 1, "the gate isn't open with every link done: %.2f", job.gate.open)
	end,
})


T.job("a lever and its gate link are saved and loaded", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		local gate = gates:add(100, -300, 200)
		local lever = levers:add(20, -300)
		local ok, why = gates:link(gate, lever)
		T.check(ok, "could not link lever to gate: %s", tostring(why))
		mapio:savemap("test_gate_lever.lua")
		T.check(T.loadmap("test_gate_lever.lua", "editing"), "saved map did not load")
		local g, l = world.entities.gate[1], world.entities.lever[1]
		T.check(g and l and g.link ~= nil and l.link == g.link,
			"gate/lever links after reload: %s, %s", tostring(g and g.link), tostring(l and l.link))
		if g and l then
			T.check(gates:links(g)[1] == l, "the reloaded gate does not link to the lever")
		end
	end,
})


-- an enemy's link is last on its save line (the angle and style before it
-- filled in), and none is saved without one
T.job("an enemy is saved and loaded with its link", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		enemies:add(100, -300, 100, 100, 0, "walker", nil, nil, 3)
		enemies:add(300, -300, 100, 100, 0, "walker")
		enemies:add(500, -113, 0, 4, 0, "brute", nil, nil, 2)
		local def = entities.lists.enemy
		local lines = {}
		for i, e in ipairs(world.entities.enemy) do lines[i] = def.save(e) end
		T.check(lines[1]:match(',0,1,3%)$'), "a linked walker saved as %s", lines[1])
		T.check(lines[2]:match('"walker"%)$'), "an unlinked walker saved as %s", lines[2])
		T.check(lines[3]:match('^enemies:add%(500,%-113,0,4,0,"brute",0,1,2%)$'), "a linked brute saved as %s", lines[3])
		mapio:savemap("test_gate_enemies.lua")
		T.check(T.loadmap("test_gate_enemies.lua", "editing"), "saved map did not load")
		local e = world.entities.enemy
		T.check(#e == 3, "%d enemies after reload, not 3", #e)
		if #e ~= 3 then return end
		T.check(e[1].link == 3 and e[2].link == nil and e[3].link == 2, "links after reload: %s, %s, %s",
			tostring(e[1].link), tostring(e[2].link), tostring(e[3].link))
		T.check(e[1].movespeed == 100 and e[3].movedist == 4, "walker speed %s, brute throws %s",
			tostring(e[1].movespeed), tostring(e[3].movedist))
	end,
})
