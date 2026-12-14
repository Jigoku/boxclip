-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

world = {}

-- split across files, all methods on world: game/backdrop.lua (sky,
-- parallax and colours), game/hud.lua (splash, HUD, pause, scoreboard,
-- debug overlay) and game/doors.lua (doorways)

world.state = {} --world.entities on checkpoint

-- maps left through a doorway, latest last: each as it was left, to go
-- back to (see world:enterdoor); emptied by the title screen
world.stack = {}
-- the doorway the player went into this update, if any
world.door = nil


function world:endoflevel()
	world.complete = true
	world.scoreboard = {}
	world.scoreboard.timer = 12
	world.scoreboard.title = world.maptitle
	world.scoreboard.status = "GOAL REACHED"
	world.scoreboard.w = 500
	world.scoreboard.opacity = 0
	world.scoreboard.fadespeed = 1
end


function world:settheme(theme)
	--theme palettes for different level style
	--intialize default fallbacks
	love.filesystem.load( "themes/default.lua" )( )

	--the theme's file sets its colours over the defaults; one missing or
	--broken leaves the map on the default theme
	theme = theme or "default"
	local path = "themes/" .. tostring(theme) .. ".lua"
	local chunk = love.filesystem.getInfo(path) and love.filesystem.load(path)
	if chunk and pcall(chunk) then
		console:debug("world", "set theme %s", theme)
	else
		console:error("world", "theme not found: %s, using default", tostring(theme))
		love.filesystem.load( "themes/default.lua" )( )
		theme = "default"
	end
	world.theme = theme

	--the background follows the platform top, unless the theme sets it
	if not accent_r then
		accent_r, accent_g, accent_b = platform_top_r, platform_top_g, platform_top_b
	end

	--then the map's own colours
	for key, hex in pairs(world.colours) do
		_G[key .. "_r"], _G[key .. "_g"], _G[key .. "_b"] = ui.fromhex(hex)
	end

end


function world:setdefaults()
	--defaults in case not specified in map file

	--default gravity
	world.gravity = 2000

	--default scores (used to track/reset on death)
	-- for remembering player.score and player.gems
	world.score = 0
	world.gems = 0

	--reset time
	world.time = 0

	world.complete = false

	--default deadzone
	-- anything falling past this point will land here
	-- (used to stop entities being lost, eg; falling forever)
	-- if it collides with gameworld, increase this value so it's below the furthest entity
	world.deadzone = 2000

	--default theme/pallete, with no colours of the map's own
	world.colours = {}
	world:settheme("default")

	--default parallax background
	world:setbackground("mountains")

	--weather: "none", "snow" or "rain"; nil for the theme's
	world.weather = nil

	--default sound options
	world.mapmusic = nil
	world.mapambient = 0

	--default map title, and a line or two about it for the act splash
	world.maptitle = "unnamed map"
	world.mapdescription = ""

	--default map to load on finish
	--either mapname.lua or title
	world.nextmap = "title"

	world.door = nil
end


function world:init(gamemode)
	mode = gamemode
	editing = false
	paused = false

	--world loading/splash/act display
	if mode == "game" then
		world:initsplash()
	else
		world.splash.active = false
	end

	--collision counter (console/debug)
	world.collision = 0

	player:init()
	-- a new map: no undo steps from the last
	if editor and editor.clearundo then editor:clearundo() end
	if editor and editor.defaultentity then editor:defaultentity() end
	if editor and editor.dropshape then editor:dropshape() end
	world:reset()
	collision:reset()
	world:setdefaults()
	if not mapio:loadmap(world.map) then
		--broken or missing map; return to the title instead of crashing
		title:init()
		return
	end

	-- find the spawn entity
	-- set as player spawn position
	for _, portal in ipairs(world.entities.portal) do
		if portal.type == "spawn" then
			player.spawnX = portal.x
			player.spawnY = portal.y
		end
	end

	world:resetcamera()
	collision:rebuild()
	world:savestate()
	-- the editor opens play testing: the map as loaded is what it saves
	if mode == "editing" and editor and editor.startplaytest then editor:startplaytest() end

	--enable cheats, if any
	if cheats.catlife then player.lives = player.lives +  9 end
	if cheats.millionare then player.score = player.score +  "1000000" end

	player:respawn()

	console:debug("world", "initialized")
