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
	The toolbar: a strip along the bottom of the screen while editing, of
	label / value pairs. On the left, the map and what's in it (entities,
	and how many are in view; platforms, enemies, pickups); on the right,
	the selected entity, the pointer's world position, the grid and zoom.
	The entity panel and minimap sit above it (editor.toolbarh); clicks on
	it are ignored
--]]

editor.toolbarh = 26

-- lists counted on their own, after the total
editor.toolbarlists = { { "platform", "platforms" }, { "enemy", "enemies" }, { "pickup", "pickups" } }


-- true if screen x, y is on the toolbar (shown while editing)
function editor:overtoolbar(x, y)
	return editing and y >= love.graphics.getHeight() - self.toolbarh
end


-- entities in all, and in view
function editor:toolbarcounts()
	local w, h = love.graphics.getDimensions()
	local x1, y1 = camera:toWorldCoords(0, 0)
	local x2, y2 = camera:toWorldCoords(w, h)
	local total, inview = 0, 0
	for _, list in pairs(world.entities) do
		total = total + #list
		for _, e in ipairs(list) do
			if e.x and e.w and e.x < x2 and e.x + e.w > x1 and e.y < y2 and e.y + e.h > y1 then
				inview = inview + 1
			end
		end
	end
	return total, inview
end


-- the left and right groups of { label, value } pairs
function editor:toolbaritems()
	local total, inview = self:toolbarcounts()
	local left = {
		{ "map", world.map or "" },
		{ "entities", total .. "  (" .. inview .. " in view)" },
	}
	for _, l in ipairs(self.toolbarlists) do
		if world.entities[l[1]] then
			table.insert(left, { l[2], #world.entities[l[1]] })
		end
	end

	local right = {}
	local list, n, e = self:selected()
	if self.shaping then
		local s = self.shaping
		table.insert(right, { "shaping", #s.points / 2 .. " points  " .. math.round(s.w) .. "x" .. math.round(s.h) })
	elseif e then
		table.insert(right, { (e.type or e.group) .. "#" .. n,
			math.round(e.x) .. ", " .. math.round(e.y) .. "  " .. math.round(e.w or 0) .. "x" .. math.round(e.h or 0) })
	end
	table.insert(right, { "cursor", math.round(self.mouse.x) .. ", " .. math.round(self.mouse.y) })
	table.insert(right, { "grid", self:snapsize() .. (self.snapping and "" or " free") })
	table.insert(right, { "zoom", math.round(camera.scale * 100) .. "%" })
	return left, right
end


-- width of a group of pairs, drawn from x if given
local function group(items, x, y, font, alpha)
	local c = ui.theme.colors
	local gap, sep = 6, 22
	local w = 0
	for i, item in ipairs(items) do
		if i > 1 then
			if x then
				ui.color(c.rule or c.textfaint, alpha)
				love.graphics.rectangle("fill", x + w + sep / 2, y + 2, 1, font:getHeight() - 4)
			end
			w = w + sep
		end
		local label, value = item[1], tostring(item[2])
		if x then
			ui.color(c.textdim, alpha)
			love.graphics.print(label, x + w, y)
			ui.color(c.value, alpha)
			love.graphics.print(value, x + w + font:getWidth(label) + gap, y)
		end
		w = w + font:getWidth(label) + gap + font:getWidth(value)
	end
	return w
end


function editor:drawtoolbar()
	if not editing then return end
	local sw, sh = love.graphics.getDimensions()
	local h = self.toolbarh
	local y = sh - h
	local f = ui.theme.fonts.small
	local m = ui.theme.material
	local bar = m.titlebar or { 0.1, 0.1, 0.12 }

	love.graphics.setColor(bar[1], bar[2], bar[3], 0.96 * ui.alpha)
	love.graphics.rectangle("fill", 0, y, sw, h)
	love.graphics.setColor(0, 0, 0, 0.6 * ui.alpha)
	love.graphics.rectangle("fill", 0, y, sw, 1)

	love.graphics.setFont(f)
	local ty = y + math.floor((h - f:getHeight()) / 2)
	local left, right = self:toolbaritems()
	local pad = 12
	local rw = group(right, nil, ty, f)
	-- the right group wins: the left is clipped short of it
	love.graphics.setScissor(0, y, math.max(0, sw - rw - pad * 3), h)
	group(left, pad, ty, f)
	love.graphics.setScissor()
	group(right, sw - rw - pad, ty, f)
end
