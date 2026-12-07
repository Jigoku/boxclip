-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

-- the editor's overlays: the status box, entity coordinates, the
-- minimap, the texture and music menus, and toasts


-- a short message at the top of the screen (the "saved" toast)
function editor:toast(text, time)
	self.saved = { text = text, time = time or 2 }
end


function editor:drawmusicmenu()
	if self.musicmenuopacity > 0 then
		ui.toast("Music: " .. (world.mapmusic or "none"), love.graphics.getWidth() / 2, 12, self.musicmenuopacity)
	end
end


function editor:drawtexturesel()
	if self.texmenuopacity <= 0 then return end

	local c = ui.theme.colors
	local size, pad = self.texmenutexsize, self.texmenupadding
	local count = self.texmenuoffset * 2 + 1
	local x, y = 12, 12
	local w = size + pad * 2
	local h = count * size + (count - 1) * pad + pad * 2

	ui.alpha = self.texmenuopacity
	ui.panel(x, y, w, h, { compact = true, solid = true })

	local n = 0
	local sel = self.texmenusel or self.texturesel
	for i = sel - self.texmenuoffset, sel + self.texmenuoffset do
		local tx, ty = x + pad, y + pad + n * (size + pad)
		local texture = self.texlist[i]
		local none = i == 0 and self.texmenunone
		if type(texture) == "userdata" or none then
			ui.color(c.text)
			if none then
				-- an empty slot: no texture
				ui.color(c.text, 0.3)
				love.graphics.rectangle("line", tx, ty, size, size, 4, 4)
				love.graphics.setFont(ui.theme.fonts.small)
				love.graphics.printf("none", tx, ty + size / 2 - ui.theme.fonts.small:getHeight() / 2, size, "center")
			else
				love.graphics.draw(texture, tx, ty, 0, size / texture:getWidth(), size / texture:getHeight())
			end
			ui.key(tostring(i), tx + 4, ty + 4, ui.theme.fonts.mono)
			if i == sel then
				ui.color(c.cursor)
				love.graphics.setLineWidth(3)
				love.graphics.rectangle("line", tx - 1, ty - 1, size + 2, size + 2, 4, 4)
				love.graphics.setLineWidth(1)
			end
		else
			ui.color(c.text, 0.3)
			love.graphics.draw(self.errortex, tx, ty, 0, size / self.errortex:getWidth(), size / self.errortex:getHeight())
		end
		n = n + 1
	end
	ui.alpha = 1
end


-- top right: editing or play testing, and the current selection (its name
-- on the line below, so a long one fits the box)
function editor:drawstatus()
	local f = ui.theme.fonts
	local margin, pad = 12, 12
	local w = 210
	local rows = {}
	if editing then
		rows = {
			{ "selection", "" },
			{ "", self.selname or "" },
		}
	end
	local _, rows_h = ui.keyvaluesize(rows)
	-- play testing: how to get back to editing
	local back = { { key = self.binds.edittoggle:upper() }, "toggle editing" }
	local _, back_h = ui.keyline(back, nil, 0, f.small)
	local header_h = 20 + f.heading:getHeight()
	local h = header_h + (editing and rows_h + 18 or back_h + 12)

	local x = love.graphics.getWidth() - w - margin
	local y = game.fpsbox and (game.fpsbox.y + game.fpsbox.h + 8) or margin

	ui.panel(x, y, w, h, { compact = true, solid = true })
	local top = ui.heading(x, y, w, editing and "Editing" or "Play testing",
		{ { key = self.binds.helptoggle:upper() }, "help" }, nil, f.small)
	if editing then
		ui.well(x + 6, top - 4, w - 12, rows_h + 12)
		ui.keyvalue(rows, x + pad, top + 2, w - pad * 2)
	else
		ui.keyline(back, x + pad, top, f.small)
	end
end


function editor:drawmmap()
	love.graphics.setCanvas(self.mmapcanvas)
	love.graphics.clear()

	-- world x, y, w, h to the minimap, centred on the camera
	local scale = self.mmapscale
	local camx, camy = camera.x * scale, camera.y * scale
	local function rect(mode, e)
		love.graphics.rectangle(mode,
			(e.x * scale) - camx + self.mmapw / 2,
			(e.y * scale) - camy + self.mmaph / 2,
			e.w * scale, e.h * scale)
	end

	-- each list with a minimap colour (entities:register), in drawing order
	for _, def in ipairs(entities.drawn) do
		local colour = def.mmap
		if colour then
			if type(colour) == "table" then love.graphics.setColor(colour) end
			for _, e in ipairs(world.entities[def.list]) do
				if type(colour) == "function" then love.graphics.setColor(colour(e)) end
				rect("fill", e)
			end
		end
	end

	love.graphics.setColor(1,1,1,1)
	rect("line", player)

	love.graphics.setCanvas()

	local pad, margin = 6, 12
	local x = love.graphics.getWidth() - margin - self.mmapw - pad * 2
	local y = love.graphics.getHeight() - margin - self.mmaph - pad * 2 - (editing and self.toolbarh or 0)
	ui.panel(x, y, self.mmapw + pad * 2, self.mmaph + pad * 2, { compact = true, solid = true, accent = false })
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(self.mmapcanvas, x + pad, y + pad)

end


function editor:drawinfo(x,y)
	if not self.showinfo then return end

	local _, n, e = self:selected()
	if e and world:inview(e) then
		local lines = { "x " .. math.round(e.x) .. ", y " .. math.round(e.y) }
		if e.target then table.insert(lines, "to " .. e.target) end
		ui.tooltip(x - 25, y - 45, self:entname(e) .. "#" .. n, lines)
	end
end
