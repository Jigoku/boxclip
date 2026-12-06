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
	paste: copy and paste one of every entity type in the editor, then
	keep running so the pasted copies are updated and drawn
--]]

-- a pasted shaped platform has its own outline: changing one leaves the other
T.job("copy/paste a shaped platform", {
	frames = 10,
	setup = function()
		T.loadmap("newmap.lua", "editing")
		platforms:add(820, -400, 200, 100, true, false, false, 0, 0, false, 0, 1, 2, false, { 0, 100, 100, 0, 200, 100 })
		local list = world.entities.platform
		local e = list[#list]
		editor:clearsel()
		e.selected = true
		editor.is_selected, editor.entity_selected, editor.selectedlist = true, e, "platform"
		editor.mouse.x, editor.mouse.y = 0, -800
		editor.mouse.rawx, editor.mouse.rawy = 0, -800
		editor:copy()
		editor:paste()
		local copy = list[#list]
		T.check(copy ~= e and copy.points, "the paste has no outline")
		if copy ~= e and copy.points then
			T.check(copy.points ~= e.points and copy.tris ~= e.tris and copy.mesh ~= e.mesh,
				"the paste shares its outline, triangles or mesh")
			copy.points[4] = 50
			T.check(e.points[4] == 0, "moving the paste's point moved the original's")
		end
	end,
})


T.job("place one of each entity", {
	frames = 2,
	setup = function()
		T.loadmap("newmap.lua", "editing")
		coins:add(0, -400)
		crates:add(60, -400, "gem")
		checkpoints:add(120, -400)
		bumpers:add(180, -400)
		pickups:add(240, -400, "gem")
		springs:add(300, -400, 0, "spring_s")
		props:add(360, -400, 0, false, "flower")
		traps:add(420, -400, "brick")
		tips:add(480, -400, "tip")
		enemies:add(540, -400, 100, 100, 0, "walker")
		materials:add(700, -400, 40, 40, "death")
		holes:add(830, -400, 20, 10)
		decals:add(760, -400, 40, 40, 0, 1)
		platforms:add(820, -400, 60, 20, true, false, false, 0, 0, false, 0, 1)
	end,
	-- queued here: editor does not exist yet when this file is loaded
	finish = function()
		for _, group in ipairs(editor.entorder) do
			T.job("copy/paste " .. group, {
				frames = 10,
				setup = function()
					local list = world.entities[group]
					if #list == 0 then
						T.fail("no %s to copy", group)
						return
					end
					local before = #list
					editor:clearsel()
					list[#list].selected = true
					editor.is_selected, editor.entity_selected = true, list[#list]
					editor.selectedlist = group
					editor.mouse.x, editor.mouse.y = 0, -800
					editor.mouse.rawx, editor.mouse.rawy = 0, -800
					editor:copy()
					editor:paste()
					T.check(#list == before + 1, "paste did not add a %s (%d -> %d)", group, before, #list)
				end,
			})
		end
	end,
})


