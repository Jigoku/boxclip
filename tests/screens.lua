-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

--[[
	screens: screenshots of UI scenes, written to tests/out/screens/
	for review, or for comparing two source trees pixel by pixel:

		SRC=<old src> OUT=/tmp/a tests/run.sh screens
		OUT=/tmp/b tests/run.sh screens
		cmp /tmp/a/screens/<scene>.png /tmp/b/screens/<scene>.png

	SHOTS=<file> runs only the scenes in that Lua file (anywhere, eg; a
	scratch folder) instead of these: ad-hoc shots without editing this
	file. It sees scene(name, opts), titlescreen() and the game's globals:

		scene("menu", { setup = function() titlescreen() end, crop = {0, 0, 512, 384} })

	scene opts: setup, each (every frame), finish, frames (default 120),
	crop = {x, y, w, h}, size = {w, h} (the window, put back after; a
	window manager may trim it to the desktop)

	scenes only use public entry points (title:init, title:open, ...) so
	they run against older code too. Frame times are fixed, so a scene
	renders the same on every run. The real mouse is ignored.

	covers: screenshots of UI scenes (`SCENES=<text>`; `SHOTS=<file>` for one-off scenes)
	run for: src/ui/ src/console.lua src/fonts.lua src/game/hud.lua src/game/backdrop.lua src/menus/title.lua src/menus/logo.lua | other drawing
--]]

love.filesystem.createDirectory("out")

-- only scenes whose name contains $SCENES, if set; only those in $SHOTS
-- (a file of scenes), if set
local filter = os.getenv("SCENES")
local shots = os.getenv("SHOTS")

local function scene(name, opts, extra)
	if filter and not name:find(filter, 1, true) then return end
	if shots and not extra then return end
	local frames = opts.frames or 120
	local size = opts.size
	T.job("screen " .. name, {
		frames = frames,
		setup = function(job)
			if size then
				job.oldw, job.oldh = love.graphics.getDimensions()
				love.window.setMode(size[1], size[2], { resizable = true })
				love.resize(love.graphics.getDimensions())
			end
			if opts.setup then opts.setup(job) end
		end,
		finish = function(job)
			if opts.finish then opts.finish(job) end
			if job.oldw then
				love.window.setMode(job.oldw, job.oldh, { resizable = true })
				love.resize(job.oldw, job.oldh)
			end
		end,
		each = function(job)
			if opts.each then opts.each(job) end
			if job.frame == frames then
				T.pixels()
				love.graphics.captureScreenshot(function(img)
					-- crop = {x, y, w, h}: keep only that area (smaller to review)
					local r = opts.crop
					if r then
						local part = love.image.newImageData(r[3], r[4])
						part:paste(img, 0, 0, r[1], r[2], r[3], r[4])
						img = part
					end
					img:encode("png", "out/" .. name .. ".png")
				end)
			end
		end,
	})
end


-- title screen, without the splash; pointer away from the menu unless set
local function titlescreen()
	if console.active then console:toggle() end
	game.fps = false
	if editor then editor.showhelpmenu, editor.paused = false, false end
	title.splash = false
	title.pulse = 0
	title:init()
	title.pointer.x, title.pointer.y = -1, -1
	if title.menu then title.menu.pulse = 0 end
end

-- screen position of the centre of row i of the title menu
-- (the same layout rules the title screen uses)
local function titlerow(i)
	local w, h = love.graphics.getDimensions()
	local panel_w = math.min(560, math.max(360, w * 0.46))
	local panel_h = math.min(h - 96, math.max(420, h * 0.72))
	local px = math.floor((w - panel_w) / 2)
	local py = math.floor((h - panel_h) / 2)
	return px + panel_w / 2, py + 118 + (i - 1) * 60 + 26
end

-- hold the pointer still (mousemoved would otherwise move it)
local function pointer(x, y)
	return function()
		title.pointer.x, title.pointer.y = x, y
		title.pointer.active = true
	end
end


scene("title_main", { setup = function() titlescreen() end })

-- the "made with LÖVE" intro: the colours filling the screen, and the
-- logo once it has settled
for _, v in ipairs({ { "fill", 1.6 }, { "logo", 5 } }) do
	scene("title_intro_" .. v[1], {
		frames = 2,
		setup = function()
			titlescreen()
			title:startsplash()
			title.intro:update(v[2])
			-- without title:init's fade from black
			transitions.active, transitions.state_fadein, transitions.fade = false, false, 0
		end,
		finish = function() title.splash = false end,
	})
