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

world = {}
world.splash = {}

world.state = {} --world.entities on checkpoint

-- maps left through a doorway, latest last: each as it was left, to go
-- back to (see world:enterdoor); emptied by the title screen
world.stack = {}
-- the doorway the player went into this update, if any
world.door = nil


--[[
	parallaxed background scenes, front layer first, by name; a map picks
	one with world.background ("none" for just the sky). Each layer is
	tinted by tint(r, g, b) of the accent colour, or a fixed colour; drift
	scrolls the back layer with time
--]]
world.parallax = {}
world.parallax.enabled = true
world.parallax.layers = {}
world.parallax.quads = {}
world.parallax.tints = {}
world.backgrounds = {
	{
		name = "mountains",
		path = "data/images/backgrounds/mountains/",
		tints = {
			function(r, g, b) return r, g, b end,     -- trees
			function(r, g, b) return r, g, b end,
			function(r, g, b) return r / 2, g / 2, b / 2 end,
			{ 0.6, 0.6, 0.66 },                        -- mountain
			{ 1, 1, 0.8 },                             -- mist
		},
		drift = true,
	},
	{
		name = "desert",
		path = "data/images/backgrounds/desert/",
		-- already coloured, so the accent only lightly shades the front
		tints = {
			function(r, g, b) return 0.5 + r / 2, 0.5 + g / 2, 0.5 + b / 2 end,
			function(r, g, b) return 0.7 + r * 0.3, 0.7 + g * 0.3, 0.7 + b * 0.3 end,
		},
	},
	{ name = "none" },
}
world.backgroundcache = {}

-- the colour a fixed tint fades to under a dark sky
world.nighttint = { 0.26, 0.3, 0.44 }


-- how light the sky is: 1 for a day sky, falling to 0 as it darkens
-- (by its brightness to the eye)
function world:daylight()
	local light = 0.299 * sky_r + 0.587 * sky_g + 0.114 * sky_b
	return math.max(0, math.min(1, (light - 0.05) / 0.4))
end


--[[
	stars, in a sky dark enough for them: they fade in as the daylight
	drops below world.starsfrom, and are all out by world.starsfull. A
	fixed field over the screen, denser towards the top, twinkling, and
	drifting a little with the camera; the background's layers cover them
--]]
world.starsfrom = 0.35
world.starsfull = 0.1
world.stars = {}
for i = 1, 170 do
	local bright = love.math.random()
	world.stars[i] = {
		u = love.math.random(),
		v = love.math.random() ^ 1.6,
		size = 0.6 + bright * bright * 1.6,
		light = 0.45 + bright * 0.55,
		-- a few of the brightest have a cross of light
		cross = bright > 0.93,
		rate = 0.5 + love.math.random() * 2.5,
		phase = love.math.random() * math.pi * 2,
		warm = love.math.random() < 0.2,
	}
end


-- how much the stars show: 0 by day, 1 on a dark night
function world:starlight()
	-- (none indoors or underground, however dark: see themes/default.lua)
	if nostars then return 0 end
	local t = (self.starsfrom - self:daylight()) / (self.starsfrom - self.starsfull)
	return math.max(0, math.min(1, t))
end


function world:drawstars()
	local alpha = self:starlight()
	if alpha <= 0 then return end
	local sw, sh = love.graphics.getDimensions()
	local time = love.timer.getTime()
	-- far away: they drift a little as the camera moves
	local du, dv = camera.x * 0.004 / sw, camera.y * 0.002 / sh
	love.graphics.push("all")
	for _, star in ipairs(self.stars) do
		local x, y = ((star.u - du) % 1) * sw, ((star.v - dv) % 1) * sh
		local twinkle = 0.7 + 0.3 * math.sin(time * star.rate + star.phase)
		local a = star.light * twinkle * alpha
		if star.warm then
			love.graphics.setColor(1, 0.92, 0.78, a)
		else
			love.graphics.setColor(0.86, 0.92, 1, a)
		end
		love.graphics.circle("fill", x, y, star.size, 8)
		if star.cross then
			local r = star.size * 4 * twinkle
			love.graphics.setColor(0.86, 0.92, 1, a * 0.5)
			love.graphics.setLineWidth(1)
			love.graphics.line(x - r, y, x + r, y)
			love.graphics.line(x, y - r, x, y + r)
		end
	end
	love.graphics.pop()
end


function world:getbackground(name)
	for _, bg in ipairs(self.backgrounds) do
		if bg.name == name then return bg end
	end
end


