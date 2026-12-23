-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

--[[
	editor_view: the editor's view: the grid fading, zoom, and the camera
	following W A S D at any frame rate

	Each job starts from New Map (T.editor.editmap) and puts what it
	tests there (see tests/common.lua)

	covers: grid fade, zoom, zoom while play testing, the player idle back in the editor, the camera at any frame rate
	run for: src/editor/init.lua src/editor/draw/grid.lua | the editor's camera, zoom, grid
--]]

local E = T.editor
local editmap = E.editmap


-- zoomed out, the grid fades as its lines close up on screen, and is not
-- drawn at all once they are gridfadepx[1] apart; normal zoom is unchanged
T.job("grid fade", {
	frames = 2,
	setup = function()
		editmap()
		local scale = camera.scale
		local low, high = editor.gridfadepx[1], editor.gridfadepx[2]
		editor.gridscale = 1
		local size = editor:snapsize()

		local function at(zoom)
			camera.scale = zoom
			return editor:gridfade()
		end
		T.check(at(1) == 1, "zoom 1: grid fade %s, want fully shown", at(1))
		T.check(at(high / size) == 1, "lines %dpx apart: fade %s, want 1", high, at(high / size))
		local mid = at((low + high) / 2 / size)
		T.check(mid > 0 and mid < 1, "lines %.1fpx apart: fade %s, want between 0 and 1", (low + high) / 2, mid)
		T.check(at(low / size) == 0, "lines %dpx apart: fade %s, want 0", low, at(low / size))
		T.check(at(0.5) < at(1) and at(0.4) < at(0.5), "fade does not fall as the camera zooms out")

		-- fully faded: only the pointer's crosshair (2 lines) is drawn
		camera.scale = editor.mincamerascale
		local lines, line = 0, love.graphics.line
		love.graphics.line = function() lines = lines + 1 end
		editor:drawgrid()
		love.graphics.line = line
		T.check(lines == 2, "zoom %s: %d lines drawn, want only the 2 crosshair lines", camera.scale, lines)

		camera.scale = scale
	end,
})


-- Ctrl + wheel zooms by the same factor per notch, keeping the map point
-- under the pointer still, within the zoom limits
T.job("zoom", {
	frames = 2,
	setup = function()
		editmap()
		local getpos = love.mouse.getPosition
		love.mouse.getPosition = function() return 200, 150 end
		camera.scale = 1
		local wx, wy = camera:toWorldCoords(200, 150)
		local px = player.x

		editor:zoom(3)
		T.check(math.abs(camera.scale - 1.1 ^ 3) < 1e-9, "3 notches in: zoom %s, want %s", camera.scale, 1.1 ^ 3)
		local ax, ay = camera:toWorldCoords(200, 150)
		T.check(math.abs(ax - wx) < 1e-6 and math.abs(ay - wy) < 1e-6,
			"point under the pointer moved from %.1f,%.1f to %.1f,%.1f", wx, wy, ax, ay)
		T.check(player.x ~= px, "the player (the camera's focus) did not move with the camera")

		editor:zoom(-3)
		T.check(math.abs(camera.scale - 1) < 1e-9, "3 notches back out: zoom %s, want 1", camera.scale)

		editor:zoom(100)
		T.check(camera.scale == editor.maxcamerascale, "zoom in past the limit: %s", camera.scale)
		editor:zoom(-200)
		T.check(camera.scale == editor.mincamerascale, "zoom out past the limit: %s", camera.scale)

		love.mouse.getPosition = getpos
		camera.scale = 1
	end,
})


