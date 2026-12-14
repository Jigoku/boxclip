-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

--[[
	editor binds (see editbinds.lua) or
	https://github.com/Jigoku/boxclip/wiki/Controls#editor-controls

	some may be undocumented, check this when adding help menu for editor
--]]

editor = {}
editing = false
require "editor/editbinds"

editor.mouse = {
	x = 0,
	y = 0,
	pressed  = { x=0, y=0 },
	released = { x=0, y=0 },
	old_pos  = { x=0, y=0 },

	--cursor drawing
	hotspotx = 6, --hotspot offset for image
	hotspoty = 4,
	cursors = textures:load("data/images/editor/cursor/"),
	cur = 1, --default cursor
}

-- Editor selection save
editor.is_selected = false
editor.entity_selected = {}

--editor settings
editor.entdir = 0				--rotation placement 0,1,2,3 = up,right,down,left
editor.entsel = 1				--current entity id for placement
editor.texturesel = 1			--texture slot to use for platforms
editor.surfacesel = 2			--surface slot to use for platforms (0 = none)
editor.showinfo = true			--display coordinates of entities
editor.showmmap = true			--show minimap
editor.showhelpmenu = false		--show helpmenu
editor.drawsel = false			--draw selection area
editor.gridscale = 1			--grid mode; 0 disables the overlay
editor.gridscalemax = 5
editor.gridunit = 10			--world units between snap points
editor.snapping = true			--entities snap to the grid (N); the grid shows either way
editor.gridfadepx = { 3, 8 }	--grid lines this close on screen: hidden, fully shown
editor.floatspeed = 1000		--editing floatspeed
editor.floatspeedboost = 2.0    --floatspeed multiplier
editor.maxcamerascale = 6		--maximum zoom
editor.mincamerascale = 0.1		--minimum zoom
editor.zoomstep = 1.1			--zoom factor per mouse wheel notch
editor.placing = false			--check if an entity is being placed
editor.dragging = false			--move the selected entity while the mouse is held
editor.entsizemin = 20			--minimum grid size per draggable entity
editor.attrrate = 120			--travel distance / scroll speed change per second ([ / ])
editor.attrdelay = 0.3			--with a grid, [ / ] held: seconds before travel steps repeat
editor.attrrepeat = 1 / 12		--and seconds between the repeats

--misc textures
editor.errortex = love.graphics.newImage("data/images/editor/error.png")

-- minimap
editor.mmapsize = 1/6 --minimap width and height, as a part of the screen's
editor.mmapzoom = 1/8 --minimap scale, as a part of the camera's
editor.mmapw = love.graphics.getWidth()*editor.mmapsize
editor.mmaph = love.graphics.getHeight()*editor.mmapsize
editor.mmapscale = camera.scale*editor.mmapzoom --follows the camera in update
editor.mmapcanvas = love.graphics.newCanvas( editor.mmapw, editor.mmaph )

-- texture preview
editor.texmenutexsize = 75
editor.texmenupadding = 10
editor.texmenuoffset = 2
editor.texmenutimer = 0
editor.texmenuduration = 2
editor.texmenuopacity = 0
editor.texmenufadespeed = 5
editor.texlist = {}

-- music track preview
editor.musicmenuopacity = 0
editor.musicmenufadespeed = 5
editor.musicmenutimer = 0
editor.musicmenuduration = 4

--placable entities, shown in the entity browser (editor/browser.lua);
--each entity file adds its own with entities:palette (entities/init.lua)
editor.entities = {}


-- a newly loaded map starts with the platform picked for placing
function editor:defaultentity()
	for i, entry in ipairs(self.entities) do
		if entry[1] == "platform" then self.entsel = i return end
	end
end

-- allow themes to be added by simply placing a theme.lua file
function editor:getthemes()
	local files = love.filesystem.getDirectoryItems( "themes/" )
	local themes = {}
	for i,f in ipairs(files) do
		table.insert(themes, f:match("^(.+).lua$"))
	end
	table.sort(themes)

	return themes
end
editor.themes = editor:getthemes()


function editor:showtexmenu(textures, selected, none)
	--make the texture browser display visible; selected is the slot
	--marked, none shows a slot 0 for "no texture"
	self.texlist = textures
	self.texmenusel = selected
	self.texmenunone = none
	self.texmenutimer = self.texmenuduration
	self.texmenuopacity = 1
