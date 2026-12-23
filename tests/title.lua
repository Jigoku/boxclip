-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

--[[
	title: title screen navigation through its input handlers
	(keyboard, mouse, wheel), checked by which menu and row are active

	covers: title navigation (keys, mouse, wheel, gamepad), graphics options, `game.cfg` settings, icons
	run for: src/menus/title.lua src/menus/about.lua src/menus/titlestands.lua src/menus/transitions.lua src/menus/splash/init.lua src/menus/init.lua src/data/credits.lua src/joystick.lua src/config.lua src/binds.lua src/game/init.lua | graphics options, saving the volume
--]]

-- label of the selected row, whichever way the title stores it
local function selected()
	local index = title.menu and title.menu.selected or title.menuitem
	local item = title.activemenu[index]
	return item and item[1]
end

local function start()
	title.splash = false
	title:init()
	title.pointer.x, title.pointer.y = -1, -1
	-- skip the fade in; input is ignored while a transition runs
	transitions.active, transitions.state_fadein, transitions.fade = false, false, 0
end

-- screen position of the centre of row i of the menu
local function rowpos(i)
	title:layout()
	local x, y, w, h = title.menu:rowbounds(i)
	return x + w / 2, y + h / 2
end

local function press(key)
	title:keypressed(key)
	title.key_delay_timer = 0
end

T.job("keyboard navigation", {
	frames = 30,
	setup = function()
		start()
		T.check(selected() == "Play Map", "first row is %s", tostring(selected()))
		press("down")
		T.check(selected() == "Edit Map", "down: %s", tostring(selected()))
		press("up"); press("up")
		T.check(selected() == "Quit", "up wraps to the last row: %s", tostring(selected()))
		press("down")
		T.check(selected() == "Play Map", "down wraps to the first row: %s", tostring(selected()))
	end,
})

T.job("open and back", {
	frames = 30,
	setup = function()
		start()
		press("down"); press("down"); press("down")
		press("return")
		T.check(title.activemenu == title.optionsmenu, "enter on Game Options did not open options")
		T.check(selected() == "Keyboard/Input", "options opens on %s", tostring(selected()))
		press("down"); press("down")
		press("return")
		T.check(title.activemenu == title.graphicsmenu, "enter on Graphics did not open graphics")
		T.check(selected() == "VSync", "graphics opens on %s", tostring(selected()))
		press("escape")
		T.check(title.activemenu == title.optionsmenu, "escape did not go back to options")
		T.check(selected() == "Graphics", "back restores the row: %s", tostring(selected()))
		press("escape")
		T.check(title.activemenu == title.mainmenu, "escape did not go back to the main menu")
		T.check(selected() == "Game Options", "back restores the main menu row: %s", tostring(selected()))
	end,
})

-- the map list is longer than the panel: the wheel scrolls it
T.job("map list scrolls", {
	frames = 60,
	setup = function(job)
		start()
		title:open(title:listmaps(0))
		job.count = #title.activemenu
	end,
	each = function(job)
		if job.frame == 5 then title:wheelmoved(0, -3) end
		if job.frame == 60 then
			local scroll = title.menu and title.menu.scroll or title.scroll
			T.check(job.count > 8, "expected a long map list, got %d rows", job.count)
			T.check(scroll > 0, "wheel did not scroll the map list (scroll=%s)", tostring(scroll))
		end
	end,
})

-- the pointer selects the row under it; a click activates it
T.job("pointer hover and click", {
	frames = 30,
	setup = function()
		start()
	end,
	each = function(job)
		-- the middle of row 4, where the menu lays it out
		title:layout()
		local rx, ry, rw, rh = title.menu:rowbounds(4)
		local x, y = rx + rw / 2, ry + rh / 2
		title:mousemoved(x, y)
		if job.frame == 10 then
			T.check(selected() == "Game Options", "hover did not select row 4: %s", tostring(selected()))
			title:mousepressed(x, y, 1)
			T.check(title.activemenu == title.optionsmenu, "click on Game Options did not open options")
		end
	end,
})