end

scene("title_main_item3", {
	setup = function()
		titlescreen()
		title:move(1)
		title:move(1)
	end,
})

scene("title_cursor_moving", {
	frames = 63,
	setup = function() titlescreen() end,
	each = function(job)
		if job.frame == 60 then title:move(1) end
	end,
})

-- a map picked to play: its door in, the player running to it
scene("title_enter", {
	frames = 105,
	setup = function()
		titlescreen()
		title:open(title:listmaps(0))
	end,
	each = function(job)
		if job.frame == 60 then title:confirm() end
	end,
})

scene("title_hover", {
	setup = function() titlescreen() end,
	each = function() pointer(titlerow(2))() end,
})

scene("title_about", {
	setup = function()
		titlescreen()
		title:open(title.aboutmenu)
	end,
})

scene("title_options", {
	setup = function()
		titlescreen()
		title:open(title.optionsmenu)
	end,
})

-- the input menu with the given gamepads plugged in (names), not the
-- machine's own, the first in use
local function pads(...)
	joystick.pads, joystick.active = {}, false
	for i, name in ipairs({ ... }) do
		local p = {}
		function p:getGUID() return "pad" .. i end
		function p:getName() return name end
		function p:isGamepad() return true end
		function p:isGamepadDown() return false end
		function p:getGamepadAxis() return 0 end
		function p:setVibration() return true end
		joystick.pads[i] = p
	end
	joystick.active = joystick.pads[1] or false
	title:joystickchanged()
end

scene("title_disabled", {
	setup = function()
		titlescreen()
		pads()
		title:open(title.optionsmenu)
		title:open(title.inputmenu)
	end,
})

-- the joystick chooser, selected (on the cursor), and its arrows
scene("title_joystick", {
	setup = function()
		titlescreen()
		pads("PLAYSTATION(R)3 Controller", "Xbox Wireless Controller")
		title:open(title.optionsmenu)
		title:open(title.inputmenu)
		title.menu.selected = 1
	end,
})

-- volume slider (selected, on the cursor) and the output row
scene("title_sound", {
	setup = function()
		titlescreen()
		title:open(title.optionsmenu)
		title:open(title.soundmenu)
	end,
})

-- a saved map at the end of the list, tagged
scene("title_maps_saved", {
	setup = function()
		titlescreen()
		love.filesystem.createDirectory("maps")
		love.filesystem.write("maps/zz_saved.lua", love.filesystem.read("maps/tutorial.lua"))
		title:open(title:listmaps(0))
		title:move(-1)
		love.filesystem.remove("maps/zz_saved.lua")
	end,
})

scene("title_maps_scrolled", {
	setup = function()
		titlescreen()
		title:open(title:listmaps(0))
		title:move(-1)
	end,
})


-- console open over the title, with a line at every overlay level
scene("console", {
	crop = {0, 0, 1024, 320},
	setup = function()
		titlescreen()
		console.buffer = {}
		game.debug = true
		console:info("game", "Boxclip %s%s", version, build)
		console:info("map", "loaded 1_act1.lua (coin=13 enemy=34 platform=49 prop=34)")
		console:debug("player", "respawned")
		console:debug("editor", "copied coin#3")
		console:warn("enemy", "unknown type \"nosuch\"")
		console:error("map", "failed to load broken.lua: maps/broken.lua:2: '=' expected near 'is'")
		console:print("42")
		game.debug = false
		console:toggle()
		console.command = "print(world.gravity)"
	end,
})

-- fps debug box over the game
scene("fps", {
	crop = {724, 0, 300, 180},
	setup = function()
		titlescreen()
		T.loadmap("1_act1.lua", "game")
		game.fps = true
	end,
})

-- editor with every panel showing: status (below the fps box), entity
-- menu, minimap, texture picker, music toast, and a hovered entity's tooltip
local function editorscene(job)
	-- hold the mouse over the first platform in view
	for _, p in ipairs(world.entities.platform) do
		if world:inview(p) then
			editor.mouse.x, editor.mouse.y = p.x + p.w / 2, p.y + p.h / 2
			editor.mouse.rawx, editor.mouse.rawy = editor.mouse.x, editor.mouse.y
			break
		end
	end
end

scene("editor", {
	setup = function()
		titlescreen()
		T.loadmap("1_act1.lua", "editing")
		game.fps = true
		editor.entsel = 12
	end,
	each = function(job)
		editorscene(job)
		if job.frame == 100 then
			editor:showmusicmenu()
			editor.texturesel = 3
			editor:showtexmenu(platforms.textures)
		end
	end,
})

