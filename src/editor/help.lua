-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

--[[
	The editor's help (H): its controls in sections, in one column that
	scrolls (the wheel, Up / Down, Page Up / Page Down, Home / End, or the
	scroll bar on the right) when it's taller than the window. Each entry
	is the keys, a line for ui.keyline (key chips with "+" and "/"
	between), and what they do. The keys come from the bindings
	(editbinds.lua, binds.lua), so the help follows them
--]]

-- a binding's name as a key chip shows it, eg; "lctrl" as "Ctrl"
local names = { lctrl = "Ctrl", rctrl = "Ctrl", lshift = "Shift", rshift = "Shift", lalt = "Alt",
	delete = "Del", escape = "Esc", ["return"] = "Enter", space = "Space", tab = "Tab" }

function editor:keyname(bind)
	if names[bind] then return names[bind] end
	local kp = bind:match("^kp(.+)$")
	if kp then return "Num " .. kp end
	return bind:upper()
end


-- a key chip for a binding (in the mono font for those the others lack)
local function key(bind)
	return { key = editor:keyname(bind), font = bind == "`" and ui.theme.fonts.mono or nil }
end

-- a mouse button or the wheel, as a chip
local function mouse(name) return { key = name } end

-- numpad keys as "Num" then each digit's chip
local function numpad(...)
	local line = { "Num" }
	for _, bind in ipairs({ ... }) do table.insert(line, { key = bind:match("^kp(.+)$") or bind }) end
	return line
end


local b = editor.binds
editor.help = {
	{ "Camera", {
		{ { key(b.up), key(b.left), key(b.down), key(b.right) }, "move" },
		{ { key(b.cameraboost) }, "hold to move faster" },
		{ { key(b.camera), "+", mouse("Wheel") }, "zoom" },
		{ { key(b.respawn) }, "back to the spawn" },
	} },
	{ "Placing", {
		{ { mouse("Left click") }, "place; drag out platforms, holes and decals" },
		{ { mouse("Wheel"), "/", key(b.entseldown), key(b.entselup) }, "choose what to place" },
		{ { key(b.entbrowser) }, "browse everything to place" },
		{ { mouse("Right click"), "/", key(b.delete) }, "remove what's under the pointer" },
		{ { key(b.entcopy), "/", key(b.entpaste) }, "copy / paste it" },
	} },
	{ "Map", {
		{ { key(b.mapsettings) }, "settings: title, theme, music, colours" },
		{ { key(b.savemap) }, "save, asking for a name" },
		{ { key(b.themecycle) }, "next theme" },
		{ { key(b.musicprev), "/", key(b.musicnext) }, "previous / next music" },
		{ { key(b.guidetoggle) }, "grid size" },
		{ { key(b.snaptoggle) }, "snap to the grid on / off" },
		{ { key(b.backgroundtoggle) }, "background on / off" },
		{ { key(b.maptoggle) }, "minimap on / off" },
	} },
	{ "Under the pointer", {
		{ { mouse("Left drag") }, "move it" },
		{ numpad(b.moveup, b.moveleft, b.movedown, b.moveright), "nudge it a grid step" },
		{ { key(b.rotate), "+", mouse("Wheel") }, "rotate (props: hold " .. editor:keyname(b.cameraboost) .. " for fine)" },
		{ { key(b.flip) }, "flip it" },
		{ { key(b.behind) }, "solid / one-way (behind)" },
		{ { key(b.decmovedist), "/", key(b.incmovedist) }, "less / more travel, swing or speed" },
		{ { key(b.texturesel), "+", mouse("Wheel") }, "texture, or where a doorway leads" },
		{ { key(b.surfacesel), "+", mouse("Wheel") }, "platform surface (0: none)" },
		{ { mouse("Middle click") }, "send it to the back" },
		{ { key(b.shape) }, "shape a platform or hole (its hint shows how)" },
		{ { key(b.link) }, "link a gate to an enemy, or unlink one (its hint shows how)" },
		{ { key(b.showinfo) }, "show its position" },
	} },
	{ "General", {
		{ { key("lctrl"), "+", key(b.undo) }, "undo" },
		{ { key("lctrl"), "+", key("lshift"), "+", key(b.undo) }, "redo" },
		{ { key(b.edittoggle) }, "play test / edit" },
		{ { key(b.pause) }, "pause moving things while editing" },
		{ { key(b.helptoggle) }, "this help" },
		{ { key(binds.console) }, "console" },
		{ { key(binds.screenshot) }, "screenshot" },
		{ { key(binds.savefolder) }, "open the save folder" },
		{ { key(binds.exit) }, "exit to the title" },
	} },
}


editor.helpscroll = 0      -- pixels scrolled down
editor.helpdrag = false    -- dragging the scroll bar