-- ctrl+wheel zoom while play testing in the editor (edit toggle off) is
-- about the player: the player isn't moved, so doesn't end up in a
-- platform and fall through it
T.job("zoom while play testing leaves the player be", {
	frames = 90,
	setup = function(job)
		editmap()
		editing = false
		love.mouse.setPosition(20, 20)
	end,
	each = function(job)
		if job.frame == 60 then
			-- on the ground by now
			job.x, job.y = player.x, player.y
			for _, n in ipairs({ 3, -5, 4, -2 }) do
				editor:zoom(n)
				if player.x ~= job.x or player.y ~= job.y then
					T.fail("zooming moved the player from %d,%d to %d,%d", job.x, job.y, player.x, player.y)
					break
				end
			end
		end
	end,
	finish = function(job)
		T.check(math.abs(player.y - job.y) < 1, "the player went from y %d to %d after zooming", job.y, player.y)
		editing = true
		camera.scale = 1
	end,
})


-- P pauses what moves while editing, not play testing: a moving platform
-- stands still while editing paused, moves while play testing, and stops
-- again back in the editor, still paused
T.job("pause is for editing", {
	frames = 60,
	setup = function(job)
		editmap()
		platforms:add({ x = 0, y = -300, w = 100, h = 20, movex = true, movespeed = 100, movedist = 200 })
		job.p = world.entities.platform[#world.entities.platform]
		editor:keypressed(editor.binds.pause)
		T.check(editor.paused, "P didn't pause")
	end,
	each = function(job)
		local p = job.p
		if job.frame == 10 then job.x = p.x end
		if job.frame == 20 then
			T.check(p.x == job.x, "paused while editing, it moved from %d to %d", job.x, p.x)
			editor:keypressed(editor.binds.edittoggle)
			job.x = p.x
		end
		if job.frame == 40 then
			T.check(p.x ~= job.x, "play testing, it stood still at %d", p.x)
			editor:keypressed(editor.binds.edittoggle)
		end
		if job.frame == 45 then job.x = p.x end
	end,
	finish = function(job)
		T.check(editing and editor.paused, "back in the editor: editing %s, paused %s", tostring(editing), tostring(editor.paused))
		T.check(job.p.x == job.x, "back in the editor, it moved from %d to %d", job.x, job.p.x)
		editor.paused = false
	end,
})


-- back to editing mid slide, the player is idle, standing where it slid
T.job("back to editing, the player is idle", {
	frames = 30,
	setup = function(job)
		editmap()
		editor:keypressed(editor.binds.edittoggle)
	end,
	each = function(job)
		if job.frame ~= 20 then return end
		player.state, player.texture = "slide", player.sprite.slide[1]
		player.w, player.h = player.texture:getWidth(), player.texture:getHeight()
		player.sliding, player.carried, player.xvel, player.angle = true, true, 300, 0.3
		job.feet = player.y + player.h
		editor:keypressed(editor.binds.edittoggle)
	end,
	finish = function(job)
		local idle = player.sprite.idle[1]
		T.check(editing, "still play testing")
		T.check(player.state == "idle" and player.texture == idle, "the player's state is %s", player.state)
		T.check(player.w == idle:getWidth() and player.h == idle:getHeight(), "its box is %dx%d", player.w, player.h)
		T.check(not player.sliding and player.xvel == 0 and player.angle == 0, "it is still sliding")
		T.check(math.abs(player.y + player.h - job.feet) < 0.01, "its feet moved from %d to %d", job.feet, player.y + player.h)
	end,
})


-- the camera keeps up with W A S D the same at any frame rate, and closely
-- (world:followrate): how far it trails the player after moving right a
-- while, at 60 and 165 fps
local trail = {}
for _, rate in ipairs({ 60, 165 }) do
	T.job("the camera trails W A S D the same at " .. rate .. " fps", {
		seconds = 0.5,
		dt = function() return 1 / rate end,
		setup = function()
			editmap()
			T.hold(editor.binds.right)
		end,
		finish = function()
			T.releaseall()
			trail[rate] = player.x + player.w / 2 - camera.x
			T.check(trail[rate] < 120, "at %d fps the camera trails %.0f px", rate, trail[rate])
			if trail[60] and trail[165] then
				T.check(math.abs(trail[60] - trail[165]) < 10, "the camera trails %.0f px at 60 fps, %.0f at 165",
					trail[60], trail[165])
			end
		end,
	})
end