end


function editor:showmusicmenu()
	--make the music menu display visible
	self.musicmenuopacity = 1
	self.musicmenutimer = self.musicmenuduration
end


function editor:settexture(dy)
	local list, _, e = self:selected()
	local def = list and entities.lists[list]

	if not (def and def.texture and def.texture(e, dy)) then
		--empty list
		self.texturesel = 1
		self:showtexmenu({ nil }, self.texturesel)
	end
end


-- the grass (or snow, ...) along a platform's top; 0 for none
function editor:setsurface(dy)
	local list, _, e = self:selected()
	local def = list and entities.lists[list]

	if not (def and def.surface and def.surface(e, dy)) then
		self:showtexmenu({ nil }, 1)
	end
end


function editor:resize(w, h)
	self.mmapw = w * self.mmapsize
	self.mmaph = h * self.mmapsize
	self.mmapcanvas = love.graphics.newCanvas(self.mmapw, self.mmaph)
end


function editor:update(dt)
	--update world before anything else
	if self.paused and editing then
		--only update these when paused (P pauses editing, not play testing)
		world:followrate(dt)
		camera:update(dt)
		player:update(dt)
		camera:follow(player.x+player.w/2, player.y+player.h/2)
		-- what's in view is counted again as it draws (world:update does
		-- this when not paused)
		world.collision = 0
	else
		world:update(dt)
	end

	self:updatesave(dt)

	-- the camera moved under a still mouse: the pointer is elsewhere now
	local c = self.mouse.camera
	if editing and not self:modal() and c
	and (c[1] ~= camera.x or c[2] ~= camera.y or c[3] ~= camera.scale) then
		self:pointat(self.mouse.screen[1], self.mouse.screen[2])
		if self.shaping then self:shapemoved() end
	end

	--update active entity selection (not under the save prompt or settings)
	if not self:modal() then self:selection() end
	self:updateshape(dt)
	self:updatelink()

	--adjust mmap scale
	self.mmapscale = camera.scale*self.mmapzoom

	self:updatebrowser(dt)

	--texture browser display
	self.texmenutimer = math.max(0, self.texmenutimer - dt)

	if self.texmenutimer == 0 then
		if self.texmenuopacity > 0 then
			self.texmenuopacity = math.max(0,self.texmenuopacity - self.texmenufadespeed * dt)
		end
	end

	--music browser display
	self.musicmenutimer = math.max(0, self.musicmenutimer - dt)

	if self.musicmenutimer == 0 then
		if self.musicmenuopacity > 0 then
			self.musicmenuopacity = math.max(0,self.musicmenuopacity - self.musicmenufadespeed * dt)
		end
	end

	self.placing = love.mouse.isDown(1)
end


-- T: the theme after the map's own, in name order; a new theme starts
-- from its own colours, as in the map settings
function editor:settheme()
	local n = 1
	for i, t in ipairs(self.themes) do
		if t == world.theme then n = i % #self.themes + 1 end
	end
	world.colours = {}
	world:settheme(self.themes[n])
end


function editor:warn(func)
	if not func then
		console:warn("editor", "action cannot be performed on selected entity")
	end
end


function editor:syncentity(entity)
	if entity and entity.shape then
		collision:updateShape(entity)
	end
end

function editor:moveSelected(dx, dy)
	local entity = self.entity_selected
	-- entity_selected is {} once the selection is removed or cleared
	if not entity or not entity.x then return end

	entity.x = entity.x + dx
	entity.y = entity.y + dy
	if entity.xorigin then entity.xorigin = entity.xorigin + dx end
	if entity.yorigin then entity.yorigin = entity.yorigin + dy end
	self:syncentity(entity)
end

-- move the pointer (and the real mouse) with a nudged entity, so the
-- entity stays under it and selected
function editor:nudgepointer(dx, dy)
	local m = self.mouse
	m.x, m.y = m.x + dx, m.y + dy
	if m.rawx then m.rawx, m.rawy = m.rawx + dx, m.rawy + dy end
	local sx, sy = love.mouse.getPosition()
	love.mouse.setPosition(sx + dx * camera.scale, sy + dy * camera.scale)
	if m.screen then m.screen = { m.screen[1] + dx * camera.scale, m.screen[2] + dy * camera.scale } end
