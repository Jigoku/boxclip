--[[
 * Copyright (C) 2015 - 2022 Ricky K. Thomson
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


 -- https://love2d.org/wiki/love.textinput
 -- https://love2d.org/wiki/love.keyboard.setTextInput
title = {}
title.key_delay_timer = 0
title.key_delay = 0.15
title.key_repeat_delay = 0.38

title.splash = true -- disable this for debugging
title.splash_logo = love.graphics.newImage("data/artsoftware.png")
title.splashDelay = 1.5
title.splashCycle = 1.5
title.splashOpacity = 1

title.opacity = 1
title.opacitystep = 1
title.opacitymin = 0.4
title.opacitymax = 1

title.overlay = {}
title.overlay.opacity = 0
title.overlay.fadespeed = 0.78

-- the mouse pointer; it only selects rows (and is drawn) once the mouse
-- moves, and gives control back to the keyboard / gamepad when they are used
title.pointer = { x = -1, y = -1, active = false }
title.menu = ui.list.new() -- selection, scrolling and cursor of the active menu
title.panel = nil
title.history = {}

title.hints = {
	{ keys = "W S", pad = "D-Pad", action = "Move" },
	{ keys = "Enter", pad = "A", action = "Select" },
	{ keys = "Esc", pad = "B", action = "Back" },
	{ keys = "Click", pad = "Stick", action = "Pointer" },
}

title.mainmenu = {
	label = "Main menu",
	{ "Play Map", hint = "Start a level", select=function() title:open(title:listmaps(0)) end },
	{ "Edit Map", hint = "Open the map editor", select=function() title:open(title:listmaps(1)) end },
	{ "New Map", hint = "Start a map in the editor", select=function()
		world.map = mapio.newmap
		transitions:fadeoutmode("editing")
		sound:play(sound.effects["start"])
	end },
	{ "Game Options", hint = "Input, sound and graphics", select=function() title:open(title.optionsmenu) end },
	{ "About", hint = "Who made it, and where it lives", select=function() title:open(title.aboutmenu) end },
	{ "Quit", hint = "Leave Boxclip", select=function() love.event.quit() end }
}
title.aboutmenu = {
	label = "About",
	-- above the rows: the game and who made it, the GitHub mark and a link
	-- to the project's page
	credits = { "Boxclip v" .. version .. build, "by " .. author },
	content = function(area) title:drawabout(area) end,
	{ "Back", hint = "Return to the title", back = true, select=function() title:back() end },
}
title.github = love.graphics.newImage("data/images/ui/github.png")
title.optionsmenu = {
	label = "Options",
	subtitle = "Tune the engine",
	{ "Keyboard/Input", hint = "Controller status", select=function() title:open(title.inputmenu) end },
	{ "Sound", hint = "Audio settings", select=function() title:open(title.soundmenu) end },
	{ "Graphics", hint = "Display settings", select=function() title:open(title.graphicsmenu) end },
	{ "Back", hint = "Return to the title", back = true, select=function() title:back() end },
}

title.inputmenu = {
	label = "Input",
	subtitle = "Controllers",
	-- the pad in use; Enter or right steps to the next connected, left back
	{ "Joystick", choice = { get = function() return joystick:getName() end },
		select = function() joystick:cycle(1) title:joystickchanged() end,
		step = function(steps) joystick:cycle(steps) title:joystickchanged() return true end },
	{ "Back", hint = "Return to options", back = true, select=function() title:back() end },
}

title.graphicsmenu = {
	label = "Graphics",
	subtitle = "Not wired up yet",
	{ "Unimplemented", hint = "Coming later", disabled = true, select=function() return end },
	{ "Back", hint = "Return to options", back = true, select=function() title:back() end },
}

title.soundmenu = {
	label = "Sound",
	subtitle = "Audio settings",
	{ "Volume", hint = "Left / right, or drag", slider = {
		min = 0, max = 100, step = 5,
		get = function() return sound.volume end,
		set = function(v) sound:setvolume(v) end,
		format = function(v) return v .. "%" end,
	} },
	-- LOVE 11 always plays through the system's default device
	{ "Output: system default", hint = "Choosing a device needs LOVE 12", disabled = true },
	{ "Back", hint = "Return to options", back = true, select=function() title:back() end },
}

-- show the pad in use on the input menu, after it changes
function title:joystickchanged()
	local item = self.inputmenu[1]
	local n = #joystick.pads
	if n == 0 then
		item.hint, item.disabled = "None connected", true
	else
		item.hint = n == 1 and "1 connected" or n .. " connected"
		item.disabled = false
	end
end
title:joystickchanged()

title.activemenu = title.mainmenu -- set the default menu to show
title.menu:setitems(title.activemenu)



function title:init()
	mode = "title"
	-- behind the menu: the sunny theme's mountains, scrolling sideways as
	-- if running through a level, without end (the layers wrap)
	world.colours = {}
	world:settheme("sunny")
	world.parallax.enabled = true
	world:setbackground("mountains")
	self.bgx, self.bgtime = 0, 0 -- how far it has scrolled (world px), seconds
	self.bgscrollspeed = 120

	sound:playambient(0)
	sound:playbgm("sounds/music/raspberry_jam.ogg")
	self.keystr = ""

	--forget maps left through doorways
	world.stack = {}

	cheats = {
		catlife = false,
		jetpack = false,
		magnet = false,
		millionare = false,
	}

	self.history = {}
	self.activemenu = self.mainmenu
	self.menu:setitems(self.mainmenu, 1)
	self.menu.hover = 0
	self.pointer.active = false

	transitions:fadein()
	console:debug("game", "initialized title")
end


function title:open(menu)
	table.insert(self.history, {
		menu = self.activemenu,
		item = self.menu.selected,
		scroll = self.menu.scroll_target,
	})
	self.activemenu = menu
	self.menu:setitems(menu)
end


function title:back()
	local previous = table.remove(self.history)
	if previous then
		self.activemenu = previous.menu
		self.menu.items = previous.menu
		self.menu.selected = previous.item
		self.menu.scroll_target = previous.scroll or 0
		return
	end
	self.activemenu = self.mainmenu
	self.menu.items = self.mainmenu
	self.menu.selected = self.menu:firstenabled()
	self.menu.scroll_target = 0
end


function title:move(dir)
	if self.menu:move(dir) then
		sound:play(sound.effects["blip"])
	end
end


-- change the selected slider row by a number of steps
function title:adjust(steps)
	local item = self.activemenu[self.menu.selected]
	-- an item that steps through choices (the joystick)
	if item and item.step and not item.disabled then
		if item.step(steps) then sound:play(sound.effects["blip"]) end
		return
	end
	if ui.list.adjust(item, steps) then
		sound:play(sound.effects["blip"])
		sound:save()
	end
end


function title:confirm()
	local item = self.activemenu[self.menu.selected]
	if not item or not item.select or item.disabled then return end
	item.select()
	sound:play(sound.effects["blip"])
	self.key_delay_timer = self.key_delay
end


function title:cancel()
	local menu = self.activemenu
	for i = #menu, 1, -1 do
		if menu[i].back then
			self.menu.selected = i
			self:confirm()
			return
		end
	end
	if menu ~= self.mainmenu then
		self:back()
		sound:play(sound.effects["blip"])
		self.key_delay_timer = self.key_delay
	end
end


function title:layout()
	local w, h = love.graphics.getDimensions()
	local panel_w = math.min(680, math.max(420, w * 0.56))
	-- the logo above, the panel centred in the rest
	local top = 28 + logo:height() + 16
	local panel_h = math.min(h - top - 48, math.max(380, h * 0.62))
	self.logoy = 28
	local panel = {
		x = math.floor((w - panel_w) / 2),
		y = math.floor(top + (h - top - panel_h) / 2),
		w = panel_w,
		h = panel_h,
	}

	local header = self:headerheight()
	local footer = 58
	local area = { x = panel.x + 28, y = panel.y + header, w = panel.w - 56, h = panel.h - header - footer }
	self.wellarea = area
	self.contentarea = nil
	if self.activemenu and self.activemenu.content then
		-- the rows at the bottom of the well, the menu's content above them
		local n = #self.activemenu
		local rows = n * 52 + (n - 1) * 8
		self.menu:geometry(area.x, area.y + area.h - rows, area.w, rows, 52, 8)
		self.contentarea = { x = area.x, y = area.y, w = area.w, h = area.h - rows - 8 }
	else
		self.menu:geometry(area.x, area.y, area.w, area.h, 52, 8)
	end

	self.panel = panel
	return panel
end


-- the panel's header: the menu's name, and its subtitle if it has one
-- (the logo above carries the game's name)
title.labelfont = fonts.large
title.subtitlefont = fonts.menu

function title:headerheight()
	local h = 22 + self.labelfont:getHeight()
	if self.activemenu and self.activemenu.subtitle then h = h + 2 + self.subtitlefont:getHeight() end
	return h + 24
end


function title:drawheader(x, y)
	local c = ui.theme.colors
	love.graphics.setFont(self.labelfont)
	ui.shadowprint(self.activemenu.label or name, x + 28, y + 22, c.title)
	if self.activemenu.subtitle then
		love.graphics.setFont(self.subtitlefont)
		ui.shadowprint(self.activemenu.subtitle, x + 29, y + 24 + self.labelfont:getHeight(), c.subtitleworld)
	end
end


-- About's content, centred in area: the game and who made it, the
-- GitHub mark, and the project's page as a link (opened by a click;
-- brighter under the pointer)
function title:drawabout(area)
	local c, f = ui.theme.colors, ui.theme.fonts
	local s = 72
	local text = homepage:gsub("^https://", "")
	local font = fonts.large
	local credits = self.aboutmenu.credits
	local creditsh = font:getHeight() + 4 + fonts.menu:getHeight() + 28
	local h = creditsh + s + 16 + font:getHeight() + 8 + f.body:getHeight()
	local cx = area.x + area.w / 2
	local y = math.floor(area.y + (area.h - h) / 2)

	love.graphics.setFont(font)
	ui.shadowprint(credits[1], area.x, y, c.text, nil, area.w, "center")
	love.graphics.setFont(fonts.menu)
	ui.shadowprint(credits[2], area.x, y + font:getHeight() + 4, c.subtitleworld, nil, area.w, "center")
	y = y + creditsh

	love.graphics.setColor(1, 1, 1, 0.92 * ui.alpha)
	love.graphics.draw(self.github, math.floor(cx - s / 2), y, 0, s / self.github:getWidth(), s / self.github:getHeight())
	y = y + s + 16

	local tw = font:getWidth(text)
	self.link = { x = math.floor(cx - tw / 2), y = y, w = tw, h = font:getHeight(), url = homepage }
	local hovered = self.pointer.active and ui.over(self.link, self.pointer.x, self.pointer.y)
	love.graphics.setFont(font)
	local colour = hovered and c.text or c.value
	ui.shadowprint(text, self.link.x, y, colour)
	ui.color(colour)
	love.graphics.rectangle("fill", self.link.x, y + font:getHeight() + 1, tw, 2)
	y = y + font:getHeight() + 8

	love.graphics.setFont(f.body)
	ui.shadowprint("Source code, issues and releases", area.x, y, c.subtitleworld, nil, area.w, "center")
end


function title:listmaps(mode)
	-- build a dynamic menu for existing maps
	-- 0 = game
	-- 1 = edit
	local maps = mapio:getmaps()
	local menu = {
		label = mode == 0 and "Play" or "Edit",
		subtitle = (mode == 0 and "Choose a map to play" or "Choose a map to edit"),
	}
	for _, map in ipairs(maps) do
		table.insert(menu, {
			map,
			tag = mapio:issaved(map) and "saved" or nil,
			hint = mode == 0 and "Load and play" or "Open in the editor",
			select = function()
				world.map = map
				transitions:fadeoutmode(mode == 0 and "game" or "editing")
				sound:play(sound.effects["start"])
			end
		})
	end
	if #maps == 0 then
		table.insert(menu, {
			"No maps found",
			hint = "Drop a map into the maps folder",
			disabled = true,
			select = function() return end,
		})
	end
	table.insert(menu, {
		"Back",
		hint = "Return to the title",
		back = true,
		select = function() title:back() end,
	})

	return menu
end


function title:keypressed(key)
	self:checkcheatcodes(key)
	self.pointer.active = false

	if self.splash then
		if key == "space" or key == "return" or key == "escape" then
			self.splash = false
			self.splashOpacity = 0
			transitions:fadein()
		end
		return
	end

	if transitions.active or console.active then return end

	if key == "down" or key == "s" then
		self:move(1)
		self.key_delay_timer = self.key_repeat_delay
	elseif key == "up" or key == "w" then
		self:move(-1)
		self.key_delay_timer = self.key_repeat_delay
	elseif key == "left" or key == "a" then
		self:adjust(-1)
		self.key_delay_timer = self.key_repeat_delay
	elseif key == "right" or key == "d" then
		self:adjust(1)
		self.key_delay_timer = self.key_repeat_delay
	elseif key == "return" or key == "kpenter" or key == "space" then
		self:confirm()
	elseif key == "escape" or key == "backspace" then
		self:cancel()
	end
end


function title:gamepadpressed(button)
	self.pointer.active = false
	if self.splash then
		self.splash = false
		self.splashOpacity = 0
		transitions:fadein()
		return
	end
	if transitions.active or console.active then return end

	if button == "dpdown" then
		self:move(1)
		self.key_delay_timer = self.key_repeat_delay
	elseif button == "dpup" then
		self:move(-1)
		self.key_delay_timer = self.key_repeat_delay
	elseif button == "dpleft" then
		self:adjust(-1)
		self.key_delay_timer = self.key_repeat_delay
	elseif button == "dpright" then
		self:adjust(1)
		self.key_delay_timer = self.key_repeat_delay
	elseif button == "a" or button == "start" then
		self:confirm()
	elseif button == "b" then
		self:cancel()
	end
end


function title:mousepressed(x, y, button)
	self.pointer.x, self.pointer.y = x, y
	self.pointer.active = true
	if self.splash then
		self.splash = false
		self.splashOpacity = 0
		transitions:fadein()
		return
	end
	if button ~= 1 or transitions.active or console.active then return end

	-- a link in the menu's content (About)
	if self.contentarea and self.link and ui.over(self.link, x, y) then
		love.system.openURL(self.link.url)
		return
	end

	local i = self.menu:hit(x, y)
	local side = i and self.menu:choiceside(i, x)
	if side then
		-- a choice row: its left arrow steps back, its right on
		self.menu.selected = i
		self:adjust(side)
	elseif i and self.menu:slidervalue(i, x) then
		-- a slider row: follow the pointer until the button is released
		self.menu.selected = i
		self.dragging = i
		self:drag()
	elseif i then
		self.menu.selected = i
		self:confirm()
	end
end


-- set the dragged slider from the pointer
function title:drag()
	local value = self.menu:slidervalue(self.dragging, self.pointer.x)
	local item = self.activemenu[self.dragging]
	if value and value ~= item.slider.get() then
		item.slider.set(value)
	end
end


function title:mousemoved(x, y)
	if x ~= self.pointer.x or y ~= self.pointer.y then
		self.pointer.active = true
	end
	self.pointer.x, self.pointer.y = x, y
end


function title:wheelmoved(_, y)
	if self.splash or not self.panel then return end
	self.menu:scrollby(-y)
end


function title:draw()

	if self.splash then
		love.graphics.setColor(0.05, 0.06, 0.08, 1)
		love.graphics.rectangle("fill", 0, 0, love.graphics.getWidth(), love.graphics.getHeight())
		love.graphics.setColor(1, 1, 1, self.splashOpacity)
		love.graphics.draw(self.splash_logo, love.graphics.getWidth() / 2 - self.splash_logo:getWidth() / 2, love.graphics.getHeight() / 2 - self.splash_logo:getHeight() / 2)
		local press = { "Press", { key = "any key" } }
		local pw = ui.keyline(press, nil, 0, ui.theme.fonts.body)
		ui.keyline(press, math.floor((love.graphics.getWidth() - pw) / 2), love.graphics.getHeight() - 84,
			ui.theme.fonts.body, 0.7 * self.splashOpacity)
		return
	end

	local w, h = love.graphics.getDimensions()
	local panel = self:layout()

	world:drawparallax()
	logo:draw(w / 2, self.logoy)

	ui.panel(panel.x, panel.y, panel.w, panel.h)
	self:drawheader(panel.x, panel.y)
	-- the menu, in a well in the panel
	local a = self.wellarea
	ui.well(a.x - 12, a.y - 12, a.w + 24, a.h + 24)
	if self.contentarea then self.activemenu.content(self.contentarea) end
	self.menu:draw()
	ui.chips(self.hints, panel.x + 22, panel.y + panel.h - 42, panel.w - 40)

	love.graphics.setFont(ui.theme.fonts.small)
	ui.color(ui.theme.colors.textfaint)
	love.graphics.printf("v" .. version .. build, 16, h - 28, w - 32, "left")

	-- the game's own pointer, as in the editor (the system one is hidden)
	if self.pointer.active and love.window.hasMouseFocus() then
		local m = editor.mouse
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(m.cursors[1], self.pointer.x - m.hotspotx, self.pointer.y - m.hotspoty)
	end

	love.graphics.setFont(fonts.default)
end


function title:update(dt)

	if title.splash then
		title.splashCycle = math.max(0, title.splashCycle - dt)

		if title.splashCycle <= 0 then
			if title.splashOpacity > 0 then
				title.splashOpacity = title.splashOpacity - 1 *dt
			else
				title.splashCycle = title.splashDelay
				title.splash = false
				transitions:fadein()
			end
		end

		return

	end

	--main title sequence

	title.opacity = (title.opacity - title.opacitystep*dt)
	if title.opacity < title.opacitymin  then
	title.opacity = title.opacitymin
		title.opacitystep = -title.opacitystep
	end
	if title.opacity > title.opacitymax  then
		title.opacity = title.opacitymax
		title.opacitystep = -title.opacitystep
	end

	if title.overlay.fadeout then
		title.overlay.opacity = title.overlay.opacity +title.overlay.fadespeed *dt

		if title.overlay.opacity > 1 then
			title.overlay.opacity = 0
			title.overlay.fadeout = false
		end
	end

	if title.overlay.fadein then
		title.overlay.opacity = title.overlay.opacity -title.overlay.fadespeed *dt

		if title.overlay.opacity < 0 then
			title.overlay.opacity = 0
			title.overlay.fadein = false
		end
	end


	--the background scrolls on, as if the camera ran through a level; the
	--layers wrap, so it never ends
	self.bgx = self.bgx + self.bgscrollspeed * dt
	self.bgtime = self.bgtime + dt
	world:scrollparallax(self.bgx, 0, self.bgtime)

	self:layout()
	self.menu:update(dt)

	-- a slider follows the pointer while the button is held
	if self.dragging then
		if love.mouse.isDown(1) and self.activemenu[self.dragging] then
			self:drag()
		else
			self.dragging = nil
			sound:play(sound.effects["blip"])
			sound:save()
		end
	end

	-- the pointer selects the row under it
	self.menu.hover = 0
	if self.pointer.active and not self.dragging and not transitions.active and not console.active then
		local i = self.menu:hit(self.pointer.x, self.pointer.y)
		if i then
			if self.menu.selected ~= i then
				self.menu.selected = i
				sound:play(sound.effects["blip"])
			end
			self.menu.hover = i
		end
	end

	-- held keys and sticks repeat; taps are handled in keypressed / gamepadpressed
	self.key_delay_timer = math.max(0, self.key_delay_timer - dt)
	if self.key_delay_timer <= 0 and not transitions.active and not console.active then
		local axis_x, axis_y = 0, 0
		if joystick.active then
			axis_x = joystick.active:getGamepadAxis("leftx") or 0
			axis_y = joystick.active:getGamepadAxis("lefty") or 0
		end
		if love.keyboard.isDown("down") or love.keyboard.isDown("s") or joystick:isDown("dpdown") or axis_y > 0.55 then
			self:move(1)
			self.key_delay_timer = self.key_delay
			self.pointer.active = false
		elseif love.keyboard.isDown("up") or love.keyboard.isDown("w") or joystick:isDown("dpup") or axis_y < -0.55 then
			self:move(-1)
			self.key_delay_timer = self.key_delay
			self.pointer.active = false
		elseif love.keyboard.isDown("left") or love.keyboard.isDown("a") or joystick:isDown("dpleft") or axis_x < -0.55 then
			self:adjust(-1)
			self.key_delay_timer = self.key_delay
			self.pointer.active = false
		elseif love.keyboard.isDown("right") or love.keyboard.isDown("d") or joystick:isDown("dpright") or axis_x > 0.55 then
			self:adjust(1)
			self.key_delay_timer = self.key_delay
			self.pointer.active = false
		end
	end
end


function title:checkcheatcodes(key)

	self.keystr = self.keystr .. key

	if string.match(self.keystr, "catlife") then
		console:info("game", "cheat enabled: catlife")
		cheats.catlife = true
		self.keystr = ""
		sound:play(sound.effects["start"])
	end
	if string.match(self.keystr, "jetpack") then
		console:info("game", "cheat enabled: jetpack")
		cheats.jetpack = true
		self.keystr = ""
		sound:play(sound.effects["start"])
	end
	if string.match(self.keystr, "magnet") then
		console:info("game", "cheat enabled: magnet")
		cheats.magnet = true
		self.keystr = ""
		sound:play(sound.effects["start"])
	end
	if string.match(self.keystr, "shield") then
		console:info("game", "cheat enabled: shield")
		cheats.shield = true
		self.keystr = ""
		sound:play(sound.effects["start"])
	end

	if string.match(self.keystr, "millionare") then
		console:info("game", "cheat enabled: millionare")
		cheats.millionare = true
		self.keystr = ""
		sound:play(sound.effects["start"])
	end
end
