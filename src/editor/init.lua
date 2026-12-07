-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2015 - 2022 Ricky Thomson and the Boxclip development team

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
editor.themesel = 1				--world theme/pallete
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


-- allow themes to be added by simply placing a theme.lua file
function editor:getthemes()
	local files = love.filesystem.getDirectoryItems( "themes/" )
	local themes = {}
	for i,f in ipairs(files) do
		table.insert(themes, f:match("^(.+).lua$"))
	end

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


-- a short message at the top of the screen (the "saved" toast)
function editor:toast(text, time)
	self.saved = { text = text, time = time or 2 }
end


-- N: entities snap to the grid, or move freely (the grid still shows)
function editor:togglesnap()
	self.snapping = not self.snapping
	self:toast("Snapping: " .. (self.snapping and "on" or "off"))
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
	if self.paused then
		--only update these when paused
		world:followrate(dt)
		camera:update(dt)
		player:update(dt)
		camera:follow(player.x+player.w/2, player.y+player.h/2)
	else
		world:update(dt)
	end

	self:updatesave(dt)

	--update active entity selection (not under the save prompt or settings)
	if not self:modal() then self:selection() end
	self:updateshape(dt)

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


function editor:settheme()
	world.theme = self.themes[self.themesel]
	world:settheme(world.theme)

	self.themesel = self.themesel +1
	if self.themesel > #self.themes then self.themesel = 1 end
end


function editor:warn(func)
	if not func then
		console:warn("editor", "action cannot be performed on selected entity")
	end
end



function editor:clearsel()
	for _, group_name in ipairs(self.entorder) do
		for _, entity in ipairs(world.entities[group_name]) do
			entity.selected = false
		end
	end

	self.is_selected = false
	self.entity_selected = {}
	self.selectedlist = nil
	self.dragging = false
end

-- the selected entity, as found by selection(): its list name, its index
-- in world.entities[list], and the entity; nothing if none is selected
function editor:selected()
	local e, list = self.entity_selected, self.selectedlist
	if not (self.is_selected and e and list and world.entities[list]) then return end
	for i, other in ipairs(world.entities[list]) do
		if other == e then return list, i, e end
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
end