-- show background name ("mountains", "desert" or "none"); layers load the
-- first time a background is used
function world:setbackground(name)
	local bg = self:getbackground(name)
	if not bg then
		console:warn("world", "no background %s", tostring(name))
		bg = self.backgrounds[1]
	end
	self.background = bg.name

	if bg.path and not self.backgroundcache[bg.name] then
		local layers = textures:load(bg.path)
		for _, img in ipairs(layers) do img:setWrap("repeat", "clamp") end
		self.backgroundcache[bg.name] = layers
	end
	self.parallax.layers = self.backgroundcache[bg.name] or {}
	self.parallax.drift = bg.drift
	self.parallax.tints = bg.tints or {}
	self.parallax.quads = {}
	for i, img in ipairs(self.parallax.layers) do
		self.parallax.quads[i] = love.graphics.newQuad(0, 0, love.graphics.getWidth(), img:getHeight(), img:getDimensions())
	end
end


--[[
	the theme colours a map can set, each a set of globals: name_r, name_g,
	name_b. A theme sets them; a map can override any after its theme with
	world:setcolour (kept in world.colours, and saved by mapio)
--]]
world.colourslots = {
	{ key = "sky", name = "Sky" },
	{ key = "accent", name = "Background" },
	{ key = "platform", name = "Platform" },
	{ key = "platform_top", name = "Platform top" },
	{ key = "platform_behind", name = "Platform behind" },
	{ key = "platform_move", name = "Moving platform" },
	{ key = "crate", name = "Crate" },
}
world.colours = {}


function world:getcolour(key)
	return _G[key .. "_r"], _G[key .. "_g"], _G[key .. "_b"]
end


-- override colour slot key with hex ("#rrggbb") for this map; hex nil
-- drops the override and goes back to the theme's colour
function world:setcolour(key, hex)
	if hex == nil then
		self.colours[key] = nil
		self:settheme(self.theme)
		return true
	end
	local r, g, b = ui.fromhex(hex)
	if not r then
		console:warn("world", "not a colour for %s: %s", tostring(key), tostring(hex))
		return false
	end
	self.colours[key] = ui.tohex(r, g, b)
	_G[key .. "_r"], _G[key .. "_g"], _G[key .. "_b"] = r, g, b
	return true
end


function world:initsplash()
	--loading/act overlay
	world.splash = {}
	world.splash.bg = love.graphics.newImage("data/images/platforms/0001.png")
	world.splash.bg:setWrap("repeat", "repeat")
	world.splash.active = true
	world.splash.opacity = 1
	world.splash.timer = 3
	world.splash.fadespeed = 1
	world.splash.box_h = 100
	world.splash.box_y = -world.splash.box_h/2
	world.splash.text_y = -world.splash.box_h/2
	transitions:fadein()
end


function world:endoflevel()
	world.complete = true
	world.scoreboard = {}
	world.scoreboard.timer = 12
	world.scoreboard.title = world.maptitle
	world.scoreboard.status = "GOAL REACHED"
	world.scoreboard.w = 500
	world.scoreboard.opacity = 0
	world.scoreboard.fadespeed = 1
	--world.scoreboard.wait = 3
end


function world:settheme(theme)
	--theme palettes for different level style
	--intialize default fallbacks
	love.filesystem.load( "themes/default.lua" )( )

	--set the desired theme name
	world.theme = theme or "default"

	--load the theme file
	if love.filesystem.load( "themes/".. theme ..".lua" )( ) then
		console:warn("world", "failed to set theme %s", theme)
	else
		console:debug("world", "set theme %s", theme)
	end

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
	--console = false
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

	--enable cheats, if any
	if cheats.catlife then player.lives = player.lives +  9 end
	if cheats.millionare then player.score = player.score +  "1000000" end

	player:respawn()

	console:debug("world", "initialized")
end



