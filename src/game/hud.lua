-- SPDX-License-Identifier: Zlib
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
	if game.debug then return end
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
	if game.debug then return end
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
	if game.debug then world:drawdebug() return end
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

	-- eg; a boss's health bar
	enemies:drawhud()
end

--[[
	the /showdebug overlay, bottom left: the player, then each entity list
	(how many, and how many drawn if it counts them, in world.<list>s), in
	a panel like the fps box (the editor's material, the rows in a well),
	labels dim and values in the accent hue
--]]
function world:drawdebug()
	if not game.debug then return end
	local c, font = ui.theme.colors, ui.theme.fonts.mono
	local yesno = function(v) return v and "yes" or "no" end

	-- each line: a list of label, value pairs
	local lines = {
		{ { "lives", player.lives }, { "score", player.score },
		  { "time", world:formattime(world.time) }, { "alive", yesno(player.alive) } },
		{ { "x", math.round(player.x) }, { "y", math.round(player.y) }, { "dir", player.dir },
		  { "xvel", math.round(player.xvel) }, { "yvel", math.round(player.yvel) },
		  { "jumping", yesno(player.jumping) }, { "sliding", yesno(player.sliding) },
		  { "zoom", camera.scale } },
	}
	local parts = {}
	for _, list in ipairs(world:entitylists()) do
		local plural = world:plural(list)
		local drawn = world[plural]
		parts[#parts + 1] = { plural, #world.entities[list] .. (drawn and "/" .. drawn or "") }
	end
	parts[#parts + 1] = { "total", world:totalents() .. "/" .. world:totalentsdrawn() }
	parts[#parts + 1] = { "ccpf", world.collision }
	local pad, margin = 14, 12
	local gap = "   "

	-- the entity counts on as many lines as fit the window's width
	local maxw = love.graphics.getWidth() - (margin + pad) * 2
	local line, linew = {}, 0
	for _, pair in ipairs(parts) do
		local pw = font:getWidth(pair[1] .. " " .. pair[2])
		if #line > 0 and linew + font:getWidth(gap) + pw > maxw then
			lines[#lines + 1], line, linew = line, {}, 0
		end
		linew = linew + (#line > 0 and font:getWidth(gap) or 0) + pw
		line[#line + 1] = pair
	end
	lines[#lines + 1] = line

	-- as coloured text, and the widest line
	local texts, w = {}, 0
	for i, l in ipairs(lines) do
		local text, plain = {}, ""
		for n, pair in ipairs(l) do
			local label = (n > 1 and gap or "") .. pair[1] .. " "
			local value = tostring(pair[2])
			text[#text + 1], text[#text + 2] = c.textdim, label
			text[#text + 1], text[#text + 2] = c.value, value
			plain = plain .. label .. value
		end
		texts[i] = text
		w = math.max(w, font:getWidth(plain))
	end

	local lh = font:getHeight() + 3
	local bw, bh = w + pad * 2, #texts * lh + pad * 2
	local x, y = margin, love.graphics.getHeight() - bh - margin
	local material = ui.theme.material
	ui.theme.material = ui.theme.materials.editor
	ui.panel(x, y, bw, bh, { compact = true, solid = true })
	ui.well(x + 6, y + 6, bw - 12, bh - 12)
	ui.theme.material = material
	love.graphics.setFont(font)
	ui.color({ 1, 1, 1, 1 })
	for i, text in ipairs(texts) do
		love.graphics.print(text, x + pad, y + pad + 1 + (i - 1) * lh)
	end
end
