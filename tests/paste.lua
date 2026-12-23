-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

--[[
	paste: copy and paste one of every entity type in the editor, then
	keep running so the pasted copies are updated and drawn. A copy is a
	snapshot; a pasted spawn or goal replaces the map's own

	covers: copy and paste of every entity type
	run for: src/editor/init.lua | copy and paste, editor-facing entity properties
--]]

-- a pasted shaped platform has its own outline: changing one leaves the other
T.job("copy/paste a shaped platform", {
	frames = 10,
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		platforms:add({ x = 820, y = -400, w = 200, h = 100, clip = true, points = { 0, 100, 100, 0, 200, 100 } })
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


-- copy takes the entity as it is: changing or removing it afterwards
-- doesn't change the paste; a pasted spawn or goal replaces the map's own
T.job("copy is a snapshot; a pasted spawn replaces the spawn", {
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		local function copy(list, e)
			editor:clearsel()
			e.selected = true
			editor.is_selected, editor.entity_selected, editor.selectedlist = true, e, list
			editor.mouse.x, editor.mouse.y = 0, -800
			editor.mouse.rawx, editor.mouse.rawy = 0, -800
			editor:copy()
		end

		coins:add(0, -400)
		local coin = world.entities.coin[#world.entities.coin]
		copy("coin", coin)
		coin.score = 999
		table.remove(world.entities.coin)
		editor:paste()
		local pasted = world.entities.coin[#world.entities.coin]
		T.check(pasted and pasted ~= coin and pasted.score ~= 999, "the paste took a change made after copying")

		local spawn
		for _, p in ipairs(world.entities.portal) do
			if p.type == "spawn" then spawn = p end
		end
		copy("portal", spawn)
		editor:paste()
		local spawns = 0
		for _, p in ipairs(world.entities.portal) do
			if p.type == "spawn" then spawns = spawns + 1 end
		end
		T.check(spawns == 1, "%d spawns after pasting one", spawns)
	end,
})


T.job("place one of each entity", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		coins:add(0, -400)
		crates:add(60, -400, "gem")
		caskets:add(940, -400, 2)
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
		platforms:add({ x = 820, y = -400, w = 60, h = 20, clip = true })
		-- a portal that a paste adds to (a spawn or goal replaces its own)
		portals:add(1000, -400, "doorway", portals.back)
		gates:add(1060, -400, 96, 1)
		levers:add(1120, -400)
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


