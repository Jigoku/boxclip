-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

props = {}
props.path = "data/images/props/"

entities:register("prop", props, {
	draworder = 20, saveorder = 80,
	tab = "Props",
	save = function(e)
		return "props:add("..math.round(e.x)..","..math.round(e.y)..","..e.dir..","..tostring(e.flip)..","..mapio.quote(e.type)..","..e.angle..")"
	end,
	-- props are only drawn, so they turn freely, by a step a wheel notch
	-- (a fine one with cameraboost held)
	rotate = function(e, notches)
		local step = love.keyboard.isDown(editor.binds.cameraboost)
			and editor.rotatestepfine or editor.rotatestep
		props:setangle(e, e.angle + notches * step, true)
		return true
	end,
})

-- the images' names, in the order textures:load gives the images, so a
-- prop's place in the list is its image's
local _, names = textures:files(props.path)
props.list = names
for _, name in ipairs(props.list) do
	entities:palette(name, "prop", { place = function(x, y) props:add(x, y, editor.entdir, false, name) end })
end

props.textures = textures:load(props.path)
props.grassquads = {}
local grassheights = { 0.9, 1, 0.9, 1, 0.82 }
for slot, name in ipairs(props.list) do
	if name == "grass" then
		local texture = props.textures[slot]
		local w, h = texture:getDimensions()
		local cellw = w / 5
		for blade = 1, 5 do
			props.grassquads[blade] = love.graphics.newQuad((blade - 1) * cellw, 0, cellw, h, w, h)
		end
		break
	end
end


-- angle is the rotation in degrees (0-360, clockwise). Maps saved before
-- props could rotate freely leave it out, and only give dir, a quarter
-- turn 0,1,2,3 = up,right,down,left
function props:add(x,y,dir,flip,type,angle)

	for i,prop in ipairs(props.list) do
		--loop over entity.list, find matching name
		-- then only insert when a match is found
		if prop == type then
			if angle == nil then
				angle = (dir or 0) * 90
				-- quarter turns were drawn mirrored on the other axis
				-- when flipped, which is the same as half a turn more
				if flip and (dir == 1 or dir == 3) then
					angle = angle + 180
				end
			end

			local p = {
				x = x or 0,
				y = y or 0,
				flip = flip,
				slot = i,
				group = "prop",
				type = type,

				editor_canrotate = true,
				editor_canflip = true
			}
			props:setangle(p, angle, false)
			table.insert(world.entities.prop, p)
			return
		end
	end
end


-- set the rotation of a prop, in degrees. w and h become the box around
-- the rotated texture. With keepcentre the prop turns about the middle
-- of its box, otherwise x,y stay the top left corner
function props:setangle(prop, angle, keepcentre)
	-- whole degrees, 0-359
	angle = math.floor(angle + 0.5) % 360

	local texture = self.textures[prop.slot]
	local tw, th = texture:getWidth(), texture:getHeight()
	local r = math.rad(angle)
	local c, s = math.abs(math.cos(r)), math.abs(math.sin(r))
	local w = math.floor(tw * c + th * s + 0.5)
	local h = math.floor(tw * s + th * c + 0.5)

	if keepcentre and prop.w and prop.h then
		prop.x = prop.x + (prop.w - w) / 2
		prop.y = prop.y + (prop.h - h) / 2
	end

	prop.angle = angle
	prop.w = w
	prop.h = h
	-- nearest quarter turn, for maps and code that only know dir
	prop.dir = math.floor(angle / 90 + 0.5) % 4
end


function props:draw()
	local count = 0
	local time = love.timer.getTime()

	for i, prop in ipairs(world.entities.prop) do
		if world:inview(prop) then
			count = count +1

			if prop.type == "arch" or prop.type == "arch2" or prop.type == "arch3"
			or prop.type == "arch3_end" or prop.type == "arch3_pillar"
			then
				love.graphics.setColor(
					platform_r,
					platform_g,
					platform_b,
					1
				)
			elseif prop.type == "porthole" or prop.type == "arch1_r" then
				love.graphics.setColor(
					platform_behind_r,
					platform_behind_g,
					platform_behind_b,
					1
				)
			else
				love.graphics.setColor(1,1,1,1)
			end

			local texture = props.textures[prop.slot]

			if prop.type == "grass" then
				local tw, th = texture:getDimensions()
				local cellw = tw / 5
				local flip = prop.flip and -1 or 1
				local phase = prop.x * 0.012 + prop.y * 0.008
				local gust = math.max(0, math.sin(time * 1.45 + phase)) ^ 10
				local gustdir = math.sin(time * 0.34 + prop.x * 0.004) >= 0 and 1 or -1
				love.graphics.setColor(platform_top_r, platform_top_g, platform_top_b, 1)
				love.graphics.push()
				love.graphics.translate(prop.x + prop.w / 2, prop.y + prop.h / 2)
				love.graphics.rotate(math.rad(prop.angle))
				for blade, quad in ipairs(props.grassquads) do
					local bladephase = phase + blade * 1.7
					local sway = math.sin(time * 1.2 + bladephase) * 0.04
						+ gust * gustdir * (0.12 + blade * 0.008)
						+ math.sin(time * 7 + bladephase * 1.7) * 0.035
					local x = ((blade - 0.5) * cellw - tw / 2) * flip
					love.graphics.draw(texture, quad, x, th / 2, sway * flip, flip, grassheights[blade], cellw / 2, th)
				end
				love.graphics.pop()
			else
				-- turn about the middle of the box, so the texture fills it
				love.graphics.draw(
					texture,
					prop.x + prop.w / 2,
					prop.y + prop.h / 2,
					math.rad(prop.angle),
					(prop.flip and -1 or 1),
					1,
					texture:getWidth() / 2,
					texture:getHeight() / 2
				)
			end

			if editing or game.debug then
				props:drawdebug(prop, i)
			end

		end
	end

	world.props = count
end


function props:drawdebug(prop, i)
	entities:debugbox(prop.x, prop.y, prop.w, prop.h, { 1, 0, 0.60, 0.39 })
end
