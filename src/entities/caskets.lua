-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

--[[
	caskets: small chests, solid like crates (physics:crates), that don't
	break: landing on one in game opens its lid, and it throws out its
	gems one at a time, each within a cone either side of straight up.
	Open, it stays solid and empty until the map is loaded again. Three
	styles (tools/gencasket.py), chosen with the texture wheel
--]]

caskets = {}

caskets.path = "data/images/caskets/"
caskets.styles = { "chest", "jewel", "strongbox" }
caskets.lid = 16          -- the lid's height, from the top of the casket
caskets.gems = 5          -- gems thrown out of each
caskets.opentime = 0.2    -- seconds for the lid to swing open
caskets.gap = 0.12        -- seconds between gems
caskets.cone = 45         -- degrees either side of straight up
caskets.speed = { 520, 760 }  -- a gem's speed out of it, at random between
caskets.wait = 0.35       -- seconds before a thrown gem can be collected
caskets.score = 50
caskets.style = 1         -- the style new caskets take: the last chosen

caskets.images = {}
for i, name in ipairs(caskets.styles) do
	caskets.images[i] = {}
	for _, part in ipairs({ "whole", "base", "lid", "inside", "mouth" }) do
		local file = part == "whole" and name or name .. "_" .. part
		caskets.images[i][part] = love.graphics.newImage(caskets.path .. file .. ".png")
	end
end
-- for the editor's texture menu
caskets.wholes = {}
for i, images in ipairs(caskets.images) do caskets.wholes[i] = images.whole end


entities:register("casket", caskets, {
	draworder = 72, updateorder = 92, saveorder = 52,
	tab = "Pickups",
	mmap = {1, 0.78, 0.2, 1},
	save = function(e)
		local style = e.style ~= 1 and ","..e.style or ""
		return "caskets:add("..math.round(e.x)..","..math.round(e.y)..style..")"
	end,
	-- the wheel steps through the styles; new ones take the last chosen
	texture = function(e, dy)
		e.style = math.max(1, math.min(#caskets.styles, e.style - dy))
		caskets.style = e.style
		editor:showtexmenu(caskets.wholes, e.style)
		return true
	end,
	select = function(e) caskets.style = e.style end,
	-- a copy is shallow: its own solid box
	paste = function(e) e.box = {} end,
})
entities:palette("casket", "casket", { place = function(x, y) caskets:add(x, y, caskets.style) end })


-- a casket with its top left at x, y; style 1 to 3 (default 1)
function caskets:add(x, y, style)
	style = math.max(1, math.min(#self.styles, math.floor(tonumber(style) or 1)))
	local whole = self.images[style].whole
	local e = {
		x = x or 0,
		y = y or 0,
		w = whole:getWidth(),
		h = whole:getHeight(),
		group = "casket",
		style = style,
		opened = false,
		time = 0,      -- seconds since it opened
		thrown = 0,    -- gems thrown so far
		box = {},      -- what is solid: all of it closed, the box open
	}
	table.insert(world.entities.casket, e)
	collision:newShape(e, "casket")
	return e
end


-- what is solid of casket e: its whole, or once open only the box (the
-- lid's place left empty); the same table each time
function caskets:solid(e)
	local b, top = e.box, e.opened and self.lid or 0
	b.x, b.y, b.w, b.h = e.x, e.y + top, e.w, e.h - top
	return b
end


-- the player landed on it: open, with a hop off it; physics:crates
function caskets:open(e)
	if e.opened then return end
	e.opened, e.time, e.thrown = true, 0, 0
	popups:add(e.x + e.w / 2, e.y + e.h / 2, "+" .. self.score)
	player.score = player.score + self.score
	joystick:vibrate(0.3, 0.3, 0.15)
	sound:play(sound.effects["crate"])
	console:debug("world", "casket opened at %d,%d", e.x, e.y)
end


-- throw one gem out of casket e's mouth, upwards within the cone
function caskets:throw(e)
	local gem = pickups:add(0, 0, "gem")
	if not gem then return end
	gem.x = e.x + e.w / 2 - gem.w / 2
	gem.y = e.y + self.lid - gem.h
	local a = math.rad((love.math.random() * 2 - 1) * self.cone)
	local speed = self.speed[1] + love.math.random() * (self.speed[2] - self.speed[1])
	-- yvel is upwards
	gem.xvel, gem.yvel = math.sin(a) * speed, math.cos(a) * speed
	gem.thrown, gem.wait = true, self.wait
	if world:inview(e) then sound:play(sound.effects["blip"]) end
end


function caskets:update(dt)
	for _, e in ipairs(world.entities.casket) do
		if e.opened then
			e.time = e.time + dt
			-- a gem every gap seconds once the lid is open
			while e.thrown < self.gems and e.time >= self.opentime + e.thrown * self.gap do
				e.thrown = e.thrown + 1
				self:throw(e)
			end
		end
	end
end


function caskets:draw()
	local count = 0
	for i, e in ipairs(world.entities.casket) do
		if world:inview(e) then
			count = count + 1
			self:drawcasket(e)
			if editing or debug then
				entities:debugbox(e.x, e.y, e.w, e.h, { 1, 0.78, 0.2, 0.39 })
			end
		end
	end
	world.caskets = count
end


-- the lid turns up on its hinge (the box's top edge): seen from the
-- front, it flattens to the hinge, then its inside rises above it
function caskets:drawcasket(e)
	local images = self.images[e.style]
	love.graphics.setColor(1, 1, 1, 1)
	if not e.opened then
		love.graphics.draw(images.whole, e.x, e.y)
		return
	end
	local hinge = e.y + self.lid
	local t = math.min(1, e.time / self.opentime)
	local sy = math.cos(t * math.pi * 0.85)
	love.graphics.draw(images.base, e.x, hinge)
	if sy > 0 then
		love.graphics.draw(images.lid, e.x, hinge, 0, 1, sy, 0, self.lid)
	end
	love.graphics.draw(images.mouth, e.x, hinge - 1)
	if sy < 0 then
		-- flipped: its bottom edge up, from the hinge
		love.graphics.draw(images.inside, e.x, hinge - 1, 0, 1, sy, 0, 0)
	end
end