-- Options > Sound: the volume slider by keys and pointer, saved and loaded;
-- the mute key. The real volume stays 0 so tests are silent
T.job("sound volume", {
	frames = 30,
	setup = function(job)
		local setvolume = love.audio.setVolume
		local volume
		love.audio.setVolume = function(v) volume = v end

		start()
		sound.enabled = true
		sound:setvolume(80)
		title:open(title.optionsmenu)
		title:open(title.soundmenu)
		T.check(selected() == "Volume", "sound opens on %s", tostring(selected()))

		press("right")
		T.check(sound.volume == 85 and volume == 0.85, "right: volume %s, set %s", sound.volume, tostring(volume))
		press("left"); press("left")
		T.check(sound.volume == 75, "left: volume %s", sound.volume)
		for _ = 1, 30 do press("right") end
		T.check(sound.volume == 100, "volume stops at 100: %s", sound.volume)

		local text = love.filesystem.read(config.file)
		T.check(text and text:find("volume=100"), "not saved: %s", tostring(text))
		sound.volume = 0
		config:load()
		sound:load()
		T.check(sound.volume == 100, "not loaded: %s", sound.volume)

		-- a click at the left end of the track sets 0
		title:layout()
		local x, y, w, h = title.menu:rowbounds(title.menu.selected)
		local tx, ty = ui.list.slidertrack(x, y, w, h)
		title:mousepressed(tx - 5, ty, 1)
		T.check(title.dragging and sound.volume == 0, "click: volume %s", sound.volume)

		love.keypressed(binds.mute)
		T.check(volume == 0 and not sound.enabled, "mute key: set %s", tostring(volume))
		love.keypressed(binds.mute)
		sound:setvolume(80)
		T.check(volume == 0.8, "unmuted: set %s", tostring(volume))

		title.dragging = nil
		love.audio.setVolume = setvolume
		love.audio.setVolume(0)
		config:set("volume", nil)
	end,
})

