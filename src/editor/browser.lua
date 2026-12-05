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
	the entity browser: thumbnails of the palette (editor.entities), the
	small panel showing the chosen one, and the browser window (E) to pick
	one from, in tabs by kind.
--]]

editor.thumbsize = 96   -- thumbnails are square, this many pixels
editor.thumbs = {}      -- palette index -> canvas, drawn on first use

-- the module that draws each entity list, by list name, in the order
-- world:draw draws them
editor.drawers = {
	{ "decal", "decals" }, { "prop", "props" }, { "platform", "platforms" },
	{ "spring", "springs" }, { "bumper", "bumpers" }, { "checkpoint", "checkpoints" },
	{ "crate", "crates" }, { "portal", "portals" }, { "coin", "coins" },
	{ "pickup", "pickups" }, { "enemy", "enemies" }, { "trap", "traps" },
	{ "material", "materials" }, { "hole", "holes" }, { "tip", "tips" },
}

-- the area a draggable type is dragged out to for its thumbnail
editor.thumbareas = {
	decal = { 160, 120 },
	death = { 120, 60 },
	hole = { 60, 36 },
}
editor.thumbarea = { 160, 48 } -- platforms


-- the box of the pixels drawn on a canvas, as x, y, w, h; nil if none
local function pixelbox(canvas)
	local data = canvas:newImageData()
	local x1, y1, x2, y2 = math.huge, math.huge, -1, -1
	for y = 0, data:getHeight() - 1 do
		for x = 0, data:getWidth() - 1 do
			local _, _, _, a = data:getPixel(x, y)
			if a > 0.05 then
				if x < x1 then x1 = x end
				if x > x2 then x2 = x end
				if y < y1 then y1 = y end
				y2 = y
			end
		end
	end
	data:release()
	if x2 < 0 then return nil end
	return x1, y1, x2 - x1 + 1, y2 - y1 + 1
end


--[[
	draw what is in lists (placed by editor:thumbnail) onto canvas, with
	the world box x, y, w, h fitted into it, scaled up to maxscale. The draw
	functions skip what is out of view and some place things with the
	camera, so a stand-in camera maps the world to the canvas while they
	run. inedit: draw as the editor shows it (for types only seen there,
	eg; the spawn), else as the game does. Returns the transform used
--]]
function editor:drawthumb(canvas, lists, inedit, x, y, w, h, maxscale)
	local size, pad = canvas:getWidth(), 6
	local s = math.min(maxscale, (size - pad * 2) / math.max(w, h, 1))
	local ox = (size - w * s) / 2 - x * s
	local oy = (size - h * s) / 2 - y * s

	local real = camera
	camera = setmetatable({
		scale = s,
		toWorldCoords = function(_, cx, cy) return (cx - ox) / s, (cy - oy) / s end,
		toCameraCoords = function(_, wx, wy) return wx * s + ox, wy * s + oy end,
	}, { __index = real })
	-- what the camera shows reaches far past the canvas, so all is in view
	local width, height = love.graphics.getWidth, love.graphics.getHeight
	love.graphics.getWidth = function() return size * 1000 end
	love.graphics.getHeight = function() return size * 1000 end
	local wasediting, wasmode = editing, mode
	editing, mode = inedit, inedit and "editing" or "game"

	-- (thumbnails are made while drawing, eg; inside a clipped grid)
	love.graphics.push("all")
	love.graphics.setScissor()
	love.graphics.setStencilTest()
	love.graphics.setCanvas({ canvas, stencil = true })
	love.graphics.clear(0, 0, 0, 0)
	love.graphics.origin()
	love.graphics.translate(ox, oy)
	love.graphics.scale(s)
	local ok, err = true, nil
	for _, d in ipairs(self.drawers) do
		if ok and #lists[d[1]] > 0 then
			love.graphics.setColor(1, 1, 1, 1)
			ok, err = pcall(_G[d[2]].draw, _G[d[2]])
		end
	end
	love.graphics.pop()

	editing, mode = wasediting, wasmode
	love.graphics.getWidth, love.graphics.getHeight = width, height
	camera = real
	if not ok then console:warn("editor", "thumbnail: %s", tostring(err)) end
	return ok, s, ox, oy
end


