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


--[[
	TODO
	remove functions from map files, store as table data; eg;

		print (table.dump(world.entities))
		^ this can be written to a map file.
		  loading maps only then relies on setting this data to world.entities

		  one problem right now is that;
			meshdata is stored as ["mesh"] = Mesh: 0x0161e8c0
			quads are stored as ["quad"] = Quad: 0x016bed50
		  this will obviously break things, needs adjusting
--]]

mapio = {}
mapio.path = love.filesystem.getSaveDirectory( )


--create maps folder if it doesn't exist
if not love.filesystem.getInfo(mapio.path .. "/maps/") then
	love.filesystem.createDirectory("maps")
end


--create screenshots folder if it doesn't exist
if not love.filesystem.getInfo(mapio.path .. "/screenshots/") then
	love.filesystem.createDirectory("screenshots")
end


--quote a string as a Lua literal, so quotes/newlines in text
--cannot break (or inject code into) the saved map file
local function q(s)
	return string.format("%q", tostring(s))
end


function mapio:savemap(map)
	if map == self.newmap then
		console:warn("map", "a new map needs a name to be saved (F3 in the editor)")
		return false
	end

	local filename = "maps/"..map
	local fh = love.filesystem.newFile(filename)

	if not fh:open("w") then
		local errortitle = "Error"
		local errormessage = "Unable to save the map '"..filename.."'"
		console:error("map", "unable to save %s", filename)
		love.window.showMessageBox(errortitle, errormessage, "error")
		return false
	end

	fh:write("world.gravity = ".. world.gravity .."\n")
	fh:write("world.mapmusic = ".. world.mapmusic .."\n")
	fh:write("world.mapambient = "..world.mapambient.."\n")
	fh:write("world.maptitle = ".. q(world.maptitle or "unnamed map") .."\n")
	fh:write("world.mapdescription = ".. q(world.mapdescription or "") .."\n")
	fh:write("world.nextmap = ".. q(world.nextmap or "title") .."\n")
	fh:write("world.deadzone = ".. world.deadzone .."\n")
	fh:write("world:settheme("..q(world.theme)..")\n")
	fh:write("world:setbackground("..q(world.background or "mountains")..")\n")
	if world.weather then
		fh:write("world.weather = "..q(world.weather).."\n")
	end
	--the map's own colours, after the theme's, in slot order
	for _, slot in ipairs(world.colourslots) do
		if world.colours[slot.key] then
			fh:write("world:setcolour("..q(slot.key)..", "..q(world.colours[slot.key])..")\n")
		end
	end


	--this is getting stupid, change how this is saved...

	for _, e in ipairs(world.entities.platform) do
		fh:write("platforms:add("..math.round(e.xorigin)..","..math.round(e.yorigin)..","..e.w..","..e.h..","..tostring(e.clip)..","..tostring(e.movex)..","..tostring(e.movey)..","..e.movespeed..","..e.movedist..","..tostring(e.swing)..","..e.angleorigin..","..e.texture..","..e.surface..","..tostring(e.fall)..")\n")
	end
	for _, e in ipairs(world.entities.hole) do
		fh:write("holes:add("..math.round(e.x)..","..math.round(e.y)..","..e.w..","..e.h..")\n")
	end
	for _, e in ipairs(world.entities.pickup) do
		fh:write("pickups:add("..math.round(e.x)..","..math.round(e.y)..","..q(e.type)..")\n")
	end
	for _, e in ipairs(world.entities.coin) do
		fh:write("coins:add("..math.round(e.x)..","..math.round(e.y)..")\n")
	end
	for _, e in ipairs(world.entities.crate) do
		fh:write("crates:add("..math.round(e.x)..","..math.round(e.y)..","..q(e.type)..")\n")
	end
	for _, e in ipairs(world.entities.checkpoint) do
		fh:write("checkpoints:add("..math.round(e.x)..","..math.round(e.y)..")\n")
	end
	for _, e in ipairs(world.entities.enemy) do
		fh:write("enemies:add("..math.round(e.xorigin)..","..math.round(e.yorigin)..","..e.movespeed..","..e.movedist ..","..e.dir..","..q(e.type)..")\n")
	end
	for _, e in ipairs(world.entities.prop) do
		fh:write("props:add("..math.round(e.x)..","..math.round(e.y)..","..e.dir..","..tostring(e.flip)..","..q(e.type)..","..e.angle..")\n")
	end
	for _, e in ipairs(world.entities.spring) do
		fh:write("springs:add("..math.round(e.x)..","..math.round(e.y)..","..e.dir.. ","..q(e.type)..")\n")
	end
	for _, e in ipairs(world.entities.portal) do
		local target = e.target and ","..q(e.target) or ""
		fh:write("portals:add("..math.round(e.x)..","..math.round(e.y)..","..q(e.type)..target..")\n")
	end
	for _, e in ipairs(world.entities.decal) do
		fh:write("decals:add("..math.round(e.x)..","..math.round(e.y)..","..e.w..","..e.h..",".. e.scrollspeed..","..e.texture..")\n")
	end
	for _, e in ipairs(world.entities.bumper) do
		fh:write("bumpers:add("..math.round(e.x)..","..math.round(e.y)..")\n")
	end
	for _, e in ipairs(world.entities.material) do
		fh:write("materials:add("..math.round(e.x)..","..math.round(e.y)..","..e.w..","..e.h..","..q(e.type)..")\n")
	end
	for _, e in ipairs(world.entities.trap) do
		fh:write("traps:add("..math.round(e.x)..","..math.round(e.y)..","..q(e.type)..(e.variant and ","..e.variant or "")..")\n")
	end
	for _, e in ipairs(world.entities.tip) do
		fh:write("tips:add("..math.round(e.xorigin)..","..math.round(e.yorigin)..","..q(e.text)..")\n")
	end

	if fh:close() then
		console:info("map", "saved %s/%s", self.path, filename)
		return true
	end
	return false
