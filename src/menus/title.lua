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
	icon = "home",
	{ "Play Map", hint = "Start a level", select=function() title:open(title:listmaps(0)) end },
	{ "Edit Map", hint = "Open the map editor", stand = "edit", select=function() title:open(title:listmaps(1)) end },
	{ "New Map", hint = "Start a map in the editor", stand = "new", select=function()
		world.map = mapio.newmap
		transitions:fadeoutmode("editing")
		sound:play(sound.effects["start"])
	end },
	{ "Game Options", hint = "Input, sound and graphics", stand = "options", select=function() title:open(title.optionsmenu) end },
	{ "About", hint = "Who made it, and where it lives", stand = "about", select=function() title:open(title.aboutmenu) end },
	{ "Quit", hint = "Leave Boxclip", stand = "quit", select=function() love.event.quit() end }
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

-- what stands on a row with stand = name in place of the player (a Back
-- row: back) (tools/gentitleicons.py): its images, drawn over one another;
-- spin, the one that turns about its middle
local function icon(name) return love.graphics.newImage("data/images/ui/title/" .. name .. ".png") end
title.stands = {
	edit = { icon("construction"), icon("pencil") },
	new = { icon("construction"), icon("plus") },
	back = { icon("back") },
	options = { icon("cog"), icon("spanner"), spin = 1 },
	about = { icon("about") },
	quit = { icon("quit") },
	keyboard = { icon("keyboard") },
	sound = { icon("sound") },
	graphics = { icon("graphics") },
	joystick = { icon("joystick") },
	volume = { icon("volume") },
	output = { icon("output") },
	vsync = { icon("vsync") },
	fpslimit = { icon("fpslimit") },
	fullscreen = { icon("fullscreen") },
	home = { icon("home") },
	play = { icon("play") },
}
title.spinspeed = 0.6 -- radians a second
title.optionsmenu = {
	label = "Options",
	icon = "options",
	subtitle = "Tune the engine",
	{ "Keyboard/Input", hint = "Controller status", stand = "keyboard", select=function() title:open(title.inputmenu) end },
	{ "Sound", hint = "Audio settings", stand = "sound", select=function() title:open(title.soundmenu) end },
	{ "Graphics", hint = "Display settings", stand = "graphics", select=function() title:open(title.graphicsmenu) end },
	{ "Back", hint = "Return to the title", back = true, select=function() title:back() end },
}

title.inputmenu = {
	label = "Input",
	icon = "keyboard",
	subtitle = "Controllers",
	-- the pad in use; Enter or right steps to the next connected, left back
	{ "Joystick", stand = "joystick", choice = { get = function() return joystick:getName() end },
		select = function() joystick:cycle(1) title:joystickchanged() end,
		step = function(steps) joystick:cycle(steps) title:joystickchanged() return true end },
	{ "Back", hint = "Return to options", back = true, select=function() title:back() end },
}

