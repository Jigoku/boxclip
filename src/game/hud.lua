-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

-- the world's screens over the game: act splash, HUD, pause, scoreboard
-- and the debug overlay (methods on world, from game/world.lua)


world.splash = {}

-- the act splash's background texture, loaded once
world.splashbg = love.graphics.newImage("data/images/platforms/0001.png")
world.splashbg:setWrap("repeat", "repeat")

function world:initsplash()
	--loading/act overlay
	local quad = world.splash.quad
	world.splash = {}
	world.splash.bg = world.splashbg
	-- made once (in drawsplash); its size follows the window's
	world.splash.quad = quad
	world.splash.active = true
	world.splash.opacity = 1
	world.splash.timer = 3
	world.splash.fadespeed = 1
	world.splash.box_h = 100
	world.splash.box_y = -world.splash.box_h/2
	world.splash.text_y = -world.splash.box_h/2
	transitions:fadein()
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

	local h = love.graphics.getHeight()
	local rows = {
		{ "SCORE", player.score },
		{ "TIME", world:formattime(world.time) },
		{ "GEMS", player.gems },
	}
	-- a shadow a pixel down and right, then the text
	for _, pass in ipairs({ { 1, 0, 0, 0, 0.6 }, { 0, 1, 1, 1, 0.6 } }) do
		local o = pass[1]
		love.graphics.setColor(pass[2], pass[3], pass[4], pass[5])
		for i, row in ipairs(rows) do
			local y = 20 * i + o
			love.graphics.printf(row[1], 20 + o, y, 300, "left", 0, 1, 1)
			love.graphics.printf(row[2], 20 + o, y, 150, "right", 0, 1, 1)
		end
		love.graphics.printf("x"..player.lives, 20 + o, h - 40 + o, 50, "right", 0, 1, 1)
	end

	love.graphics.draw(pickups.textures[pickups.slot("life")],20,h-40,0,0.5,0.5)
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


			-- each entity list: how many, and how many drawn (if it counts
			-- them, in world.<list>s), in two lines
			local parts = {}
			for _, list in ipairs(world:entitylists()) do
				local plural = world:plural(list)
				local drawn = world[plural]
				parts[#parts + 1] = plural .. ": " .. #world.entities[list] .. (drawn and "(" .. drawn .. ")" or "")
			end
			parts[#parts + 1] = "total: " .. world:totalents() .. "(" .. world:totalentsdrawn() .. ")"
			parts[#parts + 1] = "ccpf: " .. world.collision
			local half = math.ceil(#parts / 2)
			local text = ""
			for i, part in ipairs(parts) do
				text = text .. (i == 1 and "" or i == half + 1 and "\n" or " | ") .. part
			end
			love.graphics.setColor(1,0.4,1,1)
			love.graphics.print(text, 20, love.graphics.getHeight()-50)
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
