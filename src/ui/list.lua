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
	a selectable, scrolling list with an animated cursor

		local list = ui.list.new()
		list:setitems(items)              -- { {"label", hint = "...", disabled = true}, ... }
		list:geometry(x, y, w, h, row, gap) -- every frame, or when the layout changes
		list:update(dt)                   -- eases scroll and cursor
		list:draw()                       -- or list:draw(function(item, x, y, w, h, active, hovered) ... end)

	input stays with the owner: list:move(dir), list:hit(px, py),
	list:scrollby(rows); list.selected is the selected index
--]]

ui.list = {}
ui.list.__index = ui.list


function ui.list.new()
	return setmetatable({
		items = {},
		selected = 1,
		hover = 0,
		scroll = 0,
		scroll_target = 0,
		cursor_y = 0,
		cursor_h = 0,
		pulse = 0,
		x = 0, y = 0, w = 0, h = 0, row = 1, gap = 0, step = 1,
	}, ui.list)
end


-- show a new set of items; selected defaults to the first enabled one
function ui.list:setitems(items, selected, scroll)
	self.items = items
	self.selected = selected or self:firstenabled()
	self.scroll = scroll or 0
	self.scroll_target = scroll or 0
end


function ui.list:geometry(x, y, w, h, row, gap)
	self.x, self.y, self.w, self.h = x, y, w, h
	self.row, self.gap = row, gap
	self.step = row + gap
end


function ui.list:firstenabled()
	for i, item in ipairs(self.items) do
		if not item.disabled then return i end
	end
	return 1
end


function ui.list:rowbounds(index)
	local y = self.y + (index - 1) * self.step - self.scroll
	return self.x, y, self.w, self.row
end


