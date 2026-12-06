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
	holes: a hole cuts through the solid platform drawn under it (not a
	platform behind), moves with a moving platform, is placed by dragging in
	the editor and shaped there (Q), survives save and reload, and does not
	change collisions. A shaped hole cuts by its outline, holes cut shaped
	platforms too, and nothing a hole draws shows where it cuts no platform
--]]

-- draw only platform p into a canvas, with (ox, oy) in the world at the
-- canvas's top left; returns the canvas's ImageData
local function render(p, ox, oy, w, h)
	local canvas = love.graphics.newCanvas(w, h)
	local list = world.entities.platform
	world.entities.platform = { p }
	camera.x, camera.y, camera.scale = p.x + p.w / 2, p.y + p.h / 2, 1

	love.graphics.push("all")
	love.graphics.setCanvas({ canvas, stencil = true })
	love.graphics.clear(0, 0, 0, 0)
	love.graphics.origin()
	love.graphics.translate(-ox, -oy)
	platforms:draw()
	love.graphics.pop()

	world.entities.platform = list
	return canvas:newImageData()
end

local function alpha(img, x, y)
	local _, _, _, a = img:getPixel(x, y)
	return a
end


T.job("hole cuts a platform", {
	frames = 2,
	setup = function()
		T.loadmap("newmap.lua", "game")
		platforms:add(5000, 5000, 200, 100, true, false, false, 0, 0, false, 0, 1, 0)
		holes:add(5050, 5020, 60, 40)
		local p = world.entities.platform[#world.entities.platform]

		local img = render(p, 4990, 4990, 260, 120)
		T.check(alpha(img, 90, 50) == 0, "the middle of the hole is drawn (alpha %.2f)", alpha(img, 90, 50))
		T.check(alpha(img, 170, 50) == 1, "the platform beside the hole is not drawn (alpha %.2f)", alpha(img, 170, 50))
		T.check(alpha(img, 90, 20) == 1, "the platform above the hole is not drawn (alpha %.2f)", alpha(img, 90, 20))

		-- moved 30px right, as a moving platform would be: the hole goes with it
		p.x = p.x + 30
		img = render(p, 4990, 4990, 260, 120)
		T.check(alpha(img, 120, 50) == 0, "the hole does not move with its platform (alpha %.2f)", alpha(img, 120, 50))
		T.check(alpha(img, 70, 50) == 1, "the hole stays where the platform was (alpha %.2f)", alpha(img, 70, 50))
		p.x = p.xorigin
	end,
})


-- the inside of a hole shows the platform's depth: its inner walls along
-- the bottom and right, in the platform's own texture and colour but
-- darker, while the rest of the hole still shows what is behind
T.job("hole depth", {
	frames = 2,
	setup = function()
		T.loadmap("newmap.lua", "game")
		platforms:add(5000, 5000, 200, 100, true, false, false, 0, 0, false, 0, 1, 0)
		local p = world.entities.platform[#world.entities.platform]
		local face = render(p, 4990, 4990, 260, 120)
		holes:add(5050, 5020, 60, 40)
		local img = render(p, 4990, 4990, 260, 120)

		-- the hole spans x 60..120, y 30..70 in the image; the walls show
		-- holes.depth (here a third of 40) px in from its bottom and right
		local function check(x, y, brightness, what)
			local fr, fg, fb = face:getPixel(x, y)
			local r, g, b, a = img:getPixel(x, y)
			T.check(a == 1, "the %s is not drawn (alpha %.2f)", what, a)
			local ratio = (r + g + b) / math.max(0.001, fr + fg + fb)
			T.check(math.abs(ratio - brightness) < 0.05,
				"the %s is %.2f as bright as the platform, want %.2f", what, ratio, brightness)
		end
		check(80, 66, holes.floor, "bottom wall")
		check(116, 40, holes.side, "right wall")
		T.check(alpha(img, 65, 35) == 0, "the top left of the hole is drawn (alpha %.2f)", alpha(img, 65, 35))
		T.check(alpha(img, 85, 45) == 0, "the middle of the hole is drawn (alpha %.2f)", alpha(img, 85, 45))
	end,
})


T.job("player stands over a hole", {
	frames = 60,
	setup = function(job)
		T.loadmap("newmap.lua", "game")
		-- under the spawn, which is on a platform's top
		job.feet = player.y + player.h
		holes:add(player.x - 20, job.feet, player.w + 40, 40)
	end,
	finish = function(job)
		local feet = player.y + player.h
		T.check(math.abs(feet - job.feet) < 1, "player fell into a hole (feet at %.1f, want %.1f)", feet, job.feet)
	end,
})


T.job("place a hole in the editor", {
	frames = 2,
	setup = function()
		T.loadmap("newmap.lua", "editing")
		for i, ent in ipairs(editor.entities) do
			if ent[1] == "hole" then editor.entsel = i end
		end
		T.check(editor.entities[editor.entsel][1] == "hole", "no hole in the entity menu")
		T.check(editor:isdraggable(), "hole is not draggable")
		editor:clearsel()
		editor:placedraggable(140, 60, -100, 20)
		local h = world.entities.hole[#world.entities.hole]
		T.check(h and h.x == -100 and h.y == 20 and h.w == 240 and h.h == 40,
			"hole placed at %s", h and string.format("%d,%d %dx%d", h.x, h.y, h.w, h.h) or "nil")
		mapio:savemap("test_holes.lua")
	end,
})

T.job("reload a map with a hole", {
	frames = 2,
	setup = function()
		T.check(T.loadmap("test_holes.lua", "editing"), "saved map did not load")
		local h = world.entities.hole[1]
		T.check(#world.entities.hole == 1 and h.x == -100 and h.y == 20 and h.w == 240 and h.h == 40,
			"hole not kept on save and reload (%d holes)", #world.entities.hole)
	end,
})


-- a platform behind (not clip) is not cut
T.job("hole leaves a platform behind", {
	frames = 2,
	setup = function()
		T.loadmap("newmap.lua", "game")
		platforms:add(5000, 5000, 200, 100, false, false, false, 0, 0, false, 0, 1, 0)
		holes:add(5050, 5020, 60, 40)
		local p = world.entities.platform[#world.entities.platform]
		local img = render(p, 4990, 4990, 260, 120)
		T.check(alpha(img, 90, 50) == 1, "a platform behind is cut (alpha %.2f)", alpha(img, 90, 50))
	end,
})


-- a shaped hole: a triangle, its corner at the box's top left. In it is
-- cut; in its box but past its long side is not
T.job("shaped hole cuts by its outline", {
	frames = 2,
	setup = function()
		T.loadmap("newmap.lua", "game")
		platforms:add(5000, 5000, 200, 100, true, false, false, 0, 0, false, 0, 1, 0)
		holes:add(5050, 5020, 80, 60, { 0, 0, 80, 0, 0, 60 })
		local p = world.entities.platform[#world.entities.platform]
		local h = world.entities.hole[#world.entities.hole]
		T.check(h.points and h.tris, "the hole has no outline")
		local img = render(p, 4990, 4990, 260, 120)
		-- the hole's box is x 60..140, y 30..90 in the image
		T.check(alpha(img, 68, 38) == 0, "inside the triangle is drawn (alpha %.2f)", alpha(img, 68, 38))
		T.check(alpha(img, 132, 84) == 1, "past the triangle, in its box, is cut (alpha %.2f)", alpha(img, 132, 84))
	end,
})


-- a hole in a shaped platform: cut, with its depth showing
T.job("hole in a shaped platform", {
	frames = 2,
	setup = function()
		T.loadmap("newmap.lua", "game")
		platforms:add(5000, 5000, 200, 100, true, false, false, 0, 0, false, 0, 1, 0,
			false, { 0, 40, 200, 0, 200, 100, 0, 100 })
		local p = world.entities.platform[#world.entities.platform]
		T.check(p.points, "the platform isn't shaped")
		local face = render(p, 4990, 4990, 260, 120)
		holes:add(5050, 5045, 60, 40)
		local img = render(p, 4990, 4990, 260, 120)
		-- the hole is x 60..120, y 55..95 in the image
		T.check(alpha(img, 75, 65) == 0, "the hole is drawn (alpha %.2f)", alpha(img, 75, 65))
		local fr, fg, fb = face:getPixel(90, 91)
		local r, g, b, a = img:getPixel(90, 91)
		local ratio = (r + g + b) / math.max(0.001, fr + fg + fb)
		T.check(a == 1 and math.abs(ratio - holes.floor) < 0.05,
			"the bottom wall is %.2f as bright (alpha %.2f), want %.2f", ratio, a, holes.floor)
	end,
})


-- in the editor, a hole half over a platform: filled over the platform,
-- and nothing filled where it cuts none
T.job("hole shows only where it cuts", {
	frames = 2,
	setup = function()
		T.loadmap("newmap.lua", "editing")
		platforms:add(5000, 5000, 200, 100, true, false, false, 0, 0, false, 0, 1, 0)
		holes:add(5150, 5020, 100, 40)
		camera.x, camera.y, camera.scale = 5150, 5050, 1
		local canvas = love.graphics.newCanvas(300, 120)
		love.graphics.push("all")
		love.graphics.setCanvas({ canvas, stencil = true })
		love.graphics.clear(0, 0, 0, 0)
		love.graphics.origin()
		love.graphics.translate(-4990, -4990)
		holes:draw()
		love.graphics.pop()
		local img = canvas:newImageData()
		-- the hole is x 160..260, y 30..70; the platform ends at x 210
		T.check(alpha(img, 185, 50) > 0, "no fill over the platform (alpha %.2f)", alpha(img, 185, 50))
		T.check(alpha(img, 235, 50) == 0, "fill past the platform (alpha %.2f)", alpha(img, 235, 50))
	end,
})


-- Q over a hole shapes it, as a platform; kept on save and reload
T.job("shape a hole in the editor", {
	frames = 2,
	setup = function()
		T.loadmap("newmap.lua", "editing")
		local cx, cy = camera:toWorldCoords(love.graphics.getWidth() / 2, love.graphics.getHeight() / 2)
		cx, cy = math.round(cx / 10) * 10, math.round(cy / 10) * 10
		platforms:add(cx - 100, cy - 100, 400, 300, true, false, false, 0, 0, false, 0, 1)
		holes:add(cx, cy, 200, 100)
		local h = world.entities.hole[#world.entities.hole]
		editor.mouse.x, editor.mouse.y = cx + 100, cy + 50
		editor.mouse.rawx, editor.mouse.rawy = cx + 100, cy + 50
		editor:selection()
		love.keypressed(editor.binds.shape)
		T.check(editor.shaping == h, "Q didn't start shaping the hole (shaping %s)", tostring(editor.shaping and editor.shaping.group))
		if editor.shaping ~= h then return end
		-- the top left corner along to x 60: a trapezoid
		T.check(editor:shapemove(1, cx + 60, cy), "moving the corner was refused")
		love.keypressed(editor.binds.shape)
		-- (the left side keeps its middle handle, as a platform's would)
		T.check(not editor.shaping and h.points and #h.points >= 8 and collision.polyvalid(h.points),
			"shaped to %s points", tostring(h.points and #h.points / 2))
		T.check(h.x == cx and h.y == cy and h.w == 200 and h.h == 100, "the hole's box is %d,%d %dx%d",
			h.x - cx, h.y - cy, h.w, h.h)
		-- selected by its outline: the cut-off corner finds the platform
		editor.mouse.x, editor.mouse.y = cx + 5, cy + 5
		editor.mouse.rawx, editor.mouse.rawy = cx + 5, cy + 5
		editor:selection()
		T.check(editor.entity_selected ~= h, "the hole is selected outside its outline")
		mapio:savemap("test_holes_shaped.lua")
		T.check(T.loadmap("test_holes_shaped.lua", "editing"), "saved map did not load")
		local back = world.entities.hole[#world.entities.hole]
		local s = back and back.points and platforms:pointstext(back.points)
		T.check(s and s == platforms:pointstext(h.points), "the outline is %s after reload, was %s",
			tostring(s), platforms:pointstext(h.points))
	end,
})


-- debug_holes.lua, a map of holes of many shapes: at each hole's middle,
-- every solid platform there is cut and every other one is not. (Each
-- hole's middle is on a platform, and in its opening, not its walls)
local function middle(h)
	if not h.points then return h.x + h.w / 2, h.y + h.h / 2 end
	local p, a, cx, cy = h.points, 0, 0, 0
	for i = 1, #p, 2 do
		local j = i + 2 > #p and 1 or i + 2
		local c = p[i] * p[j + 1] - p[j] * p[i + 1]
		a, cx, cy = a + c, cx + (p[i] + p[j]) * c, cy + (p[i + 1] + p[j + 1]) * c
	end
	return h.x + cx / (3 * a), h.y + cy / (3 * a)
end

local function on(p, x, y)
	if p.points then return collision.inpoly(p, x, y) end
	return x > p.x + 2 and x < p.x + p.w - 2 and y > p.y + 2 and y < p.y + p.h - 2
end

T.job("debug_holes: each hole cuts what it should", {
	frames = 2,
	setup = function()
		T.check(T.loadmap("debug_holes.lua", "game"), "debug_holes.lua did not load")
		T.check(#world.entities.hole >= 20, "only %d holes", #world.entities.hole)
		for i, h in ipairs(world.entities.hole) do
			local x, y = middle(h)
			x, y = math.floor(x), math.floor(y)
			local found = 0
			for _, p in ipairs(world.entities.platform) do
				if on(p, x, y) then
					found = found + 1
					local a = alpha(render(p, x - 1, y - 1, 3, 3), 1, 1)
					local solid = p.clip and not p.swing
					T.check(a == (solid and 0 or 1), "hole %d at %d,%d: a %s platform is %s (alpha %.2f)",
						i, x, y, solid and "solid" or "behind", a == 0 and "cut" or "drawn", a)
				end
			end
			T.check(found > 0, "hole %d at %d,%d is on no platform", i, x, y)
		end
	end,
})
