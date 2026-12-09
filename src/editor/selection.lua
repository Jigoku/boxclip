-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

-- selecting in the editor: what's under the pointer (editor:selection),
-- an entity's selectable area (editor:bounds), its name, and what's
-- behind it


function editor:clearsel()
	for _, group_name in ipairs(self.entorder) do
		for _, entity in ipairs(world.entities[group_name]) do
			entity.selected = false
		end
	end

	self.is_selected = false
	self.entity_selected = {}
	self.selectedlist = nil
	self.dragging = false
end


-- the selected entity, as found by selection(): its list name, its index
-- in world.entities[list], and the entity; nothing if none is selected
function editor:selected()
	local e, list = self.entity_selected, self.selectedlist
	if not (self.is_selected and e and list and world.entities[list]) then return end
	for i, other in ipairs(world.entities[list]) do
		if other == e then return list, i, e end
	end
end


-- true if the selected palette type is dragged out to size when placed
function editor:isdraggable()
	return self.entities[self.entsel].drag ~= nil
end


-- centred panel listing every editor key
-- selectable area of an entity, as x, y, w, h
-- must not change while an entity animates in place, or the selection
-- box moves and hit testing changes under the cursor; types whose
-- position or size animates define :selectbounds(e) to return a fixed area
function editor:bounds(e)
	local def = entities:owner(e)
	local owner = def and def.module
	if owner and owner.selectbounds then
		local x, y, w, h = owner:selectbounds(e)
		if x then return x, y, w, h end
	end

	if e.movex then
		--moving entity: the whole horizontal path
		return e.xorigin, e.y, e.movedist+e.w, e.h
	elseif e.movey then
		--moving entity: the whole vertical path
		return e.xorigin, e.yorigin, e.w, e.h+e.movedist
	elseif e.swing then
		--swinging entity: the pivot
		local origin = chainlink.textures["origin"]
		return e.xorigin-origin:getWidth()/2, e.yorigin-origin:getHeight()/2,
			origin:getWidth(), origin:getHeight()
	end

	--static entity
	return e.x, e.y, e.w, e.h
end


function editor:selection()
	if not editing then return false end

	-- Keep the active selection fixed while dragging. Re-running hit testing
	-- against the moving entity creates a snapping feedback loop.
	if self.dragging then return end

	-- no need to find a selection if we are placing a new entity
	if self.placing then return end

	-- nor while shaping a platform: it's the only one
	if self.shaping then return end

	self:clearsel()

	-- the pointer itself, where the cursor is drawn (not its snapped point)
	local px = self.mouse.rawx or self.mouse.x
	local py = self.mouse.rawy or self.mouse.y

	-- nothing selected until an entity under the pointer is found
	self.selbox = nil
	self.selname = "null"
	self.mouse.cur = 1

	local best, bestlist = self:entityat(px, py)
	if not best then return end

	local bx, by, bw, bh = self:bounds(best)
	best.selected = true
	self.is_selected = true
	self.entity_selected = best
	self.selectedlist = bestlist
	self.selname = self:entname(best)
	self.selbox = { x = bx, y = by, w = bw, h = bh }
	self.mouse.cur = 2 -- selection cursor

	local def = entities.lists[bestlist]
	if def and def.select then def.select(best) end
end


-- the entity in view at world x, y drawn on top, and its list
function editor:entityat(x, y)
	for _, list in ipairs(self.entorder) do
		-- reverse: the entity drawn last (on top) first
		for _, e in ripairs(world.entities[list]) do
			if world:inview(e) and self:onentity(e, x, y) then return e, list end
		end
	end
end


-- true if world x, y is on entity e: in its selectable area, its right
-- and bottom edges not (so a click on them can place the next thing
-- alongside); a shaped platform by its outline, so the empty corners of
-- its box find what's behind
function editor:onentity(e, x, y)
	if e.points then return collision.inpoly(e, x, y) end
	local bx, by, bw, bh = self:bounds(e)
	return x >= bx and x < bx + bw and y >= by and y < by + bh
end


-- an entity's name as the editor shows it: its list's label(e), if any
function editor:entname(e)
	local def = entities:owner(e)
	if def and def.label then return def.label(e) end
	return e.type or e.group
end


-- B (behind): the entity under the pointer, by its list's behind(e) hook
-- (eg; a platform solid or one-way); over nothing it does nothing
function editor:behind()
	local _, _, e = self:selected()
	local def = e and entities:owner(e)
	if not (def and def.behind) then return end
	def.behind(e)
	self.selname = self:entname(e)
end
