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
	stateless drawing helpers; all positions are screen pixels
--]]

-- multiplies every colour's alpha; set it to fade a whole group of widgets
ui.alpha = 1


-- set a theme colour (or any {r,g,b,a}), with an extra alpha factor
function ui.color(c, a)
	love.graphics.setColor(c[1], c[2], c[3], (c[4] or 1) * (a or 1) * ui.alpha)
end


-- true where widgets draw the world look (not the console's flat one)
function ui.world()
	return not ui.flat
end


--[[
	a panel. In the world look, a platform (ui.platform); else a flat dark
	panel with an accent bar. opts (all optional):
		compact = true  smaller radius and shadow, for overlays and toasts
		flat = true     the flat panel in the world look too (debug overlays)
		accent = false  no accent bar (flat)
		shadow = false  no drop shadow
		solid = true    opaque fill (flat)
		fill            fill colour, instead of the theme's panel colour
		alpha           extra alpha factor
--]]
function ui.panel(x, y, w, h, opts)
	opts = opts or {}
	-- kept for a heading's title bar, which fits inside it
	ui.lastpanel = { x = x, y = y, w = w, h = h,
		r = opts.compact and ui.theme.radius.compact or ui.theme.radius.panel }
	if ui.world() and not opts.flat then
		ui.platform(x, y, w, h, { compact = opts.compact, alpha = opts.alpha, shadow = opts.shadow })
		return
	end
	local c, a = ui.theme.colors, opts.alpha
	local r = opts.compact and ui.theme.radius.compact or ui.theme.radius.panel
	local sx, sy = 10, 16
	local inset = 18
	if opts.compact then sx, sy, inset = 4, 6, 10 end

	if opts.shadow ~= false then
		ui.color(c.shadow, a)
		love.graphics.rectangle("fill", x + sx, y + sy, w, h, r, r)
	end

	if opts.fill then
		ui.color(opts.fill, a)
	elseif opts.solid then
		love.graphics.setColor(c.panel[1], c.panel[2], c.panel[3], (a or 1) * ui.alpha)
	else
		ui.color(c.panel, a)
	end
	love.graphics.rectangle("fill", x, y, w, h, r, r)

	ui.color(c.border, a)
	love.graphics.setLineWidth(1)
	love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, r, r)

	if opts.accent ~= false then
		ui.color(c.accent, a)
		love.graphics.rectangle("fill", x + inset, y, w - inset * 2, opts.compact and 3 or 4, 2, 2)
	end
end


-- large header of a full panel: eyebrow label, title, subtitle
function ui.header(x, y, eyebrow, title, subtitle)
	local c, f = ui.theme.colors, ui.theme.fonts
	-- on a textured panel, shadowed and a little brighter
	local function text(s, tx, ty, colour, bright)
		if ui.world() then
			ui.shadowprint(s or "", tx, ty, bright or colour)
		else
			ui.color(colour)
			love.graphics.print(s or "", tx, ty)
		end
	end

	love.graphics.setFont(f.eyebrow)
	text(eyebrow, x + 28, y + 22, c.eyebrow, c.eyebrowworld)
	love.graphics.setFont(f.title)
	text(title, x + 28, y + 42, c.title)
	love.graphics.setFont(f.subtitle)
	text(subtitle, x + 30, y + 88, c.subtitle, c.subtitleworld)
end


