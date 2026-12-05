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


--[[
	a panel: drop shadow, fill, accent bar along the top, border
	opts (all optional):
		compact = true  smaller radius and shadow, for overlays and toasts
		accent = false  no accent bar
		shadow = false  no drop shadow
		solid = true    opaque fill, for panels over a busy scene
		fill            fill colour, instead of the theme's panel colour
		alpha           extra alpha factor
--]]
function ui.panel(x, y, w, h, opts)
	opts = opts or {}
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

	if opts.accent ~= false then
		ui.color(c.accent, a)
		love.graphics.rectangle("fill", x + inset, y, w - inset * 2, opts.compact and 3 or 4, 2, 2)
	end

	ui.color(c.border, a)
	love.graphics.setLineWidth(1)
	love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, r, r)
end


-- large header of a full panel: eyebrow label, title, subtitle
function ui.header(x, y, eyebrow, title, subtitle)
	local c, f = ui.theme.colors, ui.theme.fonts

	love.graphics.setFont(f.eyebrow)
	ui.color(c.eyebrow)
	love.graphics.print(eyebrow or "", x + 28, y + 22)

	love.graphics.setFont(f.title)
	ui.color(c.title)
	love.graphics.print(title or "", x + 28, y + 42)

	love.graphics.setFont(f.subtitle)
	ui.color(c.subtitle)
	love.graphics.print(subtitle or "", x + 30, y + 88)
end


--[[
	compact header for a small panel: a title on the left, an optional
	hint on the right (eg; the key that closes it), and a rule below.
	hintfont: eg; the mono font, for key names the body font lacks (`)
	returns the y where the panel's content starts
--]]
function ui.heading(x, y, w, title, hint, alpha, hintfont)
	local c, f = ui.theme.colors, ui.theme.fonts
	local pad = 12

	love.graphics.setFont(f.heading)
	ui.color(c.title, alpha)
	love.graphics.print(title, x + pad, y + 10)

	if hint then
		love.graphics.setFont(hintfont or f.small)
		ui.color(c.textfaint, alpha)
		love.graphics.printf(hint, x, y + 13, w - pad, "right")
	end

	local ry = y + 12 + f.heading:getHeight()
	ui.rule(x + pad, ry, w - pad * 2, alpha)
	return ry + 8
end


-- a thin divider line
function ui.rule(x, y, w, alpha)
	ui.color(ui.theme.colors.rule, alpha)
	love.graphics.rectangle("fill", x, y, w, 1)
end


--[[
	key hint chips in a row, eg; {{keys = "Esc", action = "Back"}, ...};
	shrinks the chips to fit maxw
--]]
function ui.chips(hints, x, y, maxw, alpha)
	local c = ui.theme.colors
	local font = ui.theme.fonts.small
	love.graphics.setFont(font)
	local pad = 8
	local gap = 6
	local chips = {}
	local total = 0
	for _, hint in ipairs(hints) do
		local width = font:getWidth(hint.keys .. "  " .. hint.action) + 16
		chips[#chips + 1] = { hint = hint, width = width }
		total = total + width
	end
	total = total + gap * (#chips - 1)
	local scale = total > maxw and (maxw / total) or 1
	for _, chip in ipairs(chips) do
		local width = math.floor(chip.width * scale)
		ui.color(c.chip, alpha)
		love.graphics.rectangle("fill", x, y, width, 24, ui.theme.radius.chip, ui.theme.radius.chip)
		ui.color(c.chipkey, alpha)
		love.graphics.print(chip.hint.keys, x + pad, y + 5)
		ui.color(c.chiptext, alpha)
		love.graphics.print(chip.hint.action, x + pad + font:getWidth(chip.hint.keys .. "  "), y + 5)
		x = x + width + gap
	end
end


-- a key name drawn as a chip, eg; in help lists; returns its width
function ui.key(text, x, y, font, alpha)
	local c = ui.theme.colors
	font = font or ui.theme.fonts.small
	love.graphics.setFont(font)
	local w = font:getWidth(text) + 12
	local h = font:getHeight() + 4
	ui.color(c.chip, alpha)
	love.graphics.rectangle("fill", x, y, w, h, 5, 5)
	ui.color(c.chipkey, alpha)
	love.graphics.print(text, x + 6, y + 2)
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


-- a short message centred on x, in a compact panel
function ui.toast(text, cx, y, alpha, font)
	font = font or ui.theme.fonts.heading
	local w = font:getWidth(text) + 40
	local h = font:getHeight() + 22
	local x = math.floor(cx - w / 2)
	ui.panel(x, y, w, h, { compact = true, alpha = alpha })
	love.graphics.setFont(font)
	ui.color(ui.theme.colors.text, alpha)
	love.graphics.printf(text, x, y + 12, w, "center")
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
	ui.color(c.rowhover, alpha)
	love.graphics.rectangle("fill", x, y, w, h, r, r)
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
	ui.color(c.rowhover, alpha)
	love.graphics.rectangle("fill", x, y, w, h, r, r)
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


-- a button; primary = true fills it in the accent hue
function ui.button(x, y, w, h, text, focused, primary, alpha)
	local c, f = ui.theme.colors, ui.theme.fonts.body
	local r = ui.theme.radius.chip
	ui.color(primary and c.cursor or c.rowhover, alpha)
	love.graphics.rectangle("fill", x, y, w, h, r, r)
	if focused then focusring(x, y, w, h, alpha) end
	love.graphics.setFont(f)
	ui.color(primary and c.textactive or c.text, alpha)
	love.graphics.printf(text, x, y + math.floor((h - f:getHeight()) / 2), w, "center")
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
		local w = font:getWidth(label) + 28
		boxes[i] = { x = x, y = y, w = w, h = h }
		x = x + w + 4
	end
	return boxes
end


-- a row of tabs (boxes from ui.tablayout): the selected one filled in the
-- accent hue, the hovered one lit
function ui.tabs(labels, boxes, selected, hovered, alpha, font)
	local c = ui.theme.colors
	local r = ui.theme.radius.chip
	font = font or ui.theme.fonts.body
	love.graphics.setFont(font)
	for i, label in ipairs(labels) do
		local b = boxes[i]
		if i == selected then
			ui.color(c.cursor, alpha)
		else
			ui.color(i == hovered and c.rowhover or c.row, alpha)
		end
		love.graphics.rectangle("fill", b.x, b.y, b.w, b.h, r, r)
		ui.color(i == selected and c.textactive or (i == hovered and c.text or c.textdim), alpha)
		love.graphics.printf(label, b.x, b.y + 7, b.w, "center")
	end
end