-- play testing in the editor: the status panel says how to get back
scene("editor_playtest", {
	crop = { 744, 0, 280, 200 },
	setup = function()
		titlescreen()
		T.loadmap("1_act1.lua", "editing")
		editing = false
	end,
})

-- the surface browser on slot 0 ("none"), over a platform without one
scene("editor_surface", {
	setup = function()
		titlescreen()
		T.loadmap("1_act1.lua", "editing")
		editor.paused = true
	end,
	each = function(job)
		editorscene(job)
		if job.frame == 100 then
			editor:selection()
			-- scroll up past the first surface
			T.hold(editor.binds.surfacesel)
			editor:wheelmoved(0, 10)
			T.releaseall()
			T.check(editor.entity_selected and editor.entity_selected.surface == 0, "no platform set to surface 0")
		end
	end,
})

-- the outline of what a click would place, at a pointer over nothing
scene("editor_place", {
	setup = function()
		titlescreen()
		T.loadmap("1_act1.lua", "editing")
		editor.paused = true
		for i, ent in ipairs(editor.entities) do
			if ent[1] == "spring_m" then editor.entsel = i end
		end
		editor.entdir = 0
		-- away from the level, so nothing is under the pointer
		player.x, player.y = -60000, -60000
		player.newX, player.newY = player.x, player.y
	end,
	each = function()
		camera.x, camera.y = player.x, player.y
		local x, y = camera:toWorldCoords(love.graphics.getWidth() / 2, 120)
		editor.mouse.x, editor.mouse.y = x, y
		editor.mouse.rawx, editor.mouse.rawy = x, y
	end,
	crop = { 312, 0, 400, 300 },
})

-- the save prompt on a new map, over a name that is taken
scene("editor_save", {
	setup = function()
		titlescreen()
		T.loadmap(mapio.newmap, "editing")
		editor.paused = true
		editor:opensave()
		editor.prompt.name = "tutorial"
	end,
	finish = function() editor:closesave() end,
})

-- the map settings form, focus on the description, a colour of the map's own
scene("editor_settings", {
	setup = function()
		titlescreen()
		T.loadmap("1_act1.lua", "editing")
		editor.paused = true
		editor:opensettings()
		editor:settingsstep("colour", 1)
		world:setcolour("accent", "#d96b2b")
		editor:settingsslot(2)
		editor.settings.focus = 2
		-- the pointer, drawn above the form, on the Save button
		local save = editor:settingslayout().rows.save
		love.mouse.setPosition(save.x + 30, save.y + 12)
	end,
	finish = function() editor:closesettings() end,
})

-- the act splash, with the map's description; and the desert background
scene("game_splash", {
	frames = 30,
	setup = function()
		titlescreen()
		T.loadmap("newmap.lua", "game")
		world:initsplash()
		transitions.active, transitions.state_fadein, transitions.fade = false, false, 0
	end,
})

-- shaped platforms: the hill and the hexagon in debug_slopes, the player
-- on the hill's top
scene("game_slopes", {
	setup = function()
		titlescreen()
		T.loadmap("debug_slopes.lua", "game")
		player.x, player.y = 1050, -400
		player.newX, player.newY = player.x, player.y
		camera.x, camera.y = 1200, -250
	end,
})

-- shape mode on debug_slopes's hexagon, a handle hovered
scene("editor_shape", {
	setup = function()
		titlescreen()
		T.loadmap("debug_slopes.lua", "editing")
		editor.paused = true
		player.x, player.y = 1350, -400
		player.newX, player.newY = player.x, player.y
	end,
	each = function(job)
		if job.frame == 60 then
			local hex
			for _, p in ipairs(world.entities.platform) do
				if p.points and #p.points == 12 then hex = p end
			end
			editor.mouse.x, editor.mouse.y = hex.x + hex.w / 2, hex.y + hex.h / 2
			editor.mouse.rawx, editor.mouse.rawy = editor.mouse.x, editor.mouse.y
			editor:selection()
			editor:startshape()
		end
		if editor.shaping then editor.shapehover = 3 end
	end,
})