--[[
	compact header for a small panel: a title on the left, an optional
	hint on the right (eg; the key that closes it): a string, or text
	with key chips (a list, as ui.keyline), and a rule below.
	hintfont: eg; the mono font, for key names the body font lacks (`)
	close: a window with a close button (ui.closebutton): leaves room for
	it, and draws the material's title bar if it has one
	returns the y where the panel's content starts
--]]
function ui.heading(x, y, w, title, hint, alpha, hintfont, close)
	local c, f = ui.theme.colors, ui.theme.fonts
	local pad = 12
	local hintw = close and w - 46 or w - pad
	local ry = y + 12 + f.heading:getHeight()

	-- a window's (one with an X): a darker title bar, if the material has
	-- one, inside the panel's rounded top, in place of the rule
	local bar = close and ui.world() and ui.theme.material.titlebar
	if bar then
		local p = ui.lastpanel
		if not (p and p.x == x and p.y == y) then p = { x = x, y = y, w = w, h = ry - y + 4, r = 0 } end
		love.graphics.push("all")
		love.graphics.stencil(function()
			love.graphics.rectangle("fill", p.x + 2, p.y + 2, p.w - 4, p.h - 4, p.r - 2, p.r - 2)
		end, "replace", 1)
		love.graphics.setStencilTest("greater", 0)
		love.graphics.setColor(bar[1], bar[2], bar[3], (alpha or 1) * ui.alpha)
		love.graphics.rectangle("fill", x, y, w, ry + 3 - y)
		love.graphics.setStencilTest()
		love.graphics.setColor(0, 0, 0, 0.5 * (alpha or 1) * ui.alpha)
		love.graphics.rectangle("fill", x + 2, ry + 3, w - 4, 1)
		love.graphics.pop()
	end

	love.graphics.setFont(f.heading)
	if ui.world() then
		ui.shadowprint(title, x + pad, y + 10, c.title, alpha)
	else
		ui.color(c.title, alpha)
		love.graphics.print(title, x + pad, y + 10)
	end

	if type(hint) == "table" then
		-- text and key chips, right-aligned, centred on the title
		local font = hintfont or f.small
		local lw, lh = ui.keyline(hint, nil, 0, font)
		ui.keyline(hint, x + hintw - lw, math.floor(y + 10 + f.heading:getHeight() / 2 - lh / 2), font, alpha)
	elseif hint then
		love.graphics.setFont(hintfont or f.small)
		if ui.world() then
			ui.shadowprint(hint, x, y + 13, c.subtitleworld, alpha, hintw, "right")
		else
			ui.color(c.textfaint, alpha)
			love.graphics.printf(hint, x, y + 13, hintw, "right")
		end
	end

	if not bar then ui.rule(x + pad, ry, w - pad * 2, alpha) end
	return ry + 8
end


-- a thin divider line
function ui.rule(x, y, w, alpha)
	ui.color(ui.theme.colors.rule, alpha)
	love.graphics.rectangle("fill", x, y, w, 1)
end


--[[
	key hint chips in a row, eg; {{keys = "Esc", action = "Back"}, ...}:
	each key on a crate, its action beside it; shrinks the gaps, then the
	text, to fit maxw
--]]
function ui.chips(hints, x, y, maxw, alpha)
	local c = ui.theme.colors
	local font = ui.theme.fonts.small
	love.graphics.setFont(font)
	local gap, after = 6, 14
	local total = 0
	for _, hint in ipairs(hints) do
		total = total + font:getWidth(hint.keys) + 16 + gap + font:getWidth(hint.action) + after
	end
	local scale = total > maxw and (maxw / total) or 1
	for _, hint in ipairs(hints) do
		x = x + math.floor((ui.key(hint.keys, x, y, font, alpha) + gap) * scale)
		if ui.world() then
			ui.shadowprint(hint.action, x, y + 5, c.text, alpha)
		else
			ui.color(c.chiptext, alpha)
			love.graphics.print(hint.action, x, y + 5)
		end
		x = x + math.floor((font:getWidth(hint.action) + after) * scale)
	end
end


--[[
	a line of text with key chips in it, eg; {"Press", {key = "F1"},
	"to edit"}: the text in font, centred on the chips; a key may name
	its own font (eg; {key = "`", font = mono}). Returns its width and
	height; draws it only when x is given
--]]
function ui.keyline(parts, x, y, font, alpha)
	local c, small = ui.theme.colors, ui.theme.fonts.small
	font = font or ui.theme.fonts.body
	local gap = 7
	local h = font:getHeight()
	for _, part in ipairs(parts) do
		if type(part) == "table" then h = math.max(h, (part.font or small):getHeight() + 10) end
	end
	local w = 0
	for i, part in ipairs(parts) do
		if i > 1 then w = w + gap end
		if type(part) == "table" then
			local kf = part.font or small
			if x then ui.key(part.key, x + w, y + math.floor((h - kf:getHeight() - 10) / 2), kf, alpha) end
			w = w + kf:getWidth(part.key) + 16
		else
			if x then
				local ty = y + math.floor((h - font:getHeight()) / 2)
				love.graphics.setFont(font)
				if ui.world() then
					ui.shadowprint(part, x + w, ty, c.text, alpha)
				else
					ui.color(c.text, alpha)
					love.graphics.print(part, x + w, ty)
				end
			end
			w = w + font:getWidth(part)
		end
	end
	return w, h
end


-- a key name on a crate, eg; in help lists; returns its width
function ui.key(text, x, y, font, alpha)
	local c = ui.theme.colors
	font = font or ui.theme.fonts.small
	love.graphics.setFont(font)
	local w = font:getWidth(text) + 16
	local h = font:getHeight() + 10
	ui.crate(x, y, w, h, alpha)
	ui.color(c.chipkey, alpha)
	love.graphics.print(text, x + 8, y + 5)
	return w
end


--[[
	rows of label / value pairs: {{"fps", 60}, {"ram", "12kB"}, ...}
	labels dim, values in the accent hue. returns the height used
--]]
function ui.keyvalue(rows, x, y, w, font, alpha)
	local c = ui.theme.colors
	font = font or ui.theme.fonts.mono
	love.graphics.setFont(font)
	local lh = font:getHeight() + 3
	for i, row in ipairs(rows) do
		local ry = y + (i - 1) * lh
		ui.color(c.textdim, alpha)
		love.graphics.print(row[1], x, ry)
		ui.color(row.color or c.value, alpha)
		love.graphics.printf(tostring(row[2]), x, ry, w, "right")
	end
	return #rows * lh
end


--[[
	a horizontal slider: a track filled up to value (0 - 1) and a knob.
	on = true when drawn on the selection cursor (darker colours)
--]]
function ui.slider(x, y, w, value, on, alpha)
	local c = ui.theme.colors
	local h = 6
	value = math.max(0, math.min(1, value))
	if ui.world() then
		-- a dark well under the track, so it shows on a textured cursor
		local pad = 10
		love.graphics.setColor(0.05, 0.05, 0.06, 0.85 * (alpha or 1) * ui.alpha)
		love.graphics.rectangle("fill", x - pad - 2, y - pad, w + pad * 2 + 4, pad * 2, pad, pad)
		love.graphics.setColor(0, 0, 0, 0.6 * (alpha or 1) * ui.alpha)
		love.graphics.setLineWidth(1.5)
		love.graphics.rectangle("line", x - pad - 2, y - pad, w + pad * 2 + 4, pad * 2, pad, pad)
		love.graphics.setLineWidth(1)
	end
	ui.color(on and c.hintactive or c.chip, on and 0.35 * (alpha or 1) or alpha)
	love.graphics.rectangle("fill", x, y - h / 2, w, h, h / 2, h / 2)
	ui.color(on and c.textactive or c.value, alpha)
	love.graphics.rectangle("fill", x, y - h / 2, w * value, h, h / 2, h / 2)
	love.graphics.circle("fill", x + w * value, y, 8)
end


-- size of a compact panel that fits keyvalue rows
function ui.keyvaluesize(rows, minw, font)
	font = font or ui.theme.fonts.mono
	local w = minw or 0
	for _, row in ipairs(rows) do
		w = math.max(w, font:getWidth(row[1]) + font:getWidth(tostring(row[2])) + 24)
	end
	return w, #rows * (font:getHeight() + 3)
end


-- a short message centred on x, in a compact panel: a string, or text
-- with key chips (a list, as ui.keyline)
function ui.toast(text, cx, y, alpha, font)
	font = font or ui.theme.fonts.heading
	if type(text) == "table" then
		-- text with key chips (see ui.keyline)
		local lw, lh = ui.keyline(text, nil, 0, font)
		local w, h = lw + 40, lh + 22
		local x = math.floor(cx - w / 2)
		ui.panel(x, y, w, h, { compact = true, alpha = alpha })
		ui.keyline(text, x + 20, y + 11, font, alpha)
		return
	end
	local w = font:getWidth(text) + 40
	local h = font:getHeight() + 22
	local x = math.floor(cx - w / 2)
	ui.panel(x, y, w, h, { compact = true, alpha = alpha })
	love.graphics.setFont(font)
	if ui.world() then
		ui.shadowprint(text, x, y + 12, ui.theme.colors.text, alpha, w, "center")
	else
		ui.color(ui.theme.colors.text, alpha)
		love.graphics.printf(text, x, y + 12, w, "center")
	end
end


--[[
	a tooltip near x, y: a title line, then more lines in the mono font
	kept inside the screen
--]]
function ui.tooltip(x, y, title, lines, alpha)
	local c, f = ui.theme.colors, ui.theme.fonts
	local pad = 8
	local w = f.mono:getWidth(title)
	for _, line in ipairs(lines) do w = math.max(w, f.mono:getWidth(line)) end
	w = w + pad * 2
	local lh = f.mono:getHeight() + 3
	local h = lh * (#lines + 1) + pad * 2

	x = math.max(4, math.min(x, love.graphics.getWidth() - w - 4))
	y = math.max(4, math.min(y, love.graphics.getHeight() - h - 4))

	ui.panel(x, y, w, h, { compact = true, accent = false, alpha = alpha })
	if ui.world() then ui.well(x + 3, y + 3, w - 6, h - 6, alpha) end
	love.graphics.setFont(f.mono)
	ui.color(c.value, alpha)
	love.graphics.print(title, x + pad, y + pad)
	ui.color(c.textdim, alpha)
	for i, line in ipairs(lines) do
		love.graphics.print(line, x + pad, y + pad + lh * i)
	end
end


-- dims the whole screen, eg; behind a pause or game over panel
function ui.backdrop(alpha)
	ui.color(ui.theme.colors.backdrop, alpha)
	love.graphics.rectangle("fill", 0, 0, love.graphics.getWidth(), love.graphics.getHeight())
end


--[[
	form widgets: a text field, a choice with arrows either side, a button
	and a colour grid. focused = true draws the keyboard focus. Callers hit
	test the same x, y, w, h they draw at.
--]]

-- a focus ring around a form widget
local function focusring(x, y, w, h, alpha)
	ui.color(ui.theme.colors.cursor, alpha)
	love.graphics.setLineWidth(2)
	love.graphics.rectangle("line", x - 1, y - 1, w + 2, h + 2, ui.theme.radius.chip + 1, ui.theme.radius.chip + 1)
	love.graphics.setLineWidth(1)
end


-- a one line text box; the caret blinks at the end while focused, and
-- the start scrolls out of view when the text is wider than the box
function ui.field(x, y, w, h, text, focused, placeholder, alpha)
	local c, f = ui.theme.colors, ui.theme.fonts.body
	local r = ui.theme.radius.chip
	if ui.world() then
		ui.well(x, y, w, h, alpha)
	else
		ui.color(c.rowhover, alpha)
		love.graphics.rectangle("fill", x, y, w, h, r, r)
	end
	if focused then focusring(x, y, w, h, alpha) end

	love.graphics.setFont(f)
	local ty = y + math.floor((h - f:getHeight()) / 2)
	local inner = w - 20
	local tw = f:getWidth(text)
	love.graphics.setScissor(x + 6, y, w - 12, h)
	if text == "" and placeholder and not focused then
		ui.color(c.textfaint, alpha)
		love.graphics.print(placeholder, x + 10, ty)
	else
		local tx = x + 10 - math.max(0, tw - inner)
		ui.color(c.text, alpha)
		love.graphics.print(text, tx, ty)
		if focused and love.timer.getTime() % 1 < 0.6 then
			ui.color(c.cursor, alpha)
			love.graphics.rectangle("fill", tx + tw + 1, ty + 1, 2, f:getHeight() - 2)
		end
	end
	love.graphics.setScissor()
end


-- the arrows of a stepper: the left and right squares, h wide each
function ui.stepperarrows(x, y, w, h)
	return x, x + w - h
end


-- a value chosen with arrows either side, eg; "< sunny >"
function ui.stepper(x, y, w, h, text, focused, alpha)
	local c, f = ui.theme.colors, ui.theme.fonts.body
	local r = ui.theme.radius.chip
	if ui.world() then
		ui.well(x, y, w, h, alpha)
	else
		ui.color(c.rowhover, alpha)
		love.graphics.rectangle("fill", x, y, w, h, r, r)
	end
	if focused then focusring(x, y, w, h, alpha) end

	local lx, rx = ui.stepperarrows(x, y, w, h)
	local cy, s = y + h / 2, 5
	ui.color(focused and c.cursor or c.value, alpha)
	love.graphics.polygon("fill", lx + h / 2 + s / 2, cy - s, lx + h / 2 + s / 2, cy + s, lx + h / 2 - s, cy)
	love.graphics.polygon("fill", rx + h / 2 - s / 2, cy - s, rx + h / 2 - s / 2, cy + s, rx + h / 2 + s, cy)

	love.graphics.setFont(f)
	ui.color(c.text, alpha)
	love.graphics.printf(text, x + h, y + math.floor((h - f:getHeight()) / 2), w - h * 2, "center")
end


--[[
	a button. accent: true fills it in the accent hue; "confirm" (save,
	apply) green, "cancel" red, so they're told apart at a glance
--]]
function ui.button(x, y, w, h, text, focused, accent, alpha)
	local c, f = ui.theme.colors, ui.theme.fonts.body
	local r = ui.theme.radius.chip
	local primary = accent == true
	local hue = (accent == "confirm" or accent == "cancel") and c[accent]
	love.graphics.setFont(f)
	local ty = y + math.floor((h - f:getHeight()) / 2)
	if ui.world() then
		-- a small platform; the primary one in the cursor's colour, an
		-- accented one in its hue
		local m = ui.theme.material
		ui.platform(x, y, w, h, { compact = true, surface = false, alpha = alpha,
			tint = primary and m.move or hue or { m.tint[1] * 0.6, m.tint[2] * 0.6, m.tint[3] * 0.6 } })
		if focused then focusring(x, y, w, h, alpha) end
		ui.shadowprint(text, x, ty, c.text, alpha, w, "center")
		return
	end
	ui.color(primary and c.cursor or hue or c.rowhover, alpha)
	love.graphics.rectangle("fill", x, y, w, h, r, r)
	if focused then focusring(x, y, w, h, alpha) end
	ui.color(primary and c.textactive or c.text, alpha)
	love.graphics.printf(text, x, ty, w, "center")
end


--[[
	a grid of colour: image stretched over x, y, w, h, with a crosshair at
	u, v (0 - 1 across and down), drawn dark or light to show on the colour
--]]
function ui.colourgrid(image, x, y, w, h, u, v, alpha)
	local c = ui.theme.colors
	love.graphics.setColor(1, 1, 1, (alpha or 1) * ui.alpha)
	love.graphics.draw(image, x, y, 0, w / image:getWidth(), h / image:getHeight())
	ui.color(c.border, alpha)
	love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1)

	local cx, cy = math.floor(x + u * w) + 0.5, math.floor(y + v * h) + 0.5
	love.graphics.setScissor(x, y, w, h)
	for _, ring in ipairs({ { 0, 0, 0, 0.7, 3 }, { 1, 1, 1, 1, 1 } }) do
		love.graphics.setColor(ring[1], ring[2], ring[3], ring[4] * (alpha or 1) * ui.alpha)
		love.graphics.setLineWidth(ring[5])
		love.graphics.line(cx - 9, cy, cx - 3, cy)
		love.graphics.line(cx + 3, cy, cx + 9, cy)
		love.graphics.line(cx, cy - 9, cx, cy - 3)
		love.graphics.line(cx, cy + 3, cx, cy + 9)
	end
	love.graphics.setLineWidth(1)
	love.graphics.setScissor()
end


-- the boxes of a row of tabs from x, y, as {x, y, w, h} per label
function ui.tablayout(labels, x, y, font)
	font = font or ui.theme.fonts.body
	local boxes, h = {}, font:getHeight() + 14
	for i, label in ipairs(labels) do
		-- room for the signpost's point
		local w = font:getWidth(label) + 24 + math.floor(h / 2)
		boxes[i] = { x = x, y = y, w = w, h = h }
		x = x + w + 8
	end
	return boxes
end


-- a row of tabs (boxes from ui.tablayout) as signposts: the selected one
-- lit and raised, the hovered one a little lighter
function ui.tabs(labels, boxes, selected, hovered, alpha, font)
	local c = ui.theme.colors
	font = font or ui.theme.fonts.body
	love.graphics.setFont(font)
	for i, label in ipairs(labels) do
		local b = boxes[i]
		local by = ui.signpost(b.x, b.y, b.w, b.h, i == selected, i == hovered, alpha)
		local colour = i == selected and c.text or (i == hovered and c.text or c.textdim)
		ui.shadowprint(label, b.x + 12, by + 7, colour, alpha)
	end
end


-- where a window's close button goes: its top right corner, as
-- {x, y, w, h}
function ui.closebox(x, y, w)
	local size = 26
	return { x = x + w - size - 10, y = y + 8, w = size, h = size }
end


-- true if px, py is inside box ({x, y, w, h})
function ui.over(box, px, py)
	return box ~= nil and px >= box.x and px < box.x + box.w and py >= box.y and py < box.y + box.h
end


-- a close button (a box from ui.closebox) with a cross; lit when hovered
function ui.closebutton(box, hovered, alpha)
	local c = ui.theme.colors
	local x, y, s = box.x, box.y, box.w
	if ui.world() then
		local m = ui.theme.material
		local f = hovered and 1 or 0.7
		ui.platform(x, y, s, s, { compact = true, surface = false, shadow = false, alpha = alpha,
			tint = hovered and m.move or { m.tint[1] * f, m.tint[2] * f, m.tint[3] * f } })
	else
		ui.color(hovered and c.rowhover or c.row, alpha)
		love.graphics.rectangle("fill", x, y, s, s, ui.theme.radius.chip, ui.theme.radius.chip)
	end
	-- the cross, shadowed
	local p = 8
	love.graphics.setLineWidth(2.5)
	for _, layer in ipairs({ { 1, { 0, 0, 0, 0.6 } }, { 0, hovered and { 0.1, 0.1, 0.12, 1 } or c.text } }) do
		local o, colour = layer[1], layer[2]
		if ui.world() and hovered and o == 1 then colour = { 1, 1, 1, 0.5 } end
		ui.color(colour, alpha)
		love.graphics.line(x + p + o, y + p + o, x + s - p + o, y + s - p + o)
		love.graphics.line(x + s - p + o, y + p + o, x + p + o, y + s - p + o)
	end
	love.graphics.setLineWidth(1)
end
