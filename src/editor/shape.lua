-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

--[[
	Shape mode: Q over a platform (or anything registered with a shape
	module: a hole) shows a handle on each of its corners. ] adds handles
	along its edges, the same distance apart on every edge: half its
	longest edge, then halved again at each level (editor.shapelevel), and
	[ goes back towards just the corners. Everything else is dimmed while
	shaping (editor:drawshapefog). Drag a handle to move its point (snapped to the grid,
	or free with Shift); a click on an edge adds a point there, and a right
	click on a handle removes it. Ctrl+click adds a handle to the
	selection or takes it out, and a box dragged from empty space selects
	the handles in it (with Ctrl, adds them): dragging a selected handle
	moves them all, and a right click on one removes them all. A move that
	would make the outline cross itself is refused. Q, Escape or F1 (which
	goes on to play testing) ends it: points in a straight line with
	their neighbours are dropped, and a shape left a rectangle is one again
	(platforms:unshape). See platforms:reshape for what an outline is.

	What can be shaped is given by its registration (entities:register):
	def.shape, a module with refit(e), reshape(e) and unshape(e), as
	platforms and holes have. Its entities have x, y, w, h, and points,
	local to x, y, when shaped
--]]

editor.shaping = nil    -- the platform (or hole) being shaped
editor.shaper = nil     -- its shape module (def.shape)
editor.shapelist = nil  -- its list in world.entities
editor.shapelevel = 0   -- 0: corners only; each level halves the handles' spacing
editor.shapegap = 10    -- px: handles are never closer than this along an edge
editor.shapefog = { 0.12, 0.12, 0.14, 0.7 } -- over everything but what's shaped
editor.shapedrag = nil  -- the index (of its x) of the point being dragged
editor.shapesel = {}    -- the points selected: index of its x -> true
editor.shapebox = nil   -- a selection box being dragged: { x0, y0, x1, y1, add = Ctrl held }, in the world
editor.shapehover = nil -- the point under the pointer, or { edge = i }
editor.shapebad = 0     -- seconds left of a refused move's flash
editor.note = nil  -- a line shown a moment (eg; why it can't be shaped)
editor.notetime = 0
editor.shapehandle = 7  -- px, a handle's radius on screen
editor.shapemagnet = 18 -- px on screen: a handle this near the pointer is under it, and the cursor jumps to it


-- points with more along each edge, at most step px apart (none with no
-- step); and which of them (by point, not by index in points) were the
-- outline's own, not along an edge
local function subdivide(points, step)
	local out, corner = {}, {}
	local n = #points
	for i = 1, n, 2 do
		local j = i + 2 > n and 1 or i + 2
		local ax, ay, bx, by = points[i], points[i + 1], points[j], points[j + 1]
		table.insert(out, ax); table.insert(out, ay)
		corner[#out / 2] = true
		local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
		local k = step and math.max(1, math.ceil(len / step - 0.01)) or 1
		for m = 1, k - 1 do
			table.insert(out, math.round(ax + (bx - ax) * m / k))
			table.insert(out, math.round(ay + (by - ay) * m / k))
			corner[#out / 2] = false
		end
	end
	return out, corner
end


-- points without those in a straight line between their neighbours
local function simplify(points)
	local p = { unpack(points) }
	local removed = true
	while removed and #p > 6 do
		removed = false
		local n = #p
		for i = 1, n, 2 do
			local h = i - 2 < 1 and n - 1 or i - 2
			local j = i + 2 > n and 1 or i + 2
			local ax, ay, bx, by, cx, cy = p[h], p[h + 1], p[i], p[i + 1], p[j], p[j + 1]
			local cross = (bx - ax) * (cy - by) - (by - ay) * (cx - bx)
			local dot = (bx - ax) * (cx - bx) + (by - ay) * (cy - by)
			if math.abs(cross) < 0.5 and dot >= 0 then
				table.remove(p, i + 1); table.remove(p, i)
				removed = true
				break
			end
		end
	end
	return p
end


-- true if points are just the corners of a w x h box at 0, 0
local function isbox(points, w, h)
	if #points ~= 8 then return false end
	for i = 1, 8, 2 do
		local x, y = points[i], points[i + 1]
		if not ((x == 0 or x == w) and (y == 0 or y == h)) then return false end
	end
	return true
end


-- a selection (index of a point's x -> true) with the points from index
-- at on moved along by d (2 a point; -2 for one removed before them)
local function reindex(sel, at, d)
	local out = {}
	for i in pairs(sel) do out[i >= at and i + d or i] = true end
	return out
end


-- a line shown at the top for a moment (eg; why it can't be shaped, or
-- an undo)
function editor:notice(parts)
	self.note, self.notetime = parts, 2.5
end


-- Q: start shaping the platform under the pointer
function editor:startshape()
	local list, _, e = self:selected()
	local def = list and entities.lists[list]
	if not (def and def.shape) then return end
	if e.swing then
		self:notice({ "A swinging platform can't be shaped yet" })
		return
	end
	-- the whole session is one undo step (ended in endshape)
	self:beginchange("shape")
	local points = e.points or { 0, 0, e.w, 0, e.w, e.h, 0, e.h }
	self.shapelevel = 0
	e.points, self.shapecorner = subdivide(simplify(points))
	self.shaper, self.shapelist = def.shape, list
	self.shaper:reshape(e)
	self:clearsel()
	self.selbox, self.selname = nil, "null"
	self.shaping = e
	self.shapedrag, self.shapehover = nil, nil
	self.shapesel, self.shapebox = {}, nil
	self.dragging, self.drawsel = false, false
	console:debug("editor", "shaping a platform: %d points", #e.points / 2)
end


-- out of shape mode, the outline left as it is: on a new map (world:init),
-- where the platform being shaped is gone
function editor:dropshape()
	self.shaping, self.shapedrag, self.shapehover = nil, nil, nil
	self.shapesel, self.shapebox = {}, nil
end


-- Q, Escape or F1: done; straight runs of points dropped, and a box made a
-- rectangle again
function editor:endshape()
	local e = self.shaping
	self:dropshape()
	if not e or not e.points then self:endchange() return end
	e.points = simplify(e.points)
	self.shaper:refit(e)
	if isbox(e.points, e.w, e.h) then
		self.shaper:unshape(e)
	else
		self.shaper:reshape(e)
	end
	-- (a platform's collision shape, a rectangle or its outline)
	if e.shape then collision:newShape(e, e.group) end
	self:endchange()
	console:debug("editor", "shaped a %s: %s", e.group, e.points and (#e.points / 2 .. " points") or "a rectangle")
end


-- the handles' spacing at a level, for an outline (its own points): half
-- its longest edge at level 1, halved at each level after, down to
-- shapegap; nil at level 0 (corners only)
local function spacing(points, level)
	if level < 1 then return nil end
	local longest, n = 0, #points
	for i = 1, n, 2 do
		local j = i + 2 > n and 1 or i + 2
		longest = math.max(longest, math.sqrt((points[j] - points[i]) ^ 2 + (points[j + 1] - points[i + 1]) ^ 2))
	end
	return math.max(editor.shapegap, longest / 2 ^ level)
end


-- more or fewer handles along the edges ([ / ]): the outline's own points
-- stay, those along its straight edges are laid out again
function editor:reshapelevel(d)
	local e = self.shaping
	if not e or self.shapedrag or self.shapebox then return end
	local own = simplify(e.points)
	-- no further once the handles are shapegap apart
	if d > 0 and self.shapelevel > 0 and spacing(own, self.shapelevel) <= self.shapegap then return end
	self.shapelevel = math.max(0, self.shapelevel + d)
	self.shapespacing = spacing(own, self.shapelevel)
	e.points, self.shapecorner = subdivide(own, self.shapespacing)
	self.shapesel = {}
	self.shaper:reshape(e)
end


-- keys while shaping (it has them all, but the camera's held keys)
function editor:shapekey(key)
	if key == self.binds.shape or key == binds.exit then
		self:endshape()
	elseif key == self.binds.edittoggle then
		-- done, and on to play testing, as F1 does anywhere in the editor
		self:endshape()
		self:keypressed(key)
	elseif key == self.binds.decmovedist then
		self:reshapelevel(-1)
	elseif key == self.binds.incmovedist then
		self:reshapelevel(1)
	elseif key == self.binds.guidetoggle then
		self.gridscale = (self.gridscale + 1) % (self.gridscalemax + 1)
	elseif key == self.binds.helptoggle then
		self.showhelpmenu = not self.showhelpmenu
	end
end


-- the point (index of its x) or edge ({ edge = index }) near world x, y
-- (the pointer itself), nearest first: a point within shapemagnet px
function editor:shapeat(x, y)
	local e = self.shaping
	local p, n = e.points, #e.points
	local r = self.shapehandle * 1.4 / camera.scale
	local best, bestd
	for i = 1, n, 2 do
		local d = math.sqrt((p[i] + e.x - x) ^ 2 + (p[i + 1] + e.y - y) ^ 2)
		if d <= self.shapemagnet / camera.scale and (not bestd or d < bestd) then best, bestd = i, d end
	end
	if best then return best end
	for i = 1, n, 2 do
		local j = i + 2 > n and 1 or i + 2
		local nx, ny = self:nearestonline(x, y, p[i] + e.x, p[i + 1] + e.y, p[j] + e.x, p[j + 1] + e.y)
		local d = math.sqrt((nx - x) ^ 2 + (ny - y) ^ 2)
		if d <= r * 0.8 and (not bestd or d < bestd) then best, bestd = { edge = i }, d end
	end
	return best
end


-- where the cursor is drawn, in the world: on the handle dragged or
-- under the pointer while shaping, so what a click grabs shows; else at
-- the pointer
function editor:cursorat()
	local e, i = self.shaping, self.shapedrag
	if e and not i and type(self.shapehover) == "number" then i = self.shapehover end
	if e and i and e.points[i] then return e.points[i] + e.x, e.points[i + 1] + e.y end
	return self.mouse.rawx or self.mouse.x, self.mouse.rawy or self.mouse.y
end


-- the pointer's world position: snapped, or free with Shift held
function editor:shapepointer()
	if love.keyboard.isDown("lshift", "rshift") then
		return math.round(self.mouse.rawx or self.mouse.x), math.round(self.mouse.rawy or self.mouse.y)
	end
	return self.mouse.x, self.mouse.y
end


-- true if point b's edges fold back on each other (a, b, c in a line, c
-- back towards a, or on b): points by index of their x
local function folds(p, a, b, c)
	local ux, uy = p[b] - p[a], p[b + 1] - p[a + 1]
	local vx, vy = p[c] - p[b], p[c + 1] - p[b + 1]
	return math.abs(ux * vy - uy * vx) < 0.5 and ux * vx + uy * vy <= 0
end


-- move point i to world x, y, and the other selected points (if i is
-- one of them) as far, if the outline stays a shape; true if it did.
-- Points next to a moved one that it passes over going back along an edge
-- (eg; a corner dragged down its side over the handles there) are
-- dropped, and the indices of the moved points (and the dragged one) follow
function editor:shapemove(i, x, y)
	local e = self.shaping
	local before, corners, sel = { unpack(e.points) }, { unpack(self.shapecorner) }, self.shapesel
	local p = e.points
	local group = sel[i]
	local moved = group and sel or { [i] = true }
	local dx, dy = x - e.x - p[i], y - e.y - p[i + 1]
	for k in pairs(moved) do p[k], p[k + 1] = p[k] + dx, p[k + 1] + dy end
	while #p > 6 do
		local n, drop = #p, nil
		for k = 1, n, 2 do
			local h = k - 2 < 1 and n - 1 or k - 2
			local j = k + 2 > n and 1 or k + 2
			if not moved[k] and (moved[h] or moved[j]) and folds(p, h, k, j) then drop = k break end
		end
		if not drop then break end
		table.remove(p, drop); table.remove(p, drop)
		table.remove(self.shapecorner, (drop + 1) / 2)
		moved = reindex(moved, drop, -2)
		if drop < i then i = i - 2 end
	end
	if not collision.polyvalid(p) then
		e.points, self.shapecorner = before, corners
		self.shapebad = 0.3
		return false
	end
	-- the selection moved, or (just i moved) none left, as its indices may have changed
	self.shapesel = group and moved or {}
	if self.shapedrag then self.shapedrag = i end
	for k in pairs(moved) do self.shapecorner[(k + 1) / 2] = true end
	self.shaper:refit(e)
	self.shaper:reshape(e)
	self:syncentity(e)
	return true
end


-- true if Ctrl is held (a click or box adds to the selection)
local function ctrl()
	return love.keyboard.isDown("lctrl", "rctrl")
end


function editor:shapepressed(x, y, button)
	local e = self.shaping
	local at = self:shapeat(x, y)
	if button == 1 then
		if type(at) == "number" then
			if ctrl() then
				-- in or out of the selection, not dragged
				self.shapesel[at] = not self.shapesel[at] or nil
			else
				-- dragged: with the selection if it's in it, else alone
				if not self.shapesel[at] then self.shapesel = { [at] = true } end
				self.shapedrag = at
			end
		elseif at then
			-- a click on an edge: a point there, being dragged
			local px, py = self:shapepointer()
			local i = at.edge + 2
			table.insert(e.points, i, py - e.y)
			table.insert(e.points, i, px - e.x)
			table.insert(self.shapecorner, (i + 1) / 2, true)
			if collision.polyvalid(e.points) then
				self.shapedrag = i
				self.shapesel = { [i] = true }
				-- (it may be just outside the box: fitted to it now, not at
				-- the next move)
				self.shaper:refit(e)
				self.shaper:reshape(e)
				self:syncentity(e)
			else
				table.remove(e.points, i); table.remove(e.points, i)
				table.remove(self.shapecorner, (i + 1) / 2)
				self.shapebad = 0.3
			end
		else
			-- on nothing: a selection box
			self.shapebox = { x, y, x, y, add = ctrl() }
		end
	elseif button == 2 and type(at) == "number" then
		-- remove a point, or the selection if it's in it, keeping a
		-- shape of 3 or more
		local gone = self.shapesel[at] and self.shapesel or { [at] = true }
		local order = {}
		for i in pairs(gone) do table.insert(order, i) end
		if #e.points / 2 - #order < 3 then self.shapebad = 0.3 return end
		table.sort(order, function(a, b) return a > b end)
		local before, corners = { unpack(e.points) }, { unpack(self.shapecorner) }
		for _, i in ipairs(order) do
			table.remove(e.points, i); table.remove(e.points, i)
			table.remove(self.shapecorner, (i + 1) / 2)
		end
		if collision.polyvalid(e.points) then
			self.shapesel = {}
			self.shaper:refit(e)
			self.shaper:reshape(e)
			self:syncentity(e)
		else
			e.points, self.shapecorner = before, corners
			self.shapebad = 0.3
		end
	end
end


-- the selection box ended: the handles in it selected (added to the
-- selection with Ctrl), or, if it was just a click, none
function editor:shapeboxed()
	local b, e = self.shapebox, self.shaping
	self.shapebox = nil
	if not (b and e) then return end
	local x0, x1 = math.min(b[1], b[3]), math.max(b[1], b[3])
	local y0, y1 = math.min(b[2], b[4]), math.max(b[2], b[4])
	local sel = b.add and self.shapesel or {}
	-- a click (a box smaller than a handle on screen) only clears it
	if math.max(x1 - x0, y1 - y0) * camera.scale >= self.shapehandle then
		local p = e.points
		for i = 1, #p, 2 do
			local x, y = p[i] + e.x, p[i + 1] + e.y
			if x >= x0 and x <= x1 and y >= y0 and y <= y1 then sel[i] = true end
		end
	end
	self.shapesel = sel
end


function editor:shapemoved()
	local e = self.shaping
	if self.shapedrag then
		if not love.mouse.isDown(1) then
			self.shapedrag = nil
		else
			local x, y = self:shapepointer()
			local i = self.shapedrag
			if x ~= e.points[i] + e.x or y ~= e.points[i + 1] + e.y then self:shapemove(i, x, y) end
			return
		end
	end
	if self.shapebox then
		if not love.mouse.isDown(1) then
			self:shapeboxed()
		else
			self.shapebox[3] = self.mouse.rawx or self.mouse.x
			self.shapebox[4] = self.mouse.rawy or self.mouse.y
			self.shapehover = nil
			return
		end
	end
	self.shapehover = self:shapeat(self.mouse.rawx or self.mouse.x, self.mouse.rawy or self.mouse.y)
end


-- the release, at world x, y
function editor:shapereleased(x, y)
	self.shapedrag = nil
	if self.shapebox then
		self.shapebox[3], self.shapebox[4] = x, y
		self:shapeboxed()
	end
end


function editor:updateshape(dt)
	self.shapebad = math.max(0, self.shapebad - dt)
	self.notetime = math.max(0, self.notetime - dt)
	-- gone (eg; another map loaded, or play testing): stop
	local e = self.shaping
	if e and not editing then self:endshape() return end
	if e then
		for _, p in ipairs(world.entities[self.shapelist] or {}) do
			if p == e then return end
		end
		self.shaping, self.shapedrag = nil, nil
		self.shapesel, self.shapebox = {}, nil
		self:endchange()
	end
end


-- while shaping, a fog over the view, and what's being shaped drawn again
-- above it, so nothing hides it: a platform, or for a hole the platforms
-- it cuts (in the world, inside the camera; the grid and handles follow)
function editor:drawshapefog()
	local e = self.shaping
	if not e then return end
	love.graphics.push("all")
	love.graphics.origin()
	love.graphics.setColor(self.shapefog)
	love.graphics.rectangle("fill", 0, 0, love.graphics.getWidth(), love.graphics.getHeight())
	love.graphics.pop()
	love.graphics.setColor(1, 1, 1, 1)
	if self.shapelist == "platform" then
		platforms:drawone(e)
	else
		for _, p in ipairs(world.entities.platform) do
			if collision:check(p.x, p.y, p.w, p.h, e.x, e.y, e.w, e.h) then platforms:drawone(p) end
		end
	end
end


-- the outline and its handles, in the world (inside the camera)
function editor:drawshape()
	local e = self.shaping
	if not e then return end
	local p, n = e.points, #e.points
	local s = 1 / camera.scale
	local c = ui.theme.colors
	local bad = self.shapebad > 0

	love.graphics.push("all")
	love.graphics.setLineWidth(2 * s)
	for i = 1, n, 2 do
		local j = i + 2 > n and 1 or i + 2
		local hovered = type(self.shapehover) == "table" and self.shapehover.edge == i
		if bad then love.graphics.setColor(1, 0.25, 0.2, 1)
		elseif hovered then ui.color(c.value)
		else love.graphics.setColor(1, 1, 1, 0.85) end
		love.graphics.line(p[i] + e.x, p[i + 1] + e.y, p[j] + e.x, p[j + 1] + e.y)
	end
	for i = 1, n, 2 do
		local x, y = p[i] + e.x, p[i + 1] + e.y
		local r = self.shapehandle * s
		local active = self.shapedrag == i or self.shapehover == i
		local selected = self.shapesel[i]
		if active then r = r * 1.3 end
		love.graphics.setColor(0.08, 0.08, 0.1, 0.9)
		love.graphics.circle("fill", x, y, r + 2 * s)
		if selected then
			-- a ring around it, so selected and hovered differ
			ui.color(c.value)
			love.graphics.circle("line", x, y, r + 4 * s)
		end
		if active or selected then ui.color(c.value)
		else love.graphics.setColor(1, 1, 1, 1) end
		if self.shapecorner[(i + 1) / 2] then
			love.graphics.circle("fill", x, y, r)
		else
			love.graphics.circle("line", x, y, r * 0.7)
		end
	end
	local b = self.shapebox
	if b then
		love.graphics.setLineWidth(s)
		love.graphics.setColor(0, 1, 1, 1)
		love.graphics.rectangle("line", math.min(b[1], b[3]), math.min(b[2], b[4]), math.abs(b[3] - b[1]), math.abs(b[4] - b[2]))
	end
	love.graphics.pop()
end


-- the hint while shaping, or a moment's notice, or link mode's hint, at
-- the top (on screen)
function editor:drawshapehint()
	local f = ui.theme.fonts.body
	local x, y = love.graphics.getWidth() / 2, 70
	if self.shaping then
		ui.toast({ "Drag points,", { key = "Click" }, "adds,", { key = "Right click" }, "removes,",
			{ key = "Ctrl" }, "+", { key = "Click" }, "or a box selects,",
			{ key = editor:keyname(self.binds.decmovedist) }, { key = editor:keyname(self.binds.incmovedist) },
			self.shapelevel == 0 and "points: corners only," or ("points every " .. math.round(self.shapespacing) .. "px,"), { key = editor:keyname(self.binds.shape) }, "done" }, x, y, 1, f)
	elseif self.notetime > 0 then
		ui.toast(self.note, x, y, math.min(1, self.notetime * 2), f)
	elseif self.linking then
		self:drawlinkhint(x, y, f)
	end
end