end


-- the entities as play testing begins (F1, or a map loaded into the
-- editor): what saving and undo keep while it goes on (mapio:maptext)
editor.playtest = nil

function editor:startplaytest()
	self.playtest = mapio:entitytext()
end


-- as play testing begins (called while still editing), the player is
-- dropped centred on the pointer, if it is over the map (in the window,
-- not on the key strip or toolbar)
function editor:dropplayer()
	if not love.window.hasMouseFocus() then return end
	local mx, my = love.mouse.getPosition()
	if self:overkeystrip(mx, my) or self:overtoolbar(mx, my) then return end
	local x, y = self:mouseworld(mx, my)
	player.x, player.y = x - player.w / 2, y - player.h / 2
	player.newX, player.newY = player.x, player.y
	self:syncentity(player)
end


-- what a key strip binding does, by its key or a click on the strip
function editor:runbind(name)
	if name == "edittoggle" then
		if editing then self:dropplayer() end
		editing = not editing
		if not editing then self:startplaytest() end
		player.xvel = 0
		player.yvel = 0
		player.angle = 0
		player.jumping = false
		player.xvelboost = 0
		self:clearsel()
	elseif name == "mapsettings" then
		self:opensettings()
	elseif name == "savemap" then
		self:opensave()
	end
end


function editor:keypressed(key)
	if self:undokey(key) then return end

	if key == self.binds.edittoggle then self:runbind("edittoggle") end

	-- map settings and saving, editing or play testing
	if key == self.binds.savemap then self:runbind("savemap") end
	if key == self.binds.mapsettings then self:runbind("mapsettings") end

	if key == self.binds.helptoggle then
		self.showhelpmenu = not self.showhelpmenu
		self.helpscroll = 0
	end
	if key == self.binds.maptoggle then self.showmmap = not self.showmmap end

	--free roaming
	if editing then
		if key == self.binds.entselup then self.entsel = math.min(#self.entities, self.entsel + 1) end
		if key == self.binds.entseldown then self.entsel = math.max(1, self.entsel - 1) end
		if key == self.binds.pause then self.paused = not self.paused end
		if key == self.binds.shape then self:startshape() end
		if key == self.binds.link then self:startlink() end
		if key == self.binds.delete then self:remove() end
		if key == self.binds.entcopy then self:copy() end
		if key == self.binds.entpaste then self:paste() end
		if key == self.binds.backgroundtoggle then self.checker = not self.checker end
		if key == self.binds.entbrowser then self:openbrowser() end
		if key == self.binds.flip then self:flip() end
		if key == self.binds.behind then self:behind() end
		if key == self.binds.guidetoggle then
			self.gridscale = (self.gridscale + 1) % (self.gridscalemax + 1)
		end
		if key == self.binds.snaptoggle then self:togglesnap() end
		if key == self.binds.respawn then self:sendtospawn() end
		if key == self.binds.showinfo then self.showinfo = not self.showinfo end

		if key == self.binds.musicprev then
			world.mapmusic = sound:stepmusic(world.mapmusic, -1)

			self:showmusicmenu()
			sound:playbgm(world.mapmusic)
			sound:playambient(world.mapambient)
		end

		if key == self.binds.musicnext then
			world.mapmusic = sound:stepmusic(world.mapmusic, 1)

			self:showmusicmenu()
			sound:playbgm(world.mapmusic)
			sound:playambient(world.mapambient)
		end


		if key == self.binds.themecycle then self:settheme() end


		-- a numpad key nudges the selected entity one grid step along each
		-- held direction (not while dragging: the mouse moves it then)
		-- (snapping: its anchor to the next grid line)
		local b = self.binds
		local nudge = key == b.moveup or key == b.movedown or key == b.moveleft or key == b.moveright
		if nudge and self.is_selected and not self.dragging then
			local step = self:snapsize()
			if step <= 0 then step = self.gridunit end
			local ax, ay = self:anchor(self.entity_selected)
			local nx, ny = ax, ay
			if love.keyboard.isDown(self.binds.moveup) then ny = self:stepfrom(ay, -1, step) end
			if love.keyboard.isDown(self.binds.movedown) then ny = self:stepfrom(ay, 1, step) end
			if love.keyboard.isDown(self.binds.moveleft) then nx = self:stepfrom(ax, -1, step) end
			if love.keyboard.isDown(self.binds.moveright) then nx = self:stepfrom(ax, 1, step) end
			local dx, dy = nx - ax, ny - ay

			if dx ~= 0 or dy ~= 0 then
				self:moveSelected(dx, dy)
				self:nudgepointer(dx, dy)
			end

			return true
		end
	end
end


function editor:checkkeys(dt)
	-- a hold of [ / ] is one undo step
	local attr = love.keyboard.isDown(self.binds.decmovedist, self.binds.incmovedist)
		and not (console.active or self:modal())
	if attr and not self.attrheld then
		self.attrheld = true
		self.attrtime, self.attrsteps = 0, 0
		self:beginchange("attribute")
	elseif not attr and self.attrheld then
		self.attrheld = false
		self:endchange()
	end
	if console.active or self:modal() then return end

	local multiplier = 1
	if love.keyboard.isDown(self.binds.cameraboost) then
		multiplier = self.floatspeedboost
	end
	local distance = self.floatspeed * multiplier / camera.scale * dt
	local dx, dy = 0, 0
	if love.keyboard.isDown(self.binds.right) then dx = distance end
	if love.keyboard.isDown(self.binds.left) then dx = -distance end
	if love.keyboard.isDown(self.binds.up) then dy = -distance end
	if love.keyboard.isDown(self.binds.down) then dy = distance end

	if dx ~= 0 or dy ~= 0 then
		player.x = player.x + dx
		player.y = player.y + dy
		player.newX = player.x
		player.newY = player.y
		self:syncentity(player)
	end

	if love.keyboard.isDown(self.binds.decmovedist) then
		self:setattribute(-1,dt)
	end
	if love.keyboard.isDown(self.binds.incmovedist) then
		self:setattribute(1,dt)
	end
end


-- [ / ] adjust the selected entity: swing angle, travel distance or scroll speed
function editor:setattribute(dir,dt)
	if self.shaping then return end
	-- travel and scroll speed change by attrrate a second in whole units,
	-- carrying the remainder, so values stay whole at any frame rate
	self.attrcarry = (self.attrcarry or 0) + dir * self.attrrate * dt
	local step = self.attrcarry >= 0 and math.floor(self.attrcarry) or math.ceil(self.attrcarry)
	self.attrcarry = self.attrcarry - step

	-- with a grid, travel steps by whole snap steps instead: one as the key
	-- goes down, then repeating after attrdelay while held
	local size = self:snapstep()
	local snapsteps = 0
	if size > 0 then
		self.attrtime = (self.attrtime or 0) + dt
		local due = 1 + math.floor(math.max(0, self.attrtime - self.attrdelay) / self.attrrepeat)
		snapsteps = due - (self.attrsteps or 0)
		self.attrsteps = due
	end
	-- travel from d, by step, or with a grid by snapsteps snap steps (the
	-- first landing on the grid), at least min
	local function travel(d, min)
		if size <= 0 then return math.max(min, d + step) end
		if snapsteps == 0 then return d end
		local on = d / size
		on = dir > 0 and math.floor(on) or math.ceil(on)
		return math.max(min, (on + dir * snapsteps) * size)
	end

	local _, _, e = self:selected()
	if not e then return end

	local def = entities:owner(e)
	if def and def.attribute and def.attribute(e, dir, dt) then return end

	if e.swing then
		-- from the resting angle: after play testing, angle is
		-- wherever the swing stopped
		local base = e.angleorigin or e.angle
		e.angleorigin = math.max(0,math.min(math.pi,base - dir*2 *dt))
		e.angle = e.angleorigin

	elseif e.movex then
		e.movedist = travel(e.movedist, e.w)

	elseif e.movey then
		-- crushers may travel less than their height, others may not
		e.movedist = travel(e.movedist, e.type == "crusher" and 0 or e.h)

	elseif e.scrollspeed then
		e.scrollspeed = e.scrollspeed + step
	end
end


function editor:wheelmoved(dx, dy)
	if self.settings then self:settingswheel(dy) end
	if self.browser then self:browserwheel(dy) end
	if self.showhelpmenu then self:helpscrollby(-dy * self:helplayout().rowh * 3) end
	if self:modal() then return end
    if love.keyboard.isDown(self.binds.camera) then
		--camera zoom
		self:zoom(dy)

	elseif love.keyboard.isDown(self.binds.texturesel) then
		--change entity texture
		self:settexture(dy)

	elseif love.keyboard.isDown(self.binds.surfacesel) then
		--change platform surface
		self:setsurface(dy)

	elseif love.keyboard.isDown(self.binds.rotate) then
		--rotate an entity
		self:rotate(dy)
	else
		--step through the placable entities
		self.entsel = math.max(1,math.min(#self.entities,self.entsel - dy))

	end
end


-- zoom by zoomstep per wheel notch, keeping the map point under the mouse
-- pointer still. The camera follows the player in the editor, so both move.
-- While play testing (edit toggle off) the player is a real one, so it
-- stays put (moving it could put it inside a platform), and the zoom is
-- about the player
function editor:zoom(notches)
	local mx, my = love.mouse.getPosition()
	local before_x, before_y = camera:toWorldCoords(mx, my)
	camera.scale = math.max(self.mincamerascale, math.min(self.maxcamerascale,
		camera.scale * self.zoomstep ^ notches))
	if not editing then return end
	local after_x, after_y = camera:toWorldCoords(mx, my)

	local dx, dy = before_x - after_x, before_y - after_y
	camera.x, camera.y = camera.x + dx, camera.y + dy
	player.x, player.y = player.x + dx, player.y + dy
	player.newX, player.newY = player.x, player.y
	self:syncentity(player)
end


function editor:mouseworld(x, y)
	return camera:toWorldCoords(x, y)
end

function editor:mousepressed(x,y,button)
	--a press is only ever the toolbar's or a form's until its own release
	self.toolbarpress, self.modalpress, self.linkpress = nil, nil, false
	--a press under a form is the form's, and so is its release, even if
	--the press closed the form (Cancel, Save)
	if self:modal() then
		self.modalpress = true
		if self.settings then self:settingspressed(x, y, button)
		elseif self.browser then self:browserpressed(x, y, button)
		elseif self.prompt and button == 1 and ui.over(self.promptclose, x, y) then self:closesave()
		elseif self.showhelpmenu and button == 1 and ui.over(self.helpclose, x, y) then self.showhelpmenu = false
		elseif self.showhelpmenu and button == 1 and self:overhelpbar(x, y) then
			self.helpdrag = true
			self:helpscrollto(y)
		end
		return
	end

	-- a press on the key strip is its own (a key's does what the key does),
	-- and so is the release; editing or play testing
	local strip = self:overkeystrip(x, y)
	if strip then
		self.toolbarpress = true
		if button == 1 and strip ~= true then self:runbind(strip.bind) end
		return
	end
	if not editing then return end

	-- a press on the toolbar is its own (it does nothing), and so is the release
	if self:overtoolbar(x, y) then
		self.toolbarpress = true
		return
	end

	local world_x, world_y = self:mouseworld(x, y)
	if self.shaping then
		self:shapepressed(world_x, world_y, button)
		return
	end
	if self.linking then
		self:linkpressed(button)
		return
	end
	self.mouse.pressed.x = self:snap(world_x)
	self.mouse.pressed.y = self:snap(world_y)
	self.mouse.old_pos.x = self.mouse.pressed.x
	self.mouse.old_pos.y = self.mouse.pressed.y
	self.dragging = button == 1 and self.is_selected
	-- where the drag started: the entity's anchor and the pointer (raw),
	-- so it moves with the pointer, its anchor snapped to the grid
	if self.dragging then
		local ax, ay = self:anchor(self.entity_selected)
		self.draganchor = { x = ax, y = ay, mx = world_x, my = world_y }
	end
end


function editor:mousereleased(x,y,button)
	--check if we have selected a draggable entity, then place if necessary
	if self.settings then self:settingsreleased() end
	self.helpdrag = false
	local modal, toolbar = self.modalpress, self.toolbarpress
	self.modalpress, self.toolbarpress = nil, nil
	if modal or toolbar or self:modal() then return end
	if not editing then return end
	-- the release of a press that linked (or of one while linking)
	if self.linkpress or self.linking then
		self.linkpress = false
		return
	end
	if self.shaping then
		self:shapereleased(self:mouseworld(x, y))
		return
	end

	local world_x, world_y = self:mouseworld(x, y)
	self.mouse.released.x = self:snap(world_x)
	self.mouse.released.y = self:snap(world_y)

	self.drawsel = false
	self.dragging = false

	if button == 1 then
		if self:isdraggable() then
			self:placedraggable(self.mouse.pressed.x, self.mouse.pressed.y, self.mouse.released.x, self.mouse.released.y)
		end

		if self.mouse.pressed.x == self.mouse.released.x
		and self.mouse.pressed.y == self.mouse.released.y then

			-- clicking an entity of the type being placed does not stack a copy
			if self.is_selected and self:sametype(self.entity_selected, self.selectedlist, self.entities[self.entsel]) then
				return true
			end

			self:place(self.mouse.released.x, self.mouse.released.y)

			return true
		end
	end

	if button == 2 then
		self:remove()
		return true
	end
	--reorder entity (sendtoback)
	if button == 3 then
		local list, n = self:selected()
		if list then
			world:sendtoback(world.entities[list],n)
			return true
		end
	end
end


-- place one of the selected palette type (not a dragged out one) at x, y
function editor:place(x, y)
	local entry = self.entities[self.entsel]
	if entry.place then entry.place(x, y) end
end


-- the box the selected palette type takes when placed at 0,0, as
-- x, y, w, h, or nil; measured by placing one into empty entity lists, so
-- the map is untouched, and kept per type and direction
editor.placeboxes = {}

-- empty entity lists in place of the map's, to place things into without
-- touching it (placebox, thumbnails): returns them, and a function that
-- puts the map's back and frees the collision shapes of what was placed
function editor:sandbox()
	local real, empty = world.entities, {}
	for name in pairs(real) do empty[name] = {} end
	world.entities = empty
	return empty, function()
		world.entities = real
		for _, list in pairs(empty) do
			for _, e in ipairs(list) do
				if e.shape then collision:removeShape(e) end
			end
		end
	end
end


function editor:placebox()
	local key = self.entsel .. ":" .. self.entdir
	local box = self.placeboxes[key]
	if box == nil then
		box = false
		local empty, restore = self:sandbox()
		local ok, err = pcall(self.place, self, 0, 0)
		restore()
		if not ok then console:warn("editor", "placebox: %s", tostring(err)) end
		for _, list in pairs(empty) do
			local e = list[1]
			if e and e.w and e.h then
				-- as the selection box will show it (a moving entity's
				-- whole path)
				box = { self:bounds(e) }
			end
		end
		self.placeboxes[key] = box
	end
	if box then return box[1], box[2], box[3], box[4] end
end


-- true if entity e, kept in world.entities[list], is of the type that
-- palette entry ent ({name, list}) places
function editor:sametype(e, list, ent)
	if not e or not ent or list ~= ent[2] then return false end
	if not e.type or e.type == ent[1] then return true end
	-- a type the palette has no entry for in this list (eg; a crate's contents)
	for _, other in ipairs(self.entities) do
		if other[2] == list and other[1] == e.type then return false end
	end
	return true
end


function editor:sendtospawn()
	for _, portal in ipairs(world.entities.portal) do
		if portal.type == "spawn" then
			player.x = portal.x
			player.y = portal.y
			player.newX = player.x
			player.newY = player.y
			self:syncentity(player)
			camera.x = player.x + player.w / 2
			camera.y = player.y + player.h / 2
			break
		end
	end
	camera.scale = 1
end


function editor:placedraggable(x1,y1,x2,y2)
	-- do not place entity if a selection is active
	if self.is_selected then return false end

	-- this function is used for placing entities which
	-- can be dragged/resized when placing
	local entry = self.entities[self.entsel]
	if entry.drag then entry.drag(self:dragarea(x1, y1, x2, y2)) end
end


-- the area dragged out between two corners, in any direction, as x, y, w, h;
-- at least entsizemin each way, so the entity can still be selected
function editor:dragarea(x1, y1, x2, y2)
	local x, y = math.min(x1, x2), math.min(y1, y2)
	local w = math.max(self.entsizemin, math.abs(x2 - x1))
	local h = math.max(self.entsizemin, math.abs(y2 - y1))
	return x, y, w, h
end


function editor:draw()
	-- the editor's windows in their own dark grey material
	local material = ui.theme.material
	ui.theme.material = ui.theme.materials.editor


	--interactive editing
	if editing then

		camera:attach()
			self:drawshapefog()
			self:drawgrid()
			if not self.shaping then self:drawlinks() end
			if self.shaping then
				self:drawshape()
			else
				self:drawpivots()
				self:drawselbox()
			end
			self:drawcursor()
		camera:detach()


		if world.collision == 0 then
			--notify keybind for camera reset when
			--no entities are in view
			ui.toast({ "Nothing in view:", { key = self.binds.respawn:upper() }, "resets the camera" },
				love.graphics.getWidth() / 2, love.graphics.getHeight() - 70 - self.toolbarh, 1, ui.theme.fonts.body)
		end

		self:drawentpanel()
		self:drawmusicmenu()
		self:drawtexturesel()
	end

	if self.showmmap then self:drawmmap() else self:drawmmappanel() end
	self:drawstatus()
	self:drawkeystrip()
	self:drawtoolbar()
	self:drawshapehint()

	-- selected entity's info, next to the cursor and above the panels
	if editing then
		local x, y = camera:toCameraCoords(self.mouse.rawx or self.mouse.x, self.mouse.rawy or self.mouse.y)
		self:drawinfo(x + 40, y + 60)
	end

	if self.showhelpmenu then self:drawhelpmenu() end

	self:drawbrowser()
	self:drawsettings()
	self:drawsaveprompt()

	-- the pointer, above a form, where the mouse is
	if self:modal() then
		local x, y = love.mouse.getPosition()
		love.graphics.setColor(1,1,1,1)
		love.graphics.draw(self.mouse.cursors[1], x-self.mouse.hotspotx, y-self.mouse.hotspoty)
	end
	ui.theme.material = material
end


function editor:removeall(group,type)
	for _, entity_list in pairs(world.entities) do
		for i, entity in ripairs(entity_list) do
			if entity.group == group and entity.type == type then
				if entity.shape then collision:removeShape(entity) end
				table.remove(entity_list, i)
			end
		end
	end
end


function editor:remove()
	--removes the currently selected entity from the world
	local list, n, e = self:selected()
	if not list then return end

	if e.shape then collision:removeShape(e) end
	table.remove(world.entities[list],n)
	console:debug("editor", "%s#%d removed", e.group, n)
	self.selbox = nil
	self:clearsel()
end


function editor:flip()
	local _, n, e = self:selected()
	if not (e and e.editor_canflip) then return end

	e.flip = not e.flip
	console:debug("editor", "%s#%d flipped", e.group, n)
	self:clearsel()
end


-- degrees a prop turns per wheel notch, and with cameraboost held
editor.rotatestep = 15
editor.rotatestepfine = 1

function editor:rotate(dy)
	--set rotation value for the entity
	local _, n, e = self:selected()
	if not (e and e.editor_canrotate) then return end

	-- dy wheel notches (a fast wheel gives more than one)
	local notches = math.floor(dy + 0.5)

	local def = entities:owner(e)
	if def and def.rotate and def.rotate(e, notches) then
		self:syncentity(e)
		console:debug("editor", "%s#%d rotated angle=%s", e.group, n, tostring(e.angle))
		self:clearsel()
		return
	end

	--four directions, 0,1,2,3 at 90degree angles; springs and spikes
	--act on the direction they face
	e.dir = (e.dir + notches) % 4
	if e.dirorigin then e.dirorigin = e.dir end

	-- an odd number of quarter turns swaps width and height
	if notches % 2 == 1 then
		e.w, e.h = e.h, e.w
	end
	self:syncentity(e)

	console:debug("editor", "%s#%d rotated dir=%s", e.group, n, e.dir)
	self:clearsel()
end


function editor:copy()
	local list, n, e = self:selected()
	if not list then return end

	console:debug("editor", "copied %s#%d", list, n)
	-- as it is now: changing or removing it later doesn't change the paste
	self.clipboard = table.deepcopy(e)
	self.clipboard.shape = nil
	-- the list the entity lives in; not always its group name
	-- (eg; coins are kept in "coin" but have group "coins")
	self.clipboardlist = list
	return true
end


function editor:paste()
	if not self.clipboard then return end

	if type(self.clipboard) ~= "table" then return end
	-- each paste its own copy, subtables (eg; outline points) and all
	local p = table.deepcopy(self.clipboard)

	p.x = self:snap(self.mouse.x)
	p.y = self:snap(self.mouse.y)
	p.selected = false
	p.shape = nil
	p.shape_w = nil
	p.shape_h = nil
	if p.xorigin then p.xorigin = p.x end
	if p.yorigin then p.yorigin = p.y end
	local def = entities.lists[self.clipboardlist]
	if def and def.paste then def.paste(p) end

	local list = world.entities[self.clipboardlist]
	table.insert(list, p)
	if p.w and p.h then collision:newShape(p, p.group) end
	console:debug("editor", "pasted %s#%d", self.clipboardlist, #list)
end


-- drag the selected entity: its anchor follows the pointer from where the
-- drag started, snapped to the grid (whole units with snapping off)
function editor:mouse_move_entity()
	local d, e = self.draganchor, self.entity_selected
	if d and e and e.x then
		local tx = d.x + (self.mouse.rawx or self.mouse.x) - d.mx
		local ty = d.y + (self.mouse.rawy or self.mouse.y) - d.my
		if self:snapstep() > 0 then
			tx, ty = self:snap(tx), self:snap(ty)
		else
			tx, ty = math.round(tx), math.round(ty)
		end
		local ax, ay = self:anchor(e)
		self:moveSelected(tx - ax, ty - ay)
	else
		self:moveSelected(self.mouse.x - self.mouse.old_pos.x, self.mouse.y - self.mouse.old_pos.y)
	end
	self.mouse.old_pos.x = self.mouse.x
	self.mouse.old_pos.y = self.mouse.y
end

-- the pointer's world position from screen x, y: snapped (where the
-- cursor is drawn) and not (rawx, rawy); and where on screen, with what
-- camera, so a camera that moves under a still mouse (eg; panning with
-- the keys) has it taken again (editor:update)
function editor:pointat(x, y)
	local world_x, world_y = self:mouseworld(x, y)
	self.mouse.x, self.mouse.y = self:snap(world_x), self:snap(world_y)
	self.mouse.rawx, self.mouse.rawy = world_x, world_y
	self.mouse.screen = { x, y }
	self.mouse.camera = { camera.x, camera.y, camera.scale }
end


function editor:mousemoved(x,y,dx,dy)
	if self.settings then self:settingsdrag(x, y) end
	if self.browser then self:browserhover(x, y) end
	if self.helpdrag then self:helpscrollto(y) end
	if not editing or self:modal() then return end

	self.mouse.old_pos.x = self.mouse.x
	self.mouse.old_pos.y = self.mouse.y

	self:pointat(x, y)

	if self.shaping then
		self:shapemoved()
		return
	end

	if self.dragging and not love.mouse.isDown(1) then
		self.dragging = false
	end

	if self.dragging and love.mouse.isDown(1) then
		self.drawsel = false
		self:mouse_move_entity()
	else
		self.drawsel = love.mouse.isDown(1)
	end

end


require "editor/snap"
require "editor/selection"
require "editor/draw/grid"
require "editor/draw/selection"
require "editor/draw/status"
require "editor/saveprompt"
require "editor/mapsettings"
require "editor/browser"
require "editor/toolbar"
require "editor/help"
require "editor/shape"
require "editor/link"
require "editor/undo"


-- true while a window (save prompt, map settings, entity browser, help)
-- has the keys and mouse
function editor:modal()
	return self.prompt ~= nil or self.settings ~= nil or self.browser ~= nil or self.showhelpmenu
end


-- a key while the help window is open: it or Escape closes it; the
-- arrows, Page Up / Down, Home and End scroll it
function editor:helpkey(key)
	if key == "escape" or key == self.binds.helptoggle then
		self.showhelpmenu = false
		return
	end
	local l = self:helplayout()
	if key == "down" then self:helpscrollby(l.rowh)
	elseif key == "up" then self:helpscrollby(-l.rowh)
	elseif key == "pagedown" then self:helpscrollby(l.view.h - l.rowh)
	elseif key == "pageup" then self:helpscrollby(-(l.view.h - l.rowh))
	elseif key == "home" then self.helpscroll = 0
	elseif key == "end" then self.helpscroll = l.max end
end