-- debug_slopes2: the first kicker over the spike pit, and the lava lake
-- with its island
for _, v in ipairs({ { "spikes", 2850, 0 }, { "lava", 8000, 380 } }) do
	scene("game_slopes2_" .. v[1], {
		setup = function()
			titlescreen()
			T.loadmap("debug_slopes2.lua", "game")
			player.x, player.y = v[2], v[3]
			player.newX, player.newY = player.x, player.y
		end,
	})
end

-- holes: an arch cut in a solid platform, a box hole off its edge (cut
-- only where it overlaps), and a hole over a platform behind (not cut)
scene("game_holes", {
	setup = function()
		titlescreen()
		T.loadmap(mapio.newmap, "game")
		-- above the spawn, clear of the ground
		local x, y = math.round(player.spawnX) - 400, math.round(player.spawnY) - 700
		platforms:add({ x = x, y = y, w = 400, h = 240, clip = true, texture = 4, surface = 0 })
		holes:add(x + 60, y + 40, 120, 160, { 0, 60, 30, 10, 60, 0, 90, 10, 120, 60, 120, 160, 0, 160 })
		holes:add(x + 330, y + 60, 140, 80)
		platforms:add({ x = x + 500, y = y, w = 240, h = 240, texture = 4, surface = 0 })
		holes:add(x + 560, y + 60, 120, 120)
		player.x, player.y = x + 240, y - player.h - 1
		player.newX, player.newY = player.x, player.y
	end,
})

-- debug_holes: the porthole and the cross, and the shaped platform
for _, v in ipairs({ { "shapes", 2150 }, { "slope", 5000 } }) do
	scene("game_debug_holes_" .. v[1], {
		setup = function()
			titlescreen()
			T.loadmap("debug_holes.lua", "game")
			player.x, player.y = v[2], -81
			player.newX, player.newY = player.x, player.y
		end,
	})
end

-- the vault theme: showcase_bonus, the player by the springs
scene("game_vault", {
	setup = function()
		titlescreen()
		T.loadmap("showcase_bonus.lua", "game")
		player.x, player.y = 420, -80
		player.newX, player.newY = player.x, player.y
	end,
})

scene("game_desert", {
	setup = function()
		titlescreen()
		T.loadmap("newmap.lua", "game")
	end,
})

-- the entity browser on the Props tab, a tile hovered; and on Platforms,
-- with the small chosen-entity panel behind it
local function browser(tabname, hover)
	return {
		setup = function()
			titlescreen()
			T.loadmap("1_act1.lua", "editing")
			editor.paused = true
			editor:openbrowser()
			for i, t in ipairs(editor.browser.tabs) do
				if t.name == tabname then editor:browsertab(i) end
			end
			editor.browser.grid:move(1, 0)
			editor.browser.grid.hover = hover or 0
		end,
		finish = function() editor:closebrowser() end,
	}
end
scene("editor_browser_props", browser("Props", 5))
scene("editor_browser_enemies", browser("Enemies"))

scene("editor_help", {
	setup = function()
		titlescreen()
		T.loadmap("1_act1.lua", "editing")
		editor.showhelpmenu = true
	end,
	each = function()
		if editor.showhelpmenu == false then editor.showhelpmenu = true end
	end,
})


-- pause overlay over the game
scene("pause", {
	setup = function()
		titlescreen()
		T.loadmap("1_act1.lua", "game")
	end,
	each = function(job)
		if job.frame == 60 then paused = true end
	end,
})

-- end of level scoreboard, faded in
scene("scoreboard", {
	frames = 150,
	setup = function()
		titlescreen()
		T.loadmap("1_act1.lua", "game")
		player.score, player.gems = 1250, 7
		world:endoflevel()
	end,
})

scene("gameover", {
	setup = function()
		titlescreen()
		player.score = 1250
		gameover:init()
		transitions.active, transitions.state_fadein, transitions.fade = false, false, 0
	end,
})


-- the editor's minimap alone (no fps box, whose numbers change every run;
-- the world paused, as moving enemies differ slightly between runs), for
-- comparing old and new minimap drawing pixel for pixel
scene("editor_minimap", {
	crop = {640, 480, 384, 288},
	setup = function()
		titlescreen()
		T.loadmap("1_act1.lua", "editing")
		editor.showmmap = true
		editor.paused = true -- entities hold still
	end,
})


-- the scenes in $SHOTS, with scene and titlescreen to hand
if shots then
	local chunk = assert(loadfile(shots))
	setfenv(chunk, setmetatable({
		scene = function(name, opts) scene(name, opts, true) end,
		titlescreen = titlescreen,
	}, { __index = _G }))
	chunk()
end
