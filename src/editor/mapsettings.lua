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
	the editor's map settings form (F2): the map's title and description
	(shown on the act splash), theme, parallax background, weather (or the
	theme's), music, and its
	own theme colours, picked on a hue / lightness grid with a saturation
	slider or typed as "#rrggbb". Changes show at once; Cancel puts back
	what the map had when the form opened, Save keeps them (F3 then saves
	the map to a file).

	While it is open it takes every key and typed character (see input.lua)
	and the mouse, like the save prompt (editor:modal()).
--]]

local utf8 = require("utf8")

editor.settings = nil           -- the form's state while it is open
editor.settingsmax = { title = 60, description = 160 }

-- the form's rows, in focus order (Tab, Up, Down)
editor.settingsfields = {
	{ id = "title", kind = "text", label = "Title" },
	{ id = "description", kind = "text", label = "Description" },
	{ id = "theme", kind = "choice", label = "Theme" },
	{ id = "background", kind = "choice", label = "Background" },
	{ id = "weather", kind = "choice", label = "Weather" },
	{ id = "music", kind = "choice", label = "Music" },
	{ id = "colour", kind = "choice", label = "Colour" },
	{ id = "hex", kind = "text" },
	{ id = "cancel", kind = "button", text = "Cancel", accent = "cancel" },
	{ id = "save", kind = "button", text = "Save", accent = "confirm" },
}

editor.settingshints = {
	{ keys = "Tab", action = "Next" },
	{ keys = "Esc", action = "Cancel" },
}


