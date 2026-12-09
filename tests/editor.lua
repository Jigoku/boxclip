-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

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


-- a loaded map starts with the platform picked, whatever was picked before
T.job("platform picked on load", {
	frames = 2,
	setup = function()
		editor.entsel = #editor.entities
		T.loadmap("1_act1.lua", "editing")
		local entry = editor.entities[editor.entsel]
		T.check(entry and entry[1] == "platform", "picked on load: %s",
			entry and entry[1] or tostring(editor.entsel))
	end,
})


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


-- put the editor's pointer at world x, y, as moving the mouse there
-- would: the cursor snapped, the pointer itself not
local function point(x, y)
	editor:pointat(camera:toCameraCoords(x, y))
end

-- make e the editor's selection, as selection() would (for made-up
-- entities in made-up lists, eg; world.entities.probe)
local function pick(e)
	editor:clearsel()
	for name, list in pairs(world.entities) do
		for _, other in ipairs(list) do
			if other == e then editor.selectedlist = name end
		end
	end
	e.selected = true
	editor.is_selected, editor.entity_selected = true, e
end

-- select e by putting the editor's pointer on it
local function hover(e)
	local bx, by, bw, bh = editor:bounds(e)
	point(bx + bw / 2, by + bh / 2)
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

-- a click on the toolbar along the bottom places and selects nothing,
-- and the next click on the map works
T.job("clicks on the toolbar are ignored", {
	frames = 2,
	setup = function()
		editmap()
		local count = 0
		for _, list in pairs(world.entities) do count = count + #list end
		-- a coin, placed by a click, with nothing selected
		for i, ent in ipairs(editor.entities) do
			if ent[1] == "coin" then editor.entsel = i end
		end
		local sx, sy = 400, love.graphics.getHeight() - editor.toolbarh / 2
		point(camera:toWorldCoords(sx, sy))
		editor:clearsel()
		editor:mousepressed(sx, sy, 1)
		T.check(not editor.dragging, "a press on the toolbar started a drag")
		editor:mousereleased(sx, sy, 1)
		local after = 0
		for _, list in pairs(world.entities) do after = after + #list end
		T.check(after == count, "a click on the toolbar placed something: %d entities, was %d", after, count)
		T.check(not editor.toolbarpress, "the toolbar press wasn't cleared on release")
	end,
})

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


-- choose palette entry name for placing
local function choose(name)
	for i, ent in ipairs(editor.entities) do
		if ent[1] == name then editor.entsel = i return end
	end
	T.fail("no palette entry %s", name)
end

-- click (press and release without moving) on entity e; returns how many
-- entities list gained
local function clickon(e, list)
	T.check(hover(e), "could not select %s (selected %s)", tostring(e and e.group), tostring(editor.selectedlist))
	local before = #world.entities[list]
	local sx, sy = camera:toCameraCoords(editor.mouse.x, editor.mouse.y)
	editor:mousepressed(sx, sy, 1)
	editor:mousereleased(sx, sy, 1)
	editor.dragging = false
	return #world.entities[list] - before
end