end


-- the camera position nearest x, y that puts world pixels on whole screen
-- pixels (Camera:attach draws at w/2 + scale * (x - camera.x)), so textures
-- aren't resampled between pixels as the camera moves
function world:snapcamera(x, y)
	local s = camera.scale
	return (math.floor(x * s - camera.w / 2 + 0.5) + camera.w / 2) / s,
		(math.floor(y * s - camera.h / 2 + 0.5) + camera.h / 2) / s
end


function world:draw()
	-- drawn from a whole-pixel camera position, put back after
	local cx, cy = camera.x, camera.y
	camera.x, camera.y = self:snapcamera(cx, cy)
	self:drawscene()
	camera.x, camera.y = cx, cy
end


function world:drawscene()

	-- while editing, the editor's checkerboard in place of the background
	if mode == "editing" and editing and editor.checker then
		editor:drawchecker()
	else
		self:drawparallax()
	end

	-- set camera for world
	camera:attach()

	love.graphics.setColor(1,1,1,1)

	-- each entity list, in its draw order (entities:register)
	entities:draw()

	player:draw()

	weather:draw()

	popups:draw()

	camera:detach()


	if mode == "editing" then
		editor:draw()
	end

	camera:draw()

	--draw the hud/scoreboard
	if mode =="game" then

		world:drawhud()

		if world.splash.opacity > 0 then
			world:drawsplash()
		end
	end


	if world.complete then
		world:drawscoreboard()
	end

	if paused then
		world:drawpause()
	end


end


function world:timer(dt)
	if not world.complete then
		--update the world time
		world.time = world.time + 1 *dt
	end
end


function world:formattime(n)
	return
		string.format("%02d",n / 60 % 60) .. ":" ..
		string.format("%02d",n % 60)
end


function world:reset()
	--clear all entities from the world
	--reinitialise default tables

	world.entities = entities:newlists()
	if particles then particles:clearslide() end
end


function world:totalents()
	--return the total number of entities
	local c = 0
	for _,t in pairs(world.entities) do
		for _,e in pairs(t) do
			c = c + 1
		end
	end
	return c
end