-- Options > Graphics: VSync steps through off, on and adaptive, FPS Limit
-- through game:fpschoices() (with vsync off; with it on, it shows Vsync and
-- stays put), Fullscreen toggles (as F5 does); all kept in game.cfg and read back. The window
-- calls are stubbed, so the test window doesn't change
T.job("graphics options", {
	frames = 2,
	setup = function()
		local w = love.window
		local setvsync, getvsync, setfull, getfull = w.setVSync, w.getVSync, w.setFullscreen, w.getFullscreen
		local getmode = w.getMode
		local vsync, full = 0, false
		-- a 165 Hz display, a rate not among game.fpslimits
		w.getMode = function() return 1024, 768, { refreshrate = 165 } end
		w.setVSync = function(v) vsync = v end
		w.getVSync = function() return vsync end
		w.setFullscreen = function(on) full = on return true end
		w.getFullscreen = function() return full end

		start()
		title:open(title.optionsmenu)
		title:open(title.graphicsmenu)
		T.check(selected() == "VSync", "graphics opens on %s", tostring(selected()))
		local row = title.activemenu[title.menu.selected]
		T.check(row.choice.get() == "Off", "vsync shown as %s", tostring(row.choice.get()))
		press("right")
		T.check(vsync == 1 and row.choice.get() == "On", "right: vsync %s", vsync)
		press("right")
		T.check(vsync == -1 and row.choice.get() == "Adaptive", "right: vsync %s", vsync)
		press("right")
		T.check(vsync == 0, "right wraps to off: vsync %s", vsync)
		press("left")
		T.check(vsync == -1 and config:get("vsync") == "-1", "left: vsync %s, saved %s",
			vsync, tostring(config:get("vsync")))

		-- with vsync on, the limit is vsync's and doesn't step
		press("down")
		T.check(selected() == "FPS Limit" and game.fpslimit == 0, "down: %s, limit %s",
			tostring(selected()), game.fpslimit)
		row = title.activemenu[title.menu.selected]
		T.check(row.choice.get() == "Vsync", "limit with vsync shown as %s", tostring(row.choice.get()))
		press("right")
		T.check(game.fpslimit == 0, "right with vsync: limit %s", game.fpslimit)

		-- with it off: off, then each in game:fpschoices(), the display's
		-- rate among them; saved only when set
		vsync = 0
		T.check(row.choice.get() == "Off", "limit shown as %s", tostring(row.choice.get()))
		local choices = ""
		for _, n in ipairs(game:fpschoices()) do choices = choices .. (choices == "" and "" or " ") .. n end
		T.check(choices == "0 30 60 120 144 165 240", "choices %s", choices)
		press("right")
		T.check(game.fpslimit == 30 and config:get("fpslimit") == "30", "right: limit %s, saved %s",
			game.fpslimit, tostring(config:get("fpslimit")))
		press("left")
		T.check(game.fpslimit == 0 and config:get("fpslimit") == nil, "left: limit %s, saved %s",
			game.fpslimit, tostring(config:get("fpslimit")))
		press("left")
		T.check(game.fpslimit == 240, "left wraps to the last: limit %s", game.fpslimit)

		press("left")
		T.check(game.fpslimit == 165, "left: limit %s", game.fpslimit)

		-- a frame waits out the rest of its time under the limit
		local sleep, gettime = love.timer.sleep, love.timer.getTime
		local now, slept = 10, 0
		love.timer.getTime = function() return now end
		love.timer.sleep = function(s) slept = s now = now + s end
		game:setfpslimit(50)
		game:limitframe()
		now = now + 0.005
		game:limitframe()
		T.check(math.abs(slept - 0.015) < 1e-9, "a frame 5ms in slept %s", slept)
		now, slept = now + 1, 0
		game:limitframe()
		T.check(slept == 0, "a late frame slept %s", slept)
		-- with vsync on, frames don't wait on the limit
		vsync = 1
		game:limitframe()
		now = now + 0.005
		game:limitframe()
		T.check(slept == 0, "a frame with vsync slept %s", slept)
		vsync = 0
		love.timer.sleep, love.timer.getTime = sleep, gettime
		game:setfpslimit(0)

		press("down")
		T.check(selected() == "Fullscreen", "down: %s", tostring(selected()))
		press("return")
		T.check(full and config:get("fullscreen") == "true", "enter: fullscreen %s, saved %s",
			tostring(full), tostring(config:get("fullscreen")))
		love.keypressed(binds.fullscreen)
		T.check(not full and config:get("fullscreen") == "false", "F5: fullscreen %s, saved %s",
			tostring(full), tostring(config:get("fullscreen")))

		-- read back from game.cfg
		config:set("vsync", 1)
		config:set("fullscreen", true)
		config:set("fpslimit", 60)
		vsync, full = 0, false
		config:load()
		game:loaddisplay()
		T.check(vsync == 1 and full and game.fpslimit == 60, "loaded: vsync %s, fullscreen %s, limit %s",
			vsync, tostring(full), game.fpslimit)

		game:setfpslimit(0, true)
		config:set("vsync", nil)
		config:set("fullscreen", nil)
		w.setVSync, w.getVSync, w.setFullscreen, w.getFullscreen = setvsync, getvsync, setfull, getfull
		w.getMode = getmode
	end,
})

-- a pointer resting on a row must not undo keyboard moves; moving the
-- mouse gives it control again. The drawn cursor hides while keys are used
T.job("pointer rests, keys win", {
	frames = 40,
	setup = function()
		start()
		title:mousemoved(rowpos(1))
		T.check(title.pointer.active, "mouse move did not activate the pointer")
	end,
	each = function(job)
		if job.frame == 5 then
			T.check(selected() == "Play Map", "pointer on row 1: %s", tostring(selected()))
			press("down")
			T.check(not title.pointer.active, "a key did not deactivate the pointer")
		elseif job.frame == 20 then
			T.check(selected() == "Edit Map", "resting pointer took the selection back: %s", tostring(selected()))
			title:mousemoved(rowpos(4))
		elseif job.frame == 25 then
			T.check(selected() == "Game Options", "moved pointer did not select row 4: %s", tostring(selected()))
		end
	end,
})