-- vsync, steps through game.vsyncmodes
local function stepvsync(steps)
	local modes, now = game.vsyncmodes, love.window.getVSync()
	local i = 1
	for k, v in ipairs(modes) do if v == now then i = k end end
	game:setvsync(modes[(i - 1 + steps) % #modes + 1], true)
	return true
end

-- the fps limit, steps through game:fpschoices(); with vsync on, vsync is
-- the limit (see game:limitframe), so it stays put
local function stepfpslimit(steps)
	if game:vsynced() then return true end
	local limits = game:fpschoices()
	local i = 1
	for k, v in ipairs(limits) do if v == game.fpslimit then i = k end end
	game:setfpslimit(limits[(i - 1 + steps) % #limits + 1], true)
	return true
end

local function togglefullscreen()
	game:setfullscreen(not love.window.getFullscreen(), true)
	return true
end

title.graphicsmenu = {
	label = "Graphics",
	icon = "graphics",
	subtitle = "Display settings",
	-- Enter or right steps to the next, left back
	{ "VSync", hint = "Off, on or adaptive", stand = "vsync",
		choice = { get = function() return game:vsyncname() end },
		select = function() stepvsync(1) end, step = stepvsync },
	{ "FPS Limit", hint = "Frames per second at most, with vsync off", stand = "fpslimit",
		choice = { get = function() return game:fpslimitname() end },
		select = function() stepfpslimit(1) end, step = stepfpslimit },
	{ "Fullscreen", hint = "Also F5", stand = "fullscreen",
		choice = { get = function() return love.window.getFullscreen() and "On" or "Off" end },
		select = togglefullscreen, step = togglefullscreen },
	{ "Back", hint = "Return to options", back = true, select=function() title:back() end },
}

title.soundmenu = {
	label = "Sound",
	icon = "sound",
	subtitle = "Audio settings",
	{ "Volume", hint = "Left / right, or drag", stand = "volume", slider = {
		min = 0, max = 100, step = 5,
		get = function() return sound.volume end,
		set = function(v) sound:setvolume(v) end,
		format = function(v) return v .. "%" end,
	} },
	-- LOVE 11 always plays through the system's default device
	{ "Output: system default", hint = "Choosing a device needs LOVE 12", stand = "output", disabled = true },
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
	self.entering, self.scrolling, self.dragging = nil, nil, nil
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
	self:enddrags()
end


-- let go of the scroll bar or a slider (eg; on leaving the menu), saving
-- the volume a slider set
function title:enddrags()
	if self.dragging then sound:save() end
	self.scrolling, self.dragging = nil, nil
end


function title:back()
	self:enddrags()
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
		local rows = n * self.rowh + (n - 1) * self.rowgap
		self.menu:geometry(area.x, area.y + area.h - rows, area.w, rows, self.rowh, self.rowgap)
		self.contentarea = { x = area.x, y = area.y, w = area.w, h = area.h - rows - 8 }
	else
		-- room above the first row for the player stood on it, and the
		-- menu's name opposite
		local room = self:playerroom()
		self.menu:geometry(area.x, area.y + room, area.w, area.h - room, self.rowh, self.rowgap)
	end

	self.panel = panel
	return panel
end


-- the player, idling on the right end of the selected row's platform,
-- facing left, moving with it; kept inside the well
title.playerinset = 14 -- px in from the platform's right end

function title:playerroom()
	return player.sprite.idle[1]:getHeight() + 4
end

-- a row's stand (title.stands) in place of the player: on the right end
-- of its platform, as the player stands
function title:drawstand(stand)
	local list = self.menu
	local w, h = stand[1]:getWidth(), stand[1]:getHeight()
	local x = math.floor(list.x + list.w - self.playerinset - w)
	local y = math.floor(list.cursor_y - h)
	local a = self.wellarea
	love.graphics.setScissor(a.x - 12, a.y - 12, a.w + 24, a.h + 24)
	self:drawicon(stand, x, y, 1, self:enteringalpha())
	love.graphics.setScissor()
end

-- a stand's images (title.stands) with their top left at x, y, scaled by
-- scale
function title:drawicon(stand, x, y, scale, alpha)
	local w, h = stand[1]:getWidth() * scale, stand[1]:getHeight() * scale
	love.graphics.setColor(1, 1, 1, ui.alpha * (alpha or 1))
	for i, img in ipairs(stand) do
		local turn = i == stand.spin and love.timer.getTime() * self.spinspeed or 0
		love.graphics.draw(img, x + w / 2, y + h / 2, turn, scale, scale, img:getWidth() / 2, img:getHeight() / 2)
	end
end

function title:drawplayer()
	local list = self.menu
	if not self:rowinview() then return end
	local item = self.activemenu and self.activemenu[list.selected]
	local stand = item and (item.stand or item.back and "back")
	if stand then
		self:drawstand(self.stands[stand])
		return
	end
	local e = self.entering
	local frames, frame, alpha = player.sprite.idle, nil, 1
	if e and e.t >= self.doorfade then
		-- running to the door, then gone through it
		frames = player.sprite.run
		frame = math.floor(e.t / 0.075)
		alpha = 1 - math.min(1, e.gone / self.doorgone)
	end
	local tex = frames[(frame or math.floor(love.timer.getTime() / 0.4)) % #frames + 1]
	local x = list.x + list.w - self.playerinset - tex:getWidth() - (e and e.run or 0)
	local y = math.floor(list.cursor_y - tex:getHeight())
	local a = self.wellarea
	love.graphics.setScissor(a.x - 12, a.y - 12, a.w + 24, a.h + 24)
	love.graphics.setColor(1, 1, 1, alpha * ui.alpha)
	-- flipped to face left
	love.graphics.draw(tex, math.floor(x) + tex:getWidth(), y, 0, -1, 1)
	love.graphics.setScissor()
end


-- entering a map (picked to play): a door fades in on the left of its
-- row, in place of its name; the player runs left along the platform into
-- it and is gone, then the game starts
title.doorfade = 0.35 -- seconds for the door to fade in
title.doorgone = 0.25 -- seconds for the player to fade inside it
title.doorw, title.doorh = 64, 100
title.runspeed = 500 -- px/s, as the player runs in game

function title:enter(map)
	self.entering = { map = map, t = 0, run = 0, gone = 0 }
	-- its row scrolled into view (it may have been scrolled away)
	self.menu:ensurevisible()
end


-- true if the selected row is in view, to stand the player (and a door)
-- on (or what stands there instead, title.stands). In a menu with content
-- (About) it stands at the right end, clear of the content centred above
function title:rowinview()
	local list = self.menu
	if list.cursor_h <= 1 then return false end
	return list.cursor_y >= list.y - 2 and list.cursor_y <= list.y + list.h
end


-- the door's x, y, w, h: stood on the selected row, where its name starts
function title:doorbounds()
	local list = self.menu
	return list.x + 14, math.floor(list.cursor_y - self.doorh + 6), self.doorw, self.doorh
end


function title:updateentering(dt)
	local e = self.entering
	if not e or e.started then return end
	e.t = e.t + dt
	if e.t < self.doorfade then return end

	local list = self.menu
	local dx, _, dw = self:doorbounds()
	local pw = player.sprite.idle[1]:getWidth()
	local centre = list.x + list.w - self.playerinset - pw / 2 - e.run
	if centre > dx + dw / 2 then
		e.run = e.run + self.runspeed * dt
	else
		e.gone = e.gone + dt
		if e.gone >= self.doorgone then
			e.started = true
			world.map = e.map
			transitions:fadeoutmode("game")
			sound:play(sound.effects["start"])
		end
	end
end


function title:drawdoor()
	local e = self.entering
	if not e or not self:rowinview() then return end
	local a = self.wellarea
	love.graphics.setScissor(a.x - 12, a.y - 12, a.w + 24, a.h + 24)
	local x, y, w, h = self:doorbounds()
	portals:drawdoor(x, y, w, h, math.min(1, e.t / self.doorfade) * ui.alpha)
	love.graphics.setScissor()
end


-- how much of the menu shows while entering: fading as the door appears,
-- leaving the player, the selected row's platform and the door in the well
function title:enteringalpha()
	return self.entering and 1 - math.min(1, self.entering.t / self.doorfade) or 1
end


-- rows while entering: all of them fade as the door appears (the selected
-- one's platform is the cursor, which stays)
function title.drawentering(item, x, y, w, h, active, hovered, alpha)
	ui.list.drawitem(item, x, y, w, h, active, hovered, (alpha or 1) * title:enteringalpha())
end


-- the menu's name, and its subtitle if it has one (the logo above
-- carries the game's name): in the well, above the rows and opposite the
-- player. A menu with content there (About) shows none: its content says
-- what it is
title.labelfont = fonts.heading
title.iconw, title.iconh = 56, 44 -- px, the box the icon beside the name fits
title.subtitlefont = fonts.menu
title.rowh, title.rowgap = 46, 4

function title:headerheight()
	return 30
end


-- the name and subtitle with their top left at x, y; or the height they take
local function label(menu, x, y, alpha)
	local c = ui.theme.colors
	local lf, sf = title.labelfont, title.subtitlefont
	if not x then
		return lf:getHeight() + (menu.subtitle and 2 + sf:getHeight() or 0)
	end
	-- the menu's icon first (title.stands), fitted to a box as tall as the
	-- name and subtitle (title.iconw wide) and centred in it; the text after
	local icon = menu.icon and title.stands[menu.icon]
	if icon then
		local bw, bh = title.iconw, math.max(label(menu), title.iconh)
		local iw, ih = icon[1]:getDimensions()
		local scale = math.min(bh / ih, bw / iw)
		title:drawicon(icon, math.floor(x + (bw - iw * scale) / 2),
			math.floor(y + (label(menu) - ih * scale) / 2), scale, alpha)
		x = x + bw + 12
	end
	love.graphics.setFont(lf)
	-- the name drawn twice, a pixel apart, to stand out (the font has no bold)
	local text = menu.label or name
	ui.shadowprint(text, x + 1, y, c.title, alpha)
	ui.color(c.title, alpha)
	love.graphics.print(text, x, y)
	if menu.subtitle then
		love.graphics.setFont(sf)
		ui.shadowprint(menu.subtitle, x + 1, y + 2 + lf:getHeight(), c.subtitleworld, alpha)
	end
end


function title:drawheader(x, y)
	if self.activemenu.content then return end
	-- centred in the room above the rows, level with their text (fading
	-- as a map's door appears, title:enter)
	local a = self.wellarea
	local room = self:playerroom()
	label(self.activemenu, a.x + 22, math.floor(a.y + (room - label(self.activemenu)) / 2), self:enteringalpha())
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
		icon = mode == 0 and "play" or "edit",
		subtitle = (mode == 0 and "Choose a map to play" or "Choose a map to edit"),
	}
	for _, map in ipairs(maps) do
		table.insert(menu, {
			map,
			tag = mapio:issaved(map) and "saved" or nil,
			hint = mode == 0 and "Load and play" or "Open in the editor",
			select = function()
				if mode == 0 then
					-- through a door on its row first (title:enter)
					title:enter(map)
					return
				end
				world.map = map
				transitions:fadeoutmode("editing")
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

	if transitions.active or console.active or self.entering then return end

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
	if transitions.active or console.active or self.entering then return end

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
	if button ~= 1 or transitions.active or console.active or self.entering then return end

	-- a link in the menu's content (About)
	if self.contentarea and self.link and ui.over(self.link, x, y) then
		love.system.openURL(self.link.url)
		return
	end

	-- the scroll bar, when the rows overflow: jump there, and drag
	if self.menu:overscrollbar(x, y) then
		self.scrolling = true
		self.menu:scrollbarto(y)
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
	if self.splash or not self.panel or self.entering then return end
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
	-- the menu, in a well in the panel
	local a = self.wellarea
	ui.well(a.x - 12, a.y - 12, a.w + 24, a.h + 24)
	self:drawheader(panel.x, panel.y)
	if self.contentarea then self.activemenu.content(self.contentarea) end
	self.menu:draw(self.entering and self.drawentering)
	self.menu:drawscrollbar(self:enteringalpha())
	self:drawdoor()
	self:drawplayer()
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
	self:updateentering(dt)

	-- the scroll bar follows the pointer while the button is held
	if self.scrolling then
		if love.mouse.isDown(1) and not self.entering then
			self.menu:scrollbarto(self.pointer.y)
		else
			self.scrolling = nil
		end
	end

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
	if self.pointer.active and not self.dragging and not self.scrolling and not transitions.active and not console.active and not self.entering then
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
	if self.key_delay_timer <= 0 and not transitions.active and not console.active and not self.entering then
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
