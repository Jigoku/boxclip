-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

-- the editor's overlays: the key strip, the status box, entity
-- coordinates, the minimap, the texture and music menus, and toasts


-- the key strip at the top left: the main keys, each a chip and what it
-- does; a click on one does what the key does (editor:runbind)
editor.keystripkeys = {
	{ "edittoggle", "Edit toggle" },
	{ "mapsettings", "Map settings" },
	{ "savemap", "Save map" },
}

-- where the key strip is: its panel { x, y, w, h } and each key's box
-- { x, y, w, h, bind, key, label }, from the bindings (a rebind shows)
function editor:keystrip()
	local f = ui.theme.fonts.small
	local r = ui.theme.radius.compact
	local gap, after, pad = 6, 14, 10
	local x, y = 12 + pad, 6
	local keyh = f:getHeight() + 10
	local items = {}
	for _, k in ipairs(self.keystripkeys) do
		local key = self:keyname(self.binds[k[1]])
		local w = f:getWidth(key) + 16 + gap + f:getWidth(k[2])
		items[#items + 1] = { x = x, y = y, w = w, h = keyh, bind = k[1], key = key, label = k[2] }
		x = x + w + after
	end
	-- its top above the screen, so only the bottom corners round
	local panel = { x = 12, y = -r, w = x - after + pad - 12, h = y + keyh + 6 + r }
	return panel, items
end

-- the screen y below the key strip (where the top's toasts and menus go)
function editor:keystripbottom()
	local panel = self:keystrip()
	return panel.y + panel.h + 8
end

-- the strip's key under screen x, y; true over the rest of its panel; nil
-- off it, or while a window is open (it's hidden then)
function editor:overkeystrip(x, y)
	if self:modal() then return nil end
	local panel, items = self:keystrip()
	if not ui.over(panel, x, y) then return nil end
	for _, item in ipairs(items) do
		if ui.over(item, x, y) then return item end
	end
	return true
end

function editor:drawkeystrip()
	if self:modal() then return end
	local f = ui.theme.fonts.small
	local panel, items = self:keystrip()
	ui.panel(panel.x, panel.y, panel.w, panel.h, { compact = true, solid = true })
	local hover = self:overkeystrip(love.mouse.getPosition())
	for _, item in ipairs(items) do
		local kw = ui.key(item.key, item.x, item.y, f)
		love.graphics.setFont(f)
		local c = ui.theme.colors
		ui.shadowprint(item.label, item.x + kw + 6, item.y + 5, hover == item and c.value or c.text)
	end
end


-- a short message at the top of the screen (the "saved" toast)
function editor:toast(text, time)
	self.saved = { text = text, time = time or 2 }
end


function editor:drawmusicmenu()
	if self.musicmenuopacity > 0 then
		ui.toast("Music: " .. (world.mapmusic or "none"), love.graphics.getWidth() / 2, self:keystripbottom(), self.musicmenuopacity)
	end
end


function editor:drawtexturesel()
	if self.texmenuopacity <= 0 then return end

	local c = ui.theme.colors
	local size, pad = self.texmenutexsize, self.texmenupadding
	local count = self.texmenuoffset * 2 + 1
	local x, y = 12, self:keystripbottom()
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
	-- top right: the help key, after "(paused)" while P has editing paused
	local hint = { { key = self.binds.helptoggle:upper() }, "help" }
	if editing and self.paused then table.insert(hint, 1, "(paused)") end
	local top = ui.heading(x, y, w, editing and "Editing" or "Play testing", hint, nil, f.small)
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

	self:drawmmappanel()
	local x, top = self:mmapbox()
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(self.mmapcanvas, x + (self:mmapbox(true)), top)

end


-- the minimap's panel, framed as the status box is: a heading with its key
-- (M) to hide it; hidden, only the heading, with the key to show it again
function editor:mmapheadh()
	return 20 + ui.theme.fonts.heading:getHeight()
end

-- where the minimap's panel is: x, the screen y its canvas starts, then
-- the panel's x, y, w, h. With pad true, only the canvas's side padding
function editor:mmapbox(pad)
	local p, margin = 6, 12
	if pad then return p end
	local f = ui.theme.fonts
	local headh = self:mmapheadh()
	local hint = { { key = self:keyname(self.binds.maptoggle) }, self.showmmap and "hide" or "show" }
	local hintw = ui.keyline(hint, nil, 0, f.small)
	local w = math.max(self.mmapw + p * 2, 12 + f.heading:getWidth("Minimap") + 16 + hintw + 12)
	local h = headh + (self.showmmap and self.mmaph + p or 4)
	local x = love.graphics.getWidth() - margin - w
	local y = love.graphics.getHeight() - margin - h - (editing and self.toolbarh or 0)
	return x + math.floor((w - self.mmapw - p * 2) / 2), y + headh, x, y, w, h, hint
end

function editor:drawmmappanel()
	local _, _, x, y, w, h, hint = self:mmapbox()
	ui.panel(x, y, w, h, { compact = true, solid = true, accent = false })
	ui.heading(x, y, w, "Minimap", hint, nil, ui.theme.fonts.small)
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