function editor:keypressed(key)
	if self:undokey(key) then return end

	if key == self.binds.edittoggle then
		editing = not editing
		player.xvel = 0
		player.yvel = 0
		player.angle = 0
		player.jumping = false
		player.xvelboost = 0

		self:clearsel()

	end

	if key == self.binds.helptoggle then self.showhelpmenu = not self.showhelpmenu end
	if key == self.binds.maptoggle then self.showmmap = not self.showmmap end

	--free roaming
	if editing then
		if key == self.binds.entselup then self.entsel = math.min(#self.entities, self.entsel + 1) end
		if key == self.binds.entseldown then self.entsel = math.max(1, self.entsel - 1) end
		if key == self.binds.pause then self.paused = not self.paused end
		if key == self.binds.shape then self:startshape() end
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
		if key == self.binds.savemap then self:opensave() end
		if key == self.binds.mapsettings then self:opensettings() end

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


		-- nudge the selected entity one grid step along each held direction
		-- (not while dragging: the mouse moves it then)
		-- (snapping: its anchor to the next grid line)
		if self.is_selected and not self.dragging then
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


function editor:snapsize()
	return self.gridscale * self.gridunit
end

-- how visible the grid is, 0 - 1: it fades out as zooming out brings its
-- lines closer than gridfadepx[2] pixels apart, and is gone (not drawn)
-- at gridfadepx[1]
function editor:gridfade()
	local apart = self:snapsize() * camera.scale
	local low, high = self.gridfadepx[1], self.gridfadepx[2]
	return math.max(0, math.min(1, (apart - low) / (high - low)))
end


-- the snap step in use: the grid's, or 0 with no grid or snapping off (N)
function editor:snapstep()
	return self.snapping and self:snapsize() or 0
end

function editor:snap(value)
	local size = self:snapstep()
	if size <= 0 then return value end
	return math.floor(value / size + 0.5) * size
end

-- an entity's anchor, the point that snaps to the grid as it moves: its
-- top left (where it starts, for a mover; a swing's pivot)
function editor:anchor(e)
	return e.xorigin or e.x, e.yorigin or e.y
end

-- the next grid line from a, a whole snap step on in direction dir (1 or
-- -1), or a step of size on from a with snapping off
function editor:stepfrom(a, dir, size)
	local step = self:snapstep()
	if step <= 0 then return a + dir * size end
	local on = a / step
	on = dir > 0 and math.floor(on + 1e-9) or math.ceil(on - 1e-9)
	return (on + dir) * step
end

function editor:mouseworld(x, y)
	return camera:toWorldCoords(x, y)
end

function editor:mousepressed(x,y,button)
	--a press under a form is the form's, and so is its release, even if
	--the press closed the form (Cancel, Save)
	if self:modal() then
		self.modalpress = true
		if self.settings then self:settingspressed(x, y, button)
		elseif self.browser then self:browserpressed(x, y, button)
		elseif self.prompt and button == 1 and ui.over(self.promptclose, x, y) then self:closesave()
		elseif self.showhelpmenu and button == 1 and ui.over(self.helpclose, x, y) then self.showhelpmenu = false end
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
	if self.modalpress or self:modal() then
		self.modalpress = nil
		return
	end
	if self.toolbarpress then
		self.toolbarpress = nil
		return
	end
	if not editing then return end
	if self.shaping then
		self.shapedrag = nil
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

function editor:placebox()
	local key = self.entsel .. ":" .. self.entdir
	local box = self.placeboxes[key]
	if box == nil then
		box = false
		local real = world.entities
		local empty = {}
		for name in pairs(real) do empty[name] = {} end
		world.entities = empty
		local ok, err = pcall(self.place, self, 0, 0)
		world.entities = real
		if not ok then console:warn("editor", "placebox: %s", tostring(err)) end
		for _, list in pairs(empty) do
			local e = list[1]
			if e then
				collision:removeShape(e)
				if e.w and e.h then
					-- as the selection box will show it (a moving
					-- entity's whole path)
					box = { self:bounds(e) }
				end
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


-- the snap grid's lines, crisp 1px lines on whole screen pixels at any
-- zoom (drawn in screen space, though called with the camera attached),
-- and the cursor's crosshair on the snapped pointer
function editor:drawgrid()
	local sw, sh = love.graphics.getDimensions()
	local size = self:snapsize()
	local fade = self:gridfade()
	love.graphics.push()
	love.graphics.origin()
	love.graphics.setLineWidth(1)
	love.graphics.setLineStyle("rough")

	if size > 0 and fade > 0 then
		local left, top = camera:toWorldCoords(0, 0)
		local right, bottom = camera:toWorldCoords(sw, sh)
		love.graphics.setColor(1, 1, 1, 0.07 * fade)
		for x = math.floor(left / size) * size, right, size do
			local px = math.floor(camera:toCameraCoords(x, 0)) + 0.5
			love.graphics.line(px, 0, px, sh)
		end
		for y = math.floor(top / size) * size, bottom, size do
			local _, py = camera:toCameraCoords(0, y)
			py = math.floor(py) + 0.5
			love.graphics.line(0, py, sw, py)
		end
	end

	-- The cursor crosshair uses the exact same snapped world position as mouse
	-- placement, so it remains aligned at every camera zoom level.
	love.graphics.setColor(0.78, 0.78, 1, 0.3)
	local cx, cy = camera:toCameraCoords(self:snap(self.mouse.x), self:snap(self.mouse.y))
	cx, cy = math.floor(cx) + 0.5, math.floor(cy) + 0.5
	love.graphics.line(cx, 0, cx, sh)
	love.graphics.line(0, cy, sw, cy)

	love.graphics.setLineStyle("smooth")
	love.graphics.pop()
end


-- while editing, a fixed checkerboard in place of the map's background
-- (L shows the background instead): squares a whole number of snap steps
-- across, at least checkersize world units, so snapped points fall on
-- their corners; doubled while zooming out brings them under checkerminpx
editor.checker = true
editor.checkersize = 80
editor.checkerminpx = 12
editor.checkercolours = { { 0.15, 0.16, 0.19 }, { 0.18, 0.19, 0.22 } }

function editor:drawchecker()
	if not self.checkerimage then
		local data = love.image.newImageData(2, 2)
		local a, b = self.checkercolours[1], self.checkercolours[2]
		data:setPixel(0, 0, a[1], a[2], a[3], 1)
		data:setPixel(1, 1, a[1], a[2], a[3], 1)
		data:setPixel(1, 0, b[1], b[2], b[3], 1)
		data:setPixel(0, 1, b[1], b[2], b[3], 1)
		-- its own settings: no mipmaps (see tools.lua), so it stays sharp
		self.checkerimage = love.graphics.newImage(data, { mipmaps = false })
		self.checkerimage:setFilter("nearest", "nearest")
		self.checkerimage:setWrap("repeat", "repeat")
		self.checkerquad = love.graphics.newQuad(0, 0, 1, 1, 2, 2)
	end

	local step = self:snapsize()
	if step <= 0 then step = self.gridunit end
	local cell = step * math.ceil(self.checkersize / step)
	while cell * camera.scale < self.checkerminpx do cell = cell * 2 end

	-- the quad's viewport in texels, one texel a square, from the world
	-- point at the screen's top left; drawn scaled to the squares' size
	local sw, sh = love.graphics.getDimensions()
	local left, top = camera:toWorldCoords(0, 0)
	local px = cell * camera.scale
	self.checkerquad:setViewport(left / cell, top / cell, sw / px + 1, sh / px + 1, 2, 2)
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(self.checkerimage, self.checkerquad, 0, 0, 0, px, px)
end


function editor:drawcursor()
	-- a form draws the pointer above itself instead (see editor:draw)
	if self:modal() then return end

	-- detach camera so cursor doesn't scale in size
	camera:detach()

	local x,y = camera:toCameraCoords(self.mouse.x,self.mouse.y)

	-- draw the cursor
	love.graphics.setColor(1,1,1,1)
	love.graphics.draw(self.mouse.cursors[self.mouse.cur], x-self.mouse.hotspotx,y-self.mouse.hotspoty)

	camera:attach()

end


function editor:drawmusicmenu()
	if self.musicmenuopacity > 0 then
		ui.toast("Music: " .. (world.mapmusic or "none"), love.graphics.getWidth() / 2, 12, self.musicmenuopacity)
	end
end


function editor:drawtexturesel()
	if self.texmenuopacity <= 0 then return end

	local c = ui.theme.colors
	local size, pad = self.texmenutexsize, self.texmenupadding
	local count = self.texmenuoffset * 2 + 1
	local x, y = 12, 12
	local w = size + pad * 2
	local h = count * size + (count - 1) * pad + pad * 2

	ui.alpha = self.texmenuopacity
	ui.panel(x, y, w, h, { compact = true, solid = true })

	local n = 0
	local sel = self.texmenusel or self.texturesel
	for i = sel - self.texmenuoffset, sel + self.texmenuoffset do
		local tx, ty = x + pad, y + pad + n * (size + pad)
		local texture = self.texlist[i]
		local none = i == 0 and self.texmenunone
		if type(texture) == "userdata" or none then
			ui.color(c.text)
			if none then
				-- an empty slot: no texture
				ui.color(c.text, 0.3)
				love.graphics.rectangle("line", tx, ty, size, size, 4, 4)
				love.graphics.setFont(ui.theme.fonts.small)
				love.graphics.printf("none", tx, ty + size / 2 - ui.theme.fonts.small:getHeight() / 2, size, "center")
			else
				love.graphics.draw(texture, tx, ty, 0, size / texture:getWidth(), size / texture:getHeight())
			end
			ui.key(tostring(i), tx + 4, ty + 4, ui.theme.fonts.mono)
			if i == sel then
				ui.color(c.cursor)
				love.graphics.setLineWidth(3)
				love.graphics.rectangle("line", tx - 1, ty - 1, size + 2, size + 2, 4, 4)
				love.graphics.setLineWidth(1)
			end
		else
			ui.color(c.text, 0.3)
			love.graphics.draw(self.errortex, tx, ty, 0, size / self.errortex:getWidth(), size / self.errortex:getHeight())
		end
		n = n + 1
	end
	ui.alpha = 1
end


function editor:draw()
	-- the editor's windows in their own dark grey material
	local material = ui.theme.material
	ui.theme.material = ui.theme.materials.editor



	--interactive editing
	if editing then

		camera:attach()
			self:drawgrid()
			if self.shaping then
				self:drawshape()
			else
				self:drawpivots()
				self:drawselbox()
				self:drawcursor()
			end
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

	if self.showmmap then self:drawmmap() end
	self:drawstatus()
	self:drawtoolbar()
	self:drawshapehint()

	-- selected entity's info, next to the cursor and above the panels
	if editing then
		local x, y = camera:toCameraCoords(self.mouse.x, self.mouse.y)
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


-- top right: editing or play testing, and the current selection (its name
-- on the line below, so a long one fits the box)
function editor:drawstatus()
	local f = ui.theme.fonts
	local margin, pad = 12, 12
	local w = 210
	local rows = {}
	if editing then
		rows = {
			{ "selection", "" },
			{ "", self.selname or "" },
		}
	end
	local _, rows_h = ui.keyvaluesize(rows)
	-- play testing: how to get back to editing
	local back = { { key = self.binds.edittoggle:upper() }, "toggle editing" }
	local _, back_h = ui.keyline(back, nil, 0, f.small)
	local header_h = 20 + f.heading:getHeight()
	local h = header_h + (editing and rows_h + 18 or back_h + 12)

	local x = love.graphics.getWidth() - w - margin
	local y = game.fpsbox and (game.fpsbox.y + game.fpsbox.h + 8) or margin

	ui.panel(x, y, w, h, { compact = true, solid = true })
	local top = ui.heading(x, y, w, editing and "Editing" or "Play testing",
		{ { key = self.binds.helptoggle:upper() }, "help" }, nil, f.small)
	if editing then
		ui.well(x + 6, top - 4, w - 12, rows_h + 12)
		ui.keyvalue(rows, x + pad, top + 2, w - pad * 2)
	else
		ui.keyline(back, x + pad, top, f.small)
	end
end


-- true if the selected palette type is dragged out to size when placed
function editor:isdraggable()
	return self.entities[self.entsel].drag ~= nil
end


function editor:drawselbox()
	if self.drawsel and not self.is_selected then
		--outline of the area being dragged out, for draggable types
		if self:isdraggable() then
			love.graphics.setColor(0,1,1,1)
			love.graphics.rectangle("line",
				self:dragarea(self.mouse.pressed.x, self.mouse.pressed.y, self.mouse.x, self.mouse.y))
		end

	elseif not self.is_selected and not self.dragging and not self:modal() and not self:isdraggable() then
		--outline of what a click would place
		local x, y, w, h = self:placebox()
		if x then
			x, y = self:snap(self.mouse.x) + x, self:snap(self.mouse.y) + y
			-- a dark edge under a light line, to show on any background
			local lw = love.graphics.getLineWidth()
			love.graphics.setLineWidth(3)
			love.graphics.setColor(0,0,0,0.35)
			love.graphics.rectangle("line", x, y, w, h)
			love.graphics.setLineWidth(1)
			love.graphics.setColor(0,1,1,0.9)
			love.graphics.rectangle("line", x, y, w, h)
			love.graphics.setLineWidth(lw)
		end

	elseif self.selbox and self.entity_selected.points then
		--a shaped platform's outline
		local e = self.entity_selected
		local lw = love.graphics.getLineWidth()
		love.graphics.setLineWidth(3)
		love.graphics.setColor(0,0.9,0,1)
		love.graphics.push()
		love.graphics.translate(e.x, e.y)
		love.graphics.polygon("line", e.points)
		love.graphics.pop()
		love.graphics.setLineWidth(lw)

	elseif self.selbox then
		--box around the selected entity
		local box = self.selbox
		local lw = love.graphics.getLineWidth()
		love.graphics.setLineWidth(3)
		--frame
		love.graphics.setColor(0,0.9,0,1)
		love.graphics.rectangle("line", box.x, box.y, box.w, box.h)

		--corner markers
		local size = 5
		love.graphics.setColor(0,1,0,1)
		for _, corner in ipairs({ {box.x, box.y}, {box.x+box.w, box.y}, {box.x, box.y+box.h}, {box.x+box.w, box.y+box.h} }) do
			love.graphics.rectangle("fill", corner[1]-size/2, corner[2]-size/2, size, size)
		end
		love.graphics.setLineWidth(lw)
	end
end


-- a yellow square on the pivot of everything that swings (platforms,
-- spikeballs): the area a click selects it by (editor:bounds), to drag
-- it from. The selection's green box is drawn over it
editor.pivotcolour = { 1, 0.85, 0.15, 0.95 }
editor.pivotlists = { "platform", "enemy" }

function editor:drawpivots()
	local lw = love.graphics.getLineWidth()
	for _, name in ipairs(self.pivotlists) do
		for _, e in ipairs(world.entities[name] or {}) do
			if e.swing and e.xorigin then
				local x, y, w, h = self:bounds(e)
				-- a dark edge under the line, to show on any background
				love.graphics.setLineWidth(3)
				love.graphics.setColor(0, 0, 0, 0.35)
				love.graphics.rectangle("line", x, y, w, h)
				love.graphics.setLineWidth(1)
				love.graphics.setColor(self.pivotcolour)
				love.graphics.rectangle("line", x, y, w, h)
			end
		end
	end
	love.graphics.setLineWidth(lw)
end


-- centred panel listing every editor key
-- selectable area of an entity, as x, y, w, h
-- must not change while an entity animates in place, or the selection
-- box moves and hit testing changes under the cursor; types whose
-- position or size animates define :selectbounds(e) to return a fixed area
function editor:bounds(e)
	local def = entities:owner(e)
	local owner = def and def.module
	if owner and owner.selectbounds then
		local x, y, w, h = owner:selectbounds(e)
		if x then return x, y, w, h end
	end

	if e.movex then
		--moving entity: the whole horizontal path
		return e.xorigin, e.y, e.movedist+e.w, e.h
	elseif e.movey then
		--moving entity: the whole vertical path
		return e.xorigin, e.yorigin, e.w, e.h+e.movedist
	elseif e.swing then
		--swinging entity: the pivot
		local origin = chainlink.textures["origin"]
		return e.xorigin-origin:getWidth()/2, e.yorigin-origin:getHeight()/2,
			origin:getWidth(), origin:getHeight()
	end

	--static entity
	return e.x, e.y, e.w, e.h
end


function editor:selection()
	if not editing then return false end

	-- Keep the active selection fixed while dragging. Re-running hit testing
	-- against the moving entity creates a snapping feedback loop.
	if self.dragging then return end

	-- no need to find a selection if we are placing a new entity
	if self.placing then return end

	-- nor while shaping a platform: it's the only one
	if self.shaping then return end

	self:clearsel()

	-- the pointer itself, not its snapped position
	local px = self.mouse.rawx or self.mouse.x
	local py = self.mouse.rawy or self.mouse.y

	-- nothing selected until an entity under the pointer is found
	self.selbox = nil
	self.selname = "null"
	self.mouse.cur = 1

	for _, list in ipairs(self.entorder) do
		-- reverse: the entity drawn last (on top) wins
		for _, e in ripairs(world.entities[list]) do
			if world:inview(e) then
				local bx, by, bw, bh = self:bounds(e)
				-- a shaped platform by its outline, so a click in an empty
				-- corner of its box finds what's behind
				if collision:check(px,py,1,1,bx,by,bw,bh)
				and not (e.points and not collision.inpoly(e, px, py)) then
					e.selected = true
					self.is_selected = true
					self.entity_selected = e
					self.selectedlist = list
					self.selname = self:entname(e)
					self.selbox = { x = bx, y = by, w = bw, h = bh }
					self.mouse.cur = 2 -- selection cursor

					local def = entities.lists[list]
					if def and def.select then def.select(e) end
					return
				end
			end
		end
	end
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


-- an entity's name as the editor shows it: its list's label(e), if any
function editor:entname(e)
	local def = entities:owner(e)
	if def and def.label then return def.label(e) end
	return e.type or e.group
end


-- B (behind): the entity under the pointer, by its list's behind(e) hook
-- (eg; a platform solid or one-way); over nothing it does nothing
function editor:behind()
	local _, _, e = self:selected()
	local def = e and entities:owner(e)
	if not (def and def.behind) then return end
	def.behind(e)
	self.selname = self:entname(e)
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
	self.clipboard = e
	-- the list the entity lives in; not always its group name
	-- (eg; coins are kept in "coin" but have group "coins")
	self.clipboardlist = list
	return true
end


function editor:paste()
	if not self.clipboard then return end

	local p = table.copy(self.clipboard)
	if type(p) ~= "table" then return end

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


function editor:drawmmap()
	love.graphics.setCanvas(self.mmapcanvas)
	love.graphics.clear()

	-- world x, y, w, h to the minimap, centred on the camera
	local scale = self.mmapscale
	local camx, camy = camera.x * scale, camera.y * scale
	local function rect(mode, e)
		love.graphics.rectangle(mode,
			(e.x * scale) - camx + self.mmapw / 2,
			(e.y * scale) - camy + self.mmaph / 2,
			e.w * scale, e.h * scale)
	end

	-- each list with a minimap colour (entities:register), in drawing order
	for _, def in ipairs(entities.drawn) do
		local colour = def.mmap
		if colour then
			if type(colour) == "table" then love.graphics.setColor(colour) end
			for _, e in ipairs(world.entities[def.list]) do
				if type(colour) == "function" then love.graphics.setColor(colour(e)) end
				rect("fill", e)
			end
		end
	end

	love.graphics.setColor(1,1,1,1)
	rect("line", player)

	love.graphics.setCanvas()

	local pad, margin = 6, 12
	local x = love.graphics.getWidth() - margin - self.mmapw - pad * 2
	local y = love.graphics.getHeight() - margin - self.mmaph - pad * 2 - (editing and self.toolbarh or 0)
	ui.panel(x, y, self.mmapw + pad * 2, self.mmaph + pad * 2, { compact = true, solid = true, accent = false })
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(self.mmapcanvas, x + pad, y + pad)

end


function editor:drawinfo(x,y)
	if not self.showinfo then return end

	local _, n, e = self:selected()
	if e and world:inview(e) then
		local lines = { "x " .. math.round(e.x) .. ", y " .. math.round(e.y) }
		if e.target then table.insert(lines, "to " .. e.target) end
		ui.tooltip(x - 25, y - 45, self:entname(e) .. "#" .. n, lines)
	end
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

function editor:mousemoved(x,y,dx,dy)
	if self.settings then self:settingsdrag(x, y) end
	if self.browser then self:browserhover(x, y) end
	if not editing or self:modal() then return end

	self.mouse.old_pos.x = self.mouse.x
	self.mouse.old_pos.y = self.mouse.y

	local world_x, world_y = self:mouseworld(x, y)
	self.mouse.x = self:snap(world_x)
	self.mouse.y = self:snap(world_y)
	-- unsnapped, for hit testing: on a coarse grid the snapped point can
	-- miss a small entity under the pointer
	self.mouse.rawx, self.mouse.rawy = world_x, world_y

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


require "editor/saveprompt"
require "editor/mapsettings"
require "editor/browser"
require "editor/toolbar"
require "editor/help"
require "editor/shape"
require "editor/undo"


-- true while a window (save prompt, map settings, entity browser, help)
-- has the keys and mouse
function editor:modal()
	return self.prompt ~= nil or self.settings ~= nil or self.browser ~= nil or self.showhelpmenu
end


-- a key while the help window is open: it or Escape closes it
function editor:helpkey(key)
	if key == "escape" or key == self.binds.helptoggle then
		self.showhelpmenu = false
	end
end
