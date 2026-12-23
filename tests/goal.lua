-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team


--[[
	goal: once the goal is reached, the player can still walk, but
	nothing can kill them while the scoreboard shows. debug_goal's goal
	sits 70 px from its platform's edge, so holding right walks the
	player past it and off. The last death goes to game over at once,
	whose background scrolls and a gamepad button leaves.

	covers: after the goal the player can still walk, and nothing kills them; the last death is game over at once, left by a gamepad button
	run for: src/menus/gameover.lua src/game/hud.lua | `player:die`, `world.complete`, the goal, the scoreboard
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
		-- the reached goal draws as activated
		local drawn, draw = {}, love.graphics.draw
		love.graphics.draw = function(img, ...) drawn[img] = true end
		local inview = world.inview
		world.inview = function() return true end
		pcall(portals.draw, portals)
		love.graphics.draw, world.inview = draw, inview
		T.check(drawn[portals.textures.goal_activated] and not drawn[portals.textures.goal],
			"the reached goal didn't draw as activated")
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


-- the last death goes to game over at once, without a respawn or the act
-- splash first
T.job("the last death is game over at once", {
	seconds = 5,
	setup = function(job)
		T.loadmap(mapio.newmap, "game")
		player.lives = 0
		player:die("test")
		job.respawned = false
	end,
	each = function(job)
		if player.alive or world.splash.active then job.respawned = true end
		if mode == "gameover" and not job.over then job.over = job.frame end
	end,
	finish = function(job)
		T.check(job.over, "no game over after the last death (mode %s)", mode)
		T.check(not job.respawned, "respawned or showed the splash before game over")
		-- its background scrolls, and a gamepad button leaves it
		T.check(gameover.bgscroll > 0, "the game over background did not scroll")
		local active, pad = joystick.active, {}
		joystick.active = pad
		transitions.active = false
		love.gamepadpressed(pad, "a")
		joystick.active = active
		T.check(mode == "title", "a gamepad button left game over for %s", mode)
		if mode ~= "title" then title:init() end
	end,
})
