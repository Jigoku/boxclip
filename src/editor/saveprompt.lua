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
	the editor's save prompt (F3): asks for the map's file name, filled in
	with the current one (or a free "mapN" for a new map). While it is
	open it takes every key and typed character (see input.lua), the
	player's actions are held off through input.override, and the pointer
	does not hover or select in the world under it.
--]]

editor.prompt = nil       -- { name = "..." } while the prompt is open
editor.promptmax = 40     -- longest name, in characters
editor.saved = nil        -- { text, time } "saved" toast

editor.prompthints = {
	{ keys = "Enter", action = "Save" },
	{ keys = "Esc", action = "Cancel" },
}


function editor:opensave()
	local file = world.map
	if file == mapio.newmap then file = self:freename() end
	self.prompt = { name = file:gsub("%.lua$", "") }
	input.override = {}
	-- text input is off unless the console is open (see console.lua)
	love.keyboard.setTextInput(true)
end


function editor:closesave()
	self.prompt = nil
	input.override = nil
	love.keyboard.setTextInput(console.active)
end


-- the first "mapN.lua" not taken by a saved or built-in map
function editor:freename()
	local n = 1
	while love.filesystem.getInfo("maps/map" .. n .. ".lua") do n = n + 1 end
	return "map" .. n .. ".lua"
end


function editor:promptfile()
	return self.prompt.name .. ".lua"
end


-- what saving under the typed name would replace, if anything
function editor:promptwarning()
	local file = self:promptfile()
	if not love.filesystem.getInfo("maps/" .. file) then return nil end
	if not mapio:issaved(file) then
		return "Same name as a built-in map: yours is used instead"
	elseif file ~= world.map then
		return "Replaces your saved map " .. file
	end
	return nil
end


-- only letters, digits, "_" and "-": a plain file name on every system
function editor:prompttext(t)
	local name = self.prompt.name .. t:gsub("[^%w_%-]", "")
	self.prompt.name = name:sub(1, self.promptmax)
end


function editor:promptkey(key)
	if key == "backspace" then
		self.prompt.name = self.prompt.name:sub(1, -2)
	elseif key == "escape" then
		self:closesave()
	elseif key == "return" or key == "kpenter" then
		if self.prompt.name == "" then return end
		local file = self:promptfile()
		if mapio:savemap(file) then
			world.map = file
			self.saved = { text = "Saved " .. file, time = 2 }
			sound:play(sound.effects["beep"])
		end
		self:closesave()
	end
end


function editor:updatesave(dt)
	if self.saved then
		self.saved.time = self.saved.time - dt
		if self.saved.time <= 0 then self.saved = nil end
	end
end


function editor:drawsaveprompt()
	local w, h = love.graphics.getDimensions()

	if self.saved then
		ui.toast(self.saved.text, w / 2, 12, math.min(1, self.saved.time * 2))
	end

	if not self.prompt then return end

	local c, f = ui.theme.colors, ui.theme.fonts
	local pw, ph = 460, 178
	local x, y = math.floor((w - pw) / 2), math.floor((h - ph) / 2)

	ui.backdrop()
	ui.panel(x, y, pw, ph, { compact = true })
	local fy = ui.heading(x, y, pw, "Save map", "maps/", nil, nil, true) + 10
	-- kept for the close button's clicks (editor:mousepressed)
	self.promptclose = ui.closebox(x, y, pw)
	ui.closebutton(self.promptclose, ui.over(self.promptclose, love.mouse.getPosition()))

	-- the name being typed, with a blinking caret, then ".lua"
	local fx, fw, fh = x + 16, pw - 32, f.item:getHeight() + 12
	ui.well(fx, fy, fw, fh)
	love.graphics.setFont(f.item)
	ui.color(c.text)
	love.graphics.print(self.prompt.name, fx + 12, fy + 6)
	local tx = fx + 12 + f.item:getWidth(self.prompt.name)
	if love.timer.getTime() % 1 < 0.6 then
		ui.color(c.cursor)
		love.graphics.rectangle("fill", tx + 1, fy + 8, 2, fh - 16)
	end
	ui.color(c.textfaint)
	love.graphics.print(".lua", tx + 5, fy + 6)

	-- what it would replace
	local warning = self:promptwarning()
	if warning then
		love.graphics.setFont(f.small)
		ui.shadowprint(warning, fx, fy + fh + 8, c.warn)
	end

	ui.chips(self.prompthints, fx, y + ph - 40, fw)
end
