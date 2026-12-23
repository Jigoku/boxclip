-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

--[[
	editor_select: selecting, placing and snapping in the editor: what's under
	the pointer, clicks and drags that place, the placement outline, the
	toolbar, nudges and the grid

	Each job starts from New Map (T.editor.editmap) and puts what it
	tests there (see tests/common.lua)

	covers: selection, placing (click, drag, outline), toolbar and key strip clicks, the minimap's panel, nudges, snapping (N), link mode (K)
	run for: src/editor/init.lua src/editor/selection.lua src/editor/snap.lua src/editor/draw/ src/editor/link.lua
--]]

local E = T.editor
local editmap, put, choose, point, pick, hover, dragthen, clickon, dragplace = E.editmap, E.put, E.choose, E.point, E.pick, E.hover, E.dragthen, E.clickon, E.dragplace


-- a loaded map starts with the platform picked, whatever was picked before
T.job("platform picked on load", {
	frames = 2,
	setup = function()
		editor.entsel = #editor.entities
		T.loadmap(mapio.newmap, "editing")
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


-- a click on the toolbar along the bottom places and selects nothing,
-- and the next click on the map works
T.job("clicks on the toolbar are ignored", {
	frames = 2,
	setup = function()
		editmap()
		local count = 0
		for _, list in pairs(world.entities) do count = count + #list end
		-- a coin, placed by a click, with nothing selected
		choose("coin")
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

		-- a toolbar press released over a window (help, opened by key
		-- meanwhile) doesn't swallow the next click on the map
		editor:mousepressed(sx, sy, 1)
		editor.showhelpmenu = true
		editor:mousereleased(sx, sy, 1)
		editor.showhelpmenu = false
		local mx, my = sx, 200
		point(camera:toWorldCoords(mx, my))
		editor:clearsel()
		editor:mousepressed(mx, my, 1)
		editor:mousereleased(mx, my, 1)
		local placed = 0
		for _, list in pairs(world.entities) do placed = placed + #list end
		T.check(placed == count + 1, "the click after a toolbar press released over help placed %d", placed - count)
	end,
})


-- the key strip at the top left: a click on a key does what the key does
-- (editing and play testing), places nothing, and its release does nothing;
-- hidden and not clickable while a window is open
T.job("the key strip", {
	frames = 2,
	setup = function()
		editmap()
		local count = 0
		for _, list in pairs(world.entities) do count = count + #list end
		choose("coin")
		local panel, items = editor:keystrip()
		local byname = {}
		for _, item in ipairs(items) do byname[item.bind] = item end
		T.check(#items == 3 and byname.edittoggle and byname.mapsettings and byname.savemap, "%d keys in the strip", #items)
		T.check(byname.edittoggle.key == "F1" and byname.savemap.key == "F3", "keys shown: %s, %s",
			tostring(byname.edittoggle.key), tostring(byname.savemap.key))
		T.check(panel.y + panel.h <= editor:keystripbottom(), "the toasts would draw over the strip")
		local function click(item)
			local x, y = item.x + item.w / 2, item.y + item.h / 2
			T.mouse.pressed(x, y, 1)
			T.mouse.released(x, y, 1)
		end

		click(byname.edittoggle)
		T.check(not editing, "a click on F1 didn't start play testing")
		click(byname.edittoggle)
		T.check(editing, "a click on F1 while play testing didn't go back to editing")

		click(byname.mapsettings)
		T.check(editor.settings, "a click on F2 didn't open the map settings")
		T.check(not editor:overkeystrip(byname.savemap.x + 4, byname.savemap.y + 4), "the strip is clickable under a window")
		editor:cancelsettings()
		click(byname.savemap)
		T.check(editor.prompt, "a click on F3 didn't open the save prompt")
		editor:closesave()

		-- between the keys: its own, nothing placed
		local last = items[#items]
		T.mouse.pressed(panel.x + panel.w - 3, last.y + 2, 1)
		T.mouse.released(panel.x + panel.w - 3, last.y + 2, 1)
		local after = 0
		for _, list in pairs(world.entities) do after = after + #list end
		T.check(after == count, "clicks on the strip placed something: %d entities, was %d", after, count)
	end,
})


-- the minimap's panel, framed as the status box: a heading with its key
-- (M, "hide"); hidden, only the heading ("show"); clear of the toolbar
T.job("the minimap's panel", {
	frames = 2,
	setup = function()
		editmap()
		local toolbar = love.graphics.getHeight() - editor.toolbarh
		local heights = {}
		for _, shown in ipairs({ true, false }) do
			editor.showmmap = shown
			local cx, cy, x, y, w, h, hint = editor:mmapbox()
			T.check(y + h <= toolbar, "minimap %s: the panel reaches the toolbar", tostring(shown))
			T.check(hint[1].key == "M" and hint[2] == (shown and "hide" or "show"), "minimap %s: heading shows %s %s",
				tostring(shown), tostring(hint[1].key), tostring(hint[2]))
			if shown then
				T.check(cy >= y + editor:mmapheadh() - 4 and cy + editor.mmaph <= y + h, "the map isn't below its heading")
				T.check(cx >= x and cx + editor.mmapw + 12 <= x + w, "the map isn't inside its panel")
			end
			heights[shown] = h
		end
		T.check(heights[false] < heights[true] / 2, "hidden, the panel is %d high (shown %d)", heights[false], heights[true])
		editor.showmmap = true
		local ok, err = pcall(editor.drawmmappanel, editor)
		T.check(ok, "drawing the panel: %s", tostring(err))
	end,
})


-- removing or changing the selection mid drag ends the drag
T.job("delete, flip, rotate while dragging", {
	frames = 2,
	setup = function()
		editmap()
		local ok, err = dragthen(world.entities.platform[1], function()
			editor:keypressed(editor.binds.delete)
		end)
		T.check(ok, "mouse move after delete crashed: %s", tostring(err))

		ok, err = dragthen(put("arch3_pillar", -250, -300), function()
		end)
		T.check(ok, "mouse move after flip crashed: %s", tostring(err))

		ok, err = dragthen(put("spike_large", 150, -300), function()
			editor:rotate(1)
		end)
		T.check(ok, "mouse move after rotate crashed: %s", tostring(err))
	end,
})


-- a click places the chosen type, but not on an entity of that same type
T.job("click on an entity", {
	frames = 2,
	setup = function()
		editmap()
		local coin = put("coin", -200, -200)
		choose("coin")
		T.check(clickon(coin, "coin") == 0, "click on a coin stacked another coin")
		T.check(clickon(world.entities.platform[1], "coin") == 1, "click on a platform did not place a coin")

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


-- selection is at the pointer itself, where the cursor is drawn, not
-- its snapped point: on a coarse grid a small entity is still
-- selectable, and a coin under the pointer is picked over the ground its
-- snapped point is on
T.job("select at the pointer", {
	frames = 2,
	setup = function()
		editmap()
		-- on the ground, its left edge just right of a grid line
		local coin = put("coin", 1, 4)
		local bx, by, bw, bh = editor:bounds(coin)

		editor.gridscale = editor.gridscalemax
		editor:mousemoved(camera:toCameraCoords(bx + bw / 2, by + bh / 2))
		editor:selection()
		T.check(editor.entity_selected == coin, "pointer on a %dx%d coin, grid %d: not selected (snapped to %d,%d)",
			bw, bh, editor:snapsize(), editor.mouse.x, editor.mouse.y)
		editor.gridscale = 1

		editor:mousemoved(camera:toCameraCoords(2, 6))
		editor:selection()
		T.check(editor.mouse.x == 0 and editor.mouse.y == 10 and not editor:onentity(coin, 0, 10)
			and editor:onentity(world.entities.platform[1], 0, 10),
			"the coin %d,%d %dx%d: snapped to %d,%d, want 0,10, off it and on the ground", bx, by, bw, bh,
			editor.mouse.x, editor.mouse.y)
		T.check(editor.entity_selected == coin, "pointer on a coin: selected %s", tostring(editor.selname))
	end,
})


-- the pointer on a coin's right edge isn't on it: a click there places
-- the next coin touching it
T.job("place coins touching", {
	frames = 2,
	setup = function()
		editmap()
		local cx, cy = -200, -200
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


-- with nothing in view, no selection box or selection cursor is left over
T.job("nothing in view", {
	frames = 2,
	setup = function()
		editmap()
		T.check(hover(world.entities.platform[1]), "could not select a platform")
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


-- a dragged out area is placed whichever way it is dragged; a click
-- places the minimum size
T.job("drag to place", {
	frames = 2,
	setup = function()
		editmap()
		choose("platform")
		local cx, cy = -200, -300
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


-- numpad nudges move the selected entity to the next grid line along each
-- held direction (its top left; a grid step once on the grid), and the
-- pointer with it so the entity stays selected
T.job("nudge", {
	frames = 2,
	setup = function()
		editmap()
		editor.gridscale = 3
		local step = editor:snapsize()
		local e = world.entities.platform[1]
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

		-- another key with a direction held: no nudge
		local ex, ey = e.x, e.y
		editor:keypressed(editor.binds.showinfo)
		editor:keypressed(editor.binds.showinfo)
		T.check(editor.is_selected, "the info key cleared the selection")
		T.check(e.x == ex and e.y == ey, "another key nudged it by %d,%d", e.x - ex, e.y - ey)

		love.keyboard.isDown, love.mouse.getPosition, love.mouse.setPosition = isdown, getpos, setpos
		editor.gridscale = 1
	end,
})


-- link mode (K): from a gate, a crate and a spike are refused (a toast,
-- and it goes on), a brute links (taking the lowest free link id), a
-- walker joins it, K on a linked one again unlinks it; a click on nothing
-- unlinks the gate and places nothing, Escape cancels without leaving
-- the editor; the links are saved
T.job("link mode", {
	frames = 2,
	setup = function()
		editmap()
		local g = put("gate", -250, -300, 32, 200)
		local c = put("crate", -100, -300)
		local b = put("brute", 100, -400)
		local w = put("walker", 400, -300)
		local sp = put("spike", -600, -300)
		local k = editor.binds.link
		local function startlink()
			T.check(hover(g), "could not point at the gate")
			love.keypressed(k)
			T.check(editor.linking == g, "K over the gate didn't start linking")
		end
		-- a click, through the game's handlers, at world x, y
		local function click(x, y)
			point(x, y)
			editor:selection()
			local sx, sy = camera:toCameraCoords(x, y)
			T.mouse.pressed(sx, sy, 1)
			T.mouse.released(sx, sy, 1)
		end

		startlink()
		T.check(hover(c), "could not point at the crate")
		love.keypressed(k)
		T.check(editor.linking == g and g.link == nil, "a gate linked to a crate: link %s", tostring(g.link))
		T.check(editor.notetime > 0, "no toast for a refused link")
		T.check(hover(sp), "could not point at the spike")
		love.keypressed(k)
		T.check(editor.linking == g and sp.link == nil, "a gate linked to a spike: link %s", tostring(sp.link))

		T.check(hover(b), "could not point at the brute")
		love.keypressed(k)
		T.check(not editor.linking, "linking went on after linking to a brute")
		T.check(g.link == 1 and b.link == 1 and b.movespeed == 0, "gate link %s, brute link %s (movespeed %s), want 1",
			tostring(g.link), tostring(b.link), tostring(b.movespeed))
		T.check(#gates:waitlist(g) == 1, "the gate waits for %d enemies, not 1", #gates:waitlist(g))

		-- a walker joins, then K on it again takes it out, then back in
		for _, want in ipairs({ 1, false, 1 }) do
			startlink()
			T.check(hover(w), "could not point at the walker")
			love.keypressed(k)
			T.check(not editor.linking and g.link == 1 and w.link == (want or nil), "the walker's link %s, want %s",
				tostring(w.link), tostring(want or nil))
		end
		T.check(#gates:waitlist(g) == 2, "the gate waits for %d enemies, not 2", #gates:waitlist(g))
		T.check(w.movespeed == 100, "linking changed the walker's speed to %s", tostring(w.movespeed))

		local n = E.count()
		startlink()
		click(-150, -150)
		T.check(not editor.linking and g.link == nil and b.link == 1, "a click on nothing: linking %s, link %s, brute's %s",
			tostring(editor.linking ~= nil), tostring(g.link), tostring(b.link))
		T.check(E.count() == n, "a click on nothing while linking placed something")

		startlink()
		love.keypressed(binds.exit)
		T.check(not editor.linking and mode == "editing", "Escape: linking %s, mode %s", tostring(editor.linking ~= nil), mode)

		startlink()
		local bx, by, bw, bh = editor:bounds(b)
		click(bx + bw / 2, by + bh / 2)
		T.check(not editor.linking and g.link == 1 and b.link == 1, "a click on the brute: link %s, its %s",
			tostring(g.link), tostring(b.link))
		T.check(E.count() == n, "a click on the brute while linking placed something")

		editor:clearsel()
		mapio:savemap("test_link.lua")
		T.check(T.loadmap("test_link.lua", "editing"), "saved map did not load")
		local lg, lb, lw = world.entities.gate[1], nil, nil
		for _, e in ipairs(world.entities.enemy) do
			if e.type == "brute" then lb = e elseif e.type == "walker" then lw = e end
		end
		T.check(lg and lg.link == 1 and lb and lb.link == 1 and lw and lw.link == 1,
			"after reload: gate link %s, brute's %s, walker's %s",
			tostring(lg and lg.link), tostring(lb and lb.link), tostring(lw and lw.link))
	end,
})
