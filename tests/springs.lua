-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2015 - 2026 Ricky K. Thomson and the Boxclip development team

--[[
	springs: each kind throws the player the way it faces, as hard as it
	should; it fires, its pad shoots out and wobbles back, and settles, at
	any frame rate; it stays still in the editor. The kinds are in the
	palette in order
--]]

-- a spring of kind facing dir, with the player overlapping it, updated
-- once; returns it
local function touch(kind, dir)
	T.loadmap("newmap.lua", "game")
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

T.job("springs stay still in the editor, kinds in palette order", {
	frames = 10,
	setup = function(job)
		T.loadmap("newmap.lua", "editing")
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
