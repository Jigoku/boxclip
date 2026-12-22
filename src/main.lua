-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team
--[[
 * This software is provided 'as-is', without any express or implied
 * warranty. In no event will the authors be held liable for any damages
 * arising from the use of this software.
 *
 * Permission is granted to anyone to use this software for any purpose,
 * including commercial applications, and to alter it and redistribute it
 * freely, subject to the following restrictions:
 *
 * 1. The origin of this software must not be misrepresented; you must not
 *    claim that you wrote the original software. If you use this software
 *    in a product, an acknowledgment in the product documentation would be
 *    appreciated but is not required.
 * 2. Altered source versions must be plainly marked as such, and must not be
 *    misrepresented as being the original software.
 * 3. This notice may not be removed or altered from any source distribution.
 --]]


--[[
	Boxclip 2d engine by ricky thomson
--]]

-- tools.lua replaces table.concat with a list merge, and LOVE's error
-- handler uses the standard one: put it back for it, or an error closes the
-- window without the error screen
local stdconcat = table.concat
local errorhandler = love.errorhandler or love.errhand
function love.errorhandler(msg)
	table.concat = stdconcat
	return errorhandler(msg)
end

-- only the game's own files run, never the save folder's: LOVE's loader
-- looks for a module's name.lua everywhere before its name/init.lua, so a
-- ui.lua in the save folder would run in place of ui/init.lua. This one is
-- asked first, and passes over the save folder
table.insert(package.loaders, 2, function(name)
	local base = name:gsub("%.", "/")
	for _, path in ipairs({ base .. ".lua", base .. "/init.lua" }) do
		if love.filesystem.getInfo(path, "file")
		and love.filesystem.getRealDirectory(path) ~= love.filesystem.getSaveDirectory() then
			return assert(love.filesystem.load(path))
		end
	end
end)

function love.load(args)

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

	require("config")
	require("joystick")
	require("tools")
	require("mapdata")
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
	require("game/particles")

	-- all code is loaded (load none after this): the save folder's files now
	-- come before the game's (conf.lua), so a saved map replaces a built-in
	-- one of the same name
	love.filesystem.setIdentity(love.filesystem.getIdentity(), false)

	runoptions(false)

	--initialise everything
	love.window.setIcon(game.icon)
	love.mouse.setVisible(false)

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

	if mode == "gameover" then
		gameover:update(dt)
	end

	-- after the world, and whatever the mode, so it stops when left
	player:slidesound()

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

	if game.fps then
		game:drawfps()
	else
		game.fpsbox = nil
	end

	--the console covers everything else
	console:draw()


	game.dtick_time = love.timer.getTime( )*1000 - game.dtick_start

	-- the fps limit from Options > Graphics, if one is set
	game:limitframe()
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


-- out of focus the sound is muted: on the title the music goes on, so
-- it carries on where it is; a game (or the editor) pauses, its music
-- too, and both resume when the window is back in focus
function love.focus(focused)
	if sound and sound.setfocus then sound:setfocus(focused) end
	if not focused then
		if (mode == "game" or mode == "editing") and not paused then
			game.focus_paused = true
			paused = true
			if sound then sound:pausemap() end
		end
	elseif game.focus_paused then
		game.focus_paused = false
		paused = false
		if sound then sound:resumemap() end
	end
end


function love.textinput(t)
	if mode == "editing" and editor.prompt then
		editor:prompttext(t)
	elseif mode == "editing" and editor.settings then
		editor:settingstext(t)
	else
		console:textinput(t)
	end
end