--[[
	draw lists onto thumb, fitted to what they draw: first at full size on
	a large canvas around their boxes, to find the pixels they cover (a
	chain, a glow, a sign past the box), then fitted to those. False if
	nothing was drawn
--]]
editor.thumbscratch = nil

function editor:fitthumb(thumb, lists, inedit)
	local x1, y1, x2, y2 = math.huge, math.huge, -math.huge, -math.huge
	for _, list in pairs(lists) do
		for _, e in ipairs(list) do
			x1, y1 = math.min(x1, e.x), math.min(y1, e.y)
			x2, y2 = math.max(x2, e.x + e.w), math.max(y2, e.y + e.h)
		end
	end
	if x2 < x1 then return false end

	self.thumbscratch = self.thumbscratch or love.graphics.newCanvas(512, 512)
	local scratch = self.thumbscratch
	-- room for what reaches past the boxes
	local cx, cy = (x1 + x2) / 2, (y1 + y2) / 2
	local reach = math.max(x2 - x1, y2 - y1, 160) * 2
	local ok, s, ox, oy = self:drawthumb(scratch, lists, inedit, cx - reach / 2, cy - reach / 2, reach, reach, 1)
	if not ok then return false end
	local px, py, pw, ph = pixelbox(scratch)
	if not px then return false end

	return (self:drawthumb(thumb, lists, inedit, (px - ox) / s, (py - oy) / s, pw / s, ph / s, 2))
end


-- a box with the entry's name, for one that cannot be drawn
function editor:drawthumblabel(canvas, name)
	love.graphics.push("all")
	love.graphics.setScissor()
	love.graphics.setCanvas(canvas)
	love.graphics.clear(0, 0, 0, 0)
	love.graphics.origin()
	local size = canvas:getWidth()
	ui.color(ui.theme.colors.rowhover)
	love.graphics.rectangle("fill", 8, 8, size - 16, size - 16, 8, 8)
	love.graphics.setFont(ui.theme.fonts.small)
	ui.color(ui.theme.colors.textdim)
	love.graphics.printf(name, 8, size / 2 - 8, size - 16, "center")
	love.graphics.pop()
end


--[[
	the thumbnail of palette entry n: one of it placed into empty entity
	lists (so the map is untouched, as editor:placebox does), drawn in the
	sunny theme so thumbnails don't change with the map. Kept once drawn
--]]
function editor:thumbnail(n)
	local thumb = self.thumbs[n]
	if thumb then return thumb end

	thumb = love.graphics.newCanvas(self.thumbsize, self.thumbsize)
	local entry = self.entities[n]

	local real = world.entities
	local empty = {}
	for name in pairs(real) do empty[name] = {} end
	local entsel, entdir, selected = self.entsel, self.entdir, self.is_selected
	self.entsel, self.entdir, self.is_selected = n, 0, false
	world.entities = empty
	local placed, err = pcall(function()
		if self:isdraggable() then
			local area = self.thumbareas[entry[1]] or self.thumbarea
			if entry[1] == "hole" then
				-- a hole shows in the platform it cuts
				platforms:add(-30, -20, 120, 76, true, false, false, 0, 0, false, 0, self.texturesel, self.surfacesel)
			end
			self:placedraggable(0, 0, area[1], area[2])
		else
			self:place(0, 0)
		end
	end)
	self.entsel, self.entdir, self.is_selected = entsel, entdir, selected
	if not placed then console:warn("editor", "thumbnail of %s: %s", entry[1], tostring(err)) end

	local any = false
	for _, l in pairs(empty) do any = any or #l > 0 end

	local ok = false
	if placed and any then
		-- in the sunny theme, without the map's own colours
		local theme, colours = world.theme, world.colours
		world.colours = {}
		world:settheme("sunny")
		ok = self:fitthumb(thumb, empty, false) or self:fitthumb(thumb, empty, true)
		world.colours = colours
		world:settheme(theme)
	end
	world.entities = real
	for _, l in pairs(empty) do
		for _, other in ipairs(l) do
			if other.shape then collision:removeShape(other) end
		end
	end

	if not ok then
		console:warn("editor", "no thumbnail for %s, using its name", entry[1])
		self:drawthumblabel(thumb, entry[1])
	end
	thumb:setFilter("linear", "linear")
	self.thumbs[n] = thumb
	return thumb, ok
