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

joystick = {}

--[[
	The gamepad the game reads, chosen in Options > Input from those
	connected, or none. The choice is kept (by the device's GUID) in
	joystick.txt in the save directory. A pad plugged in later is used if
	it is the one chosen, or if none is in use and none wasn't chosen; if
	the one in use is unplugged, the next connected pad takes over.
	Only gamepads count: buttons are read as a gamepad's
--]]
--TODO, add pause buttons

joystick.settings = "joystick.txt" -- in the save directory
joystick.pads = {}       -- connected gamepads, in the order they came
joystick.active = false  -- the one in use
joystick.chosen = nil    -- the GUID chosen, "none", or nil for the first


function joystick:load()
	local text = love.filesystem.read(self.settings)
	self.chosen = text and text:match("device=(%S+)") or nil
	if self.chosen == "first" then self.chosen = nil end
	self.pads, self.active = {}, false
	for _, js in ipairs(love.joystick.getJoysticks()) do
		self:added(js)
	end
end


function joystick:save()
	local ok, err = love.filesystem.write(self.settings, "device=" .. (self.chosen or "first") .. "\n")
	if not ok then
		console:error("input", "failed to save %s: %s", self.settings, tostring(err))
	end
end


-- a device was plugged in (love.joystickadded)
function joystick:added(js)
	if not js:isGamepad() then return end
	for _, pad in ipairs(self.pads) do
		if pad == js then return end
	end
	table.insert(self.pads, js)
	local guid = js:getGUID()
	if guid == self.chosen
	or (not self.active and self.chosen ~= "none" and not self:connected(self.chosen)) then
		self.active = js
		console:info("input", "using %s", js:getName())
	end
end


-- a device was unplugged (love.joystickremoved)
function joystick:removed(js)
	for i, pad in ipairs(self.pads) do
		if pad == js then table.remove(self.pads, i) break end
	end
	if self.active == js then
		self.active = self.chosen ~= "none" and self.pads[1] or false
		console:info("input", "%s unplugged, using %s", js:getName(), self:getName())
	end
end


-- whether a pad with this GUID is connected
function joystick:connected(guid)
	for _, pad in ipairs(self.pads) do
		if pad:getGUID() == guid then return true end
	end
	return false
end


-- step the one in use through the connected pads and none, and keep it
function joystick:cycle(steps)
	local n = #self.pads + 1 -- the pads, then none
	local at = n
	for i, pad in ipairs(self.pads) do
		if pad == self.active then at = i end
	end
	at = (at - 1 + steps) % n + 1
	self.active = self.pads[at] or false
	self.chosen = self.active and self.active:getGUID() or "none"
	self:save()
end


function joystick:isDown(button)
	--make sure a joypad is connected before testing button presses
	if not joystick.active then return end
	return joystick.active:isGamepadDown(button)
end

function joystick:vibrate(left,right,dur)
	if not joystick.active then return end
	console:trace("input", "vibrate left=%s right=%s dur=%s", left, right, dur)
	return joystick.active:setVibration(left,right,dur)
end

function joystick:getName()
	if not joystick.active then
		return #self.pads > 0 and "none" or "disconnected"
	end
	return joystick.active:getName()
end


joystick:load()
