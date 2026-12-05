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
-- line colours by level are in ui.theme.colors.log

-- messages up to this level are written to stdout (see -q/-v/--log, /log)
console.level = "warn"

-- lines shown in the overlay, as {t, level, tag, msg};
-- kept from before console:init()
console.buffer = {}
console.scrollback = 11
console.start = love.timer.getTime()


function console:init()
	love.keyboard.setTextInput(false)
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
	-- the console is laid out from the window size when drawn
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


-- drop down panel at the top of the screen: recent log lines and a prompt
function console:draw()
	if not (self.active and self.opacity > 0) then return end

	local c, f = ui.theme.colors, ui.theme.fonts
	local fade = math.min(1, self.opacity / self.minopacity)
	local margin, pad = 12, 14
	local lh = f.mono:getHeight() + 4
	local prompt_h = f.mono:getHeight() + 12

	local x = margin
	local w = love.graphics.getWidth() - margin * 2
	local header_h = 20 + f.heading:getHeight()
	local h = header_h + self.scrollback * lh + prompt_h + 22
	-- slides down as it fades in
	local y = margin - math.floor((1 - fade) * 24)

	ui.alpha = fade
	-- a tool: always the plain flat look
	local flat = ui.flat
	ui.flat = true
	ui.panel(x, y, w, h, { fill = ui.theme.colors.console, flat = true })
	local top = ui.heading(x, y, w, "Console", { "log " .. self.level, { key = binds.console, font = f.mono }, "close" },
		nil, f.mono)

	-- log lines, oldest first, clipped to the panel
	love.graphics.setFont(f.mono)
	local stamp_w = f.mono:getWidth("00:00.0  ")
	love.graphics.setScissor(x + pad, top, w - pad * 2, self.scrollback * lh)
	for i, line in ipairs(self.buffer) do
		local ly = top + (i - 1) * lh
		ui.color(c.textfaint)
		love.graphics.print(string.format("%02d:%04.1f", math.floor(line.t / 60), line.t % 60), x + pad, ly)
		local lx = x + pad + stamp_w
		if line.tag then
			ui.color(c.textdim)
			love.graphics.print(line.tag, lx, ly)
			lx = lx + f.mono:getWidth(line.tag .. "  ")
		end
		ui.color(c.log[line.level] or c.text)
		love.graphics.print(line.msg, lx, ly)
	end
	love.graphics.setScissor()

	-- prompt
	local py = y + h - prompt_h - 12
	ui.color(c.row)
	love.graphics.rectangle("fill", x + pad - 6, py, w - (pad - 6) * 2, prompt_h, ui.theme.radius.row, ui.theme.radius.row)
	ui.color(c.value)
	love.graphics.print(">", x + pad + 4, py + 6)
	ui.color(c.text)
	love.graphics.print(self.command, x + pad + 22, py + 6)
	if love.timer.getTime() % 1 < 0.5 then
		ui.color(c.cursor)
		love.graphics.rectangle("fill", x + pad + 23 + f.mono:getWidth(self.command), py + 5, 2, f.mono:getHeight() + 2)
	end

	ui.alpha = 1
	ui.flat = flat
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
		table.insert(self.buffer, { t = t, level = level, tag = tag, msg = msg })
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
