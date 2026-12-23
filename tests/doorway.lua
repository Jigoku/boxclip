-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team


--[[
	doorway (issue #22): pressing up in a doorway loads the map it leads
	to; the map left is kept as it was and comes back through a doorway
	leading "back" (or to that map), or when the room's goal is reached.
	score and lives carry over. A doorway's target saves with the map
	and is set in the editor with the texture key and the wheel.

	covers: doorways to a map and back, carrying score and lives; target set and saved
	run for: src/entities/portals.lua src/game/doors.lua | `world:enterdoor` and `leavedoor`
--]]

-- add a doorway around the player, who is standing still
local function doorhere(target)
	local d = portals.doorw
	portals:add(math.round(player.x + player.w/2 - d/2), math.round(player.y + player.h - portals.doorh), "doorway", target)
	collision:rebuild()
	return world.entities.portal[#world.entities.portal]
end

-- stand still a few frames, then press up
local function pressup(job)
	input.override = {}
	if job.frame >= 20 then input.override.up = true end
end

-- the first map: New Map, given coins and its own theme (the room,
-- debug_goal.lua, is sunny), saved, as a doorway leads to a map file
local first = "test_doorway_a.lua"
local parent = {}

T.job("start on the first map", {
	seconds = 2,
	setup = function()
		T.loadmap(mapio.newmap, "game")
		world:settheme("frost")
		coins:add(100, -100)
		coins:add(150, -100)
		T.check(mapio:savemap(first), "could not save %s", first)
		T.check(T.loadmap(first, "game"), "%s did not load", first)
		input.override = {}
	end,
	finish = function()
		player.score, player.lives = 1234, 7
		parent.entities = world.entities
		parent.coins = #world.entities.coin
		parent.door = doorhere("debug_goal.lua")
		parent.x, parent.y = player.x, player.y
		-- something changed in the map, to see it kept
		table.remove(world.entities.coin, 1)
	end,
})

T.job("go through a doorway", {
	frames = 40,
	each = pressup,
	finish = function()
		T.check(world.map == "debug_goal.lua", "map is %s, not debug_goal.lua", world.map)
		T.check(#world.stack == 1, "%d maps left, not 1", #world.stack)
		T.check(world.entities ~= parent.entities, "the entities were not replaced")
		T.check(player.score == 1234, "score %d did not carry over", player.score)
		T.check(player.lives == 7, "lives %d did not carry over", player.lives)
		T.check(world.splash.opacity == 0, "act splash shown for a doorway")
		T.check(world:themename() == "sunny", "theme %s, not the room's", tostring(world:themename()))
	end,
})

T.job("come back through a doorway", {
	frames = 40,
	setup = function()
		input.override = {}
		player.score = 1300
		doorhere(portals.back)
	end,
	each = pressup,
	finish = function()
		T.check(world.map == first, "map is %s, not %s", world.map, first)
		T.check(#world.stack == 0, "%d maps left, not 0", #world.stack)
		T.check(#world.entities.coin == parent.coins - 1, "the map was not kept as it was: %d coins, not %d",
			#world.entities.coin, parent.coins - 1)
		T.check(player.score == 1300, "score %d did not carry back", player.score)
		T.check(world:themename() == "frost" and ui.tohex(world:getcolour("platform")) == world.colours.platform,
			"theme %s, not the first map's", tostring(world:themename()))
		local d = parent.door
		T.check(math.abs(player.x + player.w/2 - (d.x + d.w/2)) < 2, "player at x %d, not at the doorway", player.x)
		T.check(math.abs(player.y - parent.y) < 2, "player at y %d, not %d", player.y, parent.y)
	end,
})

T.job("holding up does not go back in", {
	frames = 30,
	each = function()
		input.override = { up = true }
	end,
	finish = function()
		T.check(world.map == first, "went through again while up was held: %s", world.map)
	end,
})

T.job("in again", {
	frames = 40,
	each = pressup,
	finish = function()
		T.check(world.map == "debug_goal.lua", "map is %s, not debug_goal.lua", world.map)
	end,
})

T.job("a doorway to the map left goes back to it", {
	frames = 40,
	setup = function()
		doorhere(first)
	end,
	each = pressup,
	finish = function()
		T.check(world.map == first, "map is %s, not %s", world.map, first)
		T.check(#world.stack == 0, "%d maps left, not 0", #world.stack)
		T.check(#world.entities.coin == parent.coins - 1, "the first map was loaded afresh, not kept")
	end,
})

T.job("in for the goal", {
	frames = 40,
	each = pressup,
	finish = function()
		input.override = {}
		T.check(world.map == "debug_goal.lua", "map is %s, not debug_goal.lua", world.map)
		world:endoflevel()
		world.scoreboard.timer = 0.1
	end,
})

T.job("the room's goal goes back", {
	frames = 30,
	finish = function()
		T.check(world.map == first, "map is %s, not %s", world.map, first)
		T.check(not world.complete, "the first map is complete")
		T.check(#world.entities.coin == parent.coins - 1, "the first map was loaded afresh, not kept")
	end,
})

T.job("doorways that lead nowhere", {
	frames = 40,
	setup = function()
		T.loadmap("debug_goal.lua", "game")
		input.override = {}
	end,
	each = function(job)
		if job.frame == 5 then doorhere("no_such_map.lua") end
		if job.frame == 22 then input.override = {} end
		if job.frame == 25 then doorhere(portals.back) end
		input.override.up = (job.frame >= 15 and job.frame < 22) or job.frame >= 30
	end,
	finish = function()
		input.override = nil
		T.check(world.map == "debug_goal.lua" and mode == "game", "map is %s in %s", world.map, mode)
	end,
})

-- editor: place, set the target, save and reload
T.job("doorway in the editor", {
	frames = 2,
	setup = function()
		T.loadmap("debug_goal.lua", "editing")
		editor:place(0, 0)  -- whatever is selected; then a doorway
		for i, ent in ipairs(editor.entities) do
			if ent[1] == "doorway" then editor.entsel = i end
		end
		editor:place(100, -1600)
		local d = world.entities.portal[#world.entities.portal]
		T.check(d.type == "doorway" and d.target == portals.back, "placed %s to %s", d.type, tostring(d.target))

		-- select it, then the texture key and the wheel set the target
		editor:clearsel()
		d.selected = true
		editor.is_selected, editor.entity_selected, editor.selectedlist = true, d, "portal"
		local _, _, sel = editor:selected()
		T.check(sel == d, "the doorway is not selected")

		local targets = portals:targets()
		T.check(targets[1] == portals.back, "the first target is not back")
		local found
		for _, t in ipairs(targets) do if t == first then found = true end end
		T.check(found, "%s is not a target", first)

		T.hold(editor.binds.texturesel)
		editor:wheelmoved(0, -1)
		T.releaseall()
		T.check(d.target == targets[2], "target %s, not %s", tostring(d.target), tostring(targets[2]))
		editor:wheelmoved(0, 1)
		T.check(d.target == targets[2], "the wheel alone changed the target")
		portals:steptarget(d, 1)
		T.check(d.target == portals.back, "target %s, not back", tostring(d.target))
		portals:steptarget(d, 1)
		T.check(d.target == targets[#targets], "target did not wrap round: %s", tostring(d.target))

		d.target = first
		T.check(mapio:savemap("test_doorway.lua"), "did not save")
	end,
})

T.job("doorway saved and reloaded", {
	frames = 2,
	setup = function()
		T.check(T.loadmap("test_doorway.lua", "editing"), "saved map did not load")
		local doors = {}
		for _, p in ipairs(world.entities.portal) do
			if p.type == "doorway" then doors[#doors+1] = p end
		end
		T.check(#doors == 1, "%d doorways, not 1", #doors)
		T.check(doors[1] and doors[1].target == first, "target %s", tostring(doors[1] and doors[1].target))
		T.check(doors[1] and doors[1].x == 100 and doors[1].y == -1600, "doorway moved")
		love.filesystem.remove("maps/" .. first)
		love.filesystem.remove("maps/test_doorway.lua")
	end,
})