function ui.list:maxscroll()
	return math.max(0, #self.items * self.step - self.gap - self.h)
end


function ui.list:clampscroll()
	self.scroll_target = math.max(0, math.min(self.scroll_target, self:maxscroll()))
end


-- scroll so the selected row is inside the list
function ui.list:ensurevisible()
	local _, y, _, h = self:rowbounds(self.selected)
	if y < self.y then
		self.scroll_target = self.scroll_target - (self.y - y)
	elseif y + h > self.y + self.h then
		self.scroll_target = self.scroll_target + (y + h - (self.y + self.h))
	end
	self:clampscroll()
end


-- scroll by a number of rows (eg; the mouse wheel)
function ui.list:scrollby(rows)
	self.scroll_target = self.scroll_target + rows * self.step
	self:clampscroll()
end


-- select the next enabled row in dir (1 or -1), wrapping; true if moved
function ui.list:move(dir)
	local count = #self.items
	if count == 0 then return false end

	local index = self.selected
	for _ = 1, count do
		index = index + dir
		if index < 1 then index = count end
		if index > count then index = 1 end
		if not self.items[index].disabled then
			self.selected = index
			self:ensurevisible()
			return true
		end
	end
	return false
end


function ui.list:over(index, px, py)
	local x, y, w, h = self:rowbounds(index)
	if py < self.y or py > self.y + self.h then return false end
	return px >= x and px <= x + w and py >= y and py <= y + h
end


-- index of the enabled row under px, py, or nil
function ui.list:hit(px, py)
	for i, item in ipairs(self.items) do
		if not item.disabled and self:over(i, px, py) then return i end
	end
end


function ui.list:update(dt)
	self.pulse = self.pulse + dt * 5
	self:clampscroll()
	self.scroll = self.scroll + (self.scroll_target - self.scroll) * math.min(1, dt * 14)

	local _, target_y, _, target_h = self:rowbounds(self.selected)
	if self.cursor_h < 1 then
		self.cursor_y, self.cursor_h = target_y, target_h
	else
		local ease = math.min(1, dt * 16)
		self.cursor_y = self.cursor_y + (target_y - self.cursor_y) * ease
		self.cursor_h = target_h
	end
end


-- the glowing selection cursor; rows and fonts may be smaller than the title's
function ui.list:drawcursor(alpha)
	if self.cursor_h <= 1 then return end
	if ui.world() then
		-- a small moving platform
		ui.platform(self.x, self.cursor_y, self.w, self.cursor_h,
			{ compact = true, tint = ui.theme.material.move, alpha = alpha })
		return
	end
	local c, r = ui.theme.colors, ui.theme.radius
	local glow = 0.55 + math.sin(self.pulse) * 0.12
	local mark = math.max(4, math.min(10, self.cursor_h / 5))

	ui.color(c.cursorglow, glow * (alpha or 1))
	love.graphics.rectangle("fill", self.x - 6, self.cursor_y - 4, self.w + 12, self.cursor_h + 8, r.glow, r.glow)
	ui.color(c.cursor, glow * (alpha or 1))
	love.graphics.rectangle("fill", self.x, self.cursor_y, self.w, self.cursor_h, r.row, r.row)
	ui.color(c.cursormark, alpha)
	love.graphics.rectangle("fill", self.x + 8, self.cursor_y + mark, 3, self.cursor_h - mark * 2, 2, 2)
end


-- the slider track of a row: x, centre y, width
function ui.list.slidertrack(x, y, w, h)
	local sw = math.floor(math.min(180, w * 0.35))
	return x + w - 22 - 54 - sw, y + h / 2, sw
end


-- the box of a choice row (item.choice): x, centre y, width
function ui.list.choicebox(x, y, w, h)
	local cw = math.floor(math.min(230, w * 0.42))
	return x + w - 22 - cw, y + h / 2, cw
end


-- -1 or 1 if pointer x is on the left or right half of row index's
-- choice box, or nil if not a choice row or not on it
function ui.list:choiceside(index, px)
	local item = self.items[index]
	if not item or not item.choice or item.disabled then return end
	local bx, _, bw = ui.list.choicebox(self:rowbounds(index))
	if px < bx or px > bx + bw then return end
	return px < bx + bw / 2 and -1 or 1
end


-- change a slider row by a number of steps; true if the value changed
function ui.list.adjust(item, steps)
	local s = item.slider
	if not s or item.disabled then return false end
	local old = s.get()
	local new = math.max(s.min, math.min(s.max, old + steps * (s.step or 1)))
	if new == old then return false end
	s.set(new)
	return true
end


-- the value of the slider of row index at pointer x, or nil if not a slider
function ui.list:slidervalue(index, px)
	local item = self.items[index]
	if not item or not item.slider or item.disabled then return end
	local s = item.slider
	local tx, _, tw = ui.list.slidertrack(self:rowbounds(index))
	local t = math.max(0, math.min(1, (px - tx) / tw))
	local step = s.step or 1
	return s.min + math.floor((s.max - s.min) * t / step + 0.5) * step
end


-- default row: background, label, a hint line under it, and a tag chip
-- on the right (item.tag, eg; "saved")
-- how strongly a row's widget shows when its row isn't selected, and when
-- it isn't but is under the pointer
ui.list.widgetidle, ui.list.widgethover = 0.35, 0.6

function ui.list.drawitem(item, x, y, w, h, active, hovered, alpha)
	local c, f = ui.theme.colors, ui.theme.fonts
	if not active then
		ui.color(hovered and c.rowhover or c.row, alpha)
		love.graphics.rectangle("fill", x, y, w, h, ui.theme.radius.row, ui.theme.radius.row)
	end

	love.graphics.setFont(f.item)
	if active and ui.world() then
		-- on the cursor's platform: shadowed white
		ui.shadowprint(item[1] or "", x + 22, y + 6, c.text, alpha)
	else
		ui.color(active and c.textactive or c.text, (item.disabled and 0.38 or 1) * (alpha or 1))
		love.graphics.print(item[1] or "", x + 22, y + 6)
	end

	if item.hint and not item.disabled then
		love.graphics.setFont(f.body)
		if active and ui.world() then
			ui.shadowprint(item.hint, x + 22, y + 30, c.subtitleworld, alpha)
		else
			ui.color(active and c.hintactive or c.textfaint, alpha)
			love.graphics.print(item.hint, x + 22, y + 30)
		end
	end

	if item.tag then
		local font = f.small
		local tw, th = font:getWidth(item.tag) + 12, font:getHeight() + 4
		ui.key(item.tag, x + w - 22 - tw, y + math.floor((h - th) / 2), font, (item.disabled and 0.38 or 1) * (alpha or 1))
	end

	-- a row's widget (choice, slider) shows faintly until the row is
	-- selected, a little more under the pointer
	local walpha = (alpha or 1) * (active and 1 or hovered and ui.list.widgethover or ui.list.widgetidle)

	if item.choice then
		ui.list.drawchoice(item, x, y, w, h, active, walpha)
	end

	if item.slider then
		local s = item.slider
		local value = s.get()
		local tx, ty, tw = ui.list.slidertrack(x, y, w, h)
		local onplatform = active and ui.world()
		ui.slider(tx, ty, tw, (value - s.min) / (s.max - s.min), active and not onplatform, walpha)
		love.graphics.setFont(f.body)
		local label = s.format and s.format(value) or tostring(value)
		if onplatform then
			ui.shadowprint(label, x, ty - f.body:getHeight() / 2, c.text, walpha, w - 22, "right")
		else
			ui.color(active and c.textactive or c.value, walpha)
			love.graphics.printf(label, x, ty - f.body:getHeight() / 2, w - 22, "right")
		end
	end
end


-- a choice row's value (item.choice.get()) in a dark well, between
-- left and right arrows, to show left / right step through the choices
function ui.list.drawchoice(item, x, y, w, h, active, alpha)
	local c, f = ui.theme.colors, ui.theme.fonts
	local bx, by, bw = ui.list.choicebox(x, y, w, h)
	local onplatform = active and ui.world()
	local a = (item.disabled and 0.38 or 1) * (alpha or 1)
	local pad = 12

	-- the well, as under a slider's track
	if ui.world() then
		love.graphics.setColor(0.05, 0.05, 0.06, 0.85 * a * ui.alpha)
	else
		ui.color(c.chip, a)
	end
	love.graphics.rectangle("fill", bx, by - pad, bw, pad * 2, pad, pad)
	if ui.world() then
		love.graphics.setColor(0, 0, 0, 0.6 * a * ui.alpha)
		love.graphics.setLineWidth(1.5)
		love.graphics.rectangle("line", bx, by - pad, bw, pad * 2, pad, pad)
		love.graphics.setLineWidth(1)
	end

	local colour = onplatform and c.text or active and c.textactive or c.value

	-- the arrows, while there is a choice
	local ah, aw = 5, 6
	if not item.disabled then
		ui.color(colour, a)
		local lx, rx = bx + pad, bx + bw - pad
		love.graphics.polygon("fill", lx - aw / 2, by, lx + aw / 2, by - ah, lx + aw / 2, by + ah)
		love.graphics.polygon("fill", rx + aw / 2, by, rx - aw / 2, by - ah, rx - aw / 2, by + ah)
	end

	-- the value, shortened to fit between them
	local font = f.body
	love.graphics.setFont(font)
	local room = bw - pad * 2 - aw * 2 - 12
	local text = tostring(item.choice.get())
	if font:getWidth(text) > room then
		while #text > 1 and font:getWidth(text .. "...") > room do
			text = text:sub(1, -2)
		end
		text = text .. "..."
	end
	local ty = math.floor(by - font:getHeight() / 2)
	if onplatform then
		ui.shadowprint(text, bx, ty, c.text, a, bw, "center")
	else
		ui.color(colour, a)
		love.graphics.printf(text, bx, ty, bw, "center")
	end
end


-- a thin scroll bar on the right edge, when there is more than fits: its
-- track's x, y, w, h and the thumb's y and height; nil if all fit
function ui.list:scrollbar()
	local max = self:maxscroll()
	if max <= 0 then return end
	local th = math.max(24, self.h * self.h / (self.h + max))
	local ty = self.y + (self.h - th) * math.max(0, math.min(1, self.scroll / max))
	return self.x + self.w + 4, self.y, 4, self.h, ty, th
end


-- true if px, py is on the scroll bar (or near it, to be easy to grab)
function ui.list:overscrollbar(px, py)
	local x, y, w, h = self:scrollbar()
	return x ~= nil and px >= x - 4 and px <= x + w + 4 and py >= y and py <= y + h
end


-- scroll so the thumb's centre is at screen y (a click or drag on the bar)
function ui.list:scrollbarto(py)
	local _, y, _, h, _, th = self:scrollbar()
	-- no room to move the thumb (a list barely taller than it)
	if not y or h - th <= 0 then return end
	local k = math.max(0, math.min(1, (py - y - th / 2) / (h - th)))
	self.scroll_target = k * self:maxscroll()
	self:clampscroll()
end


function ui.list:drawscrollbar(alpha)
	local x, y, w, h, ty, th = self:scrollbar()
	if not x then return end
	local c = ui.theme.colors
	ui.color(c.chip, alpha)
	love.graphics.rectangle("fill", x, y, w, h, 2, 2)
	ui.color(c.value, alpha)
	love.graphics.rectangle("fill", x, ty, w, th, 2, 2)
end


-- cursor, then the visible rows clipped to the list
function ui.list:draw(drawitem, alpha)
	drawitem = drawitem or ui.list.drawitem

	-- the cursor's glow reaches 6px left/right and 4px above/below the list,
	-- plus a pixel for the eased (fractional) cursor position; a platform
	-- cursor's surface (grass) reaches half its height above the top row
	local above = 5
	local m = ui.theme.material
	if ui.world() and m.surface then
		above = math.max(above, math.ceil(platforms.grass[m.surface]:getHeight() / 2) + 1)
	end
	love.graphics.setScissor(self.x - 7, self.y - above, self.w + 14, self.h + 5 + above)
	self:drawcursor(alpha)

	love.graphics.setScissor(self.x, self.y, self.w, self.h)
	for i, item in ipairs(self.items) do
		local x, y, w, h = self:rowbounds(i)
		if y + h > self.y and y < self.y + self.h then
			drawitem(item, x, y, w, h, i == self.selected, i == self.hover, alpha)
		end
	end
	love.graphics.setScissor()
end
