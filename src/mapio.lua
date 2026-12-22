-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team


-- A map is a call to each entity's add method, in its list's save order
-- (mapio:maptext writes them; entities:register gives each list's save
-- line), after its settings. It looks like Lua but is never run: mapdata
-- reads it, and only what mapio:check knows is done, so a map from anyone
-- is safe to load.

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
-- for the entities' save lines (entities:register)
mapio.quote = q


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

	fh:write(self:maptext())

	if fh:close() then
		console:info("map", "saved %s/%s", self.path, filename)
		return true
	end
	return false
end


-- strings joined, pairwise (not table.concat: tools.lua replaces it), so
-- each line isn't copied once for each line after it
local function join(parts)
	if #parts == 0 then return "" end
	while #parts > 1 do
		local merged = {}
		for i = 1, #parts, 2 do
			merged[#merged + 1] = parts[i] .. (parts[i + 1] or "")
		end
		parts = merged
	end
	return parts[1]
end


-- the map as it would be saved: its settings, then each entity as a call
-- that adds it again (entities:register); also the editor's undo steps
function mapio:maptext()
	local parts = {}
	local out = { write = function(_, s) parts[#parts + 1] = s end }

	out:write("world.gravity = ".. world.gravity .."\n")
	if world.mapmusic then
		out:write("world.mapmusic = ".. q(world.mapmusic) .."\n")
	end
	out:write("world.mapambient = "..world.mapambient.."\n")
	out:write("world.maptitle = ".. q(world.maptitle or "unnamed map") .."\n")
	out:write("world.mapdescription = ".. q(world.mapdescription or "") .."\n")
	out:write("world.nextmap = ".. q(world.nextmap or "title") .."\n")
	out:write("world.deadzone = ".. world.deadzone .."\n")
	out:write("world:setbackground("..q(world.background or "mountains")..")\n")
	if world.weather then
		out:write("world.weather = "..q(world.weather).."\n")
	end
	if world.nostars then out:write("world.nostars = true\n") end
	--every colour, in slot order, whether a theme's or the map's own
	for _, slot in ipairs(world.colourslots) do
		out:write("world:setcolour("..q(slot.key)..", "..q(world.colours[slot.key])..")\n")
	end


	--each entity as a call that adds it again (entities:register); while
	--play testing in the editor, as they were when it began (play moves
	--and breaks things), see editor:startplaytest
	out:write(mode == "editing" and not editing and editor.playtest or self:entitytext())

	return join(parts)
end


-- each entity's line, as a map file has them
function mapio:entitytext()
	local parts = {}
	entities:save({ write = function(_, s) parts[#parts + 1] = s end })
	return join(parts)
end


-- the name of a map started from "New Map" and not saved yet; it is made
-- from mapio.blank rather than read from a file
mapio.newmap = "(new map)"

-- a spawn on one platform (the player is 60x80)
mapio.blank = [[
world.gravity = 2000
world.mapambient = 0
world.maptitle = "unnamed map"
world.mapdescription = ""
world.nextmap = "title"
world.deadzone = 2000
world:setbackground("mountains")
world:setcolour("sky", "#4db3ff")
world:setcolour("accent", "#5cab4f")
world:setcolour("platform", "#ffb366")
world:setcolour("platform_top", "#5cab4f")
world:setcolour("platform_behind", "#785c36")
world:setcolour("platform_move", "#edab63")
world:setcolour("crate", "#e6d6b8")
platforms:add({ x = -300, y = 0, w = 600, h = 80, clip = true })
portals:add(-30,-80,"spawn")
]]


-- old maps kept their music as a number, an index into this list
local oldmusic = {
	"intense", "busy", "intro", "riverside", "exploration", "rainbow",
	"level_complete", "fight", "paradise", "happy", "grasslands",
	"raspberry_jam", "happysynth", "galacticfunk", "weaponchange",
}

-- old maps named their theme (world:settheme), and one of these brought its
-- own weather, unless the map chose one
local oldweather = { frost = "snow" }

-- settings a map sets that the game doesn't know go back to their defaults
-- (eg; a map from a newer or older version), each with a warning
local function checksettings(mapname)
	if type(world.mapmusic) == "number" and oldmusic[world.mapmusic] then
		-- an old map's track number: the track it named
		world.mapmusic = sound.musicdir .. oldmusic[world.mapmusic] .. ".ogg"
	elseif type(world.mapmusic) ~= "string" then
		-- none, or a number that names no track
		if world.mapmusic and world.mapmusic ~= 0 then
			console:warn("map", "%s: music %s is a number, not a file: none played", mapname, tostring(world.mapmusic))
		end
		world.mapmusic = nil
	end

	local id = world.mapambient
	if id ~= 0 and not (type(id) == "number" and sound.ambience[id]) then
		console:warn("map", "%s: no ambient sound %s: none played", mapname, tostring(id))
		world.mapambient = 0
	end

	if world.weather ~= nil then
		local known = false
		for _, kind in ipairs(weather.kinds) do
			if world.weather == kind then known = true end
		end
		if not known then
			console:warn("map", "%s: no weather %s: none", mapname, tostring(world.weather))
			world.weather = nil
		end
	end
	world.weather = world.weather or oldweather[world.preset]
	if world.weather == "none" then world.weather = nil end
end


-- the settings a map can have, and their types (mapmusic: a number in old
-- maps)
local settings = {
	gravity = "number", deadzone = "number", mapambient = "number",
	mapmusic = "string or number", maptitle = "string", mapdescription = "string",
	nextmap = "string", weather = "string", nostars = "boolean",
}

-- the world's methods a map can call (settheme: old maps)
local worldcalls = { settheme = true, setbackground = true, setcolour = true }


-- the entity module a map calls name, or nil
local function entitymodule(name)
	local module = rawget(_G, name)
	for _, def in pairs(entities.lists) do
		if module ~= nil and def.module == module then return module end
	end
end


-- is key one of the map's colours?
local function iscolour(key)
	for _, slot in ipairs(world.colourslots) do
		if slot.key == key then return true end
	end
	return false
end


-- what a map's text does, for mapio:run, or nil and an error if it isn't a
-- map or calls anything a map can't. A setting or colour that isn't known
-- (eg; a newer version's) is left out with a warning. Nothing is done yet
function mapio:check(text, name)
	local statements, err = mapdata.parse(text)
	if not statements then return nil, err end

	local todo = {}
	for _, s in ipairs(statements) do
		local line = mapdata.line(text, s.at)
		if s.set then
			local kind = s.object == "world" and settings[s.name]
			if s.object ~= "world" then
				return nil, ("line %d: a map can't set %s.%s"):format(line, s.object, s.name)
			elseif not kind then
				console:warn("map", "%s: line %d: no setting %s, left out", name, line, s.name)
			elseif not kind:find(type(s.value), 1, true) then
				console:warn("map", "%s: line %d: %s should be a %s, left out", name, line, s.name, kind)
			else
				todo[#todo + 1] = s
			end
		elseif s.object == "world" and worldcalls[s.name] then
			if s.name == "setcolour" and not iscolour(s.args[1]) then
				console:warn("map", "%s: line %d: no colour %s, left out", name, line, tostring(s.args[1]))
			else
				todo[#todo + 1] = s
			end
		else
			s.module = s.name == "add" and entitymodule(s.object)
			if not s.module then
				return nil, ("line %d: a map can't call %s:%s"):format(line, s.object, s.name)
			end
			todo[#todo + 1] = s
		end
	end
	return todo
end


-- do what mapio:check gave; true, or false and an error
function mapio:run(todo)
	return pcall(function()
		for _, s in ipairs(todo) do
			if s.set then
				world[s.name] = s.value
			else
				local object = s.module or world
				object[s.name](object, unpack(s.args, 1, s.n))
			end
		end
	end)
end


function mapio:loadmap(mapname)
	local text, todo, err
	if mapname == self.newmap then
		text = self.blank
	else
		text, err = love.filesystem.read("maps/" .. mapname)
	end
	if text then todo, err = self:check(text, mapname) end

	if todo then
		local ok, runerr = self:run(todo)
		if ok then checksettings(mapname) end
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


function mapio:getmaps()
	-- built-in maps and saved ones together; a saved map replaces a
	-- built-in one of the same name
	return love.filesystem.getDirectoryItems("maps")
end


-- true if a map comes from the save directory, not the game's own maps
function mapio:issaved(map)
	return love.filesystem.getRealDirectory("maps/" .. map) == love.filesystem.getSaveDirectory()
end
