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
