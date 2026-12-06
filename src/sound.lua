--[[
 * Copyright (C) 2015 - 2022 Ricky K. Thomson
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

sound = {}

sound.enabled = true -- false mutes everything (-m, or the mute key)
sound.volume = 80    -- master volume, 0 - 100; set in Options > Sound, kept
                     -- in game.cfg (config.lua)

function sound:init()
	self:load()
	self:apply()
end


-- set the master volume from sound.volume and sound.enabled; silent
-- while the window is out of focus (sound:setfocus)
function sound:apply()
	love.audio.setVolume(self.enabled and not self.unfocused and self.volume / 100 or 0)
end


-- the window lost or regained focus: everything goes on playing, muted
-- while it's out of focus
function sound:setfocus(focused)
	self.unfocused = not focused
	self:apply()
end


function sound:setvolume(volume)
	self.volume = math.max(0, math.min(100, math.floor(volume + 0.5)))
	self:apply()
end


function sound:load()
	local volume = tonumber(config:get("volume"))
	if volume then
		self.volume = math.max(0, math.min(100, volume))
	end
end


function sound:save()
	config:set("volume", self.volume)
end


sound.effects = {
	["jump"] = love.audio.newSource("data/sounds/effect/jump.ogg", "static"),
	["gem"] = love.audio.newSource("data/sounds/effect/gem.ogg", "static"),
	["hit"] = love.audio.newSource("data/sounds/effect/hit.ogg", "static"),
	["beep"] = love.audio.newSource("data/sounds/effect/beep.ogg", "static"),
	["die"] = love.audio.newSource("data/sounds/effect/die.ogg", "static"),
	["crate"] = love.audio.newSource("data/sounds/effect/crate.ogg", "static"),
	["lifeup"] = love.audio.newSource("data/sounds/effect/lifeup.ogg", "static"),
	["kill"] = love.audio.newSource("data/sounds/effect/kill.ogg", "static"),
	["checkpoint"] = love.audio.newSource("data/sounds/effect/checkpoint.ogg", "static"),
	["goal"] = love.audio.newSource("data/sounds/effect/goal.ogg", "static"),
	["spring"] = love.audio.newSource("data/sounds/effect/spring.ogg", "static"),
	["blip"] = love.audio.newSource("data/sounds/effect/blip.ogg", "static"),
	["magnet"] = love.audio.newSource("data/sounds/effect/magnet.ogg", "static"),
	["shield"] = love.audio.newSource("data/sounds/effect/shield.ogg", "static"),
	["creek"] = love.audio.newSource("data/sounds/effect/creak.ogg", "static"),
	["slice"] = love.audio.newSource("data/sounds/effect/slice.ogg", "static"),
	["bumper"] = love.audio.newSource("data/sounds/effect/bumper.ogg", "static"),
	["brick"] = love.audio.newSource("data/sounds/effect/brick.ogg", "static"),
	["start"] = love.audio.newSource("data/sounds/music/start.ogg", "static"),
	["bounce"] = love.audio.newSource("data/sounds/effect/bounce.ogg", "static"),
	-- a steady scrape that loops for a whole slide (tools/genslide.py)
	["slide"] = love.audio.newSource("data/sounds/effect/slide_loop.wav", "static"),
	["crush"] = love.audio.newSource("data/sounds/effect/crush.ogg", "static"),
}

-- background music: every .ogg in data/sounds/music, named by its path
-- from data/ (eg; "sounds/music/happy.ogg"), as maps keep it in
-- world.mapmusic (nil for none); sound.musiclist has the names in order
sound.musicdir = "sounds/music/"
sound.musiclist = {}
sound.music = {}
for _, file in ipairs(love.filesystem.getDirectoryItems("data/" .. sound.musicdir)) do
	if file:match("%.ogg$") then
		local name = sound.musicdir .. file
		table.insert(sound.musiclist, name)
		sound.music[name] = love.audio.newSource("data/" .. name, "stream")
	end
end
table.sort(sound.musiclist)

sound.ambience = {
	[0] = nil,
	[1] = love.audio.newSource("data/sounds/ambient/swamp.ogg", "stream"),
	[2] = love.audio.newSource("data/sounds/ambient/stream.ogg", "stream"),
	[3] = love.audio.newSource("data/sounds/ambient/drip.ogg", "stream"),
	[4] = love.audio.newSource("data/sounds/ambient/storm.ogg", "stream")
}


function sound:toggle()
	self.enabled = not self.enabled
	self:apply()
end


-- play music by name (see sound.music), looping; nil stops it
function sound:playbgm(name)
	self:stoplooping(self.music)
	self.bgm = name and self.music[name]
	if name and not self.bgm then
		console:warn("sound", "no music %s", tostring(name))
	end

	if self.bgm then
		self.bgm:setLooping(true)
		self.bgm:setVolume(0.5)
		self.bgm:play()
	end
end


-- the music d (-1 or 1) on from name in sound.musiclist, through none
-- (nil) at either end
function sound:stepmusic(name, d)
	local list, n = self.musiclist, 0
	for i, v in ipairs(list) do
		if v == name then n = i end
	end
	return list[(n + d) % (#list + 1)]
end


function sound:playambient(id)
	self.ambient = self.ambience[id]
	self:stoplooping(self.ambience)

	if id ~= 0 then
		self.ambient:setLooping(true)
		self.ambient:setVolume(1)
		self.ambient:play()
	end
end


-- pause or resume the map's music and ambient sound, those playing (a
-- map without them has none)
function sound:pausemap()
	if self.bgm then self.bgm:pause() end
	if self.ambient then self.ambient:pause() end
end


function sound:resumemap()
	if self.bgm then self.bgm:play() end
	if self.ambient then self.ambient:play() end
end


function sound:play(fx)
	-- sound restarts each time this is called
	fx:stop()
	fx:play()
end


-- keep a looping effect playing while on is true (it starts from the
-- beginning) and stopped when it isn't
function sound:loopwhile(fx, on)
	if on then
		if not fx:isPlaying() then
			fx:setLooping(true)
			fx:play()
		end
	elseif fx:isPlaying() then
		fx:stop()
	end
end


function sound:playloop(fx)
	-- sound only restarts if current sample has finished
	if not fx:isPlaying() then
		fx:play()
	end
end


function sound:stoplooping(type)
	for _,t in pairs(type) do
		t:stop()
	end
end