-- a held key repeats at title.key_delay, not every frame
T.job("held key repeat", {
	frames = 2,
	setup = function()
		start()
		title:open(title:listmaps(0))
		local isdown, move = love.keyboard.isDown, title.move
		local moves = 0
		title.move = function(self, dir) moves = moves + 1; return move(self, dir) end
		love.keyboard.isDown = function(...)
			for _, k in ipairs({...}) do if k == "down" then return true end end
			return false
		end

		title:keypressed("down")
		for _ = 1, 60 do title:update(1 / 60) end -- held for a second

		love.keyboard.isDown, title.move = isdown, move
		-- 1 press, then repeats at 0.38s and every 0.15s after: 6
		T.check(moves >= 4 and moves <= 7, "held for 1s: %d moves", moves)
	end,
})

-- the background, the sunny theme's mountains, scrolls on: each layer
-- moves the same small step every frame, the near ones more
T.job("background scrolls smoothly", {
	frames = 2,
	setup = function()
		start()
		T.check(world.background == "mountains" and world:themename() == "sunny" and #world.parallax.layers > 0,
			"background %s, theme %s, %d layers", tostring(world.background), tostring(world:themename()),
			#world.parallax.layers)
		local dt = 1 / 60
		local function offsets()
			local t = {}
			for i, q in ipairs(world.parallax.quads) do t[i] = (q:getViewport()) end
			return t
		end
		title:update(dt)
		local before, first = offsets(), nil
		local worst = 0
		for _ = 1, 600 do -- 10 seconds
			title:update(dt)
			local now = offsets()
			for i = 1, #now do
				local step = now[i] - before[i]
				first = first or {}
				first[i] = first[i] or step
				worst = math.max(worst, math.abs(step - first[i]))
				T.check(step > 0, "layer %d didn't move on: %s", i, step)
			end
			before = now
		end
		T.check(worst < 0.001, "background jumped %.3fpx in one frame", worst)
		T.check(first[1] > first[#first - 1], "the near layer moves no faster than the far ones")
	end,
})


-- maps from the save directory are tagged "saved" in the map lists
T.job("saved maps tagged", {
	frames = 2,
	setup = function()
		love.filesystem.createDirectory("maps")
		love.filesystem.write("maps/zz_saved.lua", love.filesystem.read("maps/tutorial.lua"))
		for _, mode in ipairs({ 0, 1 }) do
			local tags = {}
			for _, item in ipairs(title:listmaps(mode)) do
				if item[1] then tags[item[1]] = item.tag or false end
			end
			T.check(tags["zz_saved.lua"] == "saved", "mode %d: saved map tag %s", mode, tostring(tags["zz_saved.lua"]))
			T.check(tags["tutorial.lua"] == false, "mode %d: built-in map tag %s", mode, tostring(tags["tutorial.lua"]))
		end
		love.filesystem.remove("maps/zz_saved.lua")
	end,
})


-- "New Map" opens the editor on a new, unsaved map
T.job("new map", {
	seconds = 3,
	setup = function()
		start()
		for _, item in ipairs(title.activemenu) do
			if item[1] == "New Map" then item.select() end
		end
		T.check(transitions.active, "New Map did not start the fade to the editor")
	end,
	each = function(job)
		if mode == "editing" then
			T.check(world.map == mapio.newmap, "editing %s, want a new map", world.map)
			T.check(#world.entities.platform == 1, "%d platforms on the new map", #world.entities.platform)
			job.seconds = nil
			job.frames = job.frame
		end
	end,
	finish = function()
		T.check(mode == "editing", "still in %s after New Map", mode)
	end,
})


-- a stand-in gamepad: what joystick.lua asks of one
local function pad(guid, name)
	local p = { downs = {} }
	function p:getGUID() return guid end
	function p:getName() return name end
	function p:isGamepad() return true end
	function p:isGamepadDown(b) return self.downs[b] or false end
	function p:getGamepadAxis() return 0 end
	function p:setVibration() return true end
	return p
end

-- the joystick settings read again, without the pads really plugged in
local function reload()
	config:load()
	joystick:load()
	joystick.pads, joystick.active = {}, false
end

-- choosing the gamepad in use: the first plugged in, unless another was
-- chosen; stepped through in Options > Input (and none), kept, and
-- moved on when the one in use is unplugged; only it drives the menus
T.job("joystick selection", {
	frames = 2,
	setup = function()
		config:set("gamepad", nil)
		reload()
		local a, b = pad("aaa", "Pad A"), pad("bbb", "Pad B")
		love.joystickadded(a)
		love.joystickadded(b)
		T.check(joystick.active == a, "the first plugged in isn't used: %s", joystick:getName())

		start()
		title:open(title.inputmenu)
		title.menu.selected = 1
		local function shown() return title.inputmenu[1].choice.get() end
		T.check(selected() == "Joystick" and shown() == "Pad A", "input menu shows %s: %s", tostring(selected()), shown())
		press("right")
		T.check(joystick.active == b and shown() == "Pad B", "right: %s", shown())
		press("return")
		T.check(joystick.active == false and shown() == "none", "Enter past the last: %s", shown())
		press("left")
		T.check(joystick.active == b, "left from none: %s", joystick:getName())

		-- a click on the chooser's left arrow steps back, its right on
		title:layout()
		local bx, by, bw = ui.list.choicebox(title.menu:rowbounds(1))
		title:mousepressed(bx + 8, by, 1)
		T.check(joystick.active == a, "a click on the left arrow: %s", joystick:getName())
		title:mousepressed(bx + bw - 8, by, 1)
		T.check(joystick.active == b, "a click on the right arrow: %s", joystick:getName())

		-- only the pad in use drives the menus
		title:open(title.mainmenu)
		local row = title.menu.selected
		love.gamepadpressed(a, "dpdown")
		T.check(title.menu.selected == row, "a pad not in use moved the menu")
		love.gamepadpressed(b, "dpdown")
		T.check(title.menu.selected ~= row, "the pad in use didn't move the menu")

		-- the choice is kept: Pad B is used once plugged in, even after A
		reload()
		T.check(joystick.chosen == "bbb", "kept choice: %s", tostring(joystick.chosen))
		love.joystickadded(a)
		T.check(joystick.active == a, "with B not plugged in, A isn't used")
		love.joystickadded(b)
		T.check(joystick.active == b, "the chosen pad didn't take over when plugged in")

		-- unplugged, the next connected one takes over
		love.joystickremoved(b)
		T.check(joystick.active == a, "after unplugging B: %s", joystick:getName())
		love.joystickremoved(a)
		T.check(joystick.active == false and joystick:getName() == "disconnected",
			"none left: %s", joystick:getName())
		T.check(title.inputmenu[1].disabled, "the input row can be chosen with no pads")

		-- none chosen stays none
		love.joystickadded(a)
		joystick:cycle(1)
		T.check(joystick.chosen == "none" and not joystick.active, "none wasn't chosen: %s", tostring(joystick.chosen))
		reload()
		love.joystickadded(a)
		T.check(not joystick.active, "a pad was used with none chosen")

		config:set("gamepad", nil)
		joystick:load()
		title:joystickchanged()
	end,
})

-- the settings file: volume and gamepad kept together, saving one keeps
-- the other; the older sound.txt and joystick.txt are moved into it once
T.job("settings in game.cfg", {
	frames = 2,
	setup = function()
		local fs = love.filesystem
		local volume, chosen = sound.volume, joystick.chosen

		fs.remove(config.file)
		config:load()
		sound.volume = 42
		sound:save()
		joystick.chosen = "abc"
		joystick:save()
		sound:setvolume(43)
		sound:save()
		local text = fs.read(config.file)
		T.check(text == "gamepad=abc\nvolume=43\n", "game.cfg: %q", tostring(text))

		-- read back, skipping what isn't a setting
		fs.write(config.file, "# a comment\n\nvolume = 7\r\ngamepad=xyz\nnonsense\n")
		config:load()
		sound:load()
		joystick:load()
		T.check(sound.volume == 7 and joystick.chosen == "xyz", "read: volume %s, gamepad %s",
			sound.volume, tostring(joystick.chosen))

		-- the older files, moved in and removed
		fs.remove(config.file)
		fs.write("sound.txt", "volume=55\n")
		fs.write("joystick.txt", "device=def\n")
		config:load()
		T.check(config:get("volume") == "55" and config:get("gamepad") == "def", "moved: volume %s, gamepad %s",
			tostring(config:get("volume")), tostring(config:get("gamepad")))
		T.check(fs.read(config.file) == "gamepad=def\nvolume=55\n", "game.cfg after moving: %q",
			tostring(fs.read(config.file)))
		T.check(not fs.getInfo("sound.txt") and not fs.getInfo("joystick.txt"), "the older files weren't removed")

		-- only one of them
		fs.remove(config.file)
		fs.write("sound.txt", "volume=60\n")
		config:load()
		T.check(fs.read(config.file) == "volume=60\n", "game.cfg from sound.txt alone: %q",
			tostring(fs.read(config.file)))

		fs.remove(config.file)
		config:load()
		sound.volume, joystick.chosen = volume, chosen
		sound:apply()
		joystick:load()
		joystick.pads, joystick.active = {}, false
	end,
})


-- the main menu: the player stands on Play Map, and each other row has
-- something of its own standing there instead (title.stands; Back rows
-- have an arrow)
T.job("main menu stands", {
	frames = 1,
	setup = function()
		start()
		T.check(title.activemenu == title.mainmenu, "not the main menu")
		T.check(title.stands.back and title.stands.back[1], "no stand for Back rows")
		-- and every row of Options and its menus
		local rows = {}
		for _, menu in ipairs({ title.optionsmenu, title.inputmenu, title.soundmenu, title.graphicsmenu }) do
			for _, row in ipairs(menu) do if not row.back then rows[#rows+1] = row end end
		end
		for _, row in ipairs(rows) do
			local stand = row.stand and title.stands[row.stand]
			T.check(stand and stand[1], "%s: nothing stands there (%s)", row[1], tostring(row.stand))
		end
		for i, row in ipairs(title.mainmenu) do
			if i == 1 then
				T.check(not row.stand, "%s: the player should stand there, not %s", row[1], tostring(row.stand))
			else
				local stand = row.stand and title.stands[row.stand]
				T.check(stand and stand[1], "%s: nothing stands there (%s)", row[1], tostring(row.stand))
			end
		end
	end,
})


-- About: the credits, the GitHub mark and a link to the project's page
-- (opened by a click) above the rows, and Back selected at the bottom,
-- its arrow stood on it
T.job("about", {
	frames = 31,
	setup = function()
		start()
		title:open(title.aboutmenu)
		T.check(not title.aboutmenu.subtitle and title.aboutmenu.credits[2]:find("Boxclip development team", 1, true),
			"credits: %s", tostring(title.aboutmenu.credits[2]))
		T.check(selected() == "Back", "selected: %s", tostring(selected()))
	end,
	each = function(job)
		-- once drawn (the link placed) and the cursor grown in
		if job.frame ~= 30 then return end
		local a, w = title.contentarea, title.wellarea
		T.check(a and title.menu.y > a.y + a.h and title.menu.y + title.menu.h <= w.y + w.h + 0.5,
			"Back isn't at the bottom of the well, below the content")
		T.check(title:rowinview(), "nothing stands on Back")
		local link = title.link
		if not T.check(link and link.url == homepage and homepage == "https://github.com/Jigoku/boxclip",
			"link: %s", tostring(link and link.url)) then return end
		local openurl, opened = love.system.openURL, nil
		love.system.openURL = function(url) opened = url end
		title:mousepressed(link.x + link.w / 2, link.y + link.h / 2, 1)
		love.system.openURL = openurl
		T.check(opened == homepage, "a click on the link opened %s", tostring(opened))
		T.check(title.activemenu == title.aboutmenu, "a click on the link left About")
		press("return")
		T.check(title.activemenu == title.mainmenu, "Back didn't return to the main menu")
	end,
})


-- About's credits (data/credits.lua): every section and name in the reel,
-- in a box clear of Back's row and its arrow; still at first, then
-- scrolling by itself; the wheel and held down scroll it by hand, and it
-- waits again after
T.job("about credits", {
	frames = 220,
	setup = function(job)
		start()
		for _, item in ipairs(title.mainmenu) do
			if item[1] == "About" then item.select() end
		end
		T.check(title.activemenu == title.aboutmenu, "About didn't open")
		T.check(title.reelpos == 0 and title.reelidle == 0, "the reel didn't start at the top")
		-- the names and sections the reel shows
		local shown = {}
		for _, l in ipairs(title:reellines(400)) do shown[l.text] = true end
		local sections = 0
		for _, section in ipairs(title.credits) do
			sections = sections + 1
			T.check(shown[section[1]] and #section > 1, "section %s missing or empty", section[1])
			for i = 2, #section do
				T.check(shown[section[i]], "%s missing", tostring(section[i]))
			end
		end
		T.check(sections >= 5, "only %d sections of credits", sections)
		T.check(shown[title.reelend[1]] and shown[title.reelend[2]], "the thanks at the end are missing")
	end,
	each = function(job)
		local f = job.frame
		if f == 30 then
			local box, row = title.reelbox, title.menu
			if not T.check(box, "no credits box on About") then return end
			local a = title.contentarea
			T.check(box.y + box.h <= row.y - 4 and box.y >= a.y, "the box isn't between the link and Back")
			T.check(box.x + box.w <= a.x + a.w - title.playerinset - 44, "the box reaches Back's arrow")
			T.check(title.reelpos == 0, "the reel moved before reelwait: %s", title.reelpos)
		elseif f == 180 then
			-- 2.5 s waited, then about half a second by itself
			T.check(title.reelpos > 5, "the reel didn't scroll by itself: %s", title.reelpos)
			job.pos = title.reelpos
			title:wheelmoved(0, 2)
			T.check(title.reelpos == job.pos - 2 * title.reelwheel, "the wheel didn't scroll it back")
			job.pos = title.reelpos
			T.hold("down")
		elseif f == 200 then
			T.releaseall()
			local moved = title.reelpos - job.pos
			T.check(math.abs(moved - 20 * title.reelhand / 60) < 1, "held down moved it %s", moved)
			job.pos = title.reelpos
		elseif f == 219 then
			T.check(title.reelpos == job.pos, "it went on by itself straight after a hand scroll")
			T.check(title.activemenu == title.aboutmenu, "held down left About")
		end
	end,
})


-- picking a map to play: a door fades in on its row, the player runs left
-- into it, and only then does the game start; the menu ignores input meanwhile
T.job("play a map through a door", {
	seconds = 5,
	setup = function(job)
		start()
		title:open(title:listmaps(0))
		job.map = selected()
		press("return")
		T.check(title.entering and title.entering.map == job.map, "picking %s didn't start entering", job.map)
		job.runs = 0
	end,
	each = function(job)
		local e = title.entering
		if mode == "title" and e then
			if e.run > (job.lastrun or 0) then job.runs = job.runs + 1 end
			job.lastrun = e.run
			if not e.started and transitions.active then job.early = true end
			if job.frame == 2 then
				press("down")
				T.check(title.activemenu[title.menu.selected][1] == job.map, "the selection moved while entering")
			end
		end
		if mode == "game" then job.seconds = nil; job.frames = job.frame end
	end,
	finish = function(job)
		T.check(not job.early, "the game started before the player reached the door")
		T.check(job.runs > 10, "the player didn't run to the door (%d frames)", job.runs)
		T.check(job.lastrun and job.lastrun > 200, "the player stopped short of the door: ran %s px", tostring(job.lastrun))
		T.check(mode == "game" and world.map == job.map, "the game didn't start %s: mode %s, map %s", job.map, mode, tostring(world.map))
	end,
})


-- a scroll bar while the rows overflow (the map list), none while they
-- fit; a click on it scrolls there
T.job("scroll bar", {
	frames = 30,
	setup = function()
		start()
		title:layout()
		T.check(not title.menu:scrollbar(), "the main menu has a scroll bar")
		title:open(title:listmaps(0))
		title:layout()
		local x, y, w, h = title.menu:scrollbar()
		if not T.check(x, "the map list (%d rows) has no scroll bar", #title.activemenu) then return end
		title:mousepressed(x + w / 2, y + h - 1, 1)
		title.scrolling = nil
		T.check(title.menu.scroll_target == title.menu:maxscroll(), "a click at its bottom scrolled to %d of %d",
			title.menu.scroll_target, title.menu:maxscroll())
		title:mousepressed(x + w / 2, y + 1, 1)
		title.scrolling = nil
		T.check(title.menu.scroll_target == 0, "a click at its top scrolled to %d", title.menu.scroll_target)
	end,
})


-- while a map is entered the list can't scroll, and its row is brought
-- into view first; no player on About; a drag ends with its menu; a list
-- too short for its scroll bar's thumb ignores clicks on it
T.job("title review fixes", {
	frames = 10,
	setup = function()
		start()
		title:open(title:listmaps(0))
		title:layout()
		local list = title.menu
		-- the selected (first) row scrolled away, then picked
		list.scroll_target, list.scroll = list:maxscroll(), list:maxscroll()
		title:enter(list.items[1][1])
		T.check(list.scroll_target == 0, "picking a row scrolled out of view left it there: %d", list.scroll_target)
		title:wheelmoved(0, -3)
		T.check(list.scroll_target == 0, "the wheel scrolled while entering: %d", list.scroll_target)
		title.entering = nil

		title.scrolling = true
		title:back()
		T.check(not title.scrolling, "a scroll bar drag outlived its menu")

		title:open(title.aboutmenu)
		title:layout()
		list.cursor_h, list.cursor_y = list.row, list.y
		T.check(title:rowinview(), "nothing would stand on About's Back row")
		title:back()

		local short = ui.list.new()
		short:setitems({ {"a"}, {"b"}, {"c"} })
		short:geometry(0, 0, 100, 20, 46, 4)
		short:scrollbarto(10)
		T.check(short.scroll_target == short.scroll_target and short.scroll_target == 0,
			"a click on a too-short scroll bar scrolled to %s", tostring(short.scroll_target))
	end,
})

-- the "made with LÖVE" intro: any key, click or gamepad button skips it,
-- and it ends on its own after 6 s; either way once, fading the title in
T.job("intro splash", {
	frames = 10,
	setup = function()
		local function ended(how)
			T.check(not title.splash, "%s: the intro still shows", how)
			T.check(transitions.state_fadein, "%s: the title doesn't fade in", how)
			transitions.active, transitions.state_fadein, transitions.fade = false, false, 0
		end

		title:startsplash()
		title:keypressed("a")
		ended("a letter key")

		title:startsplash()
		title:mousepressed(10, 10, 1)
		ended("a click")

		title:startsplash()
		title:gamepadpressed("x")
		ended("a gamepad button")

		title:startsplash()
		local done = 0
		title.intro.onDone = function() done = done + 1 title:endsplash() end
		title:update(5.9)
		T.check(title.splash, "the intro ended before 6 s")
		title:update(0.2)
		ended("6 s")
		title.intro:update(1)
		title.intro:skip()
		T.check(done == 1, "onDone ran %d times, want once", done)
	end,
})
