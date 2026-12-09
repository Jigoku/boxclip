-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

-- what the editor draws for selecting: the selection box (or a shaped
-- platform's outline), what a click would place, the pointer, and the
-- squares on swing pivots


function editor:drawcursor()
	-- a form draws the pointer above itself instead (see editor:draw)
	if self:modal() then return end

	-- detach camera so cursor doesn't scale in size
	camera:detach()

	-- at the pointer itself (the grid's crosshair and the placement
	-- outline show where it snaps to), or on a shape's handle
	local x,y = camera:toCameraCoords(self:cursorat())

	-- draw the cursor: while shaping, the hand over a handle or edge
	local cur = self.mouse.cur
	if self.shaping then cur = (self.shapedrag or self.shapehover) and 2 or 1 end
	love.graphics.setColor(1,1,1,1)
	love.graphics.draw(self.mouse.cursors[cur], x-self.mouse.hotspotx,y-self.mouse.hotspoty)

	camera:attach()

end


function editor:drawselbox()
	if self.drawsel and not self.is_selected then
		--outline of the area being dragged out, for draggable types
		if self:isdraggable() then
			love.graphics.setColor(0,1,1,1)
			love.graphics.rectangle("line",
				self:dragarea(self.mouse.pressed.x, self.mouse.pressed.y, self.mouse.x, self.mouse.y))
		end

	elseif not self.is_selected and not self.dragging and not self:modal() and not self:isdraggable() then
		--outline of what a click would place
		local x, y, w, h = self:placebox()
		if x then
			x, y = self:snap(self.mouse.x) + x, self:snap(self.mouse.y) + y
			-- a dark edge under a light line, to show on any background
			local lw = love.graphics.getLineWidth()
			love.graphics.setLineWidth(3)
			love.graphics.setColor(0,0,0,0.35)
			love.graphics.rectangle("line", x, y, w, h)
			love.graphics.setLineWidth(1)
			love.graphics.setColor(0,1,1,0.9)
			love.graphics.rectangle("line", x, y, w, h)
			love.graphics.setLineWidth(lw)
		end

	elseif self.selbox and self.entity_selected.points then
		--a shaped platform's outline
		local e = self.entity_selected
		local lw = love.graphics.getLineWidth()
		love.graphics.setLineWidth(3)
		love.graphics.setColor(0,0.9,0,1)
		love.graphics.push()
		love.graphics.translate(e.x, e.y)
		love.graphics.polygon("line", e.points)
		love.graphics.pop()
		love.graphics.setLineWidth(lw)

	elseif self.selbox then
		--box around the selected entity
		local box = self.selbox
		local lw = love.graphics.getLineWidth()
		love.graphics.setLineWidth(3)
		--frame
		love.graphics.setColor(0,0.9,0,1)
		love.graphics.rectangle("line", box.x, box.y, box.w, box.h)

		--corner markers
		local size = 5
		love.graphics.setColor(0,1,0,1)
		for _, corner in ipairs({ {box.x, box.y}, {box.x+box.w, box.y}, {box.x, box.y+box.h}, {box.x+box.w, box.y+box.h} }) do
			love.graphics.rectangle("fill", corner[1]-size/2, corner[2]-size/2, size, size)
		end
		love.graphics.setLineWidth(lw)
	end
end


-- a yellow square on the pivot of everything that swings (platforms,
-- spikeballs): the area a click selects it by (editor:bounds), to drag
-- it from. The selection's green box is drawn over it
editor.pivotcolour = { 1, 0.85, 0.15, 0.95 }
editor.pivotlists = { "platform", "enemy" }

function editor:drawpivots()
	local lw = love.graphics.getLineWidth()
	for _, name in ipairs(self.pivotlists) do
		for _, e in ipairs(world.entities[name] or {}) do
			if e.swing and e.xorigin then
				local x, y, w, h = self:bounds(e)
				-- a dark edge under the line, to show on any background
				love.graphics.setLineWidth(3)
				love.graphics.setColor(0, 0, 0, 0.35)
				love.graphics.rectangle("line", x, y, w, h)
				love.graphics.setLineWidth(1)
				love.graphics.setColor(self.pivotcolour)
				love.graphics.rectangle("line", x, y, w, h)
			end
		end
	end
	love.graphics.setLineWidth(lw)
end
