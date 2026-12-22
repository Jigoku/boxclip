-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

-- the world's sky and background: parallax scenes, daylight, stars and
-- the map's colours (methods on world, from game/world.lua)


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
	-- (none indoors or underground, however dark: see data/themes.lua)
	if self.nostars then return 0 end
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
	a map's colours, each a set of globals (name_r, name_g, name_b) that the
	drawing code uses. world.colours has them all as "#rrggbb", as maps save
	them: world:settheme starts them from a theme (world.themes),
	world:setcolour changes one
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
world.themes = love.filesystem.load("data/themes.lua")()


-- the name of the theme the map's colours are, or nil if they're its own
function world:themename()
	for name, theme in pairs(self.themes) do
		local same = true
		for _, slot in ipairs(self.colourslots) do
			if self.colours[slot.key] ~= theme[slot.key] then same = false end
		end
		if same then return name end
	end
	return nil
end


-- set the colour globals from world.colours
function world:applycolours()
	for _, slot in ipairs(self.colourslots) do
		local key = slot.key
		_G[key .. "_r"], _G[key .. "_g"], _G[key .. "_b"] = ui.fromhex(self.colours[key])
	end
end


function world:getcolour(key)
	return _G[key .. "_r"], _G[key .. "_g"], _G[key .. "_b"]
end


-- set the map's colour slot key to hex ("#rrggbb")
function world:setcolour(key, hex)
	local r, g, b = ui.fromhex(hex)
	if not r then
		console:warn("world", "not a colour for %s: %s", tostring(key), tostring(hex))
		return false
	end
	self.colours[key] = ui.tohex(r, g, b)
	_G[key .. "_r"], _G[key .. "_g"], _G[key .. "_b"] = r, g, b
	return true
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


function world:resize(w, h)
	for i, img in ripairs(world.parallax.layers) do
		world.parallax.quads[i]:setViewport(0, 0, w, img:getHeight())
	end
end