end


-- the name of a map started from "New Map" and not saved yet; it is made
-- from mapio.blank rather than read from a file
mapio.newmap = "(new map)"

-- a spawn on one platform
mapio.blank = [[
world.gravity = 2000
world.mapmusic = 0
world.mapambient = 0
world.maptitle = "unnamed map"
world.mapdescription = ""
world.nextmap = "title"
world.deadzone = 2000
world:settheme("sunny")
world:setbackground("mountains")
platforms:add(-300,0,600,80,true,false,false,0,0,false,0,1,2)
portals:add(-player.w/2,-player.h,"spawn")
]]


function mapio:loadmap(mapname)
	local loaded, chunk, err
	if mapname == self.newmap then
		loaded, chunk, err = true, loadstring(self.blank, "=" .. mapname)
	else
		loaded, chunk, err = pcall(love.filesystem.load, "maps/".. mapname)
	end
	if not loaded then chunk, err = nil, chunk end

	if chunk then
		local ok, runerr = pcall(chunk)
		if ok then
			--one line summary, eg; "loaded 1_act1.lua (coin=12 enemy=34 ...)"
			local counts = {}
			for group, list in pairs(world.entities) do
				if #list > 0 then counts[#counts+1] = group .. "=" .. #list end
			end
			table.sort(counts)
			local summary = ""
			for i, c in ipairs(counts) do
				summary = summary .. (i > 1 and " " or "") .. c
			end
			console:info("map", "loaded %s (%s)", mapname, summary)
			return true
		end
		err = runerr
	end

	console:error("map", "failed to load %s: %s", mapname, tostring(err))
	return false
end

--[[ broken
function mapio:getmaptitle(map)
	local filename = "maps/"..map
	local fh = love.filesystem.newFile(filename)

	if not fh:open("r") then
		local errortitle = "Error"
		local errormessage = "Unable to read the map '"..filename.."'\n"..
		love.window.showMessageBox(errortitle, errormessage, "error")
	end

	local file = fh:read()
	local key = string.match(file, "^world.maptitle = .*")
	fh:close()

end
--]]

function mapio:getmaps()
	-- built-in maps and saved ones together; a saved map replaces a
	-- built-in one of the same name
	return love.filesystem.getDirectoryItems("maps")
end


-- true if a map comes from the save directory, not the game's own maps
function mapio:issaved(map)
	return love.filesystem.getRealDirectory("maps/" .. map) == love.filesystem.getSaveDirectory()
end
