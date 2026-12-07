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
	The editor's help (H): its controls in sections, laid out in two
	columns. Each entry is the keys, a line for ui.keyline (key chips with
	"+" and "/" between), and what they do. The keys come from the
	bindings (editbinds.lua, binds.lua), so the help follows them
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
		{ { key(b.shape) }, "shape a platform or hole: drag its points" },
		{ { key(b.showinfo) }, "show its position" },
	} },
	{ "General", {
		{ { key("lctrl"), "+", key(b.undo) }, "undo" },
		{ { key("lctrl"), "+", key("lshift"), "+", key(b.undo) }, "redo" },
		{ { key(b.edittoggle) }, "play test / edit" },
		{ { key(b.pause) }, "pause moving things" },
		{ { key(b.helptoggle) }, "this help" },
		{ { key(binds.console) }, "console" },
		{ { key(binds.screenshot) }, "screenshot" },
		{ { key(binds.savefolder) }, "open the save folder" },
		{ { key(binds.exit) }, "exit to the title" },
	} },
}


-- the sections in two columns: the first holds sections until it has
-- about half the entries
function editor:helpcolumns()
	local total = 0
	for _, section in ipairs(self.help) do total = total + #section[2] end
	local columns, count = { {}, {} }, 0
	for _, section in ipairs(self.help) do
		local col = count < total / 2 and 1 or 2
		table.insert(columns[col], section)
		count = count + #section[2]
	end
	return columns
end


function editor:drawhelpmenu()
	local c, f = ui.theme.colors, ui.theme.fonts
	local pad, gutter, between = 16, 32, 14
	local rowh = f.small:getHeight() + 14
	local headh = f.body:getHeight() + 12
	local columns = self:helpcolumns()

	-- widths of the keys and of what they do, and each column's height
	local keyw, textw, colh = 0, 0, {}
	for i, col in ipairs(columns) do
		colh[i] = 0
		for s, section in ipairs(col) do
			colh[i] = colh[i] + headh + #section[2] * rowh + (s > 1 and between or 0)
			for _, entry in ipairs(section[2]) do
				keyw = math.max(keyw, (ui.keyline(entry[1], nil, 0, f.small)))
				textw = math.max(textw, f.body:getWidth(entry[2]))
			end
		end
	end
	local colw = keyw + 14 + textw

	local w = pad * 2 + colw * 2 + gutter
	local header_h = 20 + f.heading:getHeight()
	local h = math.min(love.graphics.getHeight() - 40, header_h + math.max(colh[1], colh[2]) + pad + 20)
	local x = math.floor((love.graphics.getWidth() - w) / 2)
	local y = math.floor((love.graphics.getHeight() - h) / 2)

	ui.panel(x, y, w, h, { solid = true })
	local top = ui.heading(x, y, w, "Editor help", nil, nil, nil, true)
	-- kept for the close button's clicks (editor:mousepressed)
	self.helpclose = ui.closebox(x, y, w)
	ui.closebutton(self.helpclose, ui.over(self.helpclose, love.mouse.getPosition()))
	-- below the title bar, if there is one
	ui.well(x + 8, top, w - 16, y + h - top - 10)

	love.graphics.setScissor(x, top + 2, w, y + h - top - 14)
	for i, col in ipairs(columns) do
		local cx = x + pad + (i - 1) * (colw + gutter)
		local cy = top + 8
		for s, section in ipairs(col) do
			if s > 1 then cy = cy + between end
			love.graphics.setFont(f.body)
			ui.shadowprint(section[1], cx, cy, c.value)
			ui.rule(cx, cy + f.body:getHeight() + 4, colw)
			cy = cy + headh
			for _, entry in ipairs(section[2]) do
				local _, lh = ui.keyline(entry[1], nil, 0, f.small)
				ui.keyline(entry[1], cx, cy + math.floor((rowh - lh) / 2), f.small)
				love.graphics.setFont(f.body)
				ui.color(c.textdim)
				love.graphics.print(entry[2], cx + keyw + 14, cy + math.floor((rowh - f.body:getHeight()) / 2))
				cy = cy + rowh
			end
		end
	end
	love.graphics.setScissor()
end
