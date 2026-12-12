-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

--[[
	Link mode: K over an entity whose list has a link hook (a gate) starts
	it, a line from it to the pointer. K or a click over another entity
	links them (def.link(e, target)); one the hook refuses (a gate takes
	only an enemy that can be killed) is said in a toast, and linking goes
	on. K or a click on nothing links it to nothing (a gate: none, so it
	stays shut). Escape or a right click cancels. A link changes the map's
	text, so it's an undo step as any other change is.

	While editing, each entity whose list has a links hook draws a dashed
	line to each entity it's linked to (def.links(e))
--]]

editor.linking = nil     -- the entity a link is being made from
editor.linklist = nil    -- its list in world.entities
editor.linkpress = false -- a press that linked: its release is ignored
editor.linkdash = 10     -- px on screen: a link line's dashes, and the gaps between
editor.linkgap = 6


-- K: start linking from the entity under the pointer
function editor:startlink()
	local list, _, e = self:selected()
	local def = list and entities.lists[list]
	if not (def and def.link) then return end
	self.linking, self.linklist = e, list
	self.dragging = false
	console:debug("editor", "linking a %s", list)
end


-- link the entity being linked to target (nil: to nothing); refused, a
-- toast says why and linking goes on
function editor:linkto(target)
	local e, def = self.linking, entities.lists[self.linklist]
	local ok, why = def.link(e, target)
	if ok == false then
		self:notice({ why or "Those can't be linked" })
		return false
	end
	self:endlink()
	console:debug("editor", "linked a %s to %s", self.linklist or "?", target and (target.type or target.group) or "nothing")
	return true
end


function editor:endlink()
	self.linking, self.linklist = nil, nil
end


-- the entity under the pointer to link to (the hook refuses the one
-- linked from)
function editor:linktarget()
	return (self:entityat(self.mouse.rawx or self.mouse.x, self.mouse.rawy or self.mouse.y))
end


-- keys while linking (it has them all, but the camera's held keys)
function editor:linkkey(key)
	if key == self.binds.link then
		self:linkto(self:linktarget())
	elseif key == binds.exit then
		self:endlink()
	elseif key == self.binds.edittoggle then
		-- cancelled, and on to play testing, as F1 does anywhere in the editor
		self:endlink()
		self:keypressed(key)
	elseif key == self.binds.helptoggle then
		self.showhelpmenu = not self.showhelpmenu
	end
end


-- a mouse press while linking: a click links, a right click cancels
function editor:linkpressed(button)
	self.linkpress = true
	if button == 1 then
		self:linkto(self:linktarget())
	elseif button == 2 then
		self:endlink()
	end
end


-- linking ends if the editing does, or what's linked from is gone
function editor:updatelink()
	local e = self.linking
	if not e then return end
	if not editing then self:endlink() return end
	for _, other in ipairs(world.entities[self.linklist] or {}) do
		if other == e then return end
	end
	self:endlink()
end


-- a dashed line from x1, y1 to x2, y2, in the world (dashes sized on
-- screen)
local function dashed(x1, y1, x2, y2)
	local dx, dy = x2 - x1, y2 - y1
	local len = math.sqrt(dx * dx + dy * dy)
	if len == 0 then return end
	local s = 1 / camera.scale
	local dash, step = editor.linkdash * s, (editor.linkdash + editor.linkgap) * s
	local ux, uy = dx / len, dy / len
	local d = 0
	while d < len do
		local e = math.min(len, d + dash)
		love.graphics.line(x1 + ux * d, y1 + uy * d, x1 + ux * e, y1 + uy * e)
		d = d + step
	end
end


local function middle(e)
	return e.x + e.w / 2, e.y + e.h / 2
end


-- each link drawn, and the one being made to the pointer (in the world,
-- inside the camera)
function editor:drawlinks()
	love.graphics.push("all")
	love.graphics.setLineWidth(2 / camera.scale)
	ui.color(ui.theme.colors.accent)
	for list, def in pairs(entities.lists) do
		if def.links then
			for _, e in ipairs(world.entities[list]) do
				local x1, y1 = middle(e)
				for _, target in ipairs(def.links(e)) do
					local x2, y2 = middle(target)
					dashed(x1, y1, x2, y2)
				end
			end
		end
	end
	if self.linking then
		local x1, y1 = middle(self.linking)
		ui.color(ui.theme.colors.cursor)
		dashed(x1, y1, self.mouse.rawx or self.mouse.x, self.mouse.rawy or self.mouse.y)
	end
	love.graphics.pop()
end


-- the hint while linking, at the top (on screen)
function editor:drawlinkhint(x, y, f)
	ui.toast({ { key = "Click" }, "or", { key = editor:keyname(self.binds.link) },
		"on what to link it to, on nothing for none,", { key = "Esc" }, "cancels" }, x, y, 1, f)
end
