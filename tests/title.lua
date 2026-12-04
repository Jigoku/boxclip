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
		press("down"); press("down")
		press("return")
		T.check(title.activemenu == title.optionsmenu, "enter on Game Options did not open options")
		T.check(selected() == "Keyboard/Input", "options opens on %s", tostring(selected()))
		press("down")
		press("return")
		T.check(title.activemenu == title.soundmenu, "enter on Sound did not open sound")
		T.check(selected() == "Back", "disabled rows are skipped: %s", tostring(selected()))
		press("escape")
		T.check(title.activemenu == title.optionsmenu, "escape did not go back to options")
		T.check(selected() == "Sound", "back restores the row: %s", tostring(selected()))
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
		local y = math.floor((h - panel_h) / 2) + 118 + 2 * 60 + 26 -- row 3
		title:mousemoved(x, y)
		if job.frame == 10 then
			T.check(selected() == "Game Options", "hover did not select row 3: %s", tostring(selected()))
			title:mousepressed(x, y, 1)
			T.check(title.activemenu == title.optionsmenu, "click on Game Options did not open options")
		end
	end,
})