-- where everything is: the panel, the scrolled area (view), the content's
-- height, the most it scrolls, the scroll bar's track and thumb, and the
-- widths of the keys and what they do
function editor:helplayout()
	local f = ui.theme.fonts
	local l = { pad = 16, between = 14, barw = 6 }
	l.rowh = f.small:getHeight() + 14
	l.headh = f.body:getHeight() + 12

	local keyw, textw, contenth = 0, 0, 0
	for s, section in ipairs(self.help) do
		contenth = contenth + l.headh + #section[2] * l.rowh + (s > 1 and l.between or 0)
		for _, entry in ipairs(section[2]) do
			keyw = math.max(keyw, (ui.keyline(entry[1], nil, 0, f.small)))
			textw = math.max(textw, f.body:getWidth(entry[2]))
		end
	end
	l.keyw, l.colw = keyw, keyw + 14 + textw
	l.contenth = contenth + 16

	local sw, sh = love.graphics.getDimensions()
	l.w = math.min(sw - 24, l.pad * 2 + l.colw + l.barw + 16)
	local header_h = 20 + f.heading:getHeight()
	l.h = math.min(sh - 40, header_h + l.contenth + l.pad + 20)
	l.x = math.floor((sw - l.w) / 2)
	l.y = math.floor((sh - l.h) / 2)
	l.top = l.y + header_h + 10
	l.view = { x = l.x + 8, y = l.top + 2, w = l.w - 16, h = l.y + l.h - l.top - 14 }
	l.max = math.max(0, l.contenth - l.view.h)
	self.helpscroll = math.max(0, math.min(self.helpscroll, l.max))
	if l.max > 0 then
		local track = { x = l.x + l.w - 8 - l.barw - 6, y = l.view.y + 6, w = l.barw, h = l.view.h - 12 }
		local th = math.max(24, track.h * l.view.h / l.contenth)
		l.track, l.thumb = track, { y = track.y + (track.h - th) * self.helpscroll / l.max, h = th }
	end
	return l
end


function editor:helpscrollby(dy)
	local l = self:helplayout()
	self.helpscroll = math.max(0, math.min(self.helpscroll + dy, l.max))
end


-- scroll so the thumb's middle is at screen y (a click or drag on the bar)
function editor:helpscrollto(y)
	local l = self:helplayout()
	if not l.track or l.track.h - l.thumb.h <= 0 then return end
	local k = (y - l.track.y - l.thumb.h / 2) / (l.track.h - l.thumb.h)
	self.helpscroll = math.max(0, math.min(1, k)) * l.max
end


-- true if screen x, y is on the scroll bar (or near it, to be easy to grab)
function editor:overhelpbar(x, y)
	local t = self:helplayout().track
	return t ~= nil and x >= t.x - 6 and x <= t.x + t.w + 6 and y >= t.y and y <= t.y + t.h
end


function editor:drawhelpmenu()
	local c, f = ui.theme.colors, ui.theme.fonts
	local l = self:helplayout()
	local x, y, w, h = l.x, l.y, l.w, l.h

	ui.panel(x, y, w, h, { solid = true })
	local top = ui.heading(x, y, w, "Editor help", nil, nil, nil, true)
	-- kept for the close button's clicks (editor:mousepressed)
	self.helpclose = ui.closebox(x, y, w)
	ui.closebutton(self.helpclose, ui.over(self.helpclose, love.mouse.getPosition()))
	-- below the title bar, if there is one
	ui.well(x + 8, top, w - 16, y + h - top - 10)

	local v = l.view
	love.graphics.setScissor(v.x, v.y, v.w, v.h)
	local cx = x + l.pad
	local cy = v.y + 6 - math.floor(self.helpscroll)
	for s, section in ipairs(self.help) do
		if s > 1 then cy = cy + l.between end
		if cy + l.headh + #section[2] * l.rowh > v.y and cy < v.y + v.h then
			love.graphics.setFont(f.body)
			ui.shadowprint(section[1], cx, cy, c.value)
			ui.rule(cx, cy + f.body:getHeight() + 4, l.colw)
		end
		cy = cy + l.headh
		for _, entry in ipairs(section[2]) do
			if cy + l.rowh > v.y and cy < v.y + v.h then
				local _, lh = ui.keyline(entry[1], nil, 0, f.small)
				ui.keyline(entry[1], cx, cy + math.floor((l.rowh - lh) / 2), f.small)
				love.graphics.setFont(f.body)
				ui.color(c.textdim)
				love.graphics.print(entry[2], cx + l.keyw + 14, cy + math.floor((l.rowh - f.body:getHeight()) / 2))
			end
			cy = cy + l.rowh
		end
	end
	love.graphics.setScissor()

	-- the scroll bar, as a list's (ui.list:drawscrollbar)
	if l.track then
		local t = l.track
		ui.color(c.chip)
		love.graphics.rectangle("fill", t.x, t.y, t.w, t.h, 2, 2)
		ui.color(c.value)
		love.graphics.rectangle("fill", t.x, l.thumb.y, t.w, l.thumb.h, 2, 2)
	end
end
