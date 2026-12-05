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
	a selectable, scrolling grid of square tiles with an animated cursor,
	the grid version of ui.list

		local grid = ui.grid.new()
		grid:setitems(items, selected)         -- any values; drawn by drawtile
		grid:geometry(x, y, w, h, minw, tile, gap) -- every frame, or when the layout changes
		grid:update(dt)                        -- eases scroll and cursor
		grid:draw(function(item, x, y, w, h, active, hovered) ... end)

	input stays with the owner: grid:move(dx, dy), grid:hit(px, py),
	grid:scrollby(rows); grid.selected is the selected index, grid.hover
	the one under the pointer (set by the owner, or 0)
--]]

ui.grid = {}
ui.grid.__index = ui.grid


function ui.grid.new()
	return setmetatable({
		items = {},
		selected = 1,
		hover = 0,
		scroll = 0,
		scroll_target = 0,
		cursor_x = nil,
		cursor_y = nil,
		pulse = 0,
		x = 0, y = 0, w = 0, h = 0, tile = 1, gap = 0, cols = 1, step = 1,
	}, ui.grid)
end


function ui.grid:setitems(items, selected)
	self.items = items
	self.selected = math.max(1, math.min(#items, selected or 1))
	self.scroll, self.scroll_target = 0, 0
	self.cursor_x = nil
	self:ensurevisible()
	self.scroll = self.scroll_target
end


-- tile: the height of a tile (its width fills the columns); the columns
-- are as many as fit tiles of minw
function ui.grid:geometry(x, y, w, h, minw, tile, gap)
	self.x, self.y, self.w, self.h = x, y, w, h
	self.gap = gap
	self.cols = math.max(1, math.floor((w + gap) / (minw + gap)))
	self.tilew = (w - gap * (self.cols - 1)) / self.cols
	self.tile = tile
	self.step = tile + gap
end


function ui.grid:rows()
	return math.ceil(#self.items / self.cols)
end


function ui.grid:tilebounds(index)
	local col = (index - 1) % self.cols
	local row = math.floor((index - 1) / self.cols)
	return math.floor(self.x + col * (self.tilew + self.gap)),
		self.y + row * self.step - self.scroll,
		math.floor(self.tilew), self.tile
end


function ui.grid:maxscroll()
	return math.max(0, self:rows() * self.step - self.gap - self.h)
end


function ui.grid:clampscroll()
	self.scroll_target = math.max(0, math.min(self.scroll_target, self:maxscroll()))
end


-- scroll so the selected tile is inside the grid
function ui.grid:ensurevisible()
	if #self.items == 0 then return end
	local top = math.floor((self.selected - 1) / self.cols) * self.step
	if top < self.scroll_target then
		self.scroll_target = top
	elseif top + self.tile > self.scroll_target + self.h then
		self.scroll_target = top + self.tile - self.h
	end
	self:clampscroll()
end


function ui.grid:scrollby(rows)
	self.scroll_target = self.scroll_target + rows * self.step
	self:clampscroll()
end


-- move the selection dx columns and dy rows, stopping at the ends;
-- true if it moved
function ui.grid:move(dx, dy)
	local count = #self.items
	if count == 0 then return false end
	local index = self.selected + dx + dy * self.cols
	if dy ~= 0 and (index < 1 or index > count) then
		-- off the top or bottom: to the first or last tile
		index = dy < 0 and 1 or count
	end
	index = math.max(1, math.min(count, index))
	if index == self.selected then return false end
	self.selected = index
	self:ensurevisible()
	return true
end


-- the index of the tile under px, py, or nil
function ui.grid:hit(px, py)
	if px < self.x or px >= self.x + self.w or py < self.y or py >= self.y + self.h then return end
	for i = 1, #self.items do
		local x, y, w, h = self:tilebounds(i)
		if px >= x and px < x + w and py >= y and py < y + h then return i end
	end
end


function ui.grid:update(dt)
	self.pulse = self.pulse + dt * 5
	self:clampscroll()
	self.scroll = self.scroll + (self.scroll_target - self.scroll) * math.min(1, dt * 14)

	local tx, ty = self:tilebounds(self.selected)
	ty = ty + self.scroll -- in the grid, not on screen
	if not self.cursor_x then
		self.cursor_x, self.cursor_y = tx, ty
	else
		local ease = math.min(1, dt * 16)
		self.cursor_x = self.cursor_x + (tx - self.cursor_x) * ease
		self.cursor_y = self.cursor_y + (ty - self.cursor_y) * ease
	end
end


-- the glowing cursor behind the selected tile
function ui.grid:drawcursor(alpha)
	if not self.cursor_x or #self.items == 0 then return end
	local c, r = ui.theme.colors, ui.theme.radius
	local glow = 0.55 + math.sin(self.pulse) * 0.12
	local x, y = self.cursor_x, self.cursor_y - self.scroll
	local w, h = math.floor(self.tilew), self.tile
	if ui.world() then
		-- a frame of moving platform around a well, so the tile's picture
		-- stays on a dark ground
		ui.platform(x - 4, y - 4, w + 8, h + 8, { compact = true, tint = ui.theme.material.move, alpha = alpha })
		ui.well(x + 3, y + 3, w - 6, h - 6, alpha)
		return
	end
	ui.color(c.cursorglow, glow * (alpha or 1))
	love.graphics.rectangle("fill", x - 5, y - 5, w + 10, h + 10, r.glow, r.glow)
	ui.color(c.cursor, glow * (alpha or 1))
	love.graphics.rectangle("fill", x, y, w, h, r.row, r.row)
end


-- a thin bar on the right edge when there is more than fits
function ui.grid:drawscrollbar(alpha)
	local max = self:maxscroll()
	if max <= 0 then return end
	local c = ui.theme.colors
	local x = self.x + self.w + 4
	local th = math.max(24, self.h * self.h / (self.h + max))
	local ty = self.y + (self.h - th) * (self.scroll / max)
	ui.color(c.chip, alpha)
	love.graphics.rectangle("fill", x, self.y, 4, self.h, 2, 2)
	ui.color(c.value, alpha)
	love.graphics.rectangle("fill", x, ty, 4, th, 2, 2)
end


-- cursor, then the visible tiles clipped to the grid, and a scroll bar
function ui.grid:draw(drawtile, alpha)
	-- room for the cursor's glow, or its frame and surface
	love.graphics.setScissor(self.x - 6, self.y - 14, self.w + 12, self.h + 20)
	self:drawcursor(alpha)
	love.graphics.setScissor(self.x - 6, self.y, self.w + 12, self.h)
	for i, item in ipairs(self.items) do
		local x, y, w, h = self:tilebounds(i)
		if y + h > self.y and y < self.y + self.h then
			drawtile(item, x, y, w, h, i == self.selected, i == self.hover, alpha)
		end
	end
	love.graphics.setScissor()
	self:drawscrollbar(alpha)
end
