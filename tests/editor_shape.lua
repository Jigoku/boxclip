-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

--[[
	editor_shape: shape mode (Q): handles, levels, dragging points, ending it

	Each job starts from New Map (T.editor.editmap) and puts what it
	tests there (see tests/common.lua)

	covers: shape mode (Q): handles, levels, dragging points, the cursor on handles, ending it
	run for: src/editor/shape.lua | shaped platforms in the editor
--]]

local E = T.editor
local editmap, point, hover = E.editmap, E.point, E.hover


-- shape mode: Q over a platform shows a handle on each corner, ] / [ add
-- or take away handles along its edges, as far apart on every edge (half
-- the longest edge, halved each level, to 10 px), Q, Escape (not to the title) or F1 end
-- it (F1 on to play testing); a dragged corner moves its point, and keeps it through ] and [; a
-- move making the outline cross itself is refused; straight runs are
-- dropped on leaving, and a box is a rectangle again. Zoomed in,
-- handles near the pointer are found and pull the cursor onto them
T.job("shape a platform", {
	frames = 2,
	setup = function()
		editmap()
		-- in the air above the ground
		local cx, cy = -250, -350
		platforms:add({ x = cx, y = cy, w = 200, h = 100, clip = true })
		local p = world.entities.platform[#world.entities.platform]
		-- (p: the platform being shaped)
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
		-- F1 ends it too, and goes on to play testing; F1 again back to editing
		T.check(shapeit(), "Q didn't start shaping for F1")
		love.keypressed(editor.binds.edittoggle)
		T.check(mode == "editing" and not editing and not editor.shaping, "F1: mode %s, editing %s, shaping %s",
			mode, tostring(editing), tostring(editor.shaping))
		love.keypressed(editor.binds.edittoggle)
		T.check(editing, "F1 after play testing didn't go back to editing")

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

		-- zoomed in, a grid step is many px on screen: handles are found
		-- near the pointer, on the grid or between grid points, and pull
		-- the cursor onto them; not from further off
		cx, cy = -250, -150
		platforms:add({ x = cx, y = cy, w = 230, h = 100, clip = true })
		p = world.entities.platform[#world.entities.platform]
		T.check(shapeit(), "Q didn't start shaping the second platform")
		-- a handle every 115px along the top: one at x 115, off the grid
		love.keypressed(editor.binds.incmovedist)
		local scale = camera.scale
		camera.x, camera.y, camera.scale = cx + 115, cy + 50, editor.maxcamerascale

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
		local got = at(cx + 1, cy + 1)
		T.check(got == corner, "pointer 1,1 off the corner: found %s, want %s", tostring(got), tostring(corner))
		-- 2.5 units off (15px on screen): pulled in, the cursor on the handle
		got = at(cx + 2, cy + 1.5)
		local hx, hy = editor:cursorat()
		T.check(got == corner and hx == cx and hy == cy, "pointer 2,1.5 off the corner: found %s, cursor at %s,%s",
			tostring(got), hx - cx, hy - cy)
		-- 4 units off each way (34px): nothing, the cursor at the pointer
		got = at(cx + 4, cy + 4)
		hx, hy = editor:cursorat()
		T.check(got == nil and hx == cx + 4 and hy == cy + 4, "pointer 4,4 off the corner: found %s, cursor at %s,%s",
			tostring(got), hx - cx, hy - cy)
		got = at(cx + 116, cy + 1)
		T.check(got == between, "pointer at 116,1: found %s, want the handle at 115 (%s)",
			tostring(got), tostring(between))
		-- and pressed there, it's the one dragged
		local sx, sy = camera:toCameraCoords(cx + 116, cy + 1)
		editor:mousepressed(sx, sy, 1)
		T.check(editor.shapedrag == between, "pressed at 116,1: dragging %s, want %s",
			tostring(editor.shapedrag), tostring(between))
		editor:mousereleased(sx, sy, 1)

		camera.scale = scale
		love.keypressed(binds.exit)
	end,
})


-- a moving platform stays still even after shaping clears its selection
T.job("a moving platform stays still while shaping", {
	frames = 30,
	setup = function(job)
		editmap()
		platforms:add({ x = -250, y = -350, w = 200, h = 40, movex = true, movey = true, movespeed = 100, movedist = 200 })
		job.p = world.entities.platform[#world.entities.platform]
		T.check(hover(job.p), "could not point at the moving platform")
		love.keypressed(editor.binds.shape)
		T.check(editor.shaping == job.p and not job.p.selected, "Q didn't start shaping and clear its selection")
		job.x, job.y = job.p.x, job.p.y
	end,
	each = function(job)
		T.check(job.p.x == job.x and job.p.y == job.y, "the shaped platform moved from %d,%d to %d,%d",
			job.x, job.y, job.p.x, job.p.y)
	end,
	-- Q ends shaping
	finish = function()
		love.keypressed(editor.binds.shape)
		T.check(not editor.shaping, "Q didn't end shaping the moving platform")
	end,
})


-- several points at once: a box dragged from empty space selects the
-- handles in it, Ctrl+click adds or takes one out, and dragging a selected
-- handle moves them all; handles the moved points pass over along an edge
-- are dropped, a move that crosses the outline is refused, and a right
-- click on a selected handle removes them all
T.job("move several points", {
	frames = 2,
	setup = function()
		editmap()
		-- low enough that its clicks stay below the key strip at the top
		local cx, cy = -250, -250
		platforms:add({ x = cx, y = cy, w = 200, h = 100, clip = true })
		local p = world.entities.platform[#world.entities.platform]
		T.check(hover(p), "could not point at the platform")
		love.keypressed(editor.binds.shape)
		T.check(editor.shaping == p, "Q didn't start shaping")

		-- the handle at x, y (local to the platform)
		local function handle(x, y)
			for i = 1, #p.points, 2 do
				if p.points[i] == x and p.points[i + 1] == y then return i end
			end
		end
		local function selected()
			local out = {}
			for i in pairs(editor.shapesel) do table.insert(out, i) end
			table.sort(out)
			-- (tools.lua's table.concat merges lists)
			local s = ""
			for k, i in ipairs(out) do s = s .. (k > 1 and "," or "") .. i end
			return s
		end
		-- press at world x0, y0, move with the button down to x1, y1, release
		local function drag(x0, y0, x1, y1)
			local sx, sy = camera:toCameraCoords(x0, y0)
			editor:mousepressed(sx, sy, 1)
			local isdown = love.mouse.isDown
			love.mouse.isDown = function() return true end
			point(x1, y1)
			local ok, err = pcall(editor.shapemoved, editor)
			love.mouse.isDown = isdown
			T.check(ok, "dragging crashed: %s", tostring(err))
			editor:mousereleased(camera:toCameraCoords(x1, y1))
		end
		local function click(x, y, button)
			local sx, sy = camera:toCameraCoords(x, y)
			editor:mousepressed(sx, sy, button or 1)
			editor:mousereleased(sx, sy, button or 1)
		end

		-- a box around the top edge: its two corners
		drag(cx - 40, cy - 40, cx + 240, cy + 30)
		T.check(not editor.shapebox, "the selection box stayed after the release")
		T.check(selected() == handle(0, 0) .. "," .. handle(200, 0), "the box selected %s", selected())
		-- dragged up 40 together: a box 140 tall, still a rectangle
		drag(cx, cy, cx, cy - 40)
		T.check(p.y == cy - 40 and p.w == 200 and p.h == 140, "moved both top corners: %d,%d %dx%d",
			p.x - cx, p.y - cy, p.w, p.h)
		T.check(handle(0, 0) and handle(200, 0) and handle(200, 140) and handle(0, 140), "not a 200x140 box after moving the top")
		cy = cy - 40

		-- a click on nothing clears it; Ctrl+click adds and takes out
		click(cx - 60, cy - 60)
		T.check(selected() == "", "a click on nothing left %s selected", selected())
		T.hold("lctrl")
		click(cx, cy)
		click(cx + 200, cy + 140)
		click(cx + 200, cy)
		click(cx + 200, cy)
		T.releaseall()
		T.check(selected() == handle(0, 0) .. "," .. handle(200, 140), "Ctrl+clicks selected %s", selected())

		-- opposite corners moved right, crossing the outline: refused
		local before = { unpack(p.points) }
		drag(cx, cy, cx + 300, cy)
		local same = #p.points == #before
		for k, v in ipairs(before) do same = same and p.points[k] == v end
		T.check(same, "a crossing move of two points changed the outline")
		-- removing both would leave 2 points: refused
		click(cx, cy, 2)
		T.check(#p.points == 8, "removing 2 of 4 points left %d", #p.points / 2)

		-- every 100px: the top row dragged down below the side handles (at
		-- 70), which are dropped
		love.keypressed(editor.binds.incmovedist)
		T.check(#p.points == 16 and selected() == "", "]: %d points, selected %s", #p.points / 2, selected())
		drag(cx - 40, cy - 40, cx + 240, cy + 30)
		T.check(selected() == handle(0, 0) .. "," .. handle(100, 0) .. "," .. handle(200, 0), "the box selected %s", selected())
		drag(cx + 100, cy, cx + 100, cy + 100)
		T.check(#p.points == 12 and collision.polyvalid(p.points), "moved below the side handles: %d points, %s",
			#p.points / 2, collision.polyvalid(p.points) and "valid" or "not valid")
		T.check(p.y == cy + 100 and p.h == 40, "the top moved to %d, %d tall", p.y - cy, p.h)
		T.check(not handle(0, -30) and not handle(200, -30), "a side handle passed over is still there")
		cy = cy + 100

		-- the middles of top and bottom selected, a right click removes both
		click(cx - 60, cy - 60)
		T.hold("lctrl")
		click(cx + 100, cy)
		click(cx + 100, cy + 40)
		T.releaseall()
		click(cx + 100, cy, 2)
		T.check(#p.points == 8 and selected() == "", "a right click on the selection: %d points, selected %s",
			#p.points / 2, selected())

		-- done: a rectangle again, nothing selected
		love.keypressed(editor.binds.shape)
		T.check(not editor.shaping and not p.points and p.w == 200 and p.h == 40,
			"ended as %dx%d, points %s", p.w, p.h, tostring(p.points))
		T.check(selected() == "", "the selection outlived shaping: %s", selected())
	end,
})


-- a click on an edge adds a point at the snapped pointer, which may be just
-- outside the box: the outline is fitted to it at once, not at the next move
T.job("a point added outside the box", {
	setup = function()
		editmap()
		-- its left edge off the grid (10), so a click by it snaps outside
		local cx, cy = -295, -250
		platforms:add({ x = cx, y = cy, w = 200, h = 100, clip = true })
		local p = world.entities.platform[#world.entities.platform]
		T.check(hover(p), "could not point at the platform")
		love.keypressed(editor.binds.shape)
		T.check(editor.shaping == p, "Q didn't start shaping")

		-- just outside the left edge, between the corners: snaps to -300
		point(cx - 3, cy + 50)
		local sx, sy = camera:toCameraCoords(cx - 3, cy + 50)
		editor:mousepressed(sx, sy, 1)
		editor:mousereleased(sx, sy, 1)
		T.check(#p.points == 10, "the click added %d points, not 1", #p.points / 2 - 4)
		local low = math.huge
		for i = 1, #p.points do low = math.min(low, p.points[i]) end
		T.check(low == 0, "a point at %d, outside the box", low)
		T.check(p.x == cx - 5 and p.w == 205, "the box is at x %d, %d wide (want %d, 205)", p.x, p.w, cx - 5)
		T.check(p.shape_w == p.w, "the collision box is %d wide, the platform %d", p.shape_w or -1, p.w)
		love.keypressed(editor.binds.shape)
	end,
})
