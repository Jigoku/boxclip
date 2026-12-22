-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

name = "Boxclip"
author = "the Boxclip development team"
homepage = "https://github.com/Jigoku/boxclip"
version = "0.3.3"
build = "-alpha"
default_width = 1024
default_height = 768

function love.conf(t)
	t.identity = "boxclip"
	-- the game's own files before the save folder's, so nothing put there
	-- stands in for them; main.lua turns it round once all code is loaded
	t.appendidentity = true
	t.version = "11.5"
	t.window.title = name .. " " .. version
	t.window.width = default_width
	t.window.height = default_height
	t.window.minwidth = default_width
	t.window.minheight = default_height
	t.modules.joystick = true
	t.modules.physics = false
	t.modules.touch = false
	t.modules.video = false
	t.window.msaa = 0
	t.window.display = 1
	t.window.resizable = true
	-- 1 on, 0 off, -1 adaptive (on, but late frames tear rather than wait);
	-- the Graphics options keep a choice in game.cfg (see game:setvsync)
	t.window.vsync = -1
	t.window.fullscreen = false
	t.window.fullscreentype = "desktop"

end