-- Update parallax viewport offsets in texture pixels, as seen from world x, y
-- (the camera's), the back layer drifting with time t if the background
-- does. Camera coordinates are world units; zooming changes the visible world
-- area, but should not change the screen-space background scale.
function world:scrollparallax(x, y, t)
	if not world.parallax.enabled then return end
	for i, img in ripairs(world.parallax.layers) do
		local depth = i / 2
		local scroll_x = x / 5 / depth
		local scroll_y = y / 5 / (i * 2) + img:getHeight() / 4
		if i == #world.parallax.layers and world.parallax.drift then
			scroll_x = scroll_x + t * 20
		end

		world.parallax.quads[i]:setViewport(
			scroll_x,
			scroll_y,
			love.graphics.getWidth(),
			love.graphics.getHeight()
		)
	end
end


function world:drawparallax()

	if not world.parallax.enabled then
		love.graphics.setBackgroundColor(sky_r, sky_g, sky_b)
		world:drawstars()
		return false
	end

	-- sky colour, and stars in a dark one
	love.graphics.setBackgroundColor(sky_r, sky_g, sky_b)
	world:drawstars()

	-- a fixed tint (mountains, clouds) dims and turns blue as the sky
	-- darkens; the rest follow the accent colour
	local day = world:daylight()
	local night = world.nighttint
	for i, img in ripairs(world.parallax.layers) do
		local tint = world.parallax.tints[i] or { 1, 1, 1 }
		if type(tint) == "function" then
			love.graphics.setColor(tint(accent_r, accent_g, accent_b))
		else
			love.graphics.setColor(
				tint[1] * (night[1] + (1 - night[1]) * day),
				tint[2] * (night[2] + (1 - night[2]) * day),
				tint[3] * (night[3] + (1 - night[3]) * day)
			)
		end
		-- The background is drawn outside the camera transform.  Its quad remains
		-- screen-sized, while the viewport offset is updated from camera movement.
		love.graphics.draw(
			img,
			world.parallax.quads[i],
			0, 0
		)
	end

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

	--[[ draw deadzone here
		unimplemented
	--]]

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


function world:drawsplash()
	if debug then return end
	-- textured background
		love.graphics.setColor(0.2,0.2,0.2,world.splash.opacity)
		-- made once; its size follows the window's
		if not self.splash.quad then
			self.splash.quad = love.graphics.newQuad(0, 0, 1, 1, self.splash.bg:getDimensions())
		end
		self.splash.quad:setViewport(0, 0, love.graphics.getWidth(), love.graphics.getHeight())
		love.graphics.draw(self.splash.bg, self.splash.quad, 0, 0)

		--box
		love.graphics.setColor(platform_r/2,platform_g/2,platform_b/2,world.splash.opacity)
		love.graphics.rectangle("fill", 0,world.splash.box_y+love.graphics.getHeight()/2,love.graphics.getWidth(), world.splash.box_h )

		--text
		love.graphics.setFont(fonts.huge)
		love.graphics.setColor(1,1,1,world.splash.opacity)
		love.graphics.print(world.maptitle, love.graphics.getWidth()-fonts.huge:getWidth(world.maptitle)-100, world.splash.text_y+love.graphics.getHeight()/2+world.splash.box_h/2)

		--the map's description, below the box
		if world.mapdescription and world.mapdescription ~= "" then
			local w = math.min(640, love.graphics.getWidth() - 200)
			love.graphics.setFont(fonts.menu)
			love.graphics.setColor(1,1,1,world.splash.opacity*0.85)
			love.graphics.printf(world.mapdescription, love.graphics.getWidth()-100-w, world.splash.box_y+love.graphics.getHeight()/2+world.splash.box_h+16, w, "right")
		end
		love.graphics.setFont(fonts.default)
end


-- pause overlay: the map's name and the keys that resume or quit
function world:drawpause()
	local w, h = 380, 176
	local x = math.floor((love.graphics.getWidth() - w) / 2)
	local y = math.floor((love.graphics.getHeight() - h) / 2.5)
	ui.backdrop()
	ui.panel(x, y, w, h, { solid = true })
	ui.header(x, y, world.maptitle, "Paused", "The game is on hold")
	ui.chips({
		{ keys = binds.pause:upper(), action = "Resume" },
		{ keys = "Esc", action = "Title screen" },
	}, x + 28, y + h - 48, w - 56)
end


-- end of level panel, faded in by world.scoreboard.opacity
function world:drawscoreboard()
	if debug then return end
	local sb, f = world.scoreboard, ui.theme.fonts
	local rows = {
		{ "Score", player.score },
		{ "Time", world:formattime(world.time) },
		{ "Gems", player.gems },
	}
	local w = math.max(sb.w, f.title:getWidth(sb.title) + 60)
	local _, rowsh = ui.keyvaluesize(rows, 0, f.subtitle)
	local h = 140 + rowsh + 36
	local x = math.floor((love.graphics.getWidth() - w) / 2)
	local y = math.floor((love.graphics.getHeight() - h) / 2)

	ui.panel(x, y, w, h, { solid = true, alpha = sb.opacity })
	ui.alpha = sb.opacity
	local next = #world.stack > 0 and "Going back in " or "Next map in "
	ui.header(x, y, "Goal reached", sb.title, next .. math.ceil(sb.timer) .. "s")
	ui.alpha = 1
	ui.well(x + 18, y + 126, w - 36, rowsh + 28, sb.opacity)
	ui.keyvalue(rows, x + 32, y + 140, w - 64, f.subtitle, sb.opacity)
end


function world:drawhud()
	if debug then world:debug() return end
	love.graphics.setFont(fonts.hud)

	love.graphics.setColor(0,0,0,0.6)

	love.graphics.printf("SCORE", 21,21,300,"left",0,1,1)
	love.graphics.printf("TIME", 21,41,300,"left",0,1,1)
	love.graphics.printf("GEMS", 21,61,300,"left",0,1,1)
	love.graphics.printf(player.score, 21,21,150,"right",0,1,1)
	love.graphics.printf(world:formattime(world.time), 21,41,150,"right",0,1,1)
	love.graphics.printf(player.gems, 21,61,150,"right",0,1,1)

	love.graphics.printf("x"..player.lives, 21,love.graphics.getHeight()-40+1,50,"right",0,1,1)


	love.graphics.setColor(1,1,1,0.6)
	love.graphics.printf("SCORE", 20,20,300,"left",0,1,1)
	love.graphics.printf("TIME", 20,40,300,"left",0,1,1)
	love.graphics.printf("GEMS", 20,60,300,"left",0,1,1)
	love.graphics.printf(player.score, 20,20,150,"right",0,1,1)
	love.graphics.printf(world:formattime(world.time), 20,40,150,"right",0,1,1)
	love.graphics.printf(player.gems, 20,60,150,"right",0,1,1)

	love.graphics.printf("x"..player.lives, 20,love.graphics.getHeight()-40,50,"right",0,1,1)
	love.graphics.setFont(fonts.hud)

	love.graphics.draw(pickups.textures[2],20,love.graphics.getHeight()-40,0,0.5,0.5)
end

function world:debug()
	if debug then
			-- this could be moved elsewhere on screen, as it's debug info (not console info)
		if not (mode == "title") then

			love.graphics.setColor(0,0,0,0.8)
			love.graphics.rectangle("fill",  20, love.graphics.getHeight()-100, 900, 90,5,5)

			--score etc
			if mode == "game" then
				love.graphics.setColor(1,1,1,1)
				love.graphics.print(
					"[lives: " .. player.lives .. "]"..
					"[score: " .. player.score .. "]"..
					"[time: " .. world:formattime(world.time) .. "]"..
					"[alive: "..(player.alive and 1 or 0).."]",
					20, love.graphics.getHeight()-100
				)
			end

			love.graphics.setColor(1,1,1,1)
			love.graphics.print(
				"X: " .. math.round(player.x) ..
				" | Y: " .. math.round(player.y) ..
				" | dir: " .. player.dir ..
				" | xvel: " .. math.round(player.xvel) ..
				" | yvel: " .. math.round(player.yvel) ..
				" | jumping: " .. (player.jumping and 1 or 0) ..
				" | sliding: " .. (player.sliding and 1 or 0) ..
				" | camera.scale: " .. camera.scale,
				20, love.graphics.getHeight()-75
			)


			love.graphics.setColor(1,0.4,1,1)
			love.graphics.print(
				"pickups: " .. #world.entities.pickup .. "(".. world.pickups .. ")" ..
				" | coins: " .. #world.entities.coin .. "(".. world.coins .. ")" ..
				" | enemies: " .. #world.entities.enemy .. "(".. world.enemies .. ")" ..
				" | platforms: " .. #world.entities.platform .. "(".. world.platforms .. ")" ..
				" | props: " .. #world.entities.prop .. "("..world.props .. ")" ..
				" | springs: " .. #world.entities.spring .. "("..world.springs .. ")" ..
				" | portals: " .. #world.entities.portal .. "("..world.portals .. ")" ..
				" | crates: " .. #world.entities.crate .. "("..world.crates .. ")" .. "\n"..
				"checkpoints: " .. #world.entities.checkpoint .. "("..world.checkpoints .. ")" ..
				" | decals: " .. #world.entities.decal .. "("..world.decals .. ")" ..
				" | bumpers: " .. #world.entities.bumper .. "("..world.bumpers .. ")" ..
				" | traps: " .. #world.entities.trap .. "(" .. world.traps .. ")" ..
				" | tips: " .. #world.entities.tip .. "(" .. world.tips .. ")" ..
				" | total: " .. world:totalents() .. "(" .. world:totalentsdrawn() .. ")" ..
				" | ccpf: " .. world.collision,
				20, love.graphics.getHeight()-50
			)
		end

	end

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


function world:totalentsdrawn()
	--returns total drawn entities visible on screen
	return world.pickups+world.coins+world.enemies+world.platforms+world.crates+
		world.checkpoints+world.portals+world.props+world.springs+world.decals+world.traps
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
				local door = world.door
				world.door = nil
				if world:enterdoor(door) then return end
			else
				--check for activated "goal" entity
				for _,p in ipairs(world.entities.portal) do
					if p.type == "goal" and p.activated then
						world:endoflevel()
					end
				end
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

function world:resize(w, h)
	for i, img in ripairs(world.parallax.layers) do
		world.parallax.quads[i]:setViewport(0, 0, w, img:getHeight())
	end
end


-- the map settings a map file sets (see mapio:savemap)
world.mapsettings = { "gravity", "mapmusic", "mapambient", "maptitle", "mapdescription", "nextmap", "deadzone", "theme", "colours", "background", "weather" }


-- go through a doorway: to its target map, or back to a map already
-- left through a doorway. The map being left is kept as it is, to come
-- back to. Score, gems, lives and time carry over. False if it leads
-- nowhere.
function world:enterdoor(door)
	local target = door.target
	if target == portals.back then
		if #self.stack == 0 then
			console:warn("world", "doorway leads back, but no map was left to go back to")
			return false
		end
		return self:leavedoor()
	end

	-- a map already left: go back to it, as it was
	for i = #self.stack, 1, -1 do
		if self.stack[i].map == target then
			return self:leavedoor(i)
		end
	end

	if not target or not love.filesystem.getInfo("maps/" .. target) then
		console:warn("world", "doorway leads to a missing map: %s", tostring(target))
		return false
	end

	local left = {
		map = self.map,
		entities = self.entities,
		state = self.state,
		time = self.time,
		spawnX = player.spawnX,
		spawnY = player.spawnY,
		--where the player stands when back: in front of the doorway
		x = door.x + door.w/2 - player.w/2,
		y = door.y + door.h - player.h,
		settings = {},
	}
	for _, k in ipairs(self.mapsettings) do left.settings[k] = self[k] end

	local score, gems, lives = player.score, player.gems, player.lives
	table.insert(self.stack, left)
	console:info("world", "doorway %s -> %s", self.map, target)

	self.map = target
	self:init("game")
	if mode ~= "game" then
		--the map failed to load, and the title is showing
		return true
	end

	--no act splash for a room: just fade in
	self.splash.active = false
	self.splash.opacity = 0
	player.score, player.gems, player.lives = score, gems, lives
	self.time = left.time
	self:savestate()
	sound:play(sound.effects["creek"])
	return true
end


-- go back to the map last left through a doorway (or to stack entry i,
-- dropping the ones above it), as it was left. False if there is none.
function world:leavedoor(i)
	i = i or #self.stack
	local left = self.stack[i]
	if not left then return false end
	for n = #self.stack, i, -1 do table.remove(self.stack, n) end

	console:info("world", "doorway %s -> %s", self.map, left.map)

	mode = "game"
	paused = false
	self.complete = false
	self.door = nil
	self.splash.active = false
	self.splash.opacity = 0

	self.map = left.map
	for _, k in ipairs(self.mapsettings) do self[k] = left.settings[k] end
	self:settheme(self.theme)
	self:setbackground(self.background)
	self.entities = left.entities
	self.state = left.state
	collision:rebuild()

	--what was collected away counts as kept, as at a checkpoint
	self.score = player.score
	self.gems = player.gems

	--respawn in front of the doorway, keeping the map's checkpoint
	player.spawnX, player.spawnY = left.x, left.y
	player:respawn()
	player.spawnX, player.spawnY = left.spawnX, left.spawnY

	transitions:fadein()
	sound:play(sound.effects["creek"])
	return true
end


function world.savestate()
	world.score = player.score
	world.gems = player.gems
	world.state = table.copy(world.entities)
end


function world.loadstate()
	player.score = world.score
	player.gems = world.gems
	world.entities = table.copy(world.state)
	collision:rebuild()
end


function world:sendtoback(t,i)
	local item = t[i]
	table.remove(t,i)
	table.insert(t,1,item)

	console:debug("editor", "%s#%d sent to back", t[i].group, i)
end


function world:sendtofront(t,i)
	local item = t[i]
	table.remove(t,i)
	table.insert(t,#t,item)

	console:debug("editor", "%s#%d sent to front", t[i].group, i)
end
