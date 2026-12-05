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

--TODO
--experiment with performance of textured polygons instead of meshes (don't need 3D)
--http://benhumphreys.ca/blog/2012/06/24/drawing-a-textured-polygon-in-love2d/

platforms = {}

platform_cradle = love.graphics.newImage("data/images/tiles/cradle.png")
platforms.grass = textures:load("data/images/surfaces/")
platforms.textures = textures:load("data/images/platforms/")
platforms.radius = 10

for _,texture in pairs(platforms.textures) do
	texture:setWrap("repeat", "repeat")
end

table.insert(editor.entities, {"platform", "platform"})
table.insert(editor.entities, {"platform_b", "platform"})
table.insert(editor.entities, {"platform_x", "platform"})
table.insert(editor.entities, {"platform_y", "platform"})
table.insert(editor.entities, {"platform_s", "platform"})
-- falling platforms (fall = true): once the player stands on one it shakes
-- for falldelay seconds, then sinks, speeding up to fallspeed, until the
-- player leaves or a platform below catches it; then it floats back up to
-- where it started at risespeed
platforms.falldelay = 0.5
platforms.fallspeed = 250  -- px/s
platforms.fallaccel = 500  -- px/s per second
platforms.risespeed = 75   -- px/s
platforms.wobble = 1.5     -- px, side to side while shaking

table.insert(editor.entities, {"platform_f", "platform"})
table.insert(editor.entities, {"platform_fb", "platform"})

function platforms:add(x,y,w,h,clip,movex,movey,movespeed,movedist,swing,angleorigin,texture,surface,fall)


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
	self:settexture(platform,texture)
	collision:newShape(platform, platform.group)

end


function platforms:settexture(platform,texture)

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

			if wobble then love.graphics.pop() end

			if editing or debug then platforms:drawdebug(platform, i) end

		end
	end
	world.platforms = count
end


function platforms:drawdebug(platform, i)
	-- debug mode drawing

	-- collision area
	if not platform.swing and platform.clip then
		love.graphics.setColor(1,0,0,0.15)
		love.graphics.rectangle("fill", platform.x, platform.y, platform.w, platform.h)
		love.graphics.setColor(1,0,0,1)
		love.graphics.rectangle("line", platform.x, platform.y, platform.w, platform.h)
	end

	if not platform.clip then
		love.graphics.setColor(0,1,0,0.15)
		love.graphics.rectangle("fill", platform.x, platform.y, platform.w, platform.h)
		love.graphics.setColor(1,0,0,1)
		love.graphics.rectangle("line", platform.x, platform.y, platform.w, platform.h)
	end

	-- yaxis waypoint
	if platform.movey then
		love.graphics.setColor(1,0,1,0.07)
		love.graphics.rectangle("fill", platform.xorigin, platform.yorigin, platform.w, platform.h+platform.movedist)
		love.graphics.setColor(1,0,1,1)
		love.graphics.rectangle("line", platform.xorigin, platform.yorigin, platform.w, platform.h+platform.movedist)
	end
	-- xaxis waypoint
	if platform.movex then
		love.graphics.setColor(1,0,1,0.07)
		love.graphics.rectangle("fill", platform.xorigin, platform.yorigin, platform.movedist+platform.w, platform.h)
		love.graphics.setColor(1,0,1,1)
		love.graphics.rectangle("line", platform.xorigin, platform.yorigin, platform.movedist+platform.w, platform.h)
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
