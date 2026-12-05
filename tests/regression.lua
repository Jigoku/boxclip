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
	regression: every built-in map loads and runs in game and editor mode,
	every enemy in the editor palette can be placed, a map survives
	save and reload, and broken maps are reported without crashing
--]]

local maps = T.maps()

for _, mode in ipairs({"game", "editing"}) do
	for _, m in ipairs(maps) do
		T.job(mode .. " " .. m, {
			frames = 90,
			setup = function()
				T.check(T.loadmap(m, mode), "%s did not load in %s mode", m, mode)
			end,
		})
	end
end


-- every palette enemy, placed the way the editor does it
local palette = {}
T.job("place palette enemies", {
	frames = 90,
	setup = function()
		T.loadmap("newmap.lua", "editing")
		for _, ent in ipairs(editor.entities) do
			if ent[2] == "enemy" then
				palette[#palette+1] = ent[1]
				T.check(ent[1] ~= "icicle_d", "icicle_d is in the editor palette")
				T.check(enemies:add(100 + #palette*120, 100, 100, 100, 0, ent[1]), "could not place %s", ent[1])
			end
		end
		T.check(#palette > 0, "no enemies in the editor palette")
		T.check(enemies:add(0, 0, 1, 1, 0, "nosuchenemy") == false, "unknown enemy type accepted")
		T.check(enemies:add(0, 0, 1, 1, 0, "player") == false, "global name accepted as an enemy type")
	end,
	finish = function()
		T.log("placed %d palette enemies: %s", #palette, T.join(palette, ","))
	end,
})

T.job("place palette enemies in game, default movedist", {
	frames = 90,
	setup = function()
		T.loadmap("newmap.lua", "game")
		for _, name in ipairs(palette) do
			enemies:add(100, 100, 100, nil, 0, name)
		end
	end,
})


-- save a map, load the saved copy, compare
local before
T.job("save 1_act1", {
	frames = 2,
	setup = function()
		T.loadmap("1_act1.lua", "editing")
		before = T.enemysummary()
		mapio:savemap("test_roundtrip.lua")
	end,
})
T.job("reload saved map", {
	frames = 30,
	setup = function()
		T.check(T.loadmap("test_roundtrip.lua", "editing"), "saved map did not load")
		local after = T.enemysummary()
		T.check(before == after, "enemies changed on save/reload: %s -> %s", before, after)
	end,
})


-- broken maps: reported, no crash, back to the title screen
local function writemap(name, body)
	love.filesystem.createDirectory("maps")
	love.filesystem.write("maps/" .. name, body)
end

T.job("syntax error in map", {
	frames = 2,
	setup = function()
		writemap("test_broken.lua", "world:settheme(\"default\")\nthis is not lua\n")
		world.map = "test_broken.lua"
		world:init("game")
		T.check(mode == "title", "broken map did not return to the title (mode=%s)", tostring(mode))
	end,
})

T.job("unknown enemy type in map", {
	frames = 30,
	setup = function()
		writemap("test_badenemy.lua", "world:settheme(\"default\")\nenemies:add(0,0,1,1,0,\"nosuch\")\n")
		T.check(T.loadmap("test_badenemy.lua", "game"), "map with an unknown enemy did not load")
		T.check(#world.entities.enemy == 0, "unknown enemy was added")
	end,
})


-- inview follows every camera change (the visible area is cached)
T.job("inview follows the camera", {
	frames = 2,
	setup = function()
		T.loadmap("newmap.lua", "editing")
		local cx, cy = camera:toWorldCoords(love.graphics.getWidth() / 2, love.graphics.getHeight() / 2)
		local e = { x = cx - 5, y = cy - 5, w = 10, h = 10 }
		T.check(world:inview(e), "entity at the screen centre is not in view")

		camera.x = camera.x + 2000
		T.check(not world:inview(e), "still in view after the camera moved 2000 away")

		camera.scale = 0.1
		T.check(world:inview(e), "not in view when zoomed out to 0.1")
		camera.scale = 1
		T.check(not world:inview(e), "still in view after zooming back in")

		camera.x = camera.x - 2000
		T.check(world:inview(e), "not in view after the camera moved back")
	end,
})


-- input.override drives the player like held keys (used by demos)
T.job("input override", {
	frames = 90,
	setup = function(job)
		T.loadmap("newmap.lua", "game")
		job.x = player.x
	end,
	each = function(job)
		if job.frame == 10 then
			T.check(player.carried, "player not standing at the start")
			job.x = player.x
			input.override = { right = true }
		elseif job.frame == 40 then
			T.check(player.x > job.x + 20, "held right: x %.1f -> %.1f", job.x, player.x)
			input.override = { jump = true }
		elseif job.frame == 42 then
			T.check(player.jumping, "held jump: not jumping")
		elseif job.frame == 90 then
			input.override = nil
			T.check(not input:held("right"), "real input still reads right after the override")
		end
	end,
})


-- pickups get a light tint: each channel a shade from 0.75 to 1
T.job("pickup tints", {
	frames = 2,
	setup = function()
		T.loadmap("newmap.lua", "game")
		local between = 0
		for i = 1, 30 do
			pickups:add(i * 40, -400, "gem")
			local c = world.entities.pickup[#world.entities.pickup].colour
			for k = 1, 3 do
				T.check(c[k] >= 0.75 and c[k] <= 1, "a pickup's tint channel is %.3f", c[k])
				if c[k] > 0.76 and c[k] < 0.99 then between = between + 1 end
			end
		end
		T.check(between > 0, "no pickup's tint was a shade between 0.75 and 1")
	end,
})


-- popups that fade out together are all removed, none skipped
T.job("popups fade out together", {
	frames = 2,
	setup = function()
		T.loadmap("newmap.lua", "game")
		for i = #popups, 1, -1 do popups[i] = nil end
		for i = 1, 3 do
			popups:add(i * 40, 0, "+1")
			local p = popups[#popups]
			p.y, p.o = p.yorigin - 100, 0.001
		end
		popups:update(1 / 60)
		T.check(#popups == 0, "%d of 3 faded popups were left", #popups)
	end,
})
