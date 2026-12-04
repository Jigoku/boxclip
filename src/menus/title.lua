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

title.menuitem = 1
title.pointer = { x = -1, y = -1, hover = 0 }
title.scroll = 0
title.scroll_target = 0
title.cursor_y = 0
title.cursor_h = 0
title.pulse = 0
title.panel = nil
title.history = {}

title.hints = {
	{ keys = "W S", pad = "D-Pad", action = "Move" },
	{ keys = "Enter", pad = "A", action = "Select" },
	{ keys = "Esc", pad = "B", action = "Back" },
	{ keys = "Click", pad = "Stick", action = "Pointer" },
}

title.mainmenu = {
	label = "Boxclip",
	subtitle = "Alpha preview",
	{ "Play Map", hint = "Start a level", select=function() title:open(title:listmaps(0)) end },
	{ "Edit Map", hint = "Open the map editor", select=function() title:open(title:listmaps(1)) end },
	{ "Game Options", hint = "Input, sound and graphics", select=function() title:open(title.optionsmenu) end },
	{ "Quit", hint = "Leave Boxclip", select=function() love.event.quit() end }
}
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
	{ "Joystick: " .. joystick:getName(), hint = "First connected device", disabled = true, select=function() return end },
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
	subtitle = "Not wired up yet",
	{ "Unimplemented", hint = "Coming later", disabled = true, select=function() return end },
	{ "Back", hint = "Return to options", back = true, select=function() title:back() end },
}

title.activemenu = title.mainmenu -- set the default menu to show



function title:init()
	mode = "title"
	self.bg = love.graphics.newImage("data/images/platforms/0001.png")
	self.bg:setWrap("repeat", "repeat")
	self.bgquad = love.graphics.newQuad( 0,0, love.graphics.getWidth(), love.graphics.getHeight(), self.bg:getDimensions() )
	self.bgscroll = 0
	self.bgscrollspeed = 25

	sound:playambient(0)
	sound:playbgm(12)
	self.keystr = ""

	cheats = {
		catlife = false,
		jetpack = false,
		magnet = false,
		millionare = false,
	}

	self.menuitem = 1
	self.scroll = 0
	self.scroll_target = 0
	self.history = {}
	self.activemenu = self.mainmenu
	self.pointer.hover = 0
	love.mouse.setVisible(true)

	transitions:fadein()
	console:debug("game", "initialized title")
end


function title:open(menu)
	table.insert(self.history, {
		menu = self.activemenu,
		item = self.menuitem,
		scroll = self.scroll_target,
	})
	self.activemenu = menu
	self.menuitem = self:firstEnabled(menu)
	self.scroll = 0
	self.scroll_target = 0
end


function title:back()
	local previous = table.remove(self.history)
	if previous then
		self.activemenu = previous.menu
		self.menuitem = previous.item
		self.scroll_target = previous.scroll or 0
		return
	end
	self.activemenu = self.mainmenu
	self.menuitem = self:firstEnabled(self.mainmenu)
	self.scroll_target = 0
end


function title:firstEnabled(menu)
	menu = menu or self.activemenu
	for i, item in ipairs(menu) do
		if not item.disabled then return i end
	end
	return 1
end


function title:move(dir)
	local count = #self.activemenu
	if count == 0 then return end

	local index = self.menuitem
	for _ = 1, count do
		index = index + dir
		if index < 1 then index = count end
		if index > count then index = 1 end
		if not self.activemenu[index].disabled then
			self.menuitem = index
			self:ensureVisible()
			sound:play(sound.effects["blip"])
			return
		end
	end
end


function title:confirm()
	local item = self.activemenu[self.menuitem]
	if not item or not item.select or item.disabled then return end
	item.select()
	sound:play(sound.effects["blip"])
	self.key_delay_timer = self.key_delay
end


function title:cancel()
	local menu = self.activemenu
	for i = #menu, 1, -1 do
		if menu[i].back then
			self.menuitem = i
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
	local panel_w = math.min(560, math.max(360, w * 0.46))
	local panel_h = math.min(h - 96, math.max(420, h * 0.72))
	local panel = {
		x = math.floor((w - panel_w) / 2),
		y = math.floor((h - panel_h) / 2),
		w = panel_w,
		h = panel_h,
	}

	local header = 118
	local footer = 58
	local row_h = 52
	local gap = 8
	local list = {
		x = panel.x + 28,
		y = panel.y + header,
		w = panel.w - 56,
		h = panel.h - header - footer,
		row = row_h,
		gap = gap,
		step = row_h + gap,
	}

	self.panel = panel
	self.list = list
	return panel, list
end


function title:rowBounds(index)
	local list = self.list
	if not list then
		self:layout()
		list = self.list
	end
	local y = list.y + (index - 1) * list.step - self.scroll
	return list.x, y, list.w, list.row
end