end


--[[
	the browser window (E): tabs of the palette by kind, each a scrolling
	grid of thumbnails. A click on a tile or Enter picks it and closes;
	Esc closes leaving the choice as it was. Modal, like map settings.
--]]

editor.browser = nil   -- the window's state while it is open

-- tabs, and the entity lists whose palette entries go in each; an entry
-- of any other list goes in "Other"
editor.browsertabs = {
	{ name = "Platforms", lists = { "platform", "hole" } },
	{ name = "Pickups", lists = { "coin", "pickup", "crate" } },
	{ name = "Enemies", lists = { "enemy" } },
	{ name = "Props", lists = { "prop", "decal" } },
	{ name = "Bouncy", lists = { "spring", "bumper" } },
	{ name = "Hazards", lists = { "trap", "material" } },
	{ name = "Markers", lists = { "portal", "checkpoint", "tip" } },
}

editor.browserhints = {
	{ keys = "Tab", action = "Next tab" },
	{ keys = "Enter", action = "Pick" },
	{ keys = "Esc, E", action = "Close" },
}


-- the tabs that have entries, each { name, items = palette indexes }
function editor:browsertablist()
	local tabs, placed = {}, {}
	for _, def in ipairs(self.browsertabs) do
		local tab = { name = def.name, items = {} }
		for n, entry in ipairs(self.entities) do
			for _, list in ipairs(def.lists) do
				if entry[2] == list and not placed[n] then
					tab.items[#tab.items + 1] = n
					placed[n] = true
				end
			end
		end
		if #tab.items > 0 then tabs[#tabs + 1] = tab end
	end
	local other = { name = "Other", items = {} }
	for n in ipairs(self.entities) do
		if not placed[n] then other.items[#other.items + 1] = n end
	end
	if #other.items > 0 then tabs[#tabs + 1] = other end
	return tabs
end


function editor:openbrowser()
	local b = { tabs = self:browsertablist(), grid = ui.grid.new(), tab = 1 }
	self.browser = b
	-- at the tab and tile of the entry chosen now
	local at = 1
	for t, tab in ipairs(b.tabs) do
		for i, n in ipairs(tab.items) do
			if n == self.entsel then b.tab, at = t, i end
		end
	end
	self:browserlayout()
	b.grid:setitems(b.tabs[b.tab].items, at)
	input.override = {}
end


function editor:closebrowser()
	self.browser = nil
	input.override = nil
end


function editor:browsertab(t)
	local b = self.browser
	b.tab = (t - 1) % #b.tabs + 1
	self:browserlayout()
	b.grid:setitems(b.tabs[b.tab].items, 1)
end


-- choose the selected tile's entry for placing, and close
function editor:browserpick()
	local b = self.browser
	local n = b.tabs[b.tab].items[b.grid.selected]
	if n then self.entsel = n end
	self:closebrowser()
end


function editor:browserkey(key)
	local b = self.browser
	if key == "escape" or key == self.binds.entbrowser then
		self:closebrowser()
	elseif key == "tab" then
		self:browsertab(b.tab + (love.keyboard.isDown("lshift", "rshift") and -1 or 1))
	elseif key == "left" then b.grid:move(-1, 0)
	elseif key == "right" then b.grid:move(1, 0)
	elseif key == "up" then b.grid:move(0, -1)
	elseif key == "down" then b.grid:move(0, 1)
	elseif key == "pageup" then b.grid:scrollby(-3)
	elseif key == "pagedown" then b.grid:scrollby(3)
	elseif key == "return" or key == "kpenter" or key == "space" then
		self:browserpick()
	end
end


-- where everything is, from the screen size; sets the grid's geometry
function editor:browserlayout()
	local b = self.browser
	local sw, sh = love.graphics.getDimensions()
	local f = ui.theme.fonts
	local l = {}
	l.w = math.min(880, sw - 60)
	l.h = math.min(640, sh - 60)
	l.x = math.floor((sw - l.w) / 2)
	l.y = math.floor((sh - l.h) / 2)
	local top = l.y + 12 + f.heading:getHeight() + 8 + 8
	local labels = {}
	for i, tab in ipairs(b.tabs) do labels[i] = tab.name end
	l.labels = labels
	l.tabs = ui.tablayout(labels, l.x + 16, top)
	local gy = top + l.tabs[1].h + 14
	l.hints = { x = l.x + 16, y = l.y + l.h - 36, w = l.w - 32 }
	l.close = ui.closebox(l.x, l.y, l.w)
	l.grid = { x = l.x + 26, y = gy + 8, w = l.w - 52 - 10, h = l.hints.y - 20 - gy - 8 }
	b.grid:geometry(l.grid.x, l.grid.y, l.grid.w, l.grid.h, 112, self.thumbsize + 30, 10)
	return l
end


function editor:browserhover(x, y)
	local b = self.browser
	local l = self:browserlayout()
	b.grid.hover = b.grid:hit(x, y) or 0
	b.closehover = ui.over(l.close, x, y)
	b.tabhover = nil
	for i, box in ipairs(l.tabs) do
		if x >= box.x and x < box.x + box.w and y >= box.y and y < box.y + box.h then b.tabhover = i end
	end
end


function editor:browserpressed(x, y, button)
	if button ~= 1 then return end
	local b = self.browser
	self:browserhover(x, y)
	if b.closehover then
		self:closebrowser()
	elseif b.tabhover then
		self:browsertab(b.tabhover)
	elseif b.grid.hover > 0 then
		b.grid.selected = b.grid.hover
		self:browserpick()
	end
end


function editor:browserwheel(dy)
	self.browser.grid:scrollby(-dy)
end


function editor:updatebrowser(dt)
	local b = self.browser
	if not b then return end
	self:browserlayout()
	b.grid:update(dt)
end


function editor:drawbrowser()
	local b = self.browser
	if not b then return end
	local c, f = ui.theme.colors, ui.theme.fonts
	local l = self:browserlayout()

	ui.panel(l.x, l.y, l.w, l.h, { compact = true, solid = true })
	ui.heading(l.x, l.y, l.w, "Entities")
	ui.closebutton(l.close, b.closehover)
	ui.tabs(l.labels, l.tabs, b.tab, b.tabhover)

	-- the grid, in a well
	ui.well(l.grid.x - 10, l.grid.y - 10, l.grid.w + 30, l.grid.h + 20)
	local size = self.thumbsize
	b.grid:draw(function(n, x, y, w, h, active, hovered)
		if not active then
			ui.color(hovered and c.rowhover or c.row)
			love.graphics.rectangle("fill", x, y, w, h, ui.theme.radius.row, ui.theme.radius.row)
		end
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(self:thumbnail(n), math.floor(x + (w - size) / 2), y + 4)
		love.graphics.setFont(f.small)
		ui.color((active and not ui.world()) and c.textactive or ((active or hovered) and c.text or c.textdim))
		love.graphics.printf(self.entities[n][1], x + 4, y + h - 22, w - 8, "center")
	end)

	ui.chips(self.browserhints, l.hints.x, l.hints.y, l.hints.w)
end


--[[
	the small panel, bottom left: the chosen entry's thumbnail and name,
	and the key that opens the browser. The wheel (and the entsel keys)
	still step through the whole palette.
--]]
function editor:entpanellayout()
	local margin, w, h = 12, 230, 84
	return margin, love.graphics.getHeight() - h - margin, w, h
end


function editor:drawentpanel()
	if not editing then return end
	local c, f = ui.theme.colors, ui.theme.fonts
	local x, y, w, h = self:entpanellayout()
	local entry = self.entities[self.entsel]
	if not entry then return end

	ui.panel(x, y, w, h, { compact = true, solid = true })
	local size = h - 16
	ui.well(x + 8, y + 8, size, size)
	love.graphics.setColor(1, 1, 1, 1)
	local thumb = self:thumbnail(self.entsel)
	love.graphics.draw(thumb, x + 8, y + 8, 0, size / thumb:getWidth(), size / thumb:getHeight())

	local tx = x + 8 + size + 12
	love.graphics.setFont(f.heading)
	ui.shadowprint(entry[1], tx, y + 12, c.text)
	love.graphics.setFont(f.small)
	ui.shadowprint(entry[2], tx, y + 14 + f.heading:getHeight(), c.subtitleworld)
	ui.key(self.binds.entbrowser:upper() .. "  browse", tx, y + h - 30, f.small)
end
