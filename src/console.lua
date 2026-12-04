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

console = {}

-- log levels; lower is more severe
console.levels = { error = 1, warn = 2, info = 3, debug = 4, trace = 5 }
console.levelnames = { "error", "warn", "info", "debug", "trace" }
console.levelcolours = {
	error = {1,0.35,0.35},
	warn  = {1,0.85,0.3},
	info  = {1,1,1},
	debug = {0.6,0.8,1},
	trace = {0.6,0.6,0.6},
}

-- messages up to this level are written to stdout (see -q/-v/--log, /log)
console.level = "warn"

-- lines shown in the overlay; kept from before console:init()
console.buffer = {}
console.scrollback = 11
console.start = love.timer.getTime()


function console:init()
	love.keyboard.setTextInput(false)
	self.h = 200
	self.w = love.graphics.getWidth()/1.5
	self.canvas = love.graphics.newCanvas(self.w, self.h)
	self.opacity = 0
	self.maxopacity = 0
	self.minopacity = 0.8
	self.fadespeed = 4
	self.active = false
	self.command = ""

	self.key_delay_timer = 0 -- used for backspace key only at the moment
	self.key_delay = 0.05

	self:info("game", "%s %s%s by %s", name, version, build, author)
	self:info("game", "%s | %s | LOVE %d.%d.%d (%s)", love.system.getOS(), _VERSION, love.getVersion())

end


function console:resize(w, h)
	self.w = w / 1.5
	self.canvas = love.graphics.newCanvas(self.w, self.h)
end


function console:toggle(v)

	self.command = ""

	if self.active then
		self.active = false
		love.keyboard.setTextInput(false)

	else
		self.active = true
		love.keyboard.setTextInput(true)
	end

end


function console:draw()
	if self.active and self.opacity > 0 then
		-- draw the console contents
		love.graphics.setCanvas(self.canvas)
		love.graphics.setFont(fonts.console)
		love.graphics.setColor(0,0,0.1,1)
		love.graphics.rectangle("fill", 0, 0, self.w, self.h,10,10)
		love.graphics.setColor(0.3,0.3,0.5,1)
		local lw = love.graphics.getLineWidth()
		love.graphics.setLineWidth(4)
		love.graphics.rectangle("line", 0, 0, self.w, self.h,10,10)
		love.graphics.setLineWidth(lw)

		love.graphics.setColor(1,1,1,1)

		for i, line in ripairs(self.buffer) do
			if i > self.scrollback then break end
			love.graphics.print(self.buffer[i],5,i*15-10)
		end

		love.graphics.print("exec> ".. self.command, 5, console.h-20)
		love.graphics.setCanvas()

		love.graphics.setColor(1,1,1,self.opacity)
		love.graphics.draw(self.canvas, 0,0)
	end
end


function console:textinput(t)
	-- concatenate text into console command input
	if self.active then
		self.command = self.command .. t
	end
end

function console:run(c)
	-- run/exec lua code here
	local fn, err = loadstring(c)
	if not fn then
		self:print(err)
	else
		local ok, result = pcall(fn)
		if not ok then
			-- There was an error, so result is an error. Print it out.
			self:print(result)
		elseif result then
			self:print(result)
		end
	end

	--alternative method
	--[[local fn, err = loadstring(console.command)
	if not fn then
		console:print(err)
	else
		local result = {pcall(fn)}
		local ok = table.remove(result, 1)
		if not ok then
			console:print(result[1])
		else
			for i = 1, #result do
				result[i] = tostring(result[i])
			end
			console:print(table.concat(result, '\t'))
		end
	end--]]
end

function console:keypressed(key)

	if key == "return" then

		-- add special commands
		if string.match(self.command, "^/") then
			if     self.command == "/quit" then love.event.quit()
			elseif self.command == "/kill" then player:die("suicide")
			elseif self.command == "/title" then title:init()
			elseif self.command == "/showfps" then fps = not fps
			elseif self.command == "/debug" then debug = not debug
			elseif self.command == "/savemap" then mapio:savemap(world.map)
			elseif string.match(self.command, "^/log") then
				local level = string.match(self.command, "^/log%s+(%a+)$")
				if level and not self:setlevel(level) then
					self:warn("console", "unknown log level: %s", level)
				end
				self:info("console", "log level: %s", self.level)
			else
				self:warn("console", "unknown command: %s", self.command)

			end
		else
			console:run(self.command)

		end

		self.command = ""
	end

	if key == "`" then
		self:toggle()
	end

end


function console:update(dt)

	if self.active then
		self.key_delay_timer = math.max(0, self.key_delay_timer - dt)
		if self.key_delay_timer <= 0 then
			if love.keyboard.isDown("backspace") then
				console.command = console.command:sub(1, -2)
			end
			self.key_delay_timer = self.key_delay
		end

		-- animate console transition when activated
		if self.opacity < 1 then
			self.opacity = math.min(self.minopacity, self.opacity + self.fadespeed * dt)
		end

	else
		-- animate console transition when deactivated
		self.opacity = math.max(self.maxopacity, self.opacity - self.fadespeed * dt)
	end

end


-- set the stdout log level by name; returns false if unknown
function console:setlevel(level)
	if not self.levels[level] then return false end
	self.level = level
	return true
end


-- true if a message at this level would be written to stdout
function console:enabled(level)
	return self.levels[level] <= self.levels[self.level]
end


-- log a message
--   level : error, warn, info, debug or trace
--   tag   : short subsystem name, eg; "map", "player", "editor"
--   fmt   : message, or string.format pattern when more arguments follow
-- the message is only formatted if stdout or the overlay will show it
function console:log(level, tag, fmt, ...)
	local n = self.levels[level]

	-- the overlay shows info and above, debug too while /debug is on
	local overlay = n <= self.levels.info or (debug == true and n <= self.levels.debug)
	local stdout = n <= self.levels[self.level]
	if not (overlay or stdout) then return end

	local msg
	if select("#", ...) > 0 then
		msg = string.format(fmt, ...)
	else
		msg = tostring(fmt)
	end

	local t = love.timer.getTime() - self.start

	if stdout then
		print(string.format("[%9.3f] %-5s %-7s %s", t, string.upper(level), tag or "", msg))
	end

	if overlay then
		if #self.buffer >= self.scrollback then
			table.remove(self.buffer, 1)
		end
		table.insert(self.buffer, {
			{1,0.5,0}, string.format("%02d:%04.1f", math.floor(t / 60), t % 60),
			{0.5,1,0.5}, " | ",
			self.levelcolours[level], (tag and tag .. ": " or "") .. msg
		})
	end
end


function console:error(tag, fmt, ...) self:log("error", tag, fmt, ...) end
function console:warn(tag, fmt, ...)  self:log("warn",  tag, fmt, ...) end
function console:info(tag, fmt, ...)  self:log("info",  tag, fmt, ...) end
function console:debug(tag, fmt, ...) self:log("debug", tag, fmt, ...) end
function console:trace(tag, fmt, ...) self:log("trace", tag, fmt, ...) end


-- kept for compatibility, eg; results of code run from the console
function console:print(event)
	self:log("info", nil, event)
end
