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

config = {}

--[[
	The game's settings, kept as key=value lines in game.cfg in the save
	directory: volume (sound.lua) and gamepad (joystick.lua). Each sets its
	own key; saving one keeps the others. Settings from the older files
	(sound.txt, joystick.txt) are moved into it the first time
--]]

config.file = "game.cfg" -- in the save directory
config.values = {}       -- key = value, both strings

-- the older files, and the key each kept its setting under
config.old = {
	{ file = "sound.txt", key = "volume", as = "volume" },
	{ file = "joystick.txt", key = "device", as = "gamepad" },
}


-- key=value lines into a table (into); other lines are skipped
function config:parse(text, into)
	for line in text:gmatch("[^\r\n]+") do
		local key, value = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
		if key then into[key] = value end
	end
	return into
end


-- read game.cfg, or move the older files' settings into it
function config:load()
	self.values = {}
	local text = love.filesystem.read(self.file)
	if text then
		self:parse(text, self.values)
		return
	end

	local moved = {}
	for _, old in ipairs(self.old) do
		local t = love.filesystem.read(old.file)
		if t then
			self.values[old.as] = self:parse(t, {})[old.key]
			table.insert(moved, old.file)
		end
	end
	if #moved > 0 and self:write() then
		for _, f in ipairs(moved) do love.filesystem.remove(f) end
		console:info("config", "moved settings into %s", self.file)
	end
end


function config:get(key)
	return self.values[key]
end


-- set a value (nil removes it) and save
function config:set(key, value)
	self.values[key] = value ~= nil and tostring(value) or nil
	return self:write()
end


function config:write()
	local keys = {}
	for key in pairs(self.values) do keys[#keys + 1] = key end
	table.sort(keys)
	-- (not table.concat: tools.lua replaces it)
	local text = ""
	for _, key in ipairs(keys) do text = text .. key .. "=" .. self.values[key] .. "\n" end

	local ok, err = love.filesystem.write(self.file, text)
	if not ok then
		console:error("config", "failed to save %s: %s", self.file, tostring(err))
	end
	return ok
end


config:load()
