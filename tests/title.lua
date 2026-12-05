--[[
 * Copyright (C) 2015 - 2026 Ricky K. Thomson
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 * u should have received a copy of the GNU General Public License
 * along with this program. If not, see <http://www.gnu.org/licenses/>.
 --]]

--[[
	title: title screen navigation through its input handlers
	(keyboard, mouse, wheel), checked by which menu and row are active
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
		T.check(selected() == "Back", "disabled rows are skipped: %s", tostring(selected()))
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
		local w, h = love.graphics.getDimensions()
		local panel_w = math.min(560, math.max(360, w * 0.46))
		local panel_h = math.min(h - 96, math.max(420, h * 0.72))
		local x = math.floor((w - panel_w) / 2) + panel_w / 2
		local y = math.floor((h - panel_h) / 2) + 118 + 3 * 60 + 26 -- row 4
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

		local text = love.filesystem.read(sound.settings)
		T.check(text and text:find("volume=100"), "not saved: %s", tostring(text))
		sound.volume = 0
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
		love.filesystem.remove(sound.settings)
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

-- the background moves the same small step every frame, also when an
-- axis wraps (the pattern repeats every tile, so compare modulo a tile)
-- the drawn offset; older code kept one value for both axes
local function bgoffset()
	if title.bgx then return title.bgx, title.bgy end
	return title.bgscroll, title.bgscroll * 0.65
end

T.job("background scrolls smoothly", {
	frames = 2,
	setup = function()
		start()
		local bw, bh = title.bg:getDimensions()
		local dt = 1 / 60
		local px, py = bgoffset()
		local worst = 0
		for _ = 1, 600 do -- 10 seconds, several wraps of each axis
			title:update(dt)
			local x, y = bgoffset()
			local dx = (x - px) % bw
			local dy = (y - py) % bh
			worst = math.max(worst,
				math.abs(dx - title.bgscrollspeed * dt),
				math.abs(dy - title.bgscrollspeed * 0.65 * dt))
			px, py = x, y
		end
		T.check(worst < 0.001, "background jumped %.2fpx in one frame", worst)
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
