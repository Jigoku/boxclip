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
	editor: editor input and placement, through the editor's own handlers
--]]

local function editmap()
	T.loadmap("1_act1.lua", "editing")
	editor.dragging = false
	editor.placing = false
	editor.entsel = 1
	editor.gridscale = 1
end


-- the entity type keys stay inside the entity list
T.job("entity type keys", {
	frames = 2,
	setup = function()
		editmap()
		editor:keypressed(editor.binds.entseldown)
		T.check(editor.entsel == 1, "kp- on the first type: entsel %d", editor.entsel)

		editor.entsel = #editor.entities
		editor:keypressed(editor.binds.entselup)
		T.check(editor.entsel == #editor.entities, "kp+ on the last type: entsel %d of %d",
			editor.entsel, #editor.entities)

		local ok, err = pcall(function() editor:mousereleased(0, 0, 1) end)
		T.check(ok, "mouse release crashed: %s", tostring(err))
		editor.entsel = 1
	end,
})


-- select e by putting the editor's pointer on it
local function hover(e)
	local bx, by, bw, bh = editor:bounds(e)
	editor.mouse.x, editor.mouse.y = bx + bw / 2, by + bh / 2
	editor:selection()
	return editor.entity_selected == e
end

-- first entity in view, of a group or matching a test
local function firstinview(match)
	for group, list in pairs(world.entities) do
		for _, e in ipairs(list) do
			local ok = type(match) == "string" and group == match
				or type(match) == "function" and match(e)
			if ok and world:inview(e) then return e end
		end
	end
end

-- press on e, run action while the button is held, then move the mouse
local function dragthen(e, action)
	T.check(hover(e), "could not select %s", tostring(e and e.group))
	local sx, sy = camera:toCameraCoords(editor.mouse.x, editor.mouse.y)
	editor:mousepressed(sx, sy, 1)
	T.check(editor.dragging, "pressing on %s did not start a drag", e.group)
	action()
	local isdown = love.mouse.isDown
	love.mouse.isDown = function() return true end
	local ok, err = pcall(function() editor:mousemoved(sx + 30, sy + 30, 30, 30) end)
	love.mouse.isDown = isdown
	editor.dragging = false
	return ok, err
end

-- removing or changing the selection mid drag ends the drag
T.job("delete, flip, rotate while dragging", {
	frames = 2,
	setup = function()
		editmap()
		local ok, err = dragthen(firstinview("platform"), function()
			editor:keypressed(editor.binds.delete)
		end)
		T.check(ok, "mouse move after delete crashed: %s", tostring(err))

		ok, err = dragthen(firstinview(function(e) return e.editor_canflip end), function()
			editor:keypressed(editor.binds.flip)
		end)
		T.check(ok, "mouse move after flip crashed: %s", tostring(err))

		ok, err = dragthen(firstinview(function(e) return e.editor_canrotate end), function()
			editor:rotate(1)
		end)
		T.check(ok, "mouse move after rotate crashed: %s", tostring(err))
	end,
})
