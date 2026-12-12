-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

--[[
	checkpoints: touched in game, the player respawns there after a death
	(world:savestate). Three devices (tools/gencheckpoint.py), chosen with
	the texture wheel, that switch on when touched, keep moving while on,
	and play an effect when the player respawns at the one touched last:

	pad     a teleporter pad: its ring lights, a column of light rises; the
	        player fades in inside it
	beacon  a lamp post: the lamp flickers on, then its beam sweeps round
	gyro    rings round a core: they spin up on their own axes, and spin
	        fast on a respawn
--]]

checkpoints = {}

checkpoints.path = "data/images/checkpoints/"
checkpoints.styles = { "pad", "beacon", "gyro" }
checkpoints.style = 1         -- the style new checkpoints take: the last chosen
checkpoints.ontime = 0.6      -- seconds a device takes to switch on
checkpoints.respawntime = 0.9 -- seconds of a respawn's effect

-- the light's colour when on
checkpoints.colour = { 0.47, 1, 0.59 }

-- per style: where its light comes from, and its moving parts
checkpoints.parts = {
	beacon  = { lx = 25, ly = 22, beam = 150, spread = 16, turn = 2.4 },
	pad     = { lx = 52, ly = 46, x0 = 14, x1 = 90, column = 130 },
	gyro    = { lx = 38, ly = 36,
		rings = { { r = 31, tilt = 0, phase = 1.2, rate = 2.0 },
		          { r = 25, tilt = math.pi / 3, phase = 0.5, rate = -2.8 },
		          { r = 19, tilt = -math.pi / 3, phase = 2.0, rate = 3.6 } } },
}

checkpoints.images = {}
for i, name in ipairs(checkpoints.styles) do
	checkpoints.images[i] = {
		off = love.graphics.newImage(checkpoints.path .. name .. ".png"),
		on = love.graphics.newImage(checkpoints.path .. name .. "_on.png"),
	}
end
-- for the editor's texture menu
checkpoints.offs = {}
for i, images in ipairs(checkpoints.images) do checkpoints.offs[i] = images.off end

checkpoints.glow = love.graphics.newImage(checkpoints.path .. "glow.png")
-- a part of an image, for one switching on bit by bit
checkpoints.quad = love.graphics.newQuad(0, 0, 1, 1, 1, 1)
-- a shape with a colour at each corner: beams and the light column
checkpoints.mesh = love.graphics.newMesh(4, "fan", "stream")


entities:register("checkpoint", checkpoints, {
	draworder = 60, updateorder = 50, saveorder = 60,
	tab = "Markers",
	mmap = {0, 1, 1, 1},         -- progress: cyan
	-- always with its style: one without is an old map's crystal (add)
	save = function(e)
		return "checkpoints:add("..math.round(e.x)..","..math.round(e.y)..","..e.style..")"
	end,
	-- the wheel steps through the styles, keeping the bottom middle where
	-- it was; new ones take the last chosen
	texture = function(e, dy)
		checkpoints:setstyle(e, e.style - dy)
		checkpoints.style = e.style
		editor:showtexmenu(checkpoints.offs, e.style)
		return true
	end,
	select = function(e) checkpoints.style = e.style end,
	-- a pasted one starts dormant
	paste = function(e) checkpoints:reset(e) end,
})
entities:palette("checkpoint", "checkpoint", { place = function(x, y) checkpoints:add(x, y, checkpoints.style) end })


