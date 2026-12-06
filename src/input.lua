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

 input = {}

-- player actions held by a demo (or a test) instead of the keyboard and
-- gamepad, eg; { right = true, jump = true }; nil for real input
input.override = nil


-- true while a player action is held: left, right, up, down, jump or slide
-- (named as in binds and binds.joystick)
function input:held(action)
	if self.override then return self.override[action] == true end
	return love.keyboard.isDown(binds[action]) or joystick:isDown(binds.joystick[action]) or false
end


function input:checkkeys(dt)
	-- Check additional keys when in the editor
	if mode == "editing" then
		if editing then editor:checkkeys(dt) end
	end
end


function love.mousemoved(x,y,dx,dy)
	if mode == "title" then title:mousemoved(x,y)
	elseif mode == "editing" then editor:mousemoved(x,y,dx,dy) end
end


-- In the editor, a change the press, release, wheel or key makes is an
-- undo step (editor:beginchange, editor/undo.lua); a press and its release
-- are one, so a drag is one step
local function changes(label, merge, f, ...)
	if mode ~= "editing" then return f(...) end
	editor:beginchange(label, merge)
	f(...)
	editor:endchange()
end

-- the numpad nudges: repeats close together are one undo step
local function nudge(key)
	local b = editor.binds
	return key == b.moveup or key == b.movedown or key == b.moveleft or key == b.moveright
end


function love.mousepressed(x, y, button)
	if mode == "title" then title:mousepressed(x,y,button)
	elseif mode == "editing" then
		-- (closed on its release; or here, if that never came)
		if editor.mousechange then editor:endchange() end
		editor.mousechange = true
		editor:beginchange("mouse")
		editor:mousepressed(x,y,button)
	end
end


function love.mousereleased(x, y, button)
	-- Mouse input is only used whilst in the editor
	if mode == "editing" then
		editor:mousereleased(x,y,button)
		if editor.mousechange then
			editor.mousechange = false
			editor:endchange()
		end
	end
end


function love.wheelmoved(x, y)
	if mode == "title" then title:wheelmoved(x,y)
	elseif mode == "editing" then changes("wheel", true, editor.wheelmoved, editor, x, y) end
end


-- only the pad in use (Options > Input) drives the menus
function love.gamepadpressed(js, button)
	if js ~= joystick.active then return end
	if mode == "title" then title:gamepadpressed(button) end
end


function love.joystickadded(js)
	joystick:added(js)
	title:joystickchanged()
end


function love.joystickremoved(js)
	joystick:removed(js)
	title:joystickchanged()
end


local keypressed

function love.keypressed(key)
	changes("key " .. key, mode == "editing" and nudge(key), keypressed, key)
end

function keypressed(key)

	--debug mode console
	if console.active then
		console:keypressed(key)
		return
	elseif mode == "editing" and editor.prompt then
		--the save prompt takes every key while it is open
		editor:promptkey(key)
		return
	elseif mode == "editing" and editor.settings then
		--so does the map settings form
		editor:settingskey(key)
		return
	elseif mode == "editing" and editor.browser then
		--and the entity browser
		editor:browserkey(key)
		return
	elseif mode == "editing" and editor.showhelpmenu then
		--and the help window
		editor:helpkey(key)
		return
	elseif mode == "editing" and editor.shaping and key ~= binds.console then
		--and shaping a platform (Escape ends it, not the editor)
		editor:shapekey(key)
		return
	else
		if key == binds.console then
			console:toggle()
		end
	end

	if     mode == "title" then title:keypressed(key)
	elseif mode == "editing" then editor:keypressed(key)
	elseif mode == "gameover" then gameover:keypressed(key)
	elseif mode == "game" then
		if key == binds.pause then
			if paused then sound:resumemap() else sound:pausemap() end
			paused = not paused
			sound:play(sound.effects["beep"])
		end
	end

	--quit
	if mode == "game" or mode == "editing" then
		player:keypressed(key)

		if key == binds.exit then
			love.audio.stop()
			title:init()
		end
	end

	--[[ take a screenshot and save to local game data folder
		   * Linux/*nix = ~/.local/share/love/boxclip/screenshots/
		   * Windows    = ????
	--]]
	if key == binds.screenshot then
		local file = "screenshots/" .. os.date("%Y-%m-%d_%H%M%S") .. ".png"
		love.graphics.captureScreenshot(file)
		console:info("input", "screenshot saved %s/%s", mapio.path, file)
	end

	--toggle fullscreen
	if key == binds.fullscreen then

		local fs, fstype = love.window.getFullscreen()

		if fs then

			local success = love.window.setMode( default_width,default_height, {resizable=true, vsync=false, minwidth=default_width, minheight=default_height})
			if mode == "game" or mode =="editing" then
				world:resetcamera()
			end
		else
			local success = love.window.setFullscreen( true, "desktop" )
		end


		if not success then
			console:error("input", "failed to toggle fullscreen")
		end

	 end

	--toggle sound
	if key == binds.mute then
		sound:toggle()
	end

	--[[ open local data folder with user set application
	     NOTE to change this:
	     $ xdg-mime default Thunar.desktop inode/directory
	--]]
	if key == binds.savefolder then
		love.system.openURL( "file://"..mapio.path )
	end

end
