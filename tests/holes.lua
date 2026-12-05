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
	holes: a hole cuts through the platform drawn under it, moves with a
	moving platform, is placed by dragging in the editor, survives save and
	reload, and does not change collisions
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
