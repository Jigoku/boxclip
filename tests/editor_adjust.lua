-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

--[[
	editor_adjust: changing entities in the editor: rotating, travel and
	speed ([ / ]), swings and spikeballs, platform surfaces, falling and
	one-way platforms, and a new entity type from its registration alone

	Each job starts from New Map (T.editor.editmap) and puts what it
	tests there (see tests/common.lua)

	covers: rotate, travel and speed ([ / ]), swings, spikeball angle, platform surface, falling and one-way (B) platforms, a new entity type from registration alone
	run for: src/editor/init.lua src/editor/editbinds.lua | the attribute keys, editor-facing entity properties
--]]

local E = T.editor
local editmap, put, choose, pick, hover = E.editmap, E.put, E.choose, E.pick, E.hover


-- rotation wraps by quarter turns; width and height swap on odd turns only.
-- not props: they turn freely (see "rotate prop")
T.job("rotate", {
	frames = 2,
	setup = function()
		editmap()
		local e = put("spike_large", -200, -200)
		T.check(e.editor_canrotate and e.w ~= e.h, "spike_large: rotates %s, %dx%d", tostring(e.editor_canrotate), e.w, e.h)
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
		local e = put("arch3_pillar", -200, -300)
		T.check(e.editor_canrotate and e.w ~= e.h, "arch3_pillar: rotates %s, %dx%d", tostring(e.editor_canrotate), e.w, e.h)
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
		T.loadmap(mapio.newmap, "game")
		enemies:add(player.x, player.y - 600, 0, 0, 0, "spikeball", 2)
		job.e = world.entities.enemy[#world.entities.enemy]
	end,
	finish = function(job)
		local e = job.e
		T.check(e.angle ~= 2 and math.abs(e.angle - 2) < 0.5, "angle %.3f, want it going round from 2", e.angle)
		T.check(e.angle >= 0 and e.angle < 2 * math.pi, "angle %.3f is not within a turn", e.angle)
	end,
})


-- [ / ] set a brute's throws before it tires, 1 to 9 (placed with 3 and no
-- link id), kept on save and reload
T.job("a brute's throws", {
	frames = 2,
	setup = function()
		editmap()
		local e = put("brute", 200, -400)
		T.check(e.movedist == 3 and e.movespeed == 0, "a placed brute: %s throws, link %s",
			tostring(e.movedist), tostring(e.movespeed))
		pick(e)
		for _ = 1, 30 do editor:setattribute(1, 1 / 60) end
		T.check(e.movedist == 5, "%d throws after half a second of ], want 5", e.movedist)
		for _ = 1, 600 do editor:setattribute(1, 1 / 60) end
		T.check(e.movedist == 9, "%d throws after holding ], want 9 at most", e.movedist)
		for _ = 1, 1200 do editor:setattribute(-1, 1 / 60) end
		T.check(e.movedist == 1, "%d throws after holding [, want 1 at least", e.movedist)
		for _ = 1, 60 do editor:setattribute(1, 1 / 60) end
		local want = e.movedist
		editor:clearsel()
		mapio:savemap("test_brute.lua")
		T.check(T.loadmap("test_brute.lua", "game"), "saved map did not load")
		local got
		for _, other in ipairs(world.entities.enemy) do
			if other.type == "brute" then got = other end
		end
		T.check(got and got.movedist == want and got.movespeed == 0, "after reload: %s throws (want %d), link %s",
			tostring(got and got.movedist), want, tostring(got and got.movespeed))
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


-- U + wheel changes a platform's surface, down to 0 (none); new platforms
-- take the last one picked, and a saved map keeps it
T.job("platform surface", {
	frames = 3,
	setup = function(job)
		editmap()
		local e = world.entities.platform[1]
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

		editmap()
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


-- spikes and icicles: the wheel steps their style (default, winter, hell),
-- new ones take the last chosen, and it saves only when not the default
T.job("spike and icicle styles", {
	frames = 3,
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		local def = entities.lists.enemy
		for _, name in ipairs({ "spike", "spike_large", "spike_timer", "icicle" }) do
			T.check(enemies.styled[name] and #enemies.styled[name] == 3, "%s has no styles", name)
		end
		enemies:add(0, -400, 0, 0, 0, "spike")
		local e = world.entities.enemy[#world.entities.enemy]
		T.check(e.style == 1 and enemies:image(e) == enemies.styled.spike[1], "a new spike isn't the default style")
		T.check(def.save(e) == 'enemies:add(0,-400,0,0,0,"spike")', "the default style saved as %s", def.save(e))
		T.check(def.texture(e, -1) and e.style == 2 and enemies.style.spike == 2, "wheel down: style %d", e.style)
		def.texture(e, -5)
		T.check(e.style == 3, "past the last: style %d", e.style)
		def.texture(e, 5)
		T.check(e.style == 1, "past the first: style %d", e.style)
		def.texture(e, -2)
		T.check(enemies:image(e) == enemies.styled.spike[3], "style 3 doesn't draw the hell art")
		T.check(def.save(e) == 'enemies:add(0,-400,0,0,0,"spike",0,3)', "style 3 saved as %s", def.save(e))

		-- loaded back, and a bad style kept in range
		local line = def.save(e)
		world.entities.enemy = {}
		assert(loadstring(line))()
		T.check(world.entities.enemy[1].style == 3, "loaded back as style %s", tostring(world.entities.enemy[1].style))
		enemies:add(0, 0, 0, 0, 0, "spike", 0, 9)
		enemies:add(0, 0, 0, 0, 0, "spike", 0, "x")
		local list = world.entities.enemy
		T.check(list[2].style == 3 and list[3].style == 1, "a bad style isn't kept in range")

		-- a new one from the palette takes the last chosen; selecting one
		-- makes its style the last chosen
		for _, entry in ipairs(editor.entities) do
			if entry[1] == "spike" then entry.place(200, -400) end
		end
		T.check(list[#list].style == 3, "placed with style %s, not the last chosen", tostring(list[#list].style))
		def.select(list[3])
		T.check(enemies.style.spike == 1, "selecting didn't take its style")

		-- an icicle keeps its style when it lands; one without styles has no wheel
		enemies:add(0, -400, 0, 0, 0, "icicle", 0, 2)
		local ice = list[#list]
		ice.landed = true
		T.check(enemies:image(ice, "icicle_d") == enemies.styled.icicle_d[2],
			"a landed icicle doesn't keep its style")
		enemies:add(0, -400, 100, 100, 0, "walker")
		local walker = list[#list]
		T.check(walker.style == nil and not def.texture(walker, -1), "a walker took a style")
		T.check(def.save(walker) == 'enemies:add(0,-400,100,100,0,"walker")', "the walker saved as %s", def.save(walker))
	end,
})
