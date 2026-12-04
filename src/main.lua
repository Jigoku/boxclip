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


--[[
	Boxclip 2d engine by ricky thomson
--]]

function love.load(args)

	debug = false

	--console first, so log flags apply to everything loaded after it
	require("console")

	--set argument flags
	--"early" flags run before the other modules are loaded
	local options = {
		{
			pattern = "^[-]-c$",
			description = "enable the console",
			exec = function() console:toggle() end
		},
		{
			pattern = "^[-]-f$",
			description = "enable fullscreen",
			exec = function() love.window.setFullscreen( true, "exclusive" ) end
		},
		{
			pattern = "^[-]-m$",
			description = "mute audio",
			exec = function() sound:toggle() end
		},
		{
			pattern = "^%-q$",
			description = "quiet: only log errors to stdout",
			early = true,
			exec = function() console:setlevel("error") end
		},
		{
			pattern = "^%-(v+)$",
			description = "verbose: -v info, -vv debug, -vvv trace",
			early = true,
			exec = function(v)
				console:setlevel(console.levelnames[math.min(#console.levelnames, console.levels.warn + #v)])
			end
		},
		{
			pattern = "^%-%-log=(%a+)$",
			description = "set stdout log level (error, warn, info, debug, trace)",
			early = true,
			exec = function(level)
				if not console:setlevel(level) then
					console:error("game", "unknown log level: %s", level)
				end
			end
		}
	}

	--parse / execute arguments
	local function runoptions(early)
		for _,arg in ipairs(args) do
			for n, o in ipairs(options) do
				local capture = string.match(arg, o.pattern)
				if capture and (o.early or false) == early then
					o.exec(capture)
				end
			end
		end
	end

	runoptions(true)
	console:init()

	require("joystick")
	require("tools")
	require("mapio")
	require("sound")
	require("binds")
	require("input")
	require("fonts")
	require("ui")
	require("textures")

	require("menus")
	require("game")
	require("editor")
	require("entities")

	runoptions(false)

	--initialise everything
	love.window.setIcon(game.icon)
	love.mouse.setVisible(false)
	--love.mouse.setGrabbed(true)

	sound:init()
	title:init()
end


function love.update(dt)

	-- Limit large stalls so physics, transitions, and editor movement cannot
	-- jump forward after a resize, minimize, or debugger pause.
	dt = math.min(dt, 0.1)

	game.ticks = game.ticks + 1
	game.utick_start = love.timer.getTime() * 1000

	transitions:run(dt)
	input:checkkeys(dt)
	console:update(dt)

	--run the world
	if mode == "title" then
		title:update(dt)

	end

	if mode == "game" then
		world:update(dt)
	end

	if mode == "editing" then
		editor:update(dt)
	end

	game.utick_time = love.timer.getTime( )*1000 - game.utick_start

end



function love.draw()
	game.dtick_start = love.timer.getTime()*1000

	if mode == "title" then
		title:draw()

	elseif mode == "game" or mode =="editing" then
		world:draw()
	elseif mode == "gameover" then
		gameover:draw()
	end

	--transition overlay
	transitions:draw()

	--draw the console
	console:draw()

	if fps then
		--fps info etc
		love.graphics.setFont(fonts.fps)
		love.graphics.setColor(0,0,0,0.7)
		love.graphics.rectangle("fill",love.graphics.getWidth()-160, 5,150,105,10)

		love.graphics.setColor(0.5,1,1,1)
		love.graphics.print(
			"fps  : " .. love.timer.getFPS() .. "\n" ..
			"ram  : " .. math.round(collectgarbage('count')) .."kB\n"..
			"vram : " .. string.format("%.2fMB", love.graphics.getStats().texturememory / 1024 / 1024) .. "\n" ..
			"tick : " .. game.ticks .. "\n" ..
			"utime: " .. math.round(game.utick_time,1) .. "ms\n" ..
			"dtime: " .. math.round(game.dtick_time,1) .. "ms",
			love.graphics.getWidth()-155, 10
		)

	end


	game.dtick_time = love.timer.getTime( )*1000 - game.dtick_start

end


function love.resize(w,h)
	console:debug("game", "resized window (%dx%d)", w, h)

	if mode == "game" or mode == "editing" then
		world:resetcamera()
	end

	if editor and editor.resize then editor:resize(w, h) end
	if console and console.resize then console:resize(w, h) end
	if title and title.resize then title:resize(w, h) end
	if gameover and gameover.resize then gameover:resize(w, h) end
	if world and world.resize then world:resize(w, h) end
end


function love.focus(focused)
	if not focused then
		if (mode == "game" or mode == "editing") and not paused then
			game.focus_paused = true
			paused = true
		end
		if sound and sound.bgm then sound.bgm:pause() end
		if sound and sound.ambient then sound.ambient:pause() end
	elseif game.focus_paused then
		game.focus_paused = false
		paused = false
		if sound and sound.bgm then sound.bgm:play() end
		if sound and sound.ambient then sound.ambient:play() end
	end
end


function love.textinput(t)
	console:textinput(t)
end

