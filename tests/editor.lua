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