function title:ensureVisible()
	if not self.list then self:layout() end
	local _, y, _, h = self:rowBounds(self.menuitem)
	local list = self.list
	if y < list.y then
		self.scroll_target = self.scroll_target - (list.y - y)
	elseif y + h > list.y + list.h then
		self.scroll_target = self.scroll_target + (y + h - (list.y + list.h))
	end
	local max_scroll = math.max(0, #self.activemenu * list.step - list.gap - list.h)
	self.scroll_target = math.max(0, math.min(self.scroll_target, max_scroll))
end


function title:pointerOver(index)
	local x, y, w, h = self:rowBounds(index)
	local px, py = self.pointer.x, self.pointer.y
	local list = self.list
	if py < list.y or py > list.y + list.h then return false end
	return px >= x and px <= x + w and py >= y and py <= y + h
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
	elseif key == "return" or key == "kpenter" or key == "space" then
		self:confirm()
	elseif key == "escape" or key == "backspace" then
		self:cancel()
	end
end


function title:gamepadpressed(button)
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
	elseif button == "a" or button == "start" then
		self:confirm()
	elseif button == "b" then
		self:cancel()
	end
end


function title:mousepressed(x, y, button)
	self.pointer.x, self.pointer.y = x, y
	if self.splash then
		self.splash = false
		self.splashOpacity = 0
		transitions:fadein()
		return
	end
	if button ~= 1 or transitions.active or console.active then return end

	for i = 1, #self.activemenu do
		if self:pointerOver(i) and not self.activemenu[i].disabled then
			self.menuitem = i
			self:confirm()
			return
		end
	end
end


function title:mousemoved(x, y)
	self.pointer.x, self.pointer.y = x, y
end


function title:wheelmoved(_, y)
	if self.splash or not self.list then return end
	self.scroll_target = self.scroll_target - y * self.list.step
	local max_scroll = math.max(0, #self.activemenu * self.list.step - self.list.gap - self.list.h)
	self.scroll_target = math.max(0, math.min(self.scroll_target, max_scroll))
end


function title:drawPanel(panel)
	love.graphics.setColor(0.04, 0.05, 0.07, 0.55)
	love.graphics.rectangle("fill", panel.x + 10, panel.y + 16, panel.w, panel.h, 18, 18)

	love.graphics.setColor(0.09, 0.11, 0.15, 0.94)
	love.graphics.rectangle("fill", panel.x, panel.y, panel.w, panel.h, 18, 18)

	love.graphics.setColor(0.95, 0.72, 0.28, 1)
	love.graphics.rectangle("fill", panel.x + 18, panel.y, panel.w - 36, 4, 2, 2)

	love.graphics.setColor(1, 1, 1, 0.08)
	love.graphics.setLineWidth(1)
	love.graphics.rectangle("line", panel.x + 0.5, panel.y + 0.5, panel.w - 1, panel.h - 1, 18, 18)
end


function title:drawHints(panel)
	local font = fonts.default
	love.graphics.setFont(font)
	local pad = 8
	local gap = 6
	local chips = {}
	local total = 0
	for _, hint in ipairs(self.hints) do
		local width = font:getWidth(hint.keys .. "  " .. hint.action) + 16
		chips[#chips + 1] = { hint = hint, width = width }
		total = total + width
	end
	total = total + gap * (#chips - 1)
	local max_w = panel.w - 40
	local scale = total > max_w and (max_w / total) or 1
	local x = panel.x + 22
	local y = panel.y + panel.h - 42
	for _, chip in ipairs(chips) do
		local width = math.floor(chip.width * scale)
		love.graphics.setColor(1, 1, 1, 0.06)
		love.graphics.rectangle("fill", x, y, width, 24, 8, 8)
		love.graphics.setColor(0.95, 0.78, 0.42, 0.95)
		love.graphics.print(chip.hint.keys, x + pad, y + 5)
		love.graphics.setColor(1, 1, 1, 0.55)
		love.graphics.print(chip.hint.action, x + pad + font:getWidth(chip.hint.keys .. "  "), y + 5)
		x = x + width + gap
	end
end


function title:resize(w, h)
	if self.bg then
		self.bgquad = love.graphics.newQuad(0, 0, w, h, self.bg:getDimensions())
	end
end


function title:draw()

	if self.splash then
		love.graphics.setColor(0.05, 0.06, 0.08, 1)
		love.graphics.rectangle("fill", 0, 0, love.graphics.getWidth(), love.graphics.getHeight())
		love.graphics.setColor(1, 1, 1, self.splashOpacity)
		love.graphics.draw(self.splash_logo, love.graphics.getWidth() / 2 - self.splash_logo:getWidth() / 2, love.graphics.getHeight() / 2 - self.splash_logo:getHeight() / 2)
		love.graphics.setFont(fonts.menu)
		love.graphics.setColor(1, 1, 1, 0.45 * self.splashOpacity)
		love.graphics.printf("Press any key", 0, love.graphics.getHeight() - 80, love.graphics.getWidth(), "center")
		return
	end

	local w, h = love.graphics.getDimensions()
	local panel, list = self:layout()

	love.graphics.setBackgroundColor(0.03, 0.04, 0.06, 1)
	love.graphics.setColor(0.75, 0.82, 0.9, 0.28)
	self.bgquad:setViewport(-self.bgscroll, -self.bgscroll * 0.65, w, h)
	love.graphics.draw(self.bg, self.bgquad, 0, 0)

	love.graphics.setColor(0.02, 0.04, 0.08, 0.45)
	love.graphics.rectangle("fill", 0, 0, w, h)

	self:drawPanel(panel)

	love.graphics.setFont(fonts.menu)
	love.graphics.setColor(0.95, 0.74, 0.32, 0.9)
	love.graphics.print(string.upper(name), panel.x + 28, panel.y + 22)

	love.graphics.setFont(fonts.huge)
	love.graphics.setColor(1, 1, 1, 0.96)
	love.graphics.print(self.activemenu.label or name, panel.x + 28, panel.y + 42)

	love.graphics.setFont(fonts.menu)
	love.graphics.setColor(1, 1, 1, 0.48)
	love.graphics.print(self.activemenu.subtitle or "", panel.x + 30, panel.y + 88)

	if self.cursor_h > 1 then
		local glow = 0.55 + math.sin(self.pulse) * 0.12
		love.graphics.setColor(0.95, 0.68, 0.24, 0.18 * glow)
		love.graphics.rectangle("fill", list.x - 6, self.cursor_y - 4, list.w + 12, self.cursor_h + 8, 12, 12)
		love.graphics.setColor(0.98, 0.78, 0.36, glow)
		love.graphics.rectangle("fill", list.x, self.cursor_y, list.w, self.cursor_h, 10, 10)
		love.graphics.setColor(1, 0.92, 0.7, 0.9)
		love.graphics.rectangle("fill", list.x + 8, self.cursor_y + 10, 3, self.cursor_h - 20, 2, 2)
	end

	love.graphics.setScissor(list.x, list.y, list.w, list.h)
	for i, item in ipairs(self.activemenu) do
		local x, y, width, height = self:rowBounds(i)
		local visible = y + height > list.y and y < list.y + list.h
		if visible then
			local active = i == self.menuitem
			local hovered = i == self.pointer.hover
			if not active then
				love.graphics.setColor(1, 1, 1, hovered and 0.08 or 0.035)
				love.graphics.rectangle("fill", x, y, width, height, 10, 10)
			end

			local label = item[1] or ""
			local alpha = item.disabled and 0.38 or 1
			love.graphics.setFont(fonts.titlemenu)
			love.graphics.setColor(active and 0.12 or 1, active and 0.08 or 1, active and 0.05 or 1, alpha)
			love.graphics.print(label, x + 22, y + 6)

			if item.hint and not item.disabled then
				love.graphics.setFont(fonts.default)
				love.graphics.setColor(active and 0.25 or 1, active and 0.18 or 1, active and 0.1 or 1, active and 0.75 or 0.4)
				love.graphics.print(item.hint, x + 22, y + 30)
			end
		end
	end
	love.graphics.setScissor()

	self:drawHints(panel)

	love.graphics.setFont(fonts.default)
	love.graphics.setColor(1, 1, 1, 0.4)
	love.graphics.printf("v" .. version .. build .. "  ·  " .. author, 16, h - 28, w - 32, "left")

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


	--scrolling background animation
	self.bgscroll = self.bgscroll + self.bgscrollspeed * dt
	if self.bg:getWidth() > 0 and self.bgscroll > self.bg:getWidth() then
		self.bgscroll = self.bgscroll - self.bg:getWidth()
	end

	self.pulse = self.pulse + dt * 5
	self:layout()

	local max_scroll = math.max(0, #self.activemenu * self.list.step - self.list.gap - self.list.h)
	self.scroll_target = math.max(0, math.min(self.scroll_target, max_scroll))
	self.scroll = self.scroll + (self.scroll_target - self.scroll) * math.min(1, dt * 14)

	local _, target_y, _, target_h = self:rowBounds(self.menuitem)
	if self.cursor_h < 1 then
		self.cursor_y, self.cursor_h = target_y, target_h
	else
		local ease = math.min(1, dt * 16)
		self.cursor_y = self.cursor_y + (target_y - self.cursor_y) * ease
		self.cursor_h = target_h
	end

	self.pointer.hover = 0
	if self.pointer.x >= 0 and not transitions.active and not console.active then
		for i, item in ipairs(self.activemenu) do
			if not item.disabled and self:pointerOver(i) then
				if self.pointer.hover ~= i and self.menuitem ~= i then
					self.menuitem = i
					sound:play(sound.effects["blip"])
				end
				self.pointer.hover = i
				break
			end
		end
	end

	-- held keys and sticks repeat; taps are handled in keypressed / gamepadpressed
	self.key_delay_timer = math.max(0, self.key_delay_timer - dt)
	if self.key_delay_timer <= 0 and not transitions.active and not console.active then
		local axis_y = 0
		if joystick.active then
			axis_y = joystick.active:getGamepadAxis("lefty") or 0
		end
		if love.keyboard.isDown("down") or love.keyboard.isDown("s") or joystick:isDown("dpdown") or axis_y > 0.55 then
			self:move(1)
		elseif love.keyboard.isDown("up") or love.keyboard.isDown("w") or joystick:isDown("dpup") or axis_y < -0.55 then
			self:move(-1)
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
