-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

-- doorways between maps (methods on world, from game/world.lua)


-- the map settings a map file sets (see mapio:savemap)
world.mapsettings = { "gravity", "mapmusic", "mapambient", "maptitle", "mapdescription", "nextmap", "deadzone", "theme", "colours", "background", "weather" }


-- go through a doorway: to its target map, or back to a map already
-- left through a doorway. The map being left is kept as it is, to come
-- back to. Score, gems, lives and time carry over. False if it leads
-- nowhere.
function world:enterdoor(door)
	local target = door.target
	if target == portals.back then
		if #self.stack == 0 then
			console:warn("world", "doorway leads back, but no map was left to go back to")
			return false
		end
		return self:leavedoor()
	end

	-- a map already left: go back to it, as it was
	for i = #self.stack, 1, -1 do
		if self.stack[i].map == target then
			return self:leavedoor(i)
		end
	end

	if not target or not love.filesystem.getInfo("maps/" .. target) then
		console:warn("world", "doorway leads to a missing map: %s", tostring(target))
		return false
	end

	local left = {
		map = self.map,
		entities = self.entities,
		state = self.state,
		time = self.time,
		spawnX = player.spawnX,
		spawnY = player.spawnY,
		--where the player stands when back: in front of the doorway
		x = door.x + door.w/2 - player.w/2,
		y = door.y + door.h - player.h,
		settings = {},
	}
	for _, k in ipairs(self.mapsettings) do left.settings[k] = self[k] end

	local score, gems, lives = player.score, player.gems, player.lives
	table.insert(self.stack, left)
	console:info("world", "doorway %s -> %s", self.map, target)

	self.map = target
	self:init("game")
	if mode ~= "game" then
		--the map failed to load, and the title is showing
		return true
	end

	--no act splash for a room: just fade in
	self.splash.active = false
	self.splash.opacity = 0
	player.score, player.gems, player.lives = score, gems, lives
	self.time = left.time
	self:savestate()
	sound:play(sound.effects["creek"])
	return true
end


-- go back to the map last left through a doorway (or to stack entry i,
-- dropping the ones above it), as it was left. False if there is none.
function world:leavedoor(i)
	i = i or #self.stack
	local left = self.stack[i]
	if not left then return false end
	for n = #self.stack, i, -1 do table.remove(self.stack, n) end

	console:info("world", "doorway %s -> %s", self.map, left.map)

	mode = "game"
	paused = false
	self.complete = false
	self.door = nil
	self.splash.active = false
	self.splash.opacity = 0

	self.map = left.map
	for _, k in ipairs(self.mapsettings) do self[k] = left.settings[k] end
	self:settheme(self.theme)
	self:setbackground(self.background)
	self.entities = left.entities
	self.state = left.state
	collision:rebuild()

	--what was collected away counts as kept, as at a checkpoint
	self.score = player.score
	self.gems = player.gems

	--respawn in front of the doorway, keeping the map's checkpoint
	player.spawnX, player.spawnY = left.x, left.y
	player:respawn()
	player.spawnX, player.spawnY = left.spawnX, left.spawnY

	transitions:fadein()
	sound:play(sound.effects["creek"])
	return true
end