-- a click places the chosen type, but not on an entity of that same type
T.job("click on an entity", {
	frames = 2,
	setup = function()
		editmap()
		choose("coin")
		T.check(clickon(firstinview("coin"), "coin") == 0, "click on a coin stacked another coin")
		T.check(clickon(firstinview("platform"), "coin") == 1, "click on a platform did not place a coin")

		-- an enemy and a crate in view, away from other entities
		local cx, cy = camera:toWorldCoords(love.graphics.getWidth() / 2, 60)
		enemies:add(cx, cy, 100, 100, 0, "walker")
		local enemy = world.entities.enemy[#world.entities.enemy]
		crates:add(cx - 300, cy, "gem")
		local crate = world.entities.crate[#world.entities.crate]

		choose(enemy.type)
		T.check(clickon(enemy, "enemy") == 0, "click on a %s stacked another", enemy.type)
		local other = "blob"
		choose(other)
		T.check(clickon(enemy, "enemy") == 1, "click on a %s did not place a %s", enemy.type, other)

		choose("crate")
		T.check(clickon(crate, "crate") == 0, "click on a crate stacked another crate")
		editor.entsel = 1
	end,
})


-- entities under gravity drop once placed, even with the pointer on them;
-- they are only held while dragged
T.job("placed pickup drops", {
	frames = 40,
	setup = function(job)
		editmap()
		choose("gem")
		-- an empty spot in view, high above the ground
		local sx, sy = love.graphics.getWidth() / 2, 40
		local wx, wy = editor:mouseworld(sx, sy)
		editor:mousemoved(sx, sy, 0, 0)
		editor.mouse.pressed.x, editor.mouse.pressed.y = editor:snap(wx), editor:snap(wy)
		editor:mousereleased(sx, sy, 1)
		job.gem = world.entities.pickup[#world.entities.pickup]
		T.check(job.gem.type == "gem", "no gem placed")
	end,
	each = function(job)
		-- keep the pointer on the gem, as if the mouse did not move
		if job.frame <= 10 then
			point(job.gem.x + job.gem.w / 2, job.gem.y + job.gem.h / 2)
		end
		-- (from frame 2: the selection only catches it after its first frame)
		if job.frame == 2 then job.y = job.gem.y end
		if job.frame == 10 then
			T.check(job.gem.y > job.y + 1, "gem under the pointer did not drop (y %.1f -> %.1f)", job.y, job.gem.y)
		end
		-- dragged: held in place
		if job.frame == 20 then
			point(job.gem.x + job.gem.w / 2, job.gem.y + job.gem.h / 2)
			editor:selection()
			T.check(editor.entity_selected == job.gem, "could not select the gem")
			editor.dragging = true
			job.held = job.gem.y
		end
		if job.frame == 30 then
			T.check(math.abs(job.gem.y - job.held) < 1, "dragged gem fell (y %.1f -> %.1f)", job.held, job.gem.y)
			editor.dragging = false
		end
	end,
})


-- selection tests the pointer itself, not its snapped position: on a
-- coarse grid a small entity is still selectable
T.job("select on a coarse grid", {
	frames = 2,
	setup = function()
		editmap()
		editor.gridscale = editor.gridscalemax
		local coin = firstinview("coin")
		local bx, by, bw, bh = editor:bounds(coin)
		local sx, sy = camera:toCameraCoords(bx + bw / 2, by + bh / 2)
		editor:mousemoved(sx, sy, 0, 0)
		editor:selection()
		T.check(editor.entity_selected == coin, "pointer on a %dx%d coin, grid %d: not selected (snapped to %d,%d)",
			bw, bh, editor:snapsize(), editor.mouse.x, editor.mouse.y)
		editor.gridscale = 1
	end,
})


-- rotation wraps by quarter turns; width and height swap on odd turns only.
-- not props: they turn freely (see "rotate prop")
T.job("rotate", {
	frames = 2,
	setup = function()
		editmap()
		local e
		for group, list in pairs(world.entities) do
			for _, x in ipairs(list) do
				if not e and x.editor_canrotate and x.w ~= x.h and x.group ~= "prop" then e = x end
			end
		end
		T.check(e, "no rotatable entity in the map")
		local w, h = e.w, e.h
		local function turn(dy, dir, sw, sh, what)
			pick(e)
			editor:rotate(dy)
			T.check(e.dir == dir and e.w == sw and e.h == sh, "%s: dir %d, %dx%d (want dir %d, %dx%d)",
				what, e.dir, e.w, e.h, dir, sw, sh)
		end
		e.dir = 0
		turn(1, 1, h, w, "0 + 1")
		turn(-1, 0, w, h, "1 - 1")
		turn(-1, 3, h, w, "0 - 1")
		turn(2, 1, h, w, "3 + 2")
		turn(-3, 2, w, h, "1 - 3")
	end,
})


-- props turn by rotatestep degrees a notch, wrapping at 360, about their
-- middle; dir follows the nearest quarter turn
T.job("rotate prop", {
	frames = 2,
	setup = function()
		editmap()
		local e = firstinview(function(x) return x.group == "prop" and x.editor_canrotate and x.w ~= x.h end)
		T.check(e, "no rotatable prop in view")
		local step = editor.rotatestep
		props:setangle(e, 0, true)
		local w, h = e.w, e.h
		local cx, cy = e.x + e.w / 2, e.y + e.h / 2
		local function turn(dy, angle, dir, what)
			pick(e)
			editor:rotate(dy)
			T.check(e.angle == angle and e.dir == dir, "%s: angle %s dir %s (want %s, %s)",
				what, e.angle, e.dir, angle, dir)
			T.check(math.abs(e.x + e.w / 2 - cx) <= 0.5 and math.abs(e.y + e.h / 2 - cy) <= 0.5,
				"%s: middle moved to %s,%s from %s,%s", what, e.x + e.w / 2, e.y + e.h / 2, cx, cy)
		end
		turn(1, step, 0, "0 + 1")
		turn(-2, 360 - step, 0, "1 - 2")
		turn(90 / step + 1, 90, 1, "a quarter turn on")
		T.check(e.w == h and e.h == w, "at 90: %dx%d (want %dx%d)", e.w, e.h, h, w)
		props:setangle(e, 0, true)
	end,
})


-- a vertical mover's travel distance never goes below its floor: 0 for
-- crushers (they may travel less than their height), the height for others
-- (with no grid: free travel)
T.job("vertical travel distance", {
	frames = 2,
	setup = function()
		editmap()
		local gridscale = editor.gridscale
		editor.gridscale = 0
		local crusher = { movey = true, type = "crusher", movedist = 10, h = 40 }
		local platform = { movey = true, movedist = 60, h = 40 }
		world.entities.probe = { crusher }
		pick(crusher)
		for _ = 1, 30 do editor:setattribute(-1, 1/60) end
		T.check(crusher.movedist == 0, "crusher travel %s after 30 steps down from 10 (want 0)", crusher.movedist)
		editor:setattribute(1, 1/60)
		T.check(crusher.movedist > 0, "crusher travel did not grow again: %s", crusher.movedist)

		world.entities.probe = { platform }
		pick(platform)
		for _ = 1, 30 do editor:setattribute(-1, 1/60) end
		T.check(platform.movedist == 40, "platform travel %s, below its height 40", platform.movedist)
		world.entities.probe = nil
		editor:clearsel()
		editor.gridscale = gridscale
	end,
})


-- holding ] for one second changes a value by the same whole amount at
-- any frame rate (with no grid: free travel)
T.job("adjust speed and frame rate", {
	frames = 2,
	setup = function()
		editmap()
		editor:clearsel()
		local gridscale = editor.gridscale
		editor.gridscale = 0
		local results = {}
		for _, fps in ipairs({ 30, 60, 144 }) do
			local e = { movex = true, movedist = 200, w = 10 }
			world.entities.probe = { e }
			pick(e)
			editor.attrcarry = 0
			for _ = 1, fps do editor:setattribute(1, 1 / fps) end
			results[#results + 1] = fps .. "fps +" .. (e.movedist - 200)
			T.check(math.abs(e.movedist - 320) <= 1 and e.movedist % 1 == 0,
				"%dfps: travel 200 -> %s after 1s (want 320, whole)", fps, e.movedist)
		end
		T.log("%s", T.join(results, ", "))
		world.entities.probe = nil
		editor:clearsel()
		editor.gridscale = gridscale
	end,
})


-- with a grid, [ / ] step travel by whole snap steps: one as the key goes
-- down (landing on the grid first), repeating only once held attrdelay;
-- at any frame rate
T.job("travel steps by the grid", {
	frames = 2,
	setup = function()
		editmap()
		editor:clearsel()
		local gridscale = editor.gridscale
		editor.gridscale = 2 -- snap steps of 20
		for _, fps in ipairs({ 60, 165 }) do
			local e = { movex = true, movedist = 137, w = 10 }
			world.entities.probe = { e }
			pick(e)
			-- ] goes down (as editor:update does), held for 0.2s
			editor.attrtime, editor.attrsteps = 0, 0
			for _ = 1, math.floor(0.2 * fps) do editor:setattribute(1, 1 / fps) end
			T.check(e.movedist == 140, "%dfps: travel 137 -> %s on a press (want 140)", fps, e.movedist)
			-- held on to 1s: a step each attrrepeat after attrdelay
			for _ = 1, math.floor(0.8 * fps) do editor:setattribute(1, 1 / fps) end
			local want = 140 + 20 * math.floor((1 - editor.attrdelay) / editor.attrrepeat + 1e-9)
			T.check(math.abs(e.movedist - want) <= 20 and e.movedist % 20 == 0,
				"%dfps: travel %s after 1s held (want about %d, on the grid)", fps, e.movedist, want)
			-- [ pressed: one step back down
			editor.attrtime, editor.attrsteps = 0, 0
			local before = e.movedist
			editor:setattribute(-1, 1 / fps)
			T.check(e.movedist == before - 20, "%dfps: [ took travel %s -> %s (want %s)", fps, before, e.movedist, before - 20)
		end
		world.entities.probe = nil
		editor:clearsel()
		editor.gridscale = gridscale
	end,
})


-- [ / ] set where a spikeball starts on its circle, all the way round; it
-- stays there in the editor, keeps it on save and reload, and goes round
-- from it in the game
T.job("a spikeball's start angle", {
	frames = 10,
	setup = function(job)
		editmap()
		enemies:add(player.x, player.y - 600, 0, 0, 0, "spikeball")
		local e = world.entities.enemy[#world.entities.enemy]
		pick(e)
		-- a second turned back from 0, past half way round
		for _ = 1, 60 do editor:setattribute(1, 1 / 60) end
		job.want = 2 * math.pi - 2
		T.check(math.abs(e.angleorigin - job.want) < 1e-6 and e.angle == e.angleorigin,
			"start angle %.3f after a second of ], want %.3f", e.angleorigin, job.want)
		job.e = e
	end,
	each = function(job)
		if job.e.angle ~= job.e.angleorigin then
			T.fail("the spikeball went round in the editor (%.3f from %.3f)", job.e.angle, job.e.angleorigin)
			job.frames = job.frame
		end
	end,
	finish = function(job)
		editor:clearsel()
		mapio:savemap("test_spikeball.lua")
		T.check(T.loadmap("test_spikeball.lua", "game"), "saved map did not load")
		local e
		for _, other in ipairs(world.entities.enemy) do
			if other.type == "spikeball" and other.xorigin == job.e.xorigin and other.yorigin == job.e.yorigin then e = other end
		end
		T.check(e and math.abs(e.angleorigin - job.want) < 0.001, "start angle after reload: %s",
			tostring(e and e.angleorigin))
		job.reloaded = e
	end,
})

T.job("a spikeball goes round from its start angle in the game", {
	frames = 3,
	setup = function(job)
		T.loadmap("newmap.lua", "game")
		enemies:add(player.x, player.y - 600, 0, 0, 0, "spikeball", 2)
		job.e = world.entities.enemy[#world.entities.enemy]
	end,
	finish = function(job)
		local e = job.e
		T.check(e.angle ~= 2 and math.abs(e.angle - 2) < 0.5, "angle %.3f, want it going round from 2", e.angle)
		T.check(e.angle >= 0 and e.angle < 2 * math.pi, "angle %.3f is not within a turn", e.angle)
	end,
})


-- everything that swings (a platform, a spikeball) shows a yellow square
-- on its pivot, the area a click selects it by; pointing there selects it
T.job("swing pivots marked", {
	frames = 2,
	setup = function()
		editmap()
		local x, y = camera.x, camera.y
		platforms:add({ x = x - 300, y = y - 200, w = 120, h = 30, swing = true, movespeed = 0, movedist = 0, angleorigin = 0 })
		enemies:add(x + 300, y - 200, 0, 0, 0, "spikeball")
		local swings = {
			world.entities.platform[#world.entities.platform],
			world.entities.enemy[#world.entities.enemy],
		}
		local rects, rect = {}, love.graphics.rectangle
		love.graphics.rectangle = function(mode, rx, ry, rw, rh)
			local r, g, b = love.graphics.getColor()
			if mode == "line" and r > 0.9 and g > 0.7 and b < 0.3 then
				rects[#rects + 1] = { rx, ry, rw, rh }
			end
		end
		editor:drawpivots()
		love.graphics.rectangle = rect
		for _, e in ipairs(swings) do
			local bx, by, bw, bh = editor:bounds(e)
			local found = false
			for _, r in ipairs(rects) do
				if r[1] == bx and r[2] == by and r[3] == bw and r[4] == bh then found = true end
			end
			T.check(found, "no yellow square on the %s's pivot", e.group or "swing")
			T.check(hover(e), "pointing at the %s's pivot didn't select it", e.group or "swing")
		end
		T.check(#rects >= 2, "%d yellow squares drawn", #rects)
	end,
})

-- [ / ] on a swing adjust its resting angle, not where the swing stopped
-- during play testing
T.job("adjust a swing", {
	frames = 2,
	setup = function()
		editmap()
		local e = { swing = true, angleorigin = 1.0, angle = 2.5 }
		world.entities.probe = { e }
		pick(e)
		editor:setattribute(1, 1 / 60)
		local want = 1.0 - 2 / 60
		T.check(math.abs(e.angleorigin - want) < 1e-6 and e.angle == e.angleorigin,
			"resting angle 1.0, stopped at 2.5: adjusted to %.3f (want %.3f)", e.angleorigin, want)
		world.entities.probe = nil
		editor:clearsel()
	end,
})


-- with nothing in view, no selection box or selection cursor is left over
T.job("nothing in view", {
	frames = 2,
	setup = function()
		editmap()
		T.check(hover(firstinview("platform")), "could not select a platform")
		T.check(editor.selbox and editor.mouse.cur == 2, "no selection box or cursor on a platform")

		-- far from every entity
		camera.x, camera.y = 1e6, 1e6
		point(1e6, 1e6)
		editor:selection()
		T.check(not editor.selbox, "selection box left over with nothing in view")
		T.check(editor.mouse.cur == 1, "selection cursor left over with nothing in view")
		T.check(editor.selname == "null", "selection name left over: %s", tostring(editor.selname))
	end,
})


-- drag from world x1, y1 to x2, y2 with the chosen type; returns the
-- entity placed in list, if any
local function dragplace(list, x1, y1, x2, y2)
	editor:clearsel()
	local before = #world.entities[list]
	editor.mouse.pressed.x, editor.mouse.pressed.y = x1, y1
	local sx, sy = camera:toCameraCoords(x2, y2)
	editor:mousereleased(sx, sy, 1)
	if #world.entities[list] > before then return world.entities[list][#world.entities[list]] end
end

-- a dragged out area is placed whichever way it is dragged; a click
-- places the minimum size
T.job("drag to place", {
	frames = 2,
	setup = function()
		editmap()
		choose("platform")
		local cx, cy = camera:toWorldCoords(love.graphics.getWidth() / 2, love.graphics.getHeight() / 2)
		cx, cy = editor:snap(cx), editor:snap(cy)
		local min = editor.entsizemin

		local function check(what, e, x, y, w, h)
			T.check(e, "%s: nothing placed", what)
			if not e then return end
			T.check(e.x == x and e.y == y and e.w == w and e.h == h,
				"%s: placed %d,%d %dx%d (want %d,%d %dx%d)", what, e.x, e.y, e.w, e.h, x, y, w, h)
		end
		check("down right", dragplace("platform", cx, cy, cx + 200, cy + 100), cx, cy, 200, 100)
		check("up left", dragplace("platform", cx, cy, cx - 200, cy - 100), cx - 200, cy - 100, 200, 100)
		check("up right", dragplace("platform", cx, cy, cx + 200, cy - 100), cx, cy - 100, 200, 100)
		check("click", dragplace("platform", cx, cy, cx, cy), cx, cy, min, min)
		editor.entsel = 1
	end,
})


-- numpad nudges move the selected entity to the next grid line along each
-- held direction (its top left; a grid step once on the grid), and the
-- pointer with it so the entity stays selected
T.job("nudge", {
	frames = 2,
	setup = function()
		editmap()
		editor.gridscale = 3
		local step = editor:snapsize()
		local e = firstinview("platform")
		T.check(hover(e), "could not select a platform")
		local x, y, mx = e.x, e.y, editor.mouse.x

		-- held keys, and a fake real mouse (the real pointer must not move)
		local held = {}
		local isdown, getpos, setpos = love.keyboard.isDown, love.mouse.getPosition, love.mouse.setPosition
		local real = { x = 300, y = 300 }
		love.keyboard.isDown = function(...)
			for _, k in ipairs({...}) do if held[k] then return true end end
			return false
		end
		love.mouse.getPosition = function() return real.x, real.y end
		love.mouse.setPosition = function(px, py) real.x, real.y = px, py end

		-- the next line right of x, and above y
		local nx = (math.floor(x / step) + 1) * step
		local ny = (math.ceil(y / step) - 1) * step
		held[editor.binds.moveright] = true
		editor:keypressed(editor.binds.moveright)
		T.check(e.x == nx and e.y == y, "right: moved %d,%d (want %d,0)", e.x - x, e.y - y, nx - x)
		T.check(editor.mouse.x == mx + nx - x, "pointer did not move with the entity")
		T.check(real.x == 300 + (nx - x) * camera.scale, "real mouse moved to %d (want %d)", real.x, 300 + (nx - x) * camera.scale)
		editor:selection()
		T.check(editor.entity_selected == e, "nudged entity is no longer selected")

		-- holding right, then pressing up: both directions, as before
		held[editor.binds.moveup] = true
		editor:keypressed(editor.binds.moveup)
		T.check(e.x == nx + step and e.y == ny, "right + up: moved %d,%d (want %d,%d)",
			e.x - x, e.y - y, nx + step - x, ny - y)

		love.keyboard.isDown, love.mouse.getPosition, love.mouse.setPosition = isdown, getpos, setpos
		editor.gridscale = 1
	end,
})


-- zoomed out, the grid fades as its lines close up on screen, and is not
-- drawn at all once they are gridfadepx[1] apart; normal zoom is unchanged
T.job("grid fade", {
	frames = 2,
	setup = function()
		editmap()
		local scale = camera.scale
		local low, high = editor.gridfadepx[1], editor.gridfadepx[2]
		editor.gridscale = 1
		local size = editor:snapsize()

		local function at(zoom)
			camera.scale = zoom
			return editor:gridfade()
		end
		T.check(at(1) == 1, "zoom 1: grid fade %s, want fully shown", at(1))
		T.check(at(high / size) == 1, "lines %dpx apart: fade %s, want 1", high, at(high / size))
		local mid = at((low + high) / 2 / size)
		T.check(mid > 0 and mid < 1, "lines %.1fpx apart: fade %s, want between 0 and 1", (low + high) / 2, mid)
		T.check(at(low / size) == 0, "lines %dpx apart: fade %s, want 0", low, at(low / size))
		T.check(at(0.5) < at(1) and at(0.4) < at(0.5), "fade does not fall as the camera zooms out")

		-- fully faded: only the pointer's crosshair (2 lines) is drawn
		camera.scale = editor.mincamerascale
		local lines, line = 0, love.graphics.line
		love.graphics.line = function() lines = lines + 1 end
		editor:drawgrid()
		love.graphics.line = line
		T.check(lines == 2, "zoom %s: %d lines drawn, want only the 2 crosshair lines", camera.scale, lines)

		camera.scale = scale
	end,
})


-- Ctrl + wheel zooms by the same factor per notch, keeping the map point
-- under the pointer still, within the zoom limits
T.job("zoom", {
	frames = 2,
	setup = function()
		editmap()
		local getpos = love.mouse.getPosition
		love.mouse.getPosition = function() return 200, 150 end
		camera.scale = 1
		local wx, wy = camera:toWorldCoords(200, 150)
		local px = player.x

		editor:zoom(3)
		T.check(math.abs(camera.scale - 1.1 ^ 3) < 1e-9, "3 notches in: zoom %s, want %s", camera.scale, 1.1 ^ 3)
		local ax, ay = camera:toWorldCoords(200, 150)
		T.check(math.abs(ax - wx) < 1e-6 and math.abs(ay - wy) < 1e-6,
			"point under the pointer moved from %.1f,%.1f to %.1f,%.1f", wx, wy, ax, ay)
		T.check(player.x ~= px, "the player (the camera's focus) did not move with the camera")

		editor:zoom(-3)
		T.check(math.abs(camera.scale - 1) < 1e-9, "3 notches back out: zoom %s, want 1", camera.scale)

		editor:zoom(100)
		T.check(camera.scale == editor.maxcamerascale, "zoom in past the limit: %s", camera.scale)
		editor:zoom(-200)
		T.check(camera.scale == editor.mincamerascale, "zoom out past the limit: %s", camera.scale)

		love.mouse.getPosition = getpos
		camera.scale = 1
	end,
})


-- U + wheel changes a platform's surface, down to 0 (none); new platforms
-- take the last one picked, and a saved map keeps it
T.job("platform surface", {
	frames = 3,
	setup = function(job)
		editmap()
		local e = firstinview("platform")
		T.check(hover(e), "could not select a platform")
		local from = e.surface
		T.hold(editor.binds.surfacesel)
		editor:wheelmoved(0, -1)
		T.check(e.surface == math.min(from + 1, #platforms.grass), "one notch down: surface %d, was %d", e.surface, from)
		editor:wheelmoved(0, 10)
		T.check(e.surface == 0, "past the top: surface %d, want 0 (none)", e.surface)
		T.check(editor.surfacesel == 0, "the surface for new platforms is %d, want 0", editor.surfacesel)
		editor:wheelmoved(0, -100)
		T.check(e.surface == #platforms.grass, "past the end: surface %d, want %d", e.surface, #platforms.grass)
		editor:wheelmoved(0, 100)
		T.releaseall()
		job.platform = e
	end,
	-- drawn with no surface on the frames between
	finish = function(job)
		local e = job.platform
		T.check(e.surface == 0, "surface %d before saving", e.surface)
		mapio:savemap("test_surface.lua")
		local x, y = e.xorigin, e.yorigin
		T.loadmap("test_surface.lua", "editing")
		local found
		for _, p in ipairs(world.entities.platform) do
			if p.xorigin == x and p.yorigin == y then found = p end
		end
		T.check(found and found.surface == 0, "after save and reload: surface %s, want 0",
			tostring(found and found.surface))
	end,
})


-- the outline drawn at the pointer is the box a click places, for every
-- type placed by clicking; measuring it leaves the map as it was
T.job("placement outline", {
	frames = 3,
	setup = function()
		editmap()
		local counts = function()
			local s = {}
			for name, list in pairs(world.entities) do s[#s+1] = name .. "=" .. #list end
			table.sort(s)
			return T.join(s, " ")
		end
		local before = counts()
		local spawn = world.entities.portal[1]
		local checked = 0
		for i, ent in ipairs(editor.entities) do
			editor.entsel = i
			if not editor:isdraggable() then
				for dir = 0, 3 do
					editor.entdir = dir
					local bx, by, bw, bh = editor:placebox()
					T.check(counts() == before, "measuring %s changed the map: %s", ent[1], counts())
					if bx then
						-- place one far away, and compare
						local x, y = 80000 + i * 1000, 80000
						local old = {}
						for _, list in pairs(world.entities) do
							for _, e in ipairs(list) do old[e] = true end
						end
						editor:place(x, y)
						local placed
						for _, list in pairs(world.entities) do
							for _, e in ipairs(list) do
								if not old[e] then placed = e end
							end
						end
						if T.check(placed, "%s placed nothing", ent[1]) then
							local px, py, pw, ph = editor:bounds(placed)
							-- a tip's width is random, so only its corner is known
							if ent[1] == "tip" then pw, ph = bw, bh end
							T.check(px == x + bx and py == y + by and pw == bw and ph == bh,
								"%s dir %d: outline %s,%s %sx%s, placed %s,%s %sx%s", ent[1], dir,
								x + bx, y + by, bw, bh, px, py, pw, ph)
							checked = checked + 1
							editor:clearsel()
							editor.entity_selected, editor.selectedlist = placed, nil
							for name, list in pairs(world.entities) do
								for n = #list, 1, -1 do
									if list[n] == placed then table.remove(list, n); collision:removeShape(placed) end
								end
							end
							if ent[1] == "spawn" or ent[1] == "goal" then
								-- placing replaced the map's own; put the old one back
								world.entities.portal = {}
								editmap()
								before = counts()
							end
						end
					else
						T.fail("no outline for %s", ent[1])
					end
				end
			end
		end
		T.check(checked > 20, "only %d types checked", checked)
		T.check(world.entities.portal[1] ~= nil, "the spawn portal is gone")
		editor.entsel, editor.entdir = 1, 0
		-- drawn on the following frames, at a pointer over nothing
		point(-90000, -90000)
	end,
})


-- "New Map" makes a spawn on one platform, without reading a file
T.job("new map", {
	frames = 30,
	setup = function()
		T.check(T.loadmap(mapio.newmap, "editing"), "new map did not load in the editor")
		T.check(#world.entities.platform == 1, "%d platforms, want 1", #world.entities.platform)
		local spawn = world.entities.portal[1]
		T.check(spawn and spawn.type == "spawn", "no spawn")
		local p = world.entities.platform[1]
		T.check(spawn and spawn.y + spawn.h == p.y, "spawn is not on the platform")
		T.check(not mapio:savemap(mapio.newmap), "saved a new map without a name")
		T.check(not love.filesystem.getInfo("maps/" .. mapio.newmap), "a file was written for the unnamed map")
	end,
})


-- F3 asks for a name, filled in; keys and typing go to the prompt only
T.job("save prompt", {
	frames = 30,
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		love.keypressed(editor.binds.savemap)
		T.check(editor.prompt, "F3 did not open the save prompt")
		if not editor.prompt then return end
		T.check(editor.prompt.name == "map1", "suggested %q, want map1", editor.prompt.name)
		T.check(input.override ~= nil, "the player's actions are not held off")
		T.check(love.keyboard.hasTextInput(), "text input is off, so typing does nothing")

		-- the pointer does not hover or select in the world under the prompt
		editor:clearsel()
		local p = world.entities.platform[1]
		local sx, sy = camera:toCameraCoords(p.x + p.w / 2, p.y + p.h / 2)
		editor:mousemoved(sx, sy, 1, 1)
		point(p.x + p.w / 2, p.y + p.h / 2)
		editor:update(1 / 60)
		T.check(not editor.is_selected, "the platform under the prompt was hovered")

		-- typing: only plain file name characters, backspace
		love.textinput("_a b/c.d")
		T.check(editor.prompt.name == "map1_abcd", "typed name %q", editor.prompt.name)
		love.keypressed("backspace")
		T.check(editor.prompt.name == "map1_abc", "after backspace %q", editor.prompt.name)

		-- editor keys and clicks don't reach the editor
		local count = #world.entities.platform
		love.keypressed(editor.binds.delete)
		editor:mousepressed(400, 300, 1)
		editor:mousereleased(400, 300, 1)
		editor.entsel = 1
		T.check(#world.entities.platform == count, "editor input went through the prompt")

		-- Esc cancels, and stays in the editor
		love.keypressed("escape")
		T.check(not editor.prompt and mode == "editing", "Esc: prompt %s, mode %s", tostring(editor.prompt), mode)
		T.check(input.override == nil, "input override left on after cancelling")
		T.check(not love.keyboard.hasTextInput(), "text input left on after cancelling")
		T.check(world.map == mapio.newmap, "cancelling renamed the map: %s", world.map)

		-- Enter saves under the typed name, and goes on with that file
		love.keypressed(editor.binds.savemap)
		editor.prompt.name = ""
		love.textinput("test_saved")
		love.keypressed("return")
		T.check(not editor.prompt, "Enter did not close the prompt")
		T.check(world.map == "test_saved.lua", "map is now %s", world.map)
		T.check(mapio:issaved("test_saved.lua"), "test_saved.lua was not saved")
		T.check(editor.saved, "no saved toast")

		-- F3 again: the current name, no warning for saving over itself
		love.keypressed(editor.binds.savemap)
		T.check(editor.prompt.name == "test_saved", "second save suggested %q", editor.prompt.name)
		T.check(editor:promptwarning() == nil, "warning when saving over itself: %s", tostring(editor:promptwarning()))
		editor.prompt.name = "tutorial"
		T.check(editor:promptwarning(), "no warning for a built-in map's name")
		love.filesystem.write("maps/test_other.lua", love.filesystem.read("maps/test_saved.lua"))
		editor.prompt.name = "test_other"
		T.check(editor:promptwarning(), "no warning for another saved map's name")
		-- an empty name is not saved
		editor.prompt.name = ""
		love.keypressed("return")
		T.check(editor.prompt, "Enter with no name closed the prompt")
		love.keypressed("escape")
		love.filesystem.remove("maps/test_other.lua")
		love.filesystem.remove("maps/test_saved.lua")
	end,
})


-- platform_f places falling platforms, solid or one-way as chosen with B
-- (platforms.placeclip), and a saved map keeps them
T.job("falling platforms", {
	frames = 30,
	setup = function()
		editmap()
		editor:clearsel()
		local placed = {}
		for _, kind in ipairs({ { "platform_f", true }, { "platform_f", false } }) do
			platforms.placeclip = kind[2]
			for i, ent in ipairs(editor.entities) do
				if ent[1] == kind[1] then editor.entsel = i end
			end
			T.check(editor.entities[editor.entsel][1] == kind[1], "%s is not in the palette", kind[1])
			T.check(editor:isdraggable(), "%s is not dragged out to size", kind[1])
			local x = 70000 + #placed * 1000
			editor:placedraggable(x, 70000, x + 300, 70040)
			local p = world.entities.platform[#world.entities.platform]
			T.check(p.fall == true and p.clip == kind[2] and p.w == 300 and p.h == 40,
				"%s placed fall=%s clip=%s %dx%d", kind[1], tostring(p.fall), tostring(p.clip), p.w, p.h)
			placed[#placed + 1] = { x = p.xorigin, clip = kind[2] }
		end
		editor.entsel = 1
		mapio:savemap("test_fall.lua")
		T.loadmap("test_fall.lua", "editing")
		for _, want in ipairs(placed) do
			local found
			for _, p in ipairs(world.entities.platform) do
				if p.xorigin == want.x then found = p end
			end
			T.check(found and found.fall == true and found.clip == want.clip,
				"after save and reload: fall=%s clip=%s", tostring(found and found.fall), tostring(found and found.clip))
		end
		-- the others are not falling platforms
		local plain = 0
		for _, p in ipairs(world.entities.platform) do
			if not p.fall then plain = plain + 1 end
		end
		T.check(plain == #world.entities.platform - 2, "%d plain platforms of %d", plain, #world.entities.platform)
		love.filesystem.remove("maps/test_fall.lua")
		platforms.placeclip = true
	end,
})


-- B: a platform solid, or one-way and drawn behind. It flips the platform
-- under the pointer (an undo step) and new platforms follow; over nothing
-- it does nothing; moving ones stay one-way; a hole cuts only the solid.
-- The one-way palette duplicates are gone
T.job("solid or one-way (B)", {
	frames = 2,
	setup = function()
		editmap()
		platforms.placeclip = true
		for _, gone in ipairs({ "platform_b", "platform_fb" }) do
			for _, ent in ipairs(editor.entities) do
				T.check(ent[1] ~= gone, "%s is still in the palette", gone)
			end
		end

		-- a solid platform, with a hole in it
		local cx, cy = math.round(camera.x), math.round(camera.y)
		platforms:add({ x = cx, y = cy - 2000, w = 300, h = 100, clip = true, surface = 0 })
		local plats = world.entities.platform
		local p = plats[#plats]
		holes:add(cx + 100, cy - 1980, 60, 60)
		local h = world.entities.hole[#world.entities.hole]
		T.check(holes:cuts(h, p), "the hole doesn't cut the solid platform")
		local undos = #editor.undos

		pick(p)
		editor.selectedlist = "platform"
		love.keypressed(editor.binds.behind)
		T.check(p.clip == false and platforms.placeclip == false, "B: clip %s, new platforms %s",
			tostring(p.clip), tostring(platforms.placeclip))
		T.check(editor.selname == "platform (one-way)", "shown as %s", tostring(editor.selname))
		T.check(not holes:cuts(h, p), "the hole still cuts the one-way platform")
		T.check(#editor.undos == undos + 1, "B made %d undo steps", #editor.undos - undos)

		-- the next platform placed is one-way too
		choose("platform")
		editor:placedraggable(70000, 70000, 70300, 70040)
		T.check(plats[#plats].clip == false, "a platform placed after B is solid")

		-- undone: solid again
		T.hold("lctrl")
		love.keypressed(editor.binds.undo)
		T.releaseall()
		local back
		for _, q in ipairs(world.entities.platform) do
			if q.xorigin == cx and q.yorigin == cy - 2000 then back = q end
		end
		T.check(back and back.clip == true, "undo left clip %s", tostring(back and back.clip))

		-- over nothing: nothing changes, and no notice
		editor:clearsel()
		choose("platform")
		undos, editor.note = #editor.undos, nil
		local placeclip = platforms.placeclip
		love.keypressed(editor.binds.behind)
		T.check(platforms.placeclip == placeclip and not editor.note, "B over nothing: new platforms %s, notice %s",
			tostring(platforms.placeclip), tostring(editor.note))
		T.check(#editor.undos == undos, "B over nothing made an undo step")

		-- a moving platform stays one-way
		platforms:add({ x = cx, y = cy - 2500, w = 200, h = 30, movex = true, movespeed = 100, movedist = 200, surface = 0 })
		local m = world.entities.platform[#world.entities.platform]
		pick(m)
		editor.selectedlist = "platform"
		love.keypressed(editor.binds.behind)
		T.check(m.clip == false, "B made a moving platform solid")

		editor:clearsel()
		platforms.placeclip = true
		editor.entsel = 1
	end,
})


-- the map settings form (F2): fields change the map at once, Esc or Cancel
-- puts back what it had, Save keeps it, and the map file keeps it too
T.job("map settings", {
	frames = 2,
	setup = function()
		editmap()
		local function count()
			local n = 0
			for _, list in pairs(world.entities) do n = n + #list end
			return n
		end
		local function focus(id)
			for i, f in ipairs(editor.settingsfields) do
				if f.id == id then editor.settings.focus = i end
			end
		end
		local function click(r)
			local x, y = r.x + r.w / 2, r.y + r.h / 2
			editor:mousepressed(x, y, 1)
			editor:mousereleased(x, y, 1)
		end
		local before = {
			title = world.maptitle, description = world.mapdescription, theme = world.theme,
			background = world.background, music = world.mapmusic, sky = { sky_r, sky_g, sky_b },
		}

		love.keypressed(editor.binds.mapsettings)
		T.check(editor.settings, "F2 did not open the map settings")
		if not editor.settings then return end
		T.check(input.override ~= nil, "the player's actions are not held off")
		T.check(love.keyboard.hasTextInput(), "text input is off, so typing does nothing")
		local entities = count()

		-- text: typed into the focused field, backspace, Tab to the next
		love.keypressed("backspace")
		love.textinput("!")
		T.check(world.maptitle == before.title:sub(1, -2) .. "!", "title %q", world.maptitle)
		love.keypressed("tab")
		love.textinput("Héllo")
		love.keypressed("backspace")
		T.check(world.mapdescription == before.description .. "Héll", "description %q", world.mapdescription)

		-- choices: arrows and clicks on the arrows step them, and show at once
		love.keypressed("tab")
		love.keypressed("right")
		T.check(world.theme ~= before.theme, "theme did not change")
		love.keypressed("down")
		love.keypressed("right")
		T.check(world.background ~= before.background and #world.parallax.layers > 0 or world.background == "none",
			"background %s, %d layers", world.background, #world.parallax.layers)
		local l = editor:settingslayout()
		local m = l.rows.music
		editor:mousepressed(m.x + m.w - 4, m.y + m.h / 2, 1)
		editor:mousereleased(m.x + m.w - 4, m.y + m.h / 2, 1)
		T.check(world.mapmusic == sound:stepmusic(before.music, 1) and editor:settingschoice("music") == world.mapmusic,
			"music %s after clicking >", tostring(world.mapmusic))

		-- the grid: a drag sets the slot's colour (slot 1, the sky)
		local g = l.grid
		editor:mousepressed(g.x + 2, g.y + g.h / 2, 1)
		editor:mousemoved(g.x + g.w * 2 / 3, g.y + g.h / 2, 1, 1)
		editor:mousereleased(g.x + g.w * 2 / 3, g.y + g.h / 2, 1)
		local r, gg, b = sky_r, sky_g, sky_b
		T.check(world.colours.sky and b > r and b > gg, "the middle of the grid at 2/3 is not blue: %s", tostring(world.colours.sky))

		-- the hex box: a whole colour applies, a partial one does not
		focus("hex")
		for _ = 1, 7 do love.keypressed("backspace") end
		love.textinput("#12zz34")
		T.check(editor.settings.hex == "#1234", "hex box %q", editor.settings.hex)
		T.check(world.colours.sky ~= "#1234", "a partial colour was applied")
		love.textinput("56")
		T.check(world.colours.sky == "#123456" and math.abs(sky_r - 0x12 / 255) < 1e-6, "typed #123456: %s, sky_r %s",
			tostring(world.colours.sky), sky_r)
		T.check(count() == entities, "the form's clicks reached the world: %d entities, was %d", count(), entities)

		-- Esc puts everything back
		love.keypressed("escape")
		T.check(not editor.settings and input.override == nil and not love.keyboard.hasTextInput(),
			"Esc did not close the form cleanly")
		T.check(world.maptitle == before.title and world.mapdescription == before.description, "text not put back")
		T.check(world.theme == before.theme and world.background == before.background and world.mapmusic == before.music,
			"theme %s, background %s, music %s not put back", world.theme, world.background, tostring(world.mapmusic))
		T.check(next(world.colours) == nil and sky_r == before.sky[1] and sky_b == before.sky[3], "colours not put back")

		-- Save (clicked) keeps them, without the click placing anything
		love.keypressed(editor.binds.mapsettings)
		world.mapdescription = ""
		love.keypressed("tab")
		love.textinput("A \"quoted\"\ndescription")
		focus("colour")
		love.keypressed("right")
		focus("hex")
		for _ = 1, 7 do love.keypressed("backspace") end
		love.textinput("#abcdef")
		editor:settingsstep("background", 1)
		local background = world.background
		world.mapmusic = "sounds/music/happy.ogg"
		click(editor:settingslayout().rows.save)
		T.check(not editor.settings, "Save did not close the form")
		T.check(count() == entities, "clicking Save placed something: %d entities, was %d", count(), entities)
		T.check(world.colours.accent == "#abcdef", "accent %s", tostring(world.colours.accent))

		-- and the map keeps them through save and reload
		T.check(mapio:savemap("test_settings.lua"), "could not save")
		world.map = "test_settings.lua"
		world:init("editing")
		T.check(world.mapdescription == "A \"quoted\"\ndescription", "description after reload %q", world.mapdescription)
		T.check(world.background == background, "background after reload %s, want %s", world.background, background)
		T.check(world.mapmusic == "sounds/music/happy.ogg", "music after reload %s", tostring(world.mapmusic))
		T.check(world.colours.accent == "#abcdef" and math.abs(accent_g - 0xcd / 255) < 1e-6,
			"accent after reload %s", tostring(world.colours.accent))
		love.filesystem.remove("maps/test_settings.lua")
	end,
})


-- every palette entry gets a thumbnail drawn by its own draw function
-- (not the name in a box), and drawing them leaves the map as it was
T.job("thumbnails", {
	frames = 2,
	setup = function()
		editmap()
		local counts = {}
		for name, list in pairs(world.entities) do counts[name] = #list end
		local theme, sky = world.theme, sky_r
		local labelled = {}
		for n, entry in ipairs(editor.entities) do
			editor.thumbs[n] = nil
			local drew
			local ok = T.try("thumbnail " .. entry[1], function() drew = select(2, editor:thumbnail(n)) end)
			if ok and not drew then labelled[#labelled + 1] = entry[1] end
		end
		T.check(#labelled == 0, "drawn as a name only: %s", T.join(labelled, ", "))
		for name, list in pairs(world.entities) do
			T.check(#list == (counts[name] or 0), "%s: %d entities, was %d", name, #list, counts[name] or 0)
		end
		T.check(world.theme == theme and sky_r == sky, "theme now %s, was %s", world.theme, theme)
		T.check(editor.entsel == 1, "entsel changed to %d", editor.entsel)
	end,
})


-- the entity browser (E): opens at the chosen entry, tabs hold every
-- entry once, a click or Enter picks, Esc leaves the choice alone, and
-- its clicks don't reach the world
T.job("entity browser", {
	frames = 2,
	setup = function()
		editmap()
		local function count()
			local n = 0
			for _, list in pairs(world.entities) do n = n + #list end
			return n
		end
		local entities = count()

		-- every palette entry in exactly one tab
		local seen = {}
		for _, tab in ipairs(editor:browsertablist()) do
			for _, n in ipairs(tab.items) do seen[n] = (seen[n] or 0) + 1 end
		end
		for n, entry in ipairs(editor.entities) do
			T.check(seen[n] == 1, "%s is in %d tabs", entry[1], seen[n] or 0)
		end

		-- opens at the chosen entry's tab and tile
		local want
		for n, entry in ipairs(editor.entities) do
			if entry[1] == "spring_m" then want = n end
		end
		editor.entsel = want
		love.keypressed(editor.binds.entbrowser)
		local b = editor.browser
		T.check(b, "E did not open the browser")
		if not b then return end
		T.check(input.override ~= nil, "the player's actions are not held off")
		T.check(b.tabs[b.tab].name == "Bouncy" and b.tabs[b.tab].items[b.grid.selected] == want,
			"opened at %s tile %d", b.tabs[b.tab].name, b.grid.selected)

		-- arrows move, Esc closes without changing the choice
		love.keypressed("right")
		love.keypressed("escape")
		T.check(not editor.browser and input.override == nil, "Esc did not close the browser")
		T.check(editor.entsel == want, "Esc changed the choice to %s", editor.entities[editor.entsel][1])

		-- Tab to the next tab, Enter picks its first entry
		love.keypressed(editor.binds.entbrowser)
		b = editor.browser
		local tab = b.tab
		love.keypressed("tab")
		T.check(b.tab == tab % #b.tabs + 1 and b.grid.selected == 1, "Tab: tab %d tile %d", b.tab, b.grid.selected)
		local first = b.tabs[b.tab].items[1]
		love.keypressed("return")
		T.check(not editor.browser and editor.entsel == first, "Enter picked %s, want %s",
			editor.entities[editor.entsel][1], editor.entities[first][1])

		-- a click on a tab, then on a tile, picks that tile
		love.keypressed(editor.binds.entbrowser)
		b = editor.browser
		local l = editor:browserlayout()
		local props
		for i, t in ipairs(b.tabs) do
			if t.name == "Props" then props = i end
		end
		local box = l.tabs[props]
		editor:mousepressed(box.x + 5, box.y + 5, 1)
		editor:mousereleased(box.x + 5, box.y + 5, 1)
		T.check(b.tab == props, "clicking the Props tab: tab %s", b.tabs[b.tab].name)
		editor:update(1 / 60)
		local x, y, w, h = b.grid:tilebounds(3)
		editor:mousemoved(x + w / 2, y + h / 2, 1, 1)
		T.check(b.grid.hover == 3, "hover on tile 3: %d", b.grid.hover)
		local third = b.tabs[props].items[3]
		editor:mousepressed(x + w / 2, y + h / 2, 1)
		editor:mousereleased(x + w / 2, y + h / 2, 1)
		T.check(not editor.browser and editor.entsel == third, "clicked %s, want %s",
			editor.entities[editor.entsel][1], editor.entities[third][1])
		T.check(count() == entities, "the browser's clicks reached the world: %d entities, was %d", count(), entities)

		-- the close button, and E, close it and leave the choice alone
		local chosen = editor.entsel
		love.keypressed(editor.binds.entbrowser)
		local close = editor:browserlayout().close
		editor:mousemoved(close.x + close.w / 2, close.y + close.h / 2, 1, 1)
		T.check(editor.browser.closehover, "the close button is not lit under the pointer")
		editor:mousepressed(close.x + close.w / 2, close.y + close.h / 2, 1)
		editor:mousereleased(close.x + close.w / 2, close.y + close.h / 2, 1)
		T.check(not editor.browser and editor.entsel == chosen, "the close button: browser %s, choice %s",
			tostring(editor.browser), editor.entities[editor.entsel][1])
		T.check(count() == entities, "clicking close reached the world")
		love.keypressed(editor.binds.entbrowser)
		love.keypressed(editor.binds.entbrowser)
		T.check(not editor.browser and editor.entsel == chosen, "E did not close the browser")

		-- the wheel scrolls a tab longer than the window
		love.keypressed(editor.binds.entbrowser)
		b = editor.browser
		editor:browsertab(props)
		editor:wheelmoved(0, -3)
		for _ = 1, 60 do editor:update(1 / 60) end
		T.check(b.grid.scroll > 0 or b.grid:maxscroll() == 0, "the wheel did not scroll (max %d)", b.grid:maxscroll())
		love.keypressed("escape")
		editor.entsel = 1
	end,
})


-- the close buttons: map settings and the save prompt cancel, help
-- closes; none of the clicks reach the world
T.job("close buttons", {
	frames = 2,
	setup = function()
		editmap()
		local function count()
			local n = 0
			for _, list in pairs(world.entities) do n = n + #list end
			return n
		end
		local entities = count()
		local function click(box)
			local x, y = box.x + box.w / 2, box.y + box.h / 2
			editor:mousepressed(x, y, 1)
			editor:mousereleased(x, y, 1)
		end

		-- map settings: a change, then close puts it back
		local title = world.maptitle
		love.keypressed(editor.binds.mapsettings)
		love.textinput("!")
		click(editor:settingslayout().close)
		T.check(not editor.settings and world.maptitle == title, "map settings close: open %s, title %q",
			tostring(editor.settings), world.maptitle)

		-- the save prompt (its box is kept when it draws)
		love.keypressed(editor.binds.savemap)
		editor:drawsaveprompt()
		click(editor.promptclose)
		T.check(not editor.prompt and input.override == nil, "save prompt close: prompt %s", tostring(editor.prompt))

		-- help
		editor.showhelpmenu = true
		editor:drawhelpmenu()
		click(editor.helpclose)
		T.check(not editor.showhelpmenu, "help close did not close it")

		T.check(count() == entities, "a close button's click reached the world: %d entities, was %d", count(), entities)
	end,
})


-- the help window holds the mouse and keys like the other windows: a
-- click or key under it doesn't reach the map, the pointer is drawn above
-- it, and H or Escape close it
T.job("help window", {
	frames = 2,
	setup = function()
		editmap()
		local function count()
			local n = 0
			for _, list in pairs(world.entities) do n = n + #list end
			return n
		end
		local entities = count()
		for i, ent in ipairs(editor.entities) do
			if ent[1] == "coin" then editor.entsel = i end
		end

		love.keypressed(editor.binds.helptoggle)
		T.check(editor.showhelpmenu and editor:modal(), "H did not open help as a window")

		-- a click in an empty spot would place a coin
		local cx, cy = love.graphics.getWidth() / 2, love.graphics.getHeight() / 2
		editor:mousemoved(cx, cy, 1, 1)
		editor:mousepressed(cx, cy, 1)
		editor:mousereleased(cx, cy, 1)
		editor:mousepressed(cx, cy, 2)
		editor:mousereleased(cx, cy, 2)
		T.check(count() == entities, "a click under help reached the map: %d entities, was %d", count(), entities)

		-- the pointer is drawn once, after the window (above it)
		local above, below = 0, 0
		local helpdrawn = false
		local draw, drawhelp = love.graphics.draw, editor.drawhelpmenu
		editor.drawhelpmenu = function(...) helpdrawn = true return drawhelp(...) end
		love.graphics.draw = function(img, ...)
			for _, cursor in pairs(editor.mouse.cursors) do
				if img == cursor then
					if helpdrawn then above = above + 1 else below = below + 1 end
				end
			end
			return draw(img, ...)
		end
		local ok, err = pcall(editor.draw, editor)
		love.graphics.draw, editor.drawhelpmenu = draw, drawhelp
		T.check(ok, "drawing the editor with help open: %s", tostring(err))
		T.check(above == 1 and below == 0, "the pointer was drawn %d times above help and %d under it", above, below)

		-- keys: none of the editor's act, and none reach the player
		local sel = editor.entsel
		love.keypressed(editor.binds.entselup)
		love.keypressed(editor.binds.entbrowser)
		T.check(editor.entsel == sel and not editor.browser, "a key under help reached the editor")
		love.keypressed(editor.binds.helptoggle)
		T.check(not editor.showhelpmenu and not editor:modal(), "H did not close help")
		love.keypressed(editor.binds.helptoggle)
		love.keypressed("escape")
		T.check(not editor.showhelpmenu and mode == "editing", "Escape: help %s, mode %s",
			tostring(editor.showhelpmenu), mode)
		editor.entsel = 1
	end,
})


-- a new entity type given only by its own registration (as an entity
-- file would) is in the browser, placed, picked, drawn, updated, saved
-- and loaded again, with no change to the editor, world or map saver
T.job("a new entity type needs only its own registration", {
	frames = 3,
	setup = function(job)
		local kind = { drawn = 0, updated = 0 }
		testkinds = kind -- global, as its save line calls it
		function kind:add(x, y)
			table.insert(world.entities.testkind, { x = x, y = y, w = 30, h = 30, group = "testkind" })
		end
		function kind:draw() self.drawn = self.drawn + 1 end
		function kind:update() self.updated = self.updated + 1 end
		entities:register("testkind", kind, {
			draworder = 1000, updateorder = 1000, saveorder = 1000,
			tab = "Tests",
			save = function(e) return "testkinds:add(" .. e.x .. "," .. e.y .. ")" end,
		})
		entities:palette("testkind", "testkind", { place = function(x, y) kind:add(x, y) end })
		job.kind = kind
		job.n = #editor.entities

		T.loadmap("newmap.lua", "editing")
		local intab
		for _, tab in ipairs(editor:browsertablist()) do
			for _, n in ipairs(tab.items) do
				if n == job.n then intab = tab.name end
			end
		end
		T.check(intab == "Tests", "the new type is in tab %s, not its own", tostring(intab))
		T.check(editor.entorder[1] == "testkind", "drawn last but not picked first: %s", editor.entorder[1])

		editor.entsel = job.n
		editor.is_selected = false
		editor:place(70000, -70000)
		T.check(#world.entities.testkind == 1, "%d placed, want 1", #world.entities.testkind)
		kind.drawn, kind.updated = 0, 0
	end,
	finish = function(job)
		local kind = job.kind
		T.check(kind.drawn > 0 and kind.updated > 0, "drawn %d and updated %d times", kind.drawn, kind.updated)
		mapio:savemap("test_testkind.lua")
		T.check(T.loadmap("test_testkind.lua", "editing"), "saved map did not load")
		local e = world.entities.testkind[1]
		T.check(#world.entities.testkind == 1 and e.x == 70000 and e.y == -70000, "not kept on save and reload")

		-- unregister it, for the jobs after
		entities.lists.testkind, entities.groups.testkind = nil, nil
		table.remove(editor.entities, job.n)
		editor.entsel = 1
		entities:sort()
		testkinds = nil
	end,
})


-- ctrl+wheel zoom while play testing in the editor (edit toggle off) is
-- about the player: the player isn't moved, so doesn't end up in a
-- platform and fall through it
T.job("zoom while play testing leaves the player be", {
	frames = 90,
	setup = function(job)
		T.loadmap("newmap.lua", "editing")
		editing = false
		love.mouse.setPosition(20, 20)
	end,
	each = function(job)
		if job.frame == 60 then
			-- on the ground by now
			job.x, job.y = player.x, player.y
			for _, n in ipairs({ 3, -5, 4, -2 }) do
				editor:zoom(n)
				if player.x ~= job.x or player.y ~= job.y then
					T.fail("zooming moved the player from %d,%d to %d,%d", job.x, job.y, player.x, player.y)
					break
				end
			end
		end
	end,
	finish = function(job)
		T.check(math.abs(player.y - job.y) < 1, "the player went from y %d to %d after zooming", job.y, player.y)
		editing = true
		camera.scale = 1
	end,
})


-- shape mode: Q over a platform shows a handle on each corner, ] / [ add
-- or take away handles along its edges, as far apart on every edge (half
-- the longest edge, halved each level, to 10 px), Q or Escape (not to the title) ends
-- it; a dragged corner moves its point, and keeps it through ] and [; a
-- move making the outline cross itself is refused; straight runs are
-- dropped on leaving, and a box is a rectangle again
T.job("shape a platform", {
	frames = 2,
	setup = function()
		editmap()
		local cx, cy = camera:toWorldCoords(love.graphics.getWidth() / 2, love.graphics.getHeight() / 2)
		cx, cy = math.round(cx / 10) * 10, math.round(cy / 10) * 10
		platforms:add({ x = cx, y = cy, w = 200, h = 100, clip = true })
		local p = world.entities.platform[#world.entities.platform]
		local function shapeit()
			T.check(hover(p), "could not point at the platform")
			love.keypressed(editor.binds.shape)
			return editor.shaping == p
		end

		-- in and out: Q, then Escape, which stays in the editor
		T.check(shapeit(), "Q didn't start shaping")
		T.check(p.points and #p.points == 8, "started with %d points, not the 4 corners", p.points and #p.points / 2 or 0)
		-- ]: every 100 px (6 points), then every 50 (12), evenly spaced
		love.keypressed(editor.binds.incmovedist)
		T.check(#p.points == 12, "] gave %d points, not 6 (every 100px)", #p.points / 2)
		love.keypressed(editor.binds.incmovedist)
		T.check(#p.points == 24, "] again: %d points, not 12 (every 50px)", #p.points / 2)
		for k = 1, #p.points, 2 do
			local j = k + 2 > #p.points and 1 or k + 2
			local d = math.abs(p.points[j] - p.points[k]) + math.abs(p.points[j + 1] - p.points[k + 1])
			if d ~= 50 then T.fail("handles %d and %d are %dpx apart, not 50", (k + 1) / 2, (j + 1) / 2, d) break end
		end
		-- no closer than 10 px, however many times
		for _ = 1, 20 do love.keypressed(editor.binds.incmovedist) end
		T.check(editor.shapelevel == 5, "] went to level %d, not 5 (every 10px)", editor.shapelevel)
		-- [ back to the corners
		for _ = 1, 8 do love.keypressed(editor.binds.decmovedist) end
		T.check(#p.points == 8 and editor.shapelevel == 0, "[ back: %d points at level %d, not 4 at 0", #p.points / 2, editor.shapelevel)
		love.keypressed(editor.binds.shape)
		T.check(not editor.shaping and not p.points, "Q didn't end shaping back to a rectangle")
		T.check(shapeit(), "Q didn't start shaping again")
		love.keypressed(binds.exit)
		T.check(mode == "editing" and not editor.shaping, "Escape: mode %s, shaping %s", mode, tostring(editor.shaping))
		T.check(not p.points, "an unchanged rectangle kept points")

		-- drag the top left corner down its side to (0, 60)
		T.check(shapeit(), "Q didn't start shaping a third time")
		local function drag(i, x, y)
			local sx, sy = camera:toCameraCoords(p.points[i] + p.x, p.points[i + 1] + p.y)
			editor:mousepressed(sx, sy, 1)
			T.check(editor.shapedrag == i, "pressed on point %d, dragging %s", i, tostring(editor.shapedrag))
			local isdown = love.mouse.isDown
			love.mouse.isDown = function() return true end
			point(x, y)
			local ok, err = pcall(editor.shapemoved, editor)
			love.mouse.isDown = isdown
			T.check(ok, "dragging crashed: %s", tostring(err))
			editor:mousereleased(camera:toCameraCoords(x, y))
			T.check(not editor.shapedrag, "still dragging after the release")
		end
		drag(1, cx, cy + 60)
		T.check(p.x == cx and p.y == cy and p.points[1] == 0 and p.points[2] == 60,
			"the corner is at %d,%d (box %d,%d), not 0,60", p.points[1], p.points[2], p.x - cx, p.y - cy)
		T.check(collision.polyvalid(p.points), "the dragged outline isn't valid")

		-- the moved corner stays through ] and [
		love.keypressed(editor.binds.incmovedist)
		T.check(#p.points > 8, "] added no points to the dragged outline")
		love.keypressed(editor.binds.decmovedist)
		local kept = false
		for k = 1, #p.points, 2 do
			if p.points[k] == 0 and p.points[k + 1] == 60 then kept = true end
		end
		T.check(kept and #p.points == 8, "] then [: %d points, the corner at 0,60 %s", #p.points / 2, kept and "kept" or "lost")

		-- across the far side: refused, the outline unchanged
		local before = { unpack(p.points) }
		drag(1, cx + 300, cy + 50)
		T.check(#p.points == #before, "a crossing move changed the point count")
		for k, v in ipairs(before) do
			if p.points[k] ~= v then T.fail("a crossing move moved point %d", (k + 1) / 2) break end
		end

		-- done: just the corners left
		love.keypressed(editor.binds.shape)
		local want = { 0, 60, 200, 0, 200, 100, 0, 100 }
		local got = p.points and #p.points or 0
		T.check(got == #want, "left with %d points, not %d", got / 2, #want / 2)
		if got == #want then
			-- the same outline, from whichever point
			local s = ""
			for k = 1, got do s = s .. p.points[k] .. "," end
			s = s .. s
			local w = ""
			for k = 1, #want do w = w .. want[k] .. "," end
			T.check(s:find(w, 1, true), "the outline is %s, not %s", s, w)
		end

		-- the session is one undo step: back to the rectangle
		T.check(#editor.undos == 1, "%d undo steps from shaping, not 1", #editor.undos)
		T.hold("lctrl")
		love.keypressed(editor.binds.undo)
		T.releaseall()
		local back = world.entities.platform[#world.entities.platform]
		T.check(back.x == cx and back.y == cy and back.w == 200 and back.h == 100 and not back.points,
			"undone to %d,%d %dx%d, points %s", back.x - cx, back.y - cy, back.w, back.h, tostring(back.points))
	end,
})


-- zoomed in, a grid step is many px on screen and the cursor is drawn
-- snapped: a handle in the cursor's grid cell is found, even with the
-- pointer itself well off it, on the grid or between grid points
T.job("shape handles under the snapped cursor", {
	frames = 2,
	setup = function()
		editmap()
		-- far from the map, where nothing else is
		camera.x, camera.y = -100000, -100000
		local cx, cy = camera:toWorldCoords(love.graphics.getWidth() / 2, love.graphics.getHeight() / 2)
		cx, cy = math.round(cx / 10) * 10, math.round(cy / 10) * 10
		platforms:add({ x = cx, y = cy, w = 230, h = 100, clip = true })
		local p = world.entities.platform[#world.entities.platform]
		T.check(hover(p), "could not point at the platform")
		love.keypressed(editor.binds.shape)
		T.check(editor.shaping == p, "Q didn't start shaping")
		-- a handle every 115px along the top: one at x 115, off the grid
		love.keypressed(editor.binds.incmovedist)
		local scale = camera.scale
		camera.scale = editor.maxcamerascale

		local function at(x, y)
			editor:mousemoved(camera:toCameraCoords(x, y))
			return editor.shapehover
		end
		local function handle(x, y)
			for i = 1, #p.points, 2 do
				if p.points[i] == x and p.points[i + 1] == y then return i end
			end
		end

		local corner, between = handle(0, 0), handle(115, 0)
		T.check(corner and between, "no handles at 0,0 and 115,0")
		-- 4 units off each way: snapped onto the corner, 34px from it on screen
		local got = at(cx + 4, cy + 4)
		T.check(got == corner, "pointer 4,4 off the corner (cursor %d,%d): found %s, want %s",
			editor.mouse.x - cx, editor.mouse.y - cy, tostring(got), tostring(corner))
		-- snapped to 120, its cell reaching back to 115
		got = at(cx + 119, cy + 3)
		T.check(got == between, "pointer at 119,3 (cursor %d,%d): found %s, want the handle at 115 (%s)",
			editor.mouse.x - cx, editor.mouse.y - cy, tostring(got), tostring(between))
		-- and pressed there, it's the one dragged
		local sx, sy = camera:toCameraCoords(cx + 119, cy + 3)
		editor:mousepressed(sx, sy, 1)
		T.check(editor.shapedrag == between, "pressed at 119,3: dragging %s, want %s",
			tostring(editor.shapedrag), tostring(between))
		editor:mousereleased(sx, sy, 1)

		camera.scale = scale
		love.keypressed(binds.exit)
	end,
})


-- the cursor is drawn snapped: an entity in its grid cell is selected,
-- though neither the cursor nor the pointer itself is on it
T.job("select in the cursor's grid cell", {
	frames = 2,
	setup = function()
		editmap()
		camera.x, camera.y = -100000, -100000
		local cx, cy = camera:toWorldCoords(love.graphics.getWidth() / 2, love.graphics.getHeight() / 2)
		cx, cy = math.round(cx / 10) * 10, math.round(cy / 10) * 10
		-- 6 across, between grid lines: the cursor can never be on it
		platforms:add({ x = cx + 2, y = cy + 2, w = 6, h = 6, clip = true })
		local p = world.entities.platform[#world.entities.platform]
		editor:mousemoved(camera:toCameraCoords(cx - 4, cy - 4))
		editor:selection()
		T.check(editor.mouse.x == cx and editor.mouse.y == cy, "cursor at %d,%d, not 0,0",
			editor.mouse.x - cx, editor.mouse.y - cy)
		T.check(editor.entity_selected == p, "platform 2,2 from the cursor not selected (got %s)",
			tostring(editor.selname))

		-- one a grid point is inside isn't picked from the cell: the cursor
		-- can be on it (here, one step right and down)
		p.x, p.y, p.w, p.h = cx + 3, cy + 3, 20, 20
		editor:selection()
		T.check(not editor.is_selected, "platform 3,3 from the cursor selected from its cell")

		-- the cursor on a platform, the pointer on a coin on it: the platform
		p.x, p.y, p.w, p.h = cx - 100, cy - 100, 200, 200
		coins:add(cx + 1, cy - 6)
		local coin = world.entities.coin[#world.entities.coin]
		local bx, by, bw, bh = editor:bounds(coin)
		editor:mousemoved(camera:toCameraCoords(cx + 1, cy - 4))
		editor:selection()
		T.check(editor:onentity(coin, cx + 1, cy - 4) and not editor:onentity(coin, cx, cy),
			"the coin %d,%d %dx%d: pointer not on it, or the cursor is", bx - cx, by - cy, bw, bh)
		T.check(editor.entity_selected == p, "cursor on the platform, pointer on a coin: selected %s",
			tostring(editor.selname))
	end,
})


-- the cursor on a coin's right edge isn't on it: a click there places the
-- next coin touching it
T.job("place coins touching", {
	frames = 2,
	setup = function()
		editmap()
		camera.x, camera.y = -100000, -100000
		local cx, cy = camera:toWorldCoords(love.graphics.getWidth() / 2, love.graphics.getHeight() / 2)
		cx, cy = math.round(cx / 10) * 10, math.round(cy / 10) * 10
		choose("coin")
		local before = #world.entities.coin
		local function click(x, y)
			editor:mousemoved(camera:toCameraCoords(x, y))
			editor:selection()
			local sx, sy = camera:toCameraCoords(x, y)
			editor:mousepressed(sx, sy, 1)
			editor:mousereleased(sx, sy, 1)
			editor.dragging = false
		end
		click(cx, cy)
		local first = world.entities.coin[#world.entities.coin]
		T.check(#world.entities.coin == before + 1, "no coin placed")
		local bx, by, bw = editor:bounds(first)
		click(bx + bw, by)
		T.check(#world.entities.coin == before + 2, "a click on a coin's right edge (%d,%d) placed no coin",
			bx + bw - cx, by - cy)
	end,
})


-- panning with the keys moves the camera under a still mouse: the
-- pointer follows, to what's under the mouse now
T.job("pointer follows the camera", {
	frames = 10,
	setup = function(job)
		editmap()
		local sx, sy = love.mouse.getPosition()
		editor:mousemoved(sx, sy, 0, 0)
		job.x, job.camera = editor.mouse.rawx, camera.x
		-- as the arrow keys do: the camera follows the editor's player
		player.x = player.x + 500
		editor:syncentity(player)
	end,
	each = function(job)
		if job.frame == 9 then
			local sx, sy = love.mouse.getPosition()
			local wx, wy = camera:toWorldCoords(sx, sy)
			T.check(camera.x ~= job.camera, "the camera didn't move")
			T.check(math.abs(editor.mouse.rawx - wx) < 1e-6 and math.abs(editor.mouse.rawy - wy) < 1e-6,
				"camera moved %.1f: pointer at %.1f, want %.1f", camera.x - job.camera,
				editor.mouse.rawx - job.x, wx - job.x)
			T.check(editor.mouse.x == editor:snap(wx), "cursor at %s, want %s", editor.mouse.x, editor:snap(wx))
		end
	end,
})


-- Ctrl+Z, Ctrl+Shift+Z: through the game's input handlers (T.mouse), each
-- change a step; undone and redone in order, keeping the camera and the
-- player; a new change drops what was undone; no step for a click that
-- changes nothing, even with things moving while the button is down
T.job("undo and redo", {
	frames = 90,
	setup = function(job)
		editmap()
		editor.paused = false
		T.check(#editor.undos == 0 and #editor.redos == 0, "steps left from before the map loaded")
		local crates, plats = world.entities.crate, world.entities.platform
		job.crates, job.plats = #crates, #plats

		-- place a crate (it stays put) at the top of the view
		choose("crate")
		local sx, sy = love.graphics.getWidth() / 2, 60
		T.mouse.moved(sx, sy, 0, 0)
		editor:selection()
		T.mouse.pressed(sx, sy, 1)
		T.mouse.released(sx, sy, 1)
		T.check(#world.entities.crate == job.crates + 1, "the click didn't place a crate")

		-- remove a platform
		local p = firstinview("platform")
		T.check(hover(p), "could not point at a platform")
		love.keypressed(editor.binds.delete)
		T.check(#world.entities.platform == job.plats - 1, "Delete didn't remove the platform")
		T.check(#editor.undos == 2, "%d steps, not 2", #editor.undos)

		-- back, twice, the camera and player where they were
		local cx, cy, px, py = camera.x, camera.y, player.x, player.y
		T.hold("lctrl")
		love.keypressed(editor.binds.undo)
		T.check(#world.entities.platform == job.plats and #world.entities.crate == job.crates + 1,
			"the first undo: %d platforms, %d crates", #world.entities.platform, #world.entities.crate)
		love.keypressed(editor.binds.undo)
		T.check(#world.entities.crate == job.crates, "the second undo left %d crates", #world.entities.crate)
		T.check(camera.x == cx and camera.y == cy and player.x == px and player.y == py, "undo moved the camera or player")
		love.keypressed(editor.binds.undo)
		T.check(#editor.undos == 0 and #editor.redos == 2, "%d back, %d forward", #editor.undos, #editor.redos)

		-- forward, twice
		T.hold("lshift")
		love.keypressed(editor.binds.undo)
		love.keypressed(editor.binds.undo)
		T.check(#world.entities.crate == job.crates + 1 and #world.entities.platform == job.plats - 1,
			"redo: %d crates, %d platforms", #world.entities.crate, #world.entities.platform)
		T.releaseall()

		-- undo, then a new change: nothing to redo
		T.hold("lctrl")
		love.keypressed(editor.binds.undo)
		T.releaseall()
		T.mouse.pressed(sx, sy, 1)
		T.mouse.released(sx, sy, 1)
		T.check(#editor.redos == 0, "%d steps forward after a new change", #editor.redos)
		job.steps = #editor.undos

		-- a right click on nothing, held while the map moves
		local nx, ny
		for y = 120, love.graphics.getHeight() - 120, 40 do
			for x = 40, love.graphics.getWidth() - 40, 40 do
				if not nx then
					T.mouse.moved(x, y, 0, 0)
					editor:selection()
					if not editor.is_selected then nx, ny = x, y end
				end
			end
		end
		T.check(nx, "nowhere in view with nothing under the pointer")
		job.nx, job.ny = nx, ny
		T.mouse.pressed(nx, ny, 2)
	end,
	finish = function(job)
		T.mouse.released(job.nx, job.ny, 2)
		T.check(#editor.undos == job.steps, "a click changing nothing made %d steps", #editor.undos - job.steps)
		editor.paused = false
	end,
})


-- the camera keeps up with W A S D the same at any frame rate, and closely
-- (world:followrate): how far it trails the player after moving right a
-- while, at 60 and 165 fps
local trail = {}
for _, rate in ipairs({ 60, 165 }) do
	T.job("the camera trails W A S D the same at " .. rate .. " fps", {
		seconds = 0.5,
		dt = function() return 1 / rate end,
		setup = function()
			T.loadmap("newmap.lua", "editing")
			T.hold(editor.binds.right)
		end,
		finish = function()
			T.releaseall()
			trail[rate] = player.x + player.w / 2 - camera.x
			T.check(trail[rate] < 120, "at %d fps the camera trails %.0f px", rate, trail[rate])
			if trail[60] and trail[165] then
				T.check(math.abs(trail[60] - trail[165]) < 10, "the camera trails %.0f px at 60 fps, %.0f at 165",
					trail[60], trail[165])
			end
		end,
	})
end


-- snapping: a dragged entity's top left follows the pointer onto the
-- grid's lines, the current grid's (so a new grid size takes at the next
-- move); a keypad nudge takes it to the next line; N turns snapping off,
-- leaving the grid shown, and both move freely then
T.job("entities snap to the grid by their top left", {
	frames = 2,
	setup = function()
		editmap()
		editor.gridscale = 2 -- lines every 20
		local e = { x = 103, y = 57, w = 20, h = 20 }
		world.entities.probe = { e }
		pick(e)

		local function drag(dx, dy)
			local ax, ay = editor:anchor(e)
			editor.dragging = true
			editor.draganchor = { x = ax, y = ay, mx = 200, my = 200 }
			point(200 + dx, 200 + dy)
			editor:mouse_move_entity()
			editor.dragging = false
		end
		local function nudge(key)
			local isdown = love.keyboard.isDown
			love.keyboard.isDown = function(k) return k == key end
			editor:keypressed(key)
			love.keyboard.isDown = isdown
		end

		T.check(editor.snapping, "snapping isn't on to begin with")
		drag(33, 11)
		T.check(e.x == 140 and e.y == 60, "dragged 103,57 by 33,11 to %s,%s (want 140,60)", e.x, e.y)
		nudge(editor.binds.moveright)
		T.check(e.x == 160, "nudged right from 140 to %s (want 160)", e.x)
		editor.gridscale = 5 -- lines every 50: the next move lands on them
		nudge(editor.binds.movedown)
		T.check(e.x == 160 and e.y == 100, "nudged down on a grid of 50: %s,%s (want 160,100)", e.x, e.y)
		drag(0, 0)
		T.check(e.x == 150 and e.y == 100, "dragged on a grid of 50: %s,%s (want 150,100)", e.x, e.y)

		editor:keypressed(editor.binds.snaptoggle)
		T.check(not editor.snapping and editor:snapsize() == 50, "N: snapping %s, grid %s",
			tostring(editor.snapping), editor:snapsize())
		drag(13, -7)
		T.check(e.x == 163 and e.y == 93, "dragged freely to %s,%s (want 163,93)", e.x, e.y)
		nudge(editor.binds.moveleft)
		T.check(e.x == 113, "nudged left freely from 163 to %s (want 113)", e.x)

		editor:keypressed(editor.binds.snaptoggle)
		T.check(editor.snapping, "N didn't turn snapping back on")
		world.entities.probe = nil
		editor:clearsel()
		editor.gridscale = 1
	end,
})
