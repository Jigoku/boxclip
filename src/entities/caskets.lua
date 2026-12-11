-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

--[[
	caskets: small chests, solid only from above (physics:crates), so
	they can be walked past, that fall and don't break: landing on one in game opens its lid, and it throws out its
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
caskets.settle = 14       -- how quickly it turns to the slope under it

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
	mmap = {1, 0.6, 0.1, 1},     -- treasure: amber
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
	-- a paste starts level, and forgets the slope the original rested on
	-- (or it would turn back to it, landing on flat ground); it tilts again
	-- to whatever it lands on. Its own solid box
	paste = function(e) e.angle, e.ground, e.slope, e.carrier, e.box = 0, nil, nil, nil, {} end,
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
		xvel = 0, yvel = 0,  -- they fall (straight down), and land on what is solid
		angle = 0,     -- radians, clockwise: the slope it rests on
		time = 0,      -- seconds since it opened
		thrown = 0,    -- gems thrown so far
		box = {},      -- what is solid: all of it closed, the box open
	}
	table.insert(world.entities.casket, e)
	collision:newShape(e, "casket")
	return e
end


-- what is solid of casket e: its whole, or once open only the box (the
-- lid's place left empty), turned with it about its bottom middle; as
-- an upright box around that, the same table each time (on the level,
-- just the box)
function caskets:solid(e)
	local b, up = e.box, e.h - (e.opened and self.lid or 0)
	local c, s = math.cos(e.angle), math.sin(e.angle)
	local px, py = e.x + e.w / 2, e.y + e.h
	local hx, hy = c * e.w / 2, s * e.w / 2
	local mx, my = px + s * up, py - c * up
	local x1 = math.min(px - hx, px + hx, mx - hx, mx + hx)
	local x2 = math.max(px - hx, px + hx, mx - hx, mx + hx)
	local y1 = math.min(py - hy, py + hy, my - hy, my + hy)
	local y2 = math.max(py - hy, py + hy, my - hy, my + hy)
	b.x, b.y, b.w, b.h = x1, y1, x2 - x1, y2 - y1
	return b
end


-- the y of casket e's solid top (the lid, or once open the box's top)
-- along its tilt, at x or, past its ends, at the end nearer x; and the
-- x of its ends. physics:crates stands things on it
function caskets:top(e, x)
	local up = e.h - (e.opened and self.lid or 0)
	local c, s = math.cos(e.angle), math.sin(e.angle)
	local mx, my = e.x + e.w / 2 + s * up, e.y + e.h - c * up
	local x1, x2 = mx - c * e.w / 2, mx + c * e.w / 2
	x = math.max(x1, math.min(x2, x))
	return my + (x - mx) * s / c, x1, x2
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
	local gem = pickups:add(0, 0, "gem", true)
	if not gem then return end
	-- its mouth, turned with it about its bottom middle
	local up = e.h - self.lid
	local mx = e.x + e.w / 2 + math.sin(e.angle) * up
	local my = e.y + e.h - math.cos(e.angle) * up
	gem.x, gem.y = mx - gem.w / 2, my - gem.h
	-- within the cone either side of its own up
	local a = e.angle + math.rad((love.math.random() * 2 - 1) * self.cone)
	local speed = self.speed[1] + love.math.random() * (self.speed[2] - self.speed[1])
	-- yvel is upwards
	gem.xvel, gem.yvel = math.sin(a) * speed, math.cos(a) * speed
	gem.thrown, gem.wait = true, self.wait
	if world:inview(e) then sound:play(sound.effects["blip"]) end
end


function caskets:update(dt)
	for _, e in ipairs(world.entities.casket) do
		-- falls as coins and pickups do, straight down
		physics:applyGravity(e, dt)
		physics:carry(e)
		e.newX = e.x
		e.carried = false
		physics:traps(e, dt)
		physics:platforms(e, dt)
		physics:crates(e, dt)
		physics:update(e)
		-- resting, it turns to lie along a slope (physics:shaped gives the
		-- floor edge under it), or level on anything flat; in the air it
		-- keeps its angle
		if e.carried then
			local target, edge = 0, e.ground and e.ground.points and e.slope
			if edge and edge.bx ~= edge.ax then
				target = math.atan((edge.by - edge.ay) / (edge.bx - edge.ax))
			end
			e.angle = e.angle + (target - e.angle) * math.min(1, self.settle * dt)
		end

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
			if editing or game.debug then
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
	-- turned about its bottom middle, which rests on the floor
	love.graphics.push()
	love.graphics.translate(e.x + e.w / 2, e.y + e.h)
	love.graphics.rotate(e.angle)
	local x, y = -e.w / 2, -e.h
	if not e.opened then
		love.graphics.draw(images.whole, x, y)
	else
		local hinge = y + self.lid
		local t = math.min(1, e.time / self.opentime)
		local sy = math.cos(t * math.pi * 0.85)
		love.graphics.draw(images.base, x, hinge)
		if sy > 0 then
			love.graphics.draw(images.lid, x, hinge, 0, 1, sy, 0, self.lid)
		end
		love.graphics.draw(images.mouth, x, hinge - 1)
		if sy < 0 then
			-- flipped: its bottom edge up, from the hinge
			love.graphics.draw(images.inside, x, hinge - 1, 0, 1, sy, 0, 0)
		end
	end
	love.graphics.pop()
end
