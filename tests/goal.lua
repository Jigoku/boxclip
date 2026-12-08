-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team


--[[
	goal: once the goal is reached, the player can still walk, but
	nothing can kill them while the scoreboard shows. debug_goal's goal
	sits 70 px from its platform's edge, so holding right walks the
	player past it and off.
--]]

T.job("walk right into the goal", {
	seconds = 4,
	setup = function(job)
		T.loadmap("debug_goal.lua", "game")
		input.override = { right = true }
		job.lives = player.lives
	end,
	each = function(job)
		if world.complete and not job.at then job.at = player.x end
	end,
	finish = function(job)
		T.check(world.complete, "the goal was not reached: x %.0f", player.x)
		T.check(player.alive, "the player died on the way")
		T.check(job.at and player.x > job.at, "the player stopped at the goal: they can still walk")
		job.lives = player.lives
	end,
})

T.job("nothing kills the player after the goal", {
	frames = 60,
	setup = function(job)
		input.override = { right = true }
		job.lives = player.lives
		T.check(mode == "game", "mode %s, not game", mode)
		player:die("test")
		T.check(player.alive, "player:die killed the player after the goal")
		T.check(player.opacity == 1, "player:die faded the player (opacity %.2f)", player.opacity)
	end,
	finish = function(job)
		T.check(player.alive, "the player died after the goal")
		T.check(player.lives == job.lives, "lives %d, not %d", player.lives, job.lives)
		input.override = nil
	end,
})
