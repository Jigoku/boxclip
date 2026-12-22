-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

entities = {}
local path = "entities/"

--[[
	The entity registry: everything the world, the map saver and the editor
	know about an entity list, given by the file that defines it, so a new
	entity type needs no game code outside its own file (docs/codemap.md
	must name the file, and a new list needs an instance in tests/paste.lua).

	entities:register(list, module, def) adds world.entities[list], an
	entity list kept by module (eg; "coin", coins). def:
		group        the group its entities carry (default: list)
		draworder    when world:draw calls module:draw(); drawn later is
		             picked first in the editor
		updateorder  when world:update calls module:update(dt), if it has
		             one; beforeplayer: updated before the player
		saveorder    when a map's entities of this list are saved, each as
		             the line save(e) returns (a call that adds it again),
		             or none if it returns nil
		tab          the browser tab its palette entries go in
		mmap         its colour on the editor's minimap, or a function(e)
		             returning one
		reset()      called when the world's entities are cleared
	and optional editor hooks, each given the entity:
		texture(e, dy)    the mouse wheel; return true if handled
		surface(e, dy)    the surface wheel; return true if handled
		rotate(e, notches) return true if handled (else the four ways)
		select(e)         it was selected
		attribute(e, dir, dt) [ / ] held (dir -1 or 1); return true if
		                  handled (else swing angle, travel or scroll speed)
		paste(e)          a copy of it was pasted
		label(e)          its name as the editor shows it (default: type or
		                  group)
		behind(e)         B over it (eg; a platform solid or one-way)
		link(e, target)   link mode (K, editor/link.lua) linked it to target,
		                  or to nothing (nil); return false and why (a
		                  line) to refuse
		links(e)          the entities it's linked to, for the lines the
		                  editor draws to them
	and shape, a module with refit(e), reshape(e) and unshape(e): shape mode
	(Q, editor/shape.lua) can give its entities an outline (as platforms)
	module:selectbounds(e) may give its fixed selectable area (editor:bounds)

	entities:palette(name, list, opts) adds a type to the editor's palette
	(editor.entities), placed into world.entities[list]. opts:
		place(x, y)        placed by a click at x, y
		drag(x, y, w, h)   or dragged out to size
		thumbarea          { w, h } dragged out for its thumbnail
		thumbsetup()       adds what its thumbnail shows it with (while
		                   thumbnails are drawn, editor.thumbnailing is true)
		subtitle()         the entity panel's second line (default: list)
--]]

entities.lists = {}   -- list name -> def
entities.groups = {}  -- group -> def

-- the registered lists with field key, ordered by it
local function ordered(key)
	local defs = {}
	for _, def in pairs(entities.lists) do
		if def[key] then defs[#defs + 1] = def end
	end
	table.sort(defs, function(a, b) return a[key] < b[key] end)
	return defs
end



-- the lists in draw, update and save order, and the order the editor
-- picks from: drawn on top first
function entities:sort()
	self.drawn = ordered("draworder")
	self.saved = ordered("saveorder")
	self.updated = {}
	for _, def in ipairs(ordered("updateorder")) do
		if def.module.update then table.insert(self.updated, def) end
	end
	editor.entorder = {}
	for i = #self.drawn, 1, -1 do
		table.insert(editor.entorder, self.drawn[i].list)
	end
end



function entities:register(list, module, def)
	assert(not self.lists[list], "duplicate entity list: " .. list)
	def.list = list
	def.module = module
	def.group = def.group or list
	self.lists[list] = def
	self.groups[def.group] = def
	self:sort()
	return def
end


function entities:palette(name, list, opts)
	local entry = opts or {}
	entry[1], entry[2] = name, list
	table.insert(editor.entities, entry)
	return entry
end


-- the definition of the list entity e belongs to, by its group
function entities:owner(e)
	return self.groups[e.group]
end


-- empty entity lists for a new map, as world.entities; what a list
-- keeps besides its entities is cleared too (reset)
function entities:newlists()
	local t = {}
	for list, def in pairs(self.lists) do
		t[list] = {}
		if def.reset then def.reset() end
	end
	return t
end


function entities:draw()
	for _, def in ipairs(self.drawn) do
		def.module:draw()
	end
end


-- the lists updated before the player (before true), or after it
function entities:update(dt, before)
	for _, def in ipairs(self.updated) do
		if (def.beforeplayer or false) == before then
			def.module:update(dt)
		end
	end
end


-- write each entity as a line of a map file (none for one whose save
-- gives nil, eg; a pickup dropped in play)
function entities:save(fh)
	for _, def in ipairs(self.saved) do
		for _, e in ipairs(world.entities[def.list]) do
			local line = def.save(e)
			if line then fh:write(line .. "\n") end
		end
	end
end


-- for a type's drawdebug (the debug view, and the editor): a box's
-- outline in colour, filled first in fill's colour if given
function entities:debugbox(x, y, w, h, colour, fill)
	if fill then
		love.graphics.setColor(fill)
		love.graphics.rectangle("fill", x, y, w, h)
	end
	love.graphics.setColor(colour)
	love.graphics.rectangle("line", x, y, w, h)
end


-- a file of the game's own, not one put in the save folder (never run)
local function ours(file)
	local info = love.filesystem.getInfo(file, "file")
	return info and love.filesystem.getRealDirectory(file) ~= love.filesystem.getSaveDirectory()
end


local files = love.filesystem.getDirectoryItems(path)
table.sort(files)

-- load all files in entities/ to allow drop-in modules
for i, file in ipairs(files) do
	local m = file:match("^([%w_]+)%.lua$")
	if m and ours(path .. file) and file ~= "init.lua" then
		console:debug("entity", "loading %s%s", path, m)

		require(path .. m)
	end

end


-- **** LOAD ENEMIES ****
local enemypath = "entities/enemies/"
local enemyfiles = love.filesystem.getDirectoryItems(enemypath)
table.sort(enemyfiles)

-- Load all files in "entities/enemies/" to allow drop-in modules
for i, file in ipairs(enemyfiles) do
	local m = file:match("^([%w_]+)%.lua$")
	if m and ours(enemypath .. file) and file ~= "init.lua" then
		console:debug("enemy", "loading %s%s", enemypath, m)
		require(enemypath .. m)
	end
end


return entities
