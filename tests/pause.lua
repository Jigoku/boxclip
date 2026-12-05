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
	pause: the pause key pauses and resumes the game, its music and its
	ambient sound, and works on a map with neither
--]]

local function press()
	local ok, err = pcall(love.keypressed, binds.pause)
	T.check(ok, "the pause key: %s", tostring(err))
end

T.job("pause without music", {
	frames = 2,
	setup = function()
		T.loadmap("newmap.lua", "game")
		sound:playbgm(0)
		sound:playambient(0)
		press()
		T.check(paused, "the pause key didn't pause")
		press()
		T.check(not paused, "the pause key didn't resume")
		paused = false
	end,
})

T.job("pause with music and ambient sound", {
	frames = 2,
	setup = function()
		T.loadmap("newmap.lua", "game")
		sound:playbgm(1)
		sound:playambient(1)
		press()
		T.check(paused and not sound.bgm:isPlaying() and not sound.ambient:isPlaying(),
			"paused: music playing %s, ambient playing %s", tostring(sound.bgm:isPlaying()),
			tostring(sound.ambient:isPlaying()))
		press()
		T.check(not paused and sound.bgm:isPlaying() and sound.ambient:isPlaying(),
			"resumed: music playing %s, ambient playing %s", tostring(sound.bgm:isPlaying()),
			tostring(sound.ambient:isPlaying()))
		paused = false
		sound:playbgm(0)
		sound:playambient(0)
	end,
})