-- a checkpoint with its top left at x, y; style 1 to 3. Maps from before
-- the devices give no style: their checkpoint was a crystal, 90x100 with
-- its top left at x, y, so it becomes a pad standing where that stood
checkpoints.old = { w = 90, h = 100 }
function checkpoints:add(x, y, style)
	local old = style == nil
	style = math.max(1, math.min(#self.styles, math.floor(tonumber(style) or 1)))
	local image = self.images[style].off
	local e = {
		x = x or 0,
		y = y or 0,
		w = image:getWidth(),
		h = image:getHeight(),
		style = style,
		group = "checkpoint",
	}
	if old then
		e.x = math.round(e.x + self.old.w / 2 - e.w / 2)
		e.y = e.y + self.old.h - e.h
	end
	self:reset(e)
	table.insert(world.entities.checkpoint, e)
	return e
end


-- dormant, as placed
function checkpoints:reset(e)
	e.activated = false
	e.current = nil      -- the one touched last: where the player respawns
	e.t = nil            -- seconds since it switched on
	e.respawn = nil      -- seconds since the player respawned at it
	e.phase = 0          -- the gyro's rings, turned so far
	e.sweep = 0          -- the beacon's beam, turned so far
end


-- change its style, its bottom middle staying put
function checkpoints:setstyle(e, style)
	style = math.max(1, math.min(#self.styles, style))
	local image = self.images[style].off
	local bx, by = e.x + e.w / 2, e.y + e.h
	e.style, e.w, e.h = style, image:getWidth(), image:getHeight()
	e.x, e.y = math.round(bx - e.w / 2), by - e.h
end


function checkpoints:name(e) return self.styles[e.style] end


-- touched: save the world (with this one on, and the one to respawn at)
function checkpoints:activate(e)
	for _, other in ipairs(world.entities.checkpoint) do other.current = nil end
	e.activated = true
	e.current = true
	e.t = 0
	-- standing on it, by the standing sprite's size: touched mid-slide, the
	-- player's own is the slide's, shorter, and the spawn would be in the
	-- ground, too far down to land on after a respawn
	local stand = player.sprite.idle[1]
	player.spawnX = e.x+(e.w/2)-stand:getWidth()/2
	player.spawnY = e.y+e.h-stand:getHeight()
	e.spawnx, e.spawny = player.spawnX, player.spawnY
	world:savestate()
	popups:add(e.x+e.w/2, e.y+e.h/2, "CHECKPOINT")
	console:debug("world", "checkpoint activated")
	sound:play(sound.effects["checkpoint"])
end


-- player:respawn has put the player back: if it's at the checkpoint
-- touched last, that plays its effect (not after a doorway, which
-- respawns the player elsewhere). The state loaded was saved as each
-- one switched on, so they're put back as fully on
function checkpoints:respawned()
	for _, e in ipairs(world.entities.checkpoint) do
		if e.activated then
			e.t = math.max(e.t or 0, self.ontime)
			if e.current and player.x == e.spawnx and player.y == e.spawny then
				e.respawn = 0
				if self:name(e) == "pad" then player.opacity = 0 end
			end
		end
	end
end


function checkpoints:update(dt)
	for _, e in ipairs(world.entities.checkpoint) do
		local name = self:name(e)
		if e.t then e.t = e.t + dt end
		if e.respawn then
			e.respawn = e.respawn + dt
			if name == "pad" and player.alive then player.opacity = math.min(1, e.respawn / (self.respawntime * 0.7)) end
			if e.respawn >= self.respawntime then
				e.respawn = nil
				if name == "pad" and player.alive then player.opacity = 1 end
			end
		end

		if e.t then
			local on = math.min(1, e.t / self.ontime)
			if name == "beacon" then
				e.sweep = e.sweep + dt * self.parts.beacon.turn * on * (e.respawn and 3 or 1)
			elseif name == "gyro" then
				-- spins up as it switches on; fast on a respawn, slowing back
				local boost = e.respawn and 1 + 4 * (1 - e.respawn / self.respawntime) or 1
				e.phase = e.phase + dt * on * on * boost
			end
		end

		if mode ~= "editing" and not e.activated and world:inview(e)
		and collision:check(player.x,player.y,player.w,player.h, e.x,e.y,e.w,e.h) then
			self:activate(e)
		end
	end
end


-- a glow of colour c (alpha a), r across, its middle at x, y
local function glow(x, y, r, c, a)
	local img = checkpoints.glow
	love.graphics.setColor(c[1], c[2], c[3], a)
	love.graphics.draw(img, x, y, 0, r / img:getWidth(), r / img:getHeight(), img:getWidth() / 2, img:getHeight() / 2)
end


-- the image switched on, only from fx0 to fx1 across and fy0 to fy1 down
-- (fractions of it)
local function partly(e, image, fx0, fx1, fy0, fy1)
	local w, h = image:getWidth(), image:getHeight()
	local qx, qy = math.floor(w * fx0), math.floor(h * fy0)
	local qw, qh = math.floor(w * fx1) - qx, math.floor(h * fy1) - qy
	if qw <= 0 or qh <= 0 then return end
	checkpoints.quad:setViewport(qx, qy, qw, qh, w, h)
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(image, checkpoints.quad, e.x + qx, e.y + qy)
end


-- a four cornered shape, each corner its own colour: x, y, r, g, b, a
local function shade(...)
	local v = { ... }
	for i = 1, 4 do
		local k = (i - 1) * 6
		checkpoints.mesh:setVertex(i, v[k + 1], v[k + 2], 0, 0, v[k + 3], v[k + 4], v[k + 5], v[k + 6])
	end
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(checkpoints.mesh)
end


function checkpoints:drawbeacon(e, on)
	local p, images, c = self.parts.beacon, self.images[e.style], self.colour
	local lx, ly = e.x + p.lx, e.y + p.ly
	-- flickers on, then stays lit
	local lit = e.t and (on >= 1 or (e.t > 0.08 and math.floor(e.t * 22) % 3 ~= 0))
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(lit and images.on or images.off, e.x, e.y)
	if not lit then return end

	-- the beam: seen from the side as it turns, it reaches out one way,
	-- shortening as it turns away, and flashes facing the viewer
	local k = on * (e.respawn and 1 or 0.55)
	local d = math.cos(e.sweep)
	local facing = math.max(0, math.sin(e.sweep))
	local far = lx + d * p.beam
	local spread = p.spread * (0.4 + 0.6 * math.abs(d))
	love.graphics.setBlendMode("add")
	shade(lx, ly - 4, c[1], c[2], c[3], 0.6 * k,
	      far, ly - spread, c[1], c[2], c[3], 0,
	      far, ly + spread, c[1], c[2], c[3], 0,
	      lx, ly + 4, c[1], c[2], c[3], 0.6 * k)
	glow(lx, ly, 50 + 50 * facing, c, (0.35 + 0.65 * facing) * on)
	if e.respawn then
		local f = 1 - e.respawn / self.respawntime
		glow(lx, ly, 140, c, f)
		glow(player.x + player.w / 2, player.y + player.h / 2, 120, c, f)
	end
	love.graphics.setBlendMode("alpha")
end


function checkpoints:drawpad(e, on)
	local p, images, c = self.parts.pad, self.images[e.style], self.colour
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(images.off, e.x, e.y)
	if not e.t then return end
	-- the ring lights from left to right
	partly(e, images.on, 0, on, 0, 1)

	-- the column rises and shimmers; bright on a respawn
	local f = e.respawn and 1 - e.respawn / self.respawntime or 0
	local a = (0.22 + 0.05 * math.sin(e.t * 6)) * on + 0.6 * f
	local x0, x1, by = e.x + p.x0, e.x + p.x1, e.y + p.ly
	local top = by - p.column * on
	love.graphics.setBlendMode("add")
	shade(x0, by, c[1], c[2], c[3], a,
	      x0, top, c[1], c[2], c[3], 0,
	      x1, top, c[1], c[2], c[3], 0,
	      x1, by, c[1], c[2], c[3], a)
	-- specks rising up it
	for i = 1, 7 do
		local h = (e.t * 45 + i * 37) % p.column
		if h < p.column * on then
			local sx = x0 + 6 + (i * 53) % (p.x1 - p.x0 - 12)
			love.graphics.setColor(c[1], c[2], c[3], (1 - h / p.column) * 0.8 * on)
			love.graphics.rectangle("fill", sx, by - h, 2, 4)
		end
	end
	if f > 0 then glow(e.x + p.lx, by - 40, 150, c, f) end
	love.graphics.setBlendMode("alpha")
end


function checkpoints:drawgyro(e, on)
	local p, images, c = self.parts.gyro, self.images[e.style], self.colour
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(e.t and on > 0.5 and images.on or images.off, e.x, e.y)

	-- each ring turns about its own axis: seen as an ellipse that narrows
	-- and widens, tilted
	local cx, cy = e.x + p.lx, e.y + p.ly
	for _, ring in ipairs(p.rings) do
		local phi = ring.phase + e.phase * ring.rate
		local ry = math.max(1, ring.r * math.abs(math.cos(phi)))
		love.graphics.push()
		love.graphics.translate(cx, cy)
		love.graphics.rotate(ring.tilt)
		love.graphics.setLineWidth(4)
		love.graphics.setColor(0.11, 0.13, 0.16, 1)
		love.graphics.ellipse("line", 0, 0, ring.r, ry)
		love.graphics.setLineWidth(2)
		if e.t then
			local k = on * (0.55 + 0.45 * math.abs(math.sin(phi)))
			love.graphics.setColor(0.87 + (c[1] - 0.87) * k, 0.7 + (c[2] - 0.7) * k, 0.27 + (c[3] - 0.27) * k, 1)
		else
			love.graphics.setColor(0.87, 0.7, 0.27, 1)
		end
		love.graphics.ellipse("line", 0, 0, ring.r, ry)
		love.graphics.pop()
	end
	love.graphics.setLineWidth(1)

	if e.t then
		love.graphics.setBlendMode("add")
		glow(cx, cy, 44 + 6 * math.sin(e.t * 4), c, 0.5 * on)
		if e.respawn then
			local f = 1 - e.respawn / self.respawntime
			glow(cx, cy, 130, c, f)
			glow(player.x + player.w / 2, player.y + player.h / 2, 110, c, f)
		end
		love.graphics.setBlendMode("alpha")
	end
end


function checkpoints:draw()
	local count = 0

	for i, e in ipairs(world.entities.checkpoint) do
		if world:inview(e) then
			count = count + 1
			local on = e.t and math.min(1, e.t / self.ontime) or 0
			self["draw" .. self:name(e)](self, e, on)

			if editing or game.debug then
				self:drawdebug(e, i)
			end
		end
	end
	world.checkpoints = count
end


function checkpoints:drawdebug(checkpoint, i)
	-- cyan, as on the minimap: it stands out as the spawn's orange does
	entities:debugbox(checkpoint.x, checkpoint.y, checkpoint.w, checkpoint.h, { 0, 1, 1, 1 }, { 0, 1, 1, 0.19 })
end
