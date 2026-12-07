-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2015 - 2022 Ricky Thomson and the Boxclip development team

platforms = {}

platform_cradle = love.graphics.newImage("data/images/tiles/cradle.png")
platforms.grass = textures:load("data/images/surfaces/")
platforms.textures = textures:load("data/images/platforms/")
platforms.radius = 10

for _,texture in pairs(platforms.textures) do
	texture:setWrap("repeat", "repeat")
end

entities:register("platform", platforms, {
	draworder = 30, updateorder = 10, beforeplayer = true, saveorder = 10,
	tab = "Platforms",
	-- shape mode (Q) shapes it
	shape = platforms,
	-- the theme's colours for those in front of the player, and behind
	mmap = function(e)
		if e.clip then return platform_r, platform_g, platform_b, 1 end
		return platform_behind_r, platform_behind_g, platform_behind_b, 1
	end,
	save = function(e) return platforms:savetext(e) end,
	-- a pasted shaped platform gets its own outline, and mesh
	paste = function(e)
		if e.points then
			e.points = { unpack(e.points) }
			platforms:reshape(e)
		end
	end,
	-- the wheel steps through the textures, the surface wheel the
	-- surfaces (0 for none); new platforms take the last chosen
	texture = function(e, dy)
		editor.texturesel = math.max(1,math.min(#platforms.textures,editor.texturesel - dy))
		editor:showtexmenu(platforms.textures, editor.texturesel)
		-- the mesh is rebuilt: a texture's size sets how often it repeats
		platforms:settexture(e,editor.texturesel)
		return true
	end,
	surface = function(e, dy)
		editor.surfacesel = math.max(0,math.min(#platforms.grass,e.surface - dy))
		editor:showtexmenu(platforms.grass, editor.surfacesel, true)
		e.surface = editor.surfacesel
		return true
	end,
	select = function(e)
		editor.texturesel = e.texture
	end,
	-- one-way platforms say so
	label = function(e)
		return e.clip and e.group or e.group .. " (one-way)"
	end,
	-- B: solid, or one-way and drawn behind; new platforms then follow.
	-- Moving and swinging platforms are always one-way
	behind = function(e)
		if e.movex or e.movey or e.swing then
			editor:notice({ "Moving and swinging platforms are always one-way" })
			return
		end
		e.clip = not e.clip
		platforms:setplaceclip(e.clip)
	end,
})

-- how platform and platform_f are placed: solid, or one-way (B)
platforms.placeclip = true

function platforms:setplaceclip(clip)
	self.placeclip = clip
	editor:notice({ "Platform:", clip and "solid" or "one-way" })
end

-- platforms dragged out to size: clip (solid; nil: solid or one-way as
-- chosen with B, platforms.placeclip, and solid in thumbnails), movex,
-- movey, movespeed, movedist, fall
local function dragged(name, clip, movex, movey, movespeed, movedist, fall)
	local chosen = clip == nil
	entities:palette(name, "platform", {
		drag = function(x, y, w, h)
			local c = clip
			if chosen then c = editor.thumbnailing or platforms.placeclip end
			platforms:add({ x = x, y = y, w = w, h = h, clip = c, movex = movex, movey = movey, fall = fall, movespeed = movespeed, movedist = movedist, texture = editor.texturesel, surface = editor.surfacesel })
		end,
		thumbarea = { 160, 48 },
		subtitle = chosen and function() return platforms.placeclip and "solid" or "one-way" end or nil,
	})
end

dragged("platform", nil, false, false, 0, 0)
dragged("platform_x", false, true, false, 100, 200)
dragged("platform_y", false, false, true, 100, 200)
-- a swinging platform, placed by a click at its pivot
entities:palette("platform_s", "platform", {
	place = function(x, y)
		platforms:add({ x = x, y = y, w = 100, h = 20, swing = true, movespeed = 1.5, movedist = 0, angleorigin = 0, texture = editor.texturesel, surface = editor.surfacesel })
	end,
})
-- falling platforms (fall = true): once the player stands on one it shakes
-- for falldelay seconds, then sinks, speeding up to fallspeed, until the
-- player leaves or a platform below catches it; then it floats back up to
-- where it started at risespeed
platforms.falldelay = 0.5
platforms.fallspeed = 250  -- px/s
platforms.fallaccel = 500  -- px/s per second
platforms.risespeed = 75   -- px/s
platforms.wobble = 1.5     -- px, side to side while shaking

dragged("platform_f", nil, false, false, 0, 0, true)

-- a platform's fields, in the order older maps pass them to platforms:add
-- one by one (platforms:add(x,y,w,h,clip,movex,...)); maps now pass one
-- table of them, leaving out what is its default
platforms.fields = { "x", "y", "w", "h", "clip", "movex", "movey", "movespeed", "movedist",
	"swing", "angleorigin", "texture", "surface", "fall", "points" }

-- a platform's line in a map file: platforms:add({x=...,y=...,w=...,h=...}) with its place
-- and size, then only what isn't the default: true flags, a mover's or
-- swing's speed and travel, a swing's angle, a texture or surface other
-- than 1 and 2, and a shaped platform's outline
function platforms:savetext(e)
	local t = { "x=" .. math.round(e.xorigin), "y=" .. math.round(e.yorigin), "w=" .. e.w, "h=" .. e.h }
	local moves = e.movex or e.movey or e.swing
	for _, name in ipairs({ "clip", "movex", "movey", "swing", "fall" }) do
		if e[name] then t[#t + 1] = name .. "=true" end
	end
	if moves then
		t[#t + 1] = "movespeed=" .. (e.speedorigin or e.movespeed)
		t[#t + 1] = "movedist=" .. e.movedist
	end
	if e.swing then t[#t + 1] = "angleorigin=" .. e.angleorigin end
	if e.texture ~= 1 then t[#t + 1] = "texture=" .. e.texture end
	if e.surface ~= 2 then t[#t + 1] = "surface=" .. e.surface end
	if e.points then t[#t + 1] = "points=" .. self:pointstext(e.points) end
	local text = t[1]
	for i = 2, #t do text = text .. "," .. t[i] end
	return "platforms:add({" .. text .. "})"
end

-- add a platform from a table of its fields (platforms.fields; any left
-- out take their defaults), or from the fields one by one, in that order
-- points: a shaped platform's outline, { x1, y1, x2, y2, ... } local to
-- x, y (see platforms:reshape); w and h are then its bounding box
function platforms:add(f, ...)
	if type(f) ~= "table" then
		local args = { f, ... }
		f = {}
		for i, name in ipairs(self.fields) do f[name] = args[i] end
	end
	local x, y, w, h, clip, movex, movey = f.x, f.y, f.w, f.h, f.clip, f.movex, f.movey
	local movespeed, movedist, swing, angleorigin = f.movespeed, f.movedist, f.swing, f.angleorigin
	local texture, surface, fall, points = f.texture, f.surface, f.fall, f.points

	table.insert(world.entities.platform, {
		--dimensions
		x = x or 0,
		y = y or 0,
		w = w or 0,
		h = h or 0,

		--properties
		group = "platform",

		--movement
		movex = movex or false,
		movey = movey or false,
		movespeed = movespeed or 100,
		-- as added: movespeed's sign flips as it turns; this is saved
		speedorigin = movespeed or 100,
		movedist = movedist or 200,
		clip = clip or false,
		xorigin = x,
		yorigin = y,
		carrying = false,

		--falling platforms: sink while the player stands on them
		fall = fall or false,
		ridden = false,  -- the player stood on it in the last update
		shaking = 0,     -- seconds the player has been on it, up to falldelay
		sink = 0,        -- px/s it is sinking at

		--swing platforms
		swing = swing or false,
		angleorigin = angleorigin or 0,
		angle = angleorigin or 0,
		radius = (swing and 200 or 0),

		--texturing
		texture = texture or 1,
		surface = surface or 2,
		mesh = love.graphics.newMesh(4, "fan", "static"),

	})
	local platform = world.entities.platform[#world.entities.platform]
	if points then
		if collision.polyvalid(points) and not swing then
			platform.points = { unpack(points) }
			self:refit(platform)
		else
			console:warn("platform", "outline at %d,%d isn't a shape; a rectangle instead", x or 0, y or 0)
		end
	end
	self:settexture(platform,platform.texture)
	collision:newShape(platform, platform.group)

end


--[[
	Shaped platforms. A platform with points has that outline instead of
	its rectangle. Its edges are found once each time the outline changes:
	each with its outward normal and its kind, by the way it faces: a
	"floor" faces up within platforms.maxslope, a "ceil" down within it,
	and the rest are walls. The outline's triangles fill its mesh and its
	stencil. physics:shaped stands things on its floors and stops them at
	its walls and ceilings
--]]
platforms.maxslope = math.rad(50) -- the steepest floor that can be stood on


-- an outline as Lua, for a map: {x1,y1,x2,y2,...}
function platforms:pointstext(points)
	-- (by hand: tools.lua replaces table.concat)
	local s = ""
	for i, v in ipairs(points) do s = s .. (i > 1 and "," or "") .. math.round(v) end
	return "{" .. s .. "}"
end


-- move a shaped platform's outline to start at 0, 0 (moving the platform
-- the other way, so it stays put), and fit its w and h to it
function platforms:refit(platform)
	local p = platform.points
	local minx, miny, maxx, maxy = math.huge, math.huge, -math.huge, -math.huge
	for i = 1, #p, 2 do
		minx, maxx = math.min(minx, p[i]), math.max(maxx, p[i])
		miny, maxy = math.min(miny, p[i + 1]), math.max(maxy, p[i + 1])
	end
	for i = 1, #p, 2 do
		p[i], p[i + 1] = p[i] - minx, p[i + 1] - miny
	end
	platform.x, platform.y = platform.x + minx, platform.y + miny
	platform.xorigin = (platform.xorigin or platform.x) + minx
	platform.yorigin = (platform.yorigin or platform.y) + miny
	platform.w, platform.h = maxx - minx, maxy - miny
end


-- after its outline changes: clockwise, its edges, triangles and mesh
function platforms:reshape(platform)
	local p = platform.points
	if collision.polyarea(p) < 0 then
		-- reverse the points' order, keeping each x with its y
		local r = {}
		for i = #p - 1, 1, -2 do r[#r + 1] = p[i]; r[#r + 1] = p[i + 1] end
		for i = 1, #r do p[i] = r[i] end
	end

	local steep = math.cos(self.maxslope)
	platform.edges = {}
	for i = 1, #p, 2 do
		local j = i + 2 > #p and 1 or i + 2
		local ax, ay, bx, by = p[i], p[i + 1], p[j], p[j + 1]
		local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
		-- outward, on a clockwise outline
		local nx, ny = (by - ay) / len, -(bx - ax) / len
		local kind = ny <= -steep and "floor" or ny >= steep and "ceil" or "wall"
		table.insert(platform.edges, { ax = ax, ay = ay, bx = bx, by = by, nx = nx, ny = ny, len = len, kind = kind })
	end

	local tex = self.textures[platform.texture]
	local tw, th = tex:getWidth(), tex:getHeight()
	platform.tris = love.math.triangulate(p)
	platform.verts = {}
	for _, t in ipairs(platform.tris) do
		for k = 1, 6, 2 do
			table.insert(platform.verts, { t[k], t[k + 1], t[k] / tw, t[k + 1] / th })
		end
	end
	platform.mesh = love.graphics.newMesh(#platform.verts, "triangles", "static")
end


-- a shaped platform back to its rectangle
function platforms:unshape(platform)
	platform.points, platform.edges, platform.tris = nil, nil, nil
	platform.mesh = love.graphics.newMesh(4, "fan", "static")
	self:settexture(platform, platform.texture)
end


-- a shaped platform's outline, as triangles (for a stencil)
function platforms:filloutline(platform)
	love.graphics.push()
	love.graphics.translate(platform.x, platform.y)
	for _, t in ipairs(platform.tris) do love.graphics.polygon("fill", t) end
	love.graphics.pop()
end


-- a platform's shape filled (for a stencil): its outline, or its
-- rectangle with rounded corners
function platforms:fillshape(platform)
	if platform.tris then
		self:filloutline(platform)
	else
		love.graphics.rectangle("fill", platform.x, platform.y, platform.w, platform.h, self.radius, self.radius)
	end
end


-- shaded edges inside a shaped platform's outline, darker the more they
-- face down or aside (as a rectangle's sides and bottom); the stencil
-- keeps the inner half of each line
function platforms:drawedgeshade(platform)
	local offset = (platform.w < 40 or platform.h < 40) and 5 or 15
	love.graphics.setLineWidth(offset * 2)
	love.graphics.setLineJoin("bevel")
	for _, e in ipairs(platform.edges) do
		if e.kind ~= "floor" then
			love.graphics.setColor(0, 0, 0, 0.33)
			love.graphics.line(platform.x + e.ax, platform.y + e.ay, platform.x + e.bx, platform.y + e.by)
		end
	end
	love.graphics.setLineWidth(1)
end


-- the surface along each of a shaped platform's floors, turned to its
-- slope and centred on it, each overlapping the next a little
function platforms:drawedgesurface(platform)
	local surface = platforms.grass[platform.surface]
	local sh = surface:getHeight()
	surface:setWrap("repeat", "repeat")
	love.graphics.setColor(platform_top_r, platform_top_g, platform_top_b, 1)
	for _, e in ipairs(platform.edges) do
		if e.kind == "floor" then
			local len = e.len + 4
			if not e.quad or e.quadlen ~= len or e.quadn ~= platform.surface then
				e.quad = love.graphics.newQuad(0, 0, len, sh, surface:getDimensions())
				e.quadlen, e.quadn = len, platform.surface
			end
			local angle = math.atan2(e.by - e.ay, e.bx - e.ax)
			love.graphics.draw(surface, e.quad, platform.x + e.ax, platform.y + e.ay, angle, 1, 1, 2, sh / 2)
		end
	end
end


function platforms:settexture(platform,texture)
	if platform.points then
		platform.texture = texture
		self:reshape(platform)
		return
	end

	local cols = platform.w/platforms.textures[texture]:getWidth()
	local rows = platform.h/platforms.textures[texture]:getHeight()

	platform.texture = texture
	platform.verts = {
		--top left
		{0,0,0,0},
		--top right
		{0+platform.w,0,cols,0},
		--bottom right
		{0+platform.w,0+platform.h,cols,rows},
		--bottom left
		{0,0+platform.h,0,rows}
	}
end


function platforms:update(dt)
	-- moving platforms etc
	for i, platform in pairs(world.entities.platform) do
		if platform.movex then physics:movex(platform, dt) end
		if platform.movey then physics:movey(platform, dt) end
		if platform.swing then physics:swing(platform, dt) end
		if platform.fall then self:fall(platform, dt) end

		physics:update(platform)
	end
end


-- a falling platform's movement this update (see platforms.falldelay)
function platforms:fall(platform, dt)
	local ridden = platform.ridden
	platform.ridden = false
	if mode ~= "game" then return end

	local y = platform.y
	if ridden then
		if platform.shaking < self.falldelay then
			if platform.shaking == 0 then sound:play(sound.effects["creek"]) end
			platform.shaking = platform.shaking + dt
		else
			platform.sink = math.min(self.fallspeed, platform.sink + self.fallaccel * dt)
			y = y + platform.sink * dt

			-- caught by a platform below: rest on its top
			for _, other in ipairs(world.entities.platform) do
				if other ~= platform
				and platform.x < other.x + other.w and other.x < platform.x + platform.w
				and platform.y + platform.h <= other.y + 1 and y + platform.h > other.y then
					y = other.y - platform.h
					platform.sink = 0
				end
			end
		end
	else
		platform.shaking = 0
		platform.sink = 0
		if y > platform.yorigin then
			-- out of view, with its start out of view too: back at once,
			-- so it never pops in on screen; otherwise float back up
			platform.origin = platform.origin or { x = platform.xorigin, w = platform.w, h = platform.h }
			platform.origin.y = platform.yorigin
			if not world:inview(platform) and not world:inview(platform.origin) then
				y = platform.yorigin
			else
				y = math.max(platform.yorigin, y - self.risespeed * dt)
			end
		end
	end
	-- the player standing on it moves with it, before their own update
	if ridden and y ~= platform.y and not player.jumping then
		player.y = player.y + (y - platform.y)
	end
	platform.newY = y
end


function platforms:draw()
	local count = 0

	for i, platform in ipairs(world.entities.platform) do
		if world:inview(platform) then
			count = count + 1


			if platform.swing then
				chainlink:draw(platform)
			end

			--[[ -- old method of drawing platforms with quads (keep this here in case something breaks)
				local quad = love.graphics.newQuad( 0,0, platform.w, platform.h, self.textures[platform.texture]:getDimensions() )
				love.graphics.setColor(r,g,b,a)
				love.graphics.draw(self.textures[platform.texture], quad, platform.x,platform.y)
			--]]

			--apply world pallete/theme colors to platform mesh on the fly
			for i,v in ipairs(platform.verts) do
				if platform.movex or platform.movey or platform.fall then
					v[5] =	platform_move_r
					v[6] =	platform_move_g
					v[7] =	platform_move_b
					v[8] = 1
				elseif not platform.clip then
					v[5] =	platform_behind_r
					v[6] =	platform_behind_g
					v[7] =	platform_behind_b
					v[8] =	1
				else
					v[5] =	platform_r
					v[6] =	platform_g
					v[7] =	platform_b
					v[8] =	1
				end
			end

			platform.mesh:setVertices(platform.verts)
			platform.mesh:setTexture(self.textures[platform.texture])

			love.graphics.setColor(1,1,1,1)

			-- a falling platform shakes before it sinks
			local wobble = platform.fall and platform.shaking > 0 and platform.sink == 0
				and platform.shaking < self.falldelay
			if wobble then
				love.graphics.push()
				love.graphics.translate(love.math.random(-self.wobble, self.wobble), 0)
			end

			if platform.points then
				-- a shaped platform: its outline, its edges shaded, and the
				-- surface along its floors
				love.graphics.stencil(function() self:filloutline(platform) end, "replace", 1)
				holes:cut(platform)
				love.graphics.setStencilTest("greater", 0)
				love.graphics.draw(platform.mesh, platform.x, platform.y)
				self:drawedgeshade(platform)
				love.graphics.setStencilTest()
				if platform.surface > 0 then
					-- (holes cut it too: all of its box, with the surface
					-- standing out above and below, but the holes)
					local sh = platforms.grass[platform.surface]:getHeight()
					love.graphics.stencil(function()
						love.graphics.rectangle("fill", platform.x - sh, platform.y - sh, platform.w + sh * 2, platform.h + sh * 2)
					end, "replace", 1)
					holes:cut(platform)
					love.graphics.setStencilTest("greater", 0)
					self:drawedgesurface(platform)
					love.graphics.setStencilTest()
				end
				holes:drawdepth(platform)
			else

				-- platform rounded corners
				local function stencil()
					love.graphics.rectangle("fill", platform.x, platform.y, platform.w, platform.h, self.radius, self.radius)
				end

				love.graphics.stencil(stencil, "replace", 1)
				holes:cut(platform)
				love.graphics.setStencilTest("greater", 0)
				love.graphics.draw(platform.mesh, platform.x, platform.y)
				self:drawshadow(platform)
				love.graphics.setStencilTest()

				-- rounded surface corners
				if platform.surface > 0 then
					local function stencil()
						love.graphics.rectangle("fill", platform.x, platform.y-platforms.grass[platform.surface]:getHeight()/2, platform.w, platform.h, self.radius, self.radius)
					end
					love.graphics.stencil(stencil, "replace", 1)
					holes:cut(platform)
					love.graphics.setStencilTest("greater", 0)
					self:drawsurface(platform)
					love.graphics.setStencilTest()
				end

				holes:drawdepth(platform)
			end

			if wobble then love.graphics.pop() end

			if editing or debug then platforms:drawdebug(platform, i) end

		end
	end
	world.platforms = count
end


function platforms:drawdebug(platform, i)
	-- debug mode drawing

	-- a shaped platform's outline: floors green, walls red, ceilings blue
	if platform.points then
		love.graphics.setLineWidth(2)
		for _, e in ipairs(platform.edges) do
			if e.kind == "floor" then love.graphics.setColor(0.2, 1, 0.3, 0.9)
			elseif e.kind == "ceil" then love.graphics.setColor(0.3, 0.6, 1, 0.9)
			else love.graphics.setColor(1, 0.25, 0.2, 0.9) end
			love.graphics.line(platform.x + e.ax, platform.y + e.ay, platform.x + e.bx, platform.y + e.by)
		end
		love.graphics.setLineWidth(1)
	end

	-- collision area
	if not platform.swing and platform.clip and not platform.points then
		entities:debugbox(platform.x, platform.y, platform.w, platform.h, { 1, 0, 0, 1 }, { 1, 0, 0, 0.15 })
	end

	if not platform.clip and not platform.points then
		entities:debugbox(platform.x, platform.y, platform.w, platform.h, { 1, 0, 0, 1 }, { 0, 1, 0, 0.15 })
	end

	-- yaxis waypoint
	if platform.movey then
		entities:debugbox(platform.xorigin, platform.yorigin, platform.w, platform.h+platform.movedist, { 1, 0, 1, 1 }, { 1, 0, 1, 0.07 })
	end
	-- xaxis waypoint
	if platform.movex then
		entities:debugbox(platform.xorigin, platform.yorigin, platform.movedist+platform.w, platform.h, { 1, 0, 1, 1 }, { 1, 0, 1, 0.07 })
	end

	--debug connector

	if platform.swing then
		love.graphics.setColor(1,0,1,0.39)
		love.graphics.line( platform.xorigin,platform.yorigin,platform.x+platform.w/2,platform.y)
		love.graphics.setColor(1,0,0,0.39)
	--[[	love.graphics.rectangle("line",
			platform.xorigin-platform_link_origin:getWidth()/2,
			platform.yorigin-platform_link_origin:getHeight()/2,
			platform_link_origin:getWidth(),
			platform_link_origin:getHeight()
		)--]]
	end

end



function platforms:drawshadow(platform)
	if platform.swing then return false end
	--shadows
	local offset = 15

	if platform.w < 40 or platform.h < 40 then
		offset = 5
	end

	--shaded edges
	love.graphics.setColor(0,0,0,0.33)
	--right
	love.graphics.rectangle("fill", platform.x+platform.w-offset, platform.y, offset, platform.h -offset)
	--bottom
	love.graphics.rectangle("fill", platform.x, platform.y+platform.h-offset, platform.w, offset)
	--left
	love.graphics.rectangle("fill", platform.x, platform.y, offset, platform.h - offset)
	--top
	--love.graphics.rectangle("fill", platform.x, platform.y, platform.w, offset)
end


-- the quad that tiles a platform's surface along its top: kept on the
-- platform, and made again only when its width or surface changes
function platforms:surfacequad(platform)
	local surface = platforms.grass[platform.surface]
	if not platform.surfacequad or platform.surfacequad_w ~= platform.w
	or platform.surfacequad_n ~= platform.surface then
		surface:setWrap("repeat", "repeat")
		platform.surfacequad = love.graphics.newQuad(0, 0, platform.w, surface:getHeight(), surface:getDimensions())
		platform.surfacequad_w, platform.surfacequad_n = platform.w, platform.surface
	end
	return platform.surfacequad
end


function platforms:drawsurface(platform)
	--top surface
	love.graphics.setColor(
		platform_top_r,
		platform_top_g,
		platform_top_b,
		1
	)

	local surface = platforms.grass[platform.surface]
	love.graphics.draw(surface, self:surfacequad(platform), platform.x, platform.y - surface:getHeight()/2)
end