function editor:opensettings()
	-- the form, open to closed, is one undo step (none if cancelled)
	if not self.settings then self:beginchange("settings") end
	local themes = {}
	for _, t in ipairs(self.themes) do themes[#themes + 1] = t end
	table.sort(themes)

	self.settings = {
		focus = 1,
		themes = themes,
		slot = 1,
		drag = nil,
		-- what Cancel puts back
		before = {
			maptitle = world.maptitle,
			mapdescription = world.mapdescription,
			theme = world.theme,
			colours = table.copy(world.colours),
			background = world.background,
			weather = world.weather,
			mapmusic = world.mapmusic,
		},
	}
	self:settingsslot(1)
	input.override = {}
	love.keyboard.setTextInput(true)
end


function editor:closesettings()
	if self.settings then self:endchange() end
	self.settings = nil
	input.override = nil
	love.keyboard.setTextInput(console.active)
end


function editor:cancelsettings()
	local before = self.settings.before
	world.maptitle = before.maptitle
	world.mapdescription = before.mapdescription
	world.theme = before.theme
	world.colours = before.colours
	world:settheme(world.theme)
	world:setbackground(before.background)
	world.weather = before.weather
	if world.mapmusic ~= before.mapmusic then
		world.mapmusic = before.mapmusic
		sound:playbgm(world.mapmusic)
	end
	self:closesettings()
end


function editor:savesettings()
	self:closesettings()
	self.saved = { text = { "Map settings saved:", { key = self.binds.savemap:upper() }, "saves the map" }, time = 2.5 }
	sound:play(sound.effects["beep"])
end


-- show colour slot n in the picker
function editor:settingsslot(n)
	local s = self.settings
	local slots = world.colourslots
	s.slot = (n - 1) % #slots + 1
	local r, g, b = world:getcolour(slots[s.slot].key)
	s.hue, s.sat, s.light = ui.tohsl(r or 1, g or 1, b or 1)
	s.hex = ui.tohex(r or 1, g or 1, b or 1)
end


-- set the slot's colour from the picker's hue, saturation and lightness
function editor:settingspick()
	local s = self.settings
	s.hex = ui.tohex(ui.fromhsl(s.hue, s.sat, s.light))
	world:setcolour(world.colourslots[s.slot].key, s.hex)
end


-- the text a choice row shows
function editor:settingschoice(id)
	local s = self.settings
	if id == "theme" then return world.theme end
	if id == "background" then return world.background end
	if id == "weather" then
		if world.weather then return world.weather end
		return "theme's (" .. (weather.themes[world.theme] or "none") .. ")"
	end
	if id == "music" then
		return world.mapmusic or "none"
	end
	if id == "colour" then return world.colourslots[s.slot].name end
end


-- the index of value in list (by name when list holds tables), or 1
local function indexof(list, value)
	for i, v in ipairs(list) do
		if v == value or type(v) == "table" and v.name == value then return i end
	end
	return 1
end


-- step a choice row by d (-1 or 1), wrapping
function editor:settingsstep(id, d)
	local s = self.settings
	if id == "theme" then
		local n = (indexof(s.themes, world.theme) - 1 + d) % #s.themes + 1
		-- a new theme starts from its own colours
		world.colours = {}
		world.theme = s.themes[n]
		world:settheme(world.theme)
		self:settingsslot(s.slot)
	elseif id == "background" then
		local list = world.backgrounds
		world:setbackground(list[(indexof(list, world.background) - 1 + d) % #list + 1].name)
	elseif id == "weather" then
		-- the theme's (nil), then each kind
		local list = weather.kinds
		local n = world.weather and indexof(list, world.weather) or 0
		n = (n + d) % (#list + 1)
		world.weather = list[n]
	elseif id == "music" then
		world.mapmusic = sound:stepmusic(world.mapmusic, d)
		sound:playbgm(world.mapmusic)
	elseif id == "colour" then
		self:settingsslot(s.slot + d)
	end
end


function editor:settingsfield()
	return self.settingsfields[self.settings.focus]
end


-- the text of a text row, and where to put it back
function editor:settingsgettext(id)
	if id == "title" then return world.maptitle or "" end
	if id == "description" then return world.mapdescription or "" end
	if id == "hex" then return self.settings.hex end
end


function editor:settingssettext(id, text)
	local s = self.settings
	if id == "title" then
		world.maptitle = text
	elseif id == "description" then
		world.mapdescription = text
	elseif id == "hex" then
		s.hex = text
		-- applied once it is a whole colour
		local r, g, b = ui.fromhex(text)
		if r then
			s.hue, s.sat, s.light = ui.tohsl(r, g, b)
			world:setcolour(world.colourslots[s.slot].key, text)
		end
	end
end


function editor:settingsfocus(n)
	local s = self.settings
	-- leaving the hex box shows the colour in use, whatever was typed
	if self:settingsfield().id == "hex" then
		s.hex = ui.tohex(world:getcolour(world.colourslots[s.slot].key))
	end
	s.focus = (n - 1) % #self.settingsfields + 1
end


function editor:settingstext(t)
	local field = self:settingsfield()
	if field.kind ~= "text" then return end
	local text = self:settingsgettext(field.id)
	if field.id == "hex" then
		t = t:gsub("[^%x#]", "")
		text = (text .. t):sub(1, 7)
	else
		local max = self.settingsmax[field.id]
		text = text .. t
		if utf8.len(text) and utf8.len(text) > max then
			text = text:sub(1, utf8.offset(text, max + 1) - 1)
		end
	end
	self:settingssettext(field.id, text)
end


function editor:settingskey(key)
	local s = self.settings
	local field = self:settingsfield()
	local back = love.keyboard.isDown("lshift", "rshift")

	if key == "escape" then
		self:cancelsettings()
	elseif key == "tab" then
		self:settingsfocus(s.focus + (back and -1 or 1))
	elseif key == "down" then
		self:settingsfocus(s.focus + 1)
	elseif key == "up" then
		self:settingsfocus(s.focus - 1)
	elseif (key == "left" or key == "right") and field.kind == "choice" then
		self:settingsstep(field.id, key == "left" and -1 or 1)
	elseif key == "backspace" and field.kind == "text" then
		local text = self:settingsgettext(field.id)
		local last = utf8.offset(text, -1)
		if last then self:settingssettext(field.id, text:sub(1, last - 1)) end
	elseif key == "return" or key == "kpenter" or (key == "space" and field.kind == "button") then
		if field.id == "cancel" then
			self:cancelsettings()
		elseif key ~= "space" or field.id == "save" then
			self:savesettings()
		end
	end
end


--[[
	where everything is, from the screen size: the panel, each row's
	control, the colour grid, saturation slider, swatch and buttons
--]]
function editor:settingslayout()
	local sw, sh = love.graphics.getDimensions()
	local f = ui.theme.fonts
	local l = { w = 580 }
	local rowh, gap = 30, 8
	local labelw = 120
	local top = 12 + f.heading:getHeight() + 8 + 14 -- heading, rule, space
	local gridh = 120
	l.h = top + 7 * (rowh + gap) + gridh + 46 + 64
	l.x = math.floor((sw - l.w) / 2)
	l.y = math.max(8, math.floor((sh - l.h) / 2))

	local cx = l.x + 16 + labelw
	local cw = l.w - 32 - labelw
	l.rows = {}
	local y = l.y + top
	for i = 1, 7 do
		local field = self.settingsfields[i]
		l.rows[field.id] = { x = cx, y = y, w = cw, h = rowh, label = field.label }
		y = y + rowh + gap
	end

	l.grid = { x = cx, y = y, w = 300, h = gridh }
	l.slider = { x = cx + 8, y = y + gridh + 22, w = 300 - 16, h = 20 }
	local rx = cx + 300 + 16
	l.swatch = { x = rx, y = y, w = cw - 316, h = 56 }
	l.rows.hex = { x = rx, y = y + 64, w = cw - 316, h = rowh }

	local by = l.y + l.h - 16 - 32
	l.rows.save = { x = l.x + l.w - 16 - 110, y = by, w = 110, h = 32 }
	l.rows.cancel = { x = l.rows.save.x - 10 - 110, y = by, w = 110, h = 32 }
	l.hints = { x = l.x + 16, y = by + 4, w = l.rows.cancel.x - l.x - 32 }
	l.close = ui.closebox(l.x, l.y, l.w)
	return l
end


local function inside(r, x, y)
	return x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h
end


-- set the picker from the pointer at x, y while dragging
function editor:settingsdrag(x, y)
	local s, l = self.settings, self:settingslayout()
	if s.drag == "grid" then
		s.hue = math.max(0, math.min(1, (x - l.grid.x) / l.grid.w))
		s.light = 1 - math.max(0, math.min(1, (y - l.grid.y) / l.grid.h))
	elseif s.drag == "sat" then
		s.sat = math.max(0, math.min(1, (x - l.slider.x) / l.slider.w))
	else
		return
	end
	self:settingspick()
end


function editor:settingspressed(x, y, button)
	if button ~= 1 then return end
	local l = self:settingslayout()

	-- the close button cancels, as Esc does
	if ui.over(l.close, x, y) then
		self:cancelsettings()
		return
	end

	if inside(l.grid, x, y) then
		self.settings.drag = "grid"
	elseif inside({ x = l.slider.x - 10, y = l.slider.y - 10, w = l.slider.w + 20, h = l.slider.h }, x, y) then
		self.settings.drag = "sat"
	end
	if self.settings.drag then
		self:settingsdrag(x, y)
		return
	end

	for i, field in ipairs(self.settingsfields) do
		local r = l.rows[field.id]
		if inside(r, x, y) then
			self:settingsfocus(i)
			if field.kind == "choice" then
				local lx, rx = ui.stepperarrows(r.x, r.y, r.w, r.h)
				if x < lx + r.h then self:settingsstep(field.id, -1) end
				if x >= rx then self:settingsstep(field.id, 1) end
			elseif field.id == "cancel" then
				self:cancelsettings()
			elseif field.id == "save" then
				self:savesettings()
			end
			return
		end
	end
end


function editor:settingsreleased()
	self.settings.drag = nil
end


function editor:settingswheel(dy)
	local x, y = love.mouse.getPosition()
	local l = self:settingslayout()
	local notch = dy > 0 and -1 or 1
	for _, field in ipairs(self.settingsfields) do
		if field.kind == "choice" and inside(l.rows[field.id], x, y) then
			self:settingsstep(field.id, notch)
		end
	end
end


-- the hue / lightness grid at the picker's saturation; made again when
-- the saturation changes
function editor:settingsgrid()
	local s = self.settings
	if s.grid and s.gridsat == s.sat then return s.grid end
	local w, h = 120, 48
	local data = love.image.newImageData(w, h)
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local r, g, b = ui.fromhsl(x / (w - 1), s.sat, 1 - y / (h - 1))
			data:setPixel(x, y, r, g, b, 1)
		end
	end
	if s.grid then s.grid:release() end
	s.grid = love.graphics.newImage(data)
	s.grid:setFilter("linear", "linear")
	s.gridsat = s.sat
	return s.grid
end


function editor:drawsettings()
	local s = self.settings
	if not s then return end

	local c, f = ui.theme.colors, ui.theme.fonts
	local l = self:settingslayout()

	-- no backdrop: the map's colours and background show undimmed
	ui.panel(l.x, l.y, l.w, l.h, { compact = true, solid = true })
	ui.heading(l.x, l.y, l.w, "Map settings", world.map, nil, nil, true)
	ui.closebutton(l.close, ui.over(l.close, love.mouse.getPosition()))

	local focus = self:settingsfield().id
	for _, field in ipairs(self.settingsfields) do
		local r = l.rows[field.id]
		if r.label then
			love.graphics.setFont(f.body)
			ui.shadowprint(r.label, l.x + 16, r.y + math.floor((r.h - f.body:getHeight()) / 2),
				focus == field.id and c.text or c.subtitleworld)
		end
		if field.kind == "text" then
			local placeholder = field.id == "description" and "shown under the title when the map starts" or nil
			ui.field(r.x, r.y, r.w, r.h, self:settingsgettext(field.id), focus == field.id, placeholder)
		elseif field.kind == "choice" then
			ui.stepper(r.x, r.y, r.w, r.h, self:settingschoice(field.id), focus == field.id)
		elseif field.kind == "button" then
			ui.button(r.x, r.y, r.w, r.h, field.text, focus == field.id, field.accent)
		end
	end

	-- the colour picker
	ui.colourgrid(self:settingsgrid(), l.grid.x, l.grid.y, l.grid.w, l.grid.h, s.hue, 1 - s.light)
	ui.slider(l.slider.x, l.slider.y, l.slider.w, s.sat)
	love.graphics.setFont(f.small)
	ui.shadowprint("Saturation", l.slider.x - 8, l.slider.y + 10, c.subtitleworld)

	local sw = l.swatch
	love.graphics.setColor(world:getcolour(world.colourslots[s.slot].key))
	love.graphics.rectangle("fill", sw.x, sw.y, sw.w, sw.h, ui.theme.radius.chip, ui.theme.radius.chip)
	ui.color(c.border)
	love.graphics.rectangle("line", sw.x + 0.5, sw.y + 0.5, sw.w - 1, sw.h - 1, ui.theme.radius.chip, ui.theme.radius.chip)
	if world.colours[world.colourslots[s.slot].key] == nil then
		love.graphics.setFont(f.small)
		ui.shadowprint("from the theme", sw.x, l.rows.hex.y + l.rows.hex.h + 6, c.subtitleworld)
	end

	ui.chips(self.settingshints, l.hints.x, l.hints.y, l.hints.w)
end