-- the entity lists, by name
function world:entitylists()
	local lists = {}
	for list in pairs(world.entities) do lists[#lists + 1] = list end
	table.sort(lists)
	return lists
end


-- a list's name for many ("enemy": "enemies"), and where its draw
-- counts the ones drawn (world.enemies)
function world:plural(list)
	return (list:gsub("y$", "ie")) .. "s"
end


function world:totalentsdrawn()
	--returns total drawn entities visible on screen
	local c = 0
	for list in pairs(world.entities) do
		c = c + (world[world:plural(list)] or 0)
	end
	return c
end


function world:inview(entity)
	-- Build the viewport in world space.  Using the camera conversion here keeps
	-- culling correct when the camera is scaled or rotated, instead of comparing
	-- against an unrotated approximation of the viewport.
	local width, height = love.graphics.getWidth(), love.graphics.getHeight()
	local x1, y1 = camera:toWorldCoords(0, 0)
	local x2, y2 = camera:toWorldCoords(width, 0)
	local x3, y3 = camera:toWorldCoords(0, height)
	local x4, y4 = camera:toWorldCoords(width, height)
	local left = math.min(x1, x2, x3, x4)
	local right = math.max(x1, x2, x3, x4)
	local top = math.min(y1, y2, y3, y4)
	local bottom = math.max(y1, y2, y3, y4)

	local entity_left, entity_right = entity.x, entity.x + entity.w
	local entity_top, entity_bottom = entity.y, entity.y + entity.h

	-- A swinging platform also includes its pivot/chain.  Use a conservative
	-- swept box so it is not culled while moving between its endpoints.
	if entity.swing then
		local radius = entity.radius or 0
		local half_width = (entity.w or 0) / 2
		local half_height = (entity.h or 0) / 2
		entity_left = entity.xorigin - radius - half_width
		entity_right = entity.xorigin + radius + half_width
		entity_top = entity.yorigin - half_height
		entity_bottom = entity.yorigin + radius + half_height
	end

	if right > entity_left and left < entity_right
	and bottom > entity_top and top < entity_bottom then
		world.collision = world.collision + 1
		return true
	end

	return false
end


function world:update(dt)

	if not paused then
		self:followrate(dt)
		camera:update(dt)
		weather:update(dt)
		physics:world(dt)
		popups:update(dt)
		-- each entity list, in its update order (entities:register)
		entities:update(dt, true)
		player:update(dt)
		entities:update(dt, false)

		world.collision = 0

		world:scrollparallax(camera.x, camera.y, world.time)

		if mode == "game"  then
			--trigger world splash/act display
			if world.splash.opacity > 0 then
				world.splash.timer = math.max(0, world.splash.timer - dt)

				if world.splash.timer <= 0 then
					world.splash.timer = 0
					world.splash.active = false
					world.splash.opacity = world.splash.opacity -world.splash.fadespeed *dt
					world.splash.text_y = world.splash.text_y + world.splash.fadespeed *dt
					world.splash.box_y = world.splash.box_y + world.splash.fadespeed*500 *dt
				end
				return
			end

			--end of level (show scoreboard)
			if world.complete then
				world.scoreboard.opacity = math.min(1, world.scoreboard.opacity+world.scoreboard.fadespeed*dt)
				world.scoreboard.timer = math.max(0, world.scoreboard.timer - dt)
				if world.scoreboard.timer <= 0 then
					--a room entered through a doorway goes back to its map
					if world:leavedoor() then return end
					if world.nextmap == "title" then title:init() return end
					world.map = world.nextmap
					world:init("game")
				end
			elseif world.door then
				-- (the goal ends the level itself: portals:update)
				local door = world.door
				world.door = nil
				if world:enterdoor(door) then return end
			end

		end

		world:timer(dt)

	end
end


function world:resetcamera()
	-- zoom 1: one texel to a screen pixel, so the art stays sharp; a bigger
	-- window shows more of the world rather than enlarging it
	camera = Camera(camera.x,camera.y,love.graphics.getWidth(),love.graphics.getHeight(),1)
	camera:setFollowStyle('LOCKON')
	self:followrate(1 / 60)
end


-- how much of the way to its target the camera moves in 1/60 s: in game,
-- and while editing (quicker, so W A S D answer at once)
world.cameralerp = 0.065
world.cameralerpediting = 0.3

-- the camera's follow lerp for a frame of dt seconds. STALKER-X moves a
-- fixed share of the way each frame, which is quicker the higher the frame
-- rate (with vsync off, nearly at once; at 60 Hz, slow): this keeps the
-- share per second the same at any rate
function world:followrate(dt)
	local per60 = (mode == "editing" and editing) and self.cameralerpediting or self.cameralerp
	camera:setFollowLerp(1 - (1 - per60) ^ (dt * 60))
end

-- a checkpoint: the score, gems and every entity as they are now, for
-- world.loadstate to put back on a death (copies, so the state stays as
-- saved however often it's loaded)
function world.savestate()
	world.score = player.score
	world.gems = player.gems
	world.state = table.deepcopy(world.entities)
end


function world.loadstate()
	player.score = world.score
	player.gems = world.gems
	world.entities = table.deepcopy(world.state)
	collision:rebuild()
end


-- move entity i of list t to the start (drawn first, behind the rest)
function world:sendtoback(t,i)
	local item = table.remove(t,i)
	table.insert(t,1,item)

	console:debug("editor", "%s#%d sent to back", item.group, i)
end


-- move entity i of list t to the end (drawn last, in front of the rest)
function world:sendtofront(t,i)
	local item = table.remove(t,i)
	table.insert(t,item)

	console:debug("editor", "%s#%d sent to front", item.group, i)
end
