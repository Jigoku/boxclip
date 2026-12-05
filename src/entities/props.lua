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

props.list = {}
for _,prop in ipairs(love.filesystem.getDirectoryItems(props.path)) do
	--possibly merge this into shared function ....
	--get file name without extension
	local name = prop:match("^(.+)%..+$")
	--store list of prop names
	table.insert(props.list, name)
	--insert into editor menu
	--files without an extension (eg; LICENSE) and folders are not entities
	if name then
		entities:palette(name, "prop", { place = function(x, y) props:add(x, y, editor.entdir, false, name) end })
	end
end

--load the textures
props.textures = textures:load(props.path)


-- angle is the rotation in degrees (0-360, clockwise). Maps saved before
-- props could rotate freely leave it out, and only give dir, a quarter
-- turn 0,1,2,3 = up,right,down,left
function props:add(x,y,dir,flip,type,angle)

	for i,prop in ipairs(props.list) do
		--maybe better way to do this?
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

			if editing or debug then
				props:drawdebug(prop, i)
			end

		end
	end

	world.props = count
end


function props:drawdebug(prop, i)
	love.graphics.setColor(1,0,0.60,0.39)
	love.graphics.rectangle(
		"line",
		prop.x,
		prop.y,
		prop.w,
		prop.h
	)
end
