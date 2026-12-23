-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

--[[
	editor_undo: undo and redo in the editor

	Each job starts from New Map (T.editor.editmap) and puts what it
	tests there (see tests/common.lua)

	covers: undo and redo
	run for: src/editor/undo.lua src/input.lua src/mapio.lua | undo hooks, `mapio:maptext`
--]]

local E = T.editor
local editmap, choose, hover = E.editmap, E.choose, E.hover


-- Ctrl+Z, Ctrl+Shift+Z: through the game's input handlers (T.mouse), each
-- change a step; undone and redone in order, keeping the camera and the
-- player; a new change drops what was undone; no step for a click that
-- changes nothing, even with things moving while the button is down
T.job("undo and redo", {
	frames = 90,
	setup = function(job)
		editmap()
		editor.paused = false
		T.check(#editor.undos == 0 and #editor.redos == 0, "steps left from before the map loaded")
		local crates, plats = world.entities.crate, world.entities.platform
		job.crates, job.plats = #crates, #plats

		-- place a crate (it stays put) at the top of the view
		choose("crate")
		local sx, sy = love.graphics.getWidth() / 2, 60
		T.mouse.moved(sx, sy, 0, 0)
		editor:selection()
		T.mouse.pressed(sx, sy, 1)
		T.mouse.released(sx, sy, 1)
		T.check(#world.entities.crate == job.crates + 1, "the click didn't place a crate")

		-- remove a platform
		local p = world.entities.platform[1]
		T.check(hover(p), "could not point at a platform")
		love.keypressed(editor.binds.delete)
		T.check(#world.entities.platform == job.plats - 1, "Delete didn't remove the platform")
		T.check(#editor.undos == 2, "%d steps, not 2", #editor.undos)

		-- back, twice, the camera and player where they were
		local cx, cy, px, py = camera.x, camera.y, player.x, player.y
		T.hold("lctrl")
		love.keypressed(editor.binds.undo)
		T.check(#world.entities.platform == job.plats and #world.entities.crate == job.crates + 1,
			"the first undo: %d platforms, %d crates", #world.entities.platform, #world.entities.crate)
		love.keypressed(editor.binds.undo)
		T.check(#world.entities.crate == job.crates, "the second undo left %d crates", #world.entities.crate)
		T.check(camera.x == cx and camera.y == cy and player.x == px and player.y == py, "undo moved the camera or player")
		love.keypressed(editor.binds.undo)
		T.check(#editor.undos == 0 and #editor.redos == 2, "%d back, %d forward", #editor.undos, #editor.redos)

		-- forward, twice
		T.hold("lshift")
		love.keypressed(editor.binds.undo)
		love.keypressed(editor.binds.undo)
		T.check(#world.entities.crate == job.crates + 1 and #world.entities.platform == job.plats - 1,
			"redo: %d crates, %d platforms", #world.entities.crate, #world.entities.platform)
		T.releaseall()

		-- undo, then a new change: nothing to redo
		T.hold("lctrl")
		love.keypressed(editor.binds.undo)
		T.releaseall()
		T.mouse.pressed(sx, sy, 1)
		T.mouse.released(sx, sy, 1)
		T.check(#editor.redos == 0, "%d steps forward after a new change", #editor.redos)
		job.steps = #editor.undos

		-- a right click on nothing, held while the map moves
		local nx, ny
		for y = 120, love.graphics.getHeight() - 120, 40 do
			for x = 40, love.graphics.getWidth() - 40, 40 do
				if not nx then
					T.mouse.moved(x, y, 0, 0)
					editor:selection()
					if not editor.is_selected then nx, ny = x, y end
				end
			end
		end
		T.check(nx, "nowhere in view with nothing under the pointer")
		job.nx, job.ny = nx, ny
		T.mouse.pressed(nx, ny, 2)
	end,
	finish = function(job)
		T.mouse.released(job.nx, job.ny, 2)
		T.check(#editor.undos == job.steps, "a click changing nothing made %d steps", #editor.undos - job.steps)
		editor.paused = false
	end,
})


-- undo and redo of a change to the map's music and ambient sound play
-- the step's own
T.job("undo and redo play the step's music", {
	setup = function()
		editmap()
		sound:playbgm(world.mapmusic)
		sound:playambient(world.mapambient)
		local track = sound.musiclist[1]
		editor:beginchange("settings")
		world.mapmusic, world.mapambient = track, 2
		sound:playbgm(track)
		sound:playambient(2)
		editor:endchange()
		T.check(#editor.undos == 1, "%d steps, not 1", #editor.undos)

		editor:undo()
		T.check(world.mapmusic == nil and sound.bgm == nil, "undo left the music %s", tostring(world.mapmusic))
		T.check(world.mapambient == 0 and sound.ambient == nil, "undo left the ambient sound %s", tostring(world.mapambient))
		editor:redo()
		T.check(sound.bgm == sound.music[track], "redo didn't play %s", track)
		T.check(sound.ambient == sound.ambience[2], "redo didn't play ambient sound 2")
		sound:playbgm(nil)
		sound:playambient(0)
	end,
})


-- no undo steps are read while play testing, nor for the wheel's zoom or
-- palette steps; the texture wheel still makes one
T.job("no undo reads for play testing, zoom or the palette", {
	setup = function()
		editmap()
		local reads, maptext = 0, mapio.maptext
		mapio.maptext = function(...) reads = reads + 1; return maptext(...) end
		local scale = camera.scale

		T.mouse.wheel(0, 1)
		T.hold(editor.binds.camera)
		T.mouse.wheel(0, 1)
		T.releaseall()
		T.check(reads == 0, "%d map reads for the palette and zoom", reads)

		editing = false
		love.keypressed(binds.jump)
		T.mouse.pressed(400, 200, 1)
		T.mouse.released(400, 200, 1)
		T.check(reads == 0, "%d map reads while play testing", reads)
		editing = true

		T.hold(editor.binds.texturesel)
		T.mouse.wheel(0, 1)
		T.releaseall()
		T.check(reads == 2, "%d map reads for the texture wheel, not 2", reads)

		mapio.maptext = maptext
		camera.scale = scale
	end,
})


-- a link (K, link mode) is one step: undone, the gate and brute are as
-- they were
T.job("undoing a link", {
	setup = function()
		editmap()
		local g = E.put("gate", -250, -300, 32, 200)
		local b = E.put("brute", 100, -400)
		local steps = #editor.undos
		T.check(hover(g), "could not point at the gate")
		love.keypressed(editor.binds.link)
		T.check(hover(b), "could not point at the brute")
		love.keypressed(editor.binds.link)
		T.check(g.link == 1, "the gate didn't link: %s", tostring(g.link))
		T.check(#editor.undos == steps + 1, "%d steps for a link, not 1", #editor.undos - steps)
		T.hold("lctrl")
		love.keypressed(editor.binds.undo)
		T.releaseall()
		local ug, ub = world.entities.gate[1], nil
		for _, e in ipairs(world.entities.enemy) do
			if e.type == "brute" then ub = e end
		end
		T.check(ug and ug.link == nil and ub and ub.movespeed == 0, "after undo: gate link %s, brute id %s",
			tostring(ug and ug.link), tostring(ub and ub.movespeed))
	end,
})


-- a step that can't be read leaves the map, and both lists, as they were
T.job("a broken step changes nothing", {
	setup = function()
		editmap()
		E.put("coin", 0, -200)
		editor.undos = { "coins:add(0,0)\nthis isn't a map" }
		local before = mapio:maptext()
		local log, errors = console.error, 0
		console.error = function() errors = errors + 1 end
		editor:undo()
		console.error = log
		T.check(errors == 1, "%d errors logged, not 1", errors)
		T.check(mapio:maptext() == before, "the map changed")
		T.check(#editor.undos == 1 and #editor.redos == 0, "%d back, %d forward", #editor.undos, #editor.redos)
		editor:clearundo()
	end,
})
