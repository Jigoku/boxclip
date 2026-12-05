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
editor.showentmenu = true		--show entmenu
editor.showhelpmenu = false		--show helpmenu
editor.drawsel = false			--draw selection area
editor.gridscale = 1			--grid mode; 0 disables the overlay
editor.gridscalemax = 5
editor.gridunit = 10			--world units between snap points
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

--misc textures
editor.errortex = love.graphics.newImage("data/images/editor/error.png")

-- minimap
editor.mmapw = love.graphics.getWidth()/3
editor.mmaph = love.graphics.getHeight()/3
editor.mmapscale = camera.scale/4 --minimap zoom; follows the camera in update
editor.mmapcanvas = love.graphics.newCanvas( editor.mmapw, editor.mmaph )

-- entity selection menu: a ui.list over editor.entities
editor.entlist = ui.list.new()
editor.entlistrows = 10 -- rows shown at once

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

--placable entities listed in entmenu
--these are defined at top of entities/*.lua
editor.entities = {}
editor.entlist:setitems(editor.entities, 1)

-- optional selection bounds per entity group, eg; editor.boundsowners.tip = tips
-- an owner may define :selectbounds(e) returning x, y, w, h (see editor:bounds)
editor.boundsowners = {}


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


editor.help = {
	{
		editor.binds.edittoggle,
		"toggle editmode"
	},
	{
		editor.binds.camera .. " + scroll",
		"set camera zoom level"
	},
	{
		editor.binds.up..", "..editor.binds.left..", "..editor.binds.down..", "..editor.binds.right,
		"move"
	},
	{
		"left mouse",
		"place entity"
	},
	{
		"right mouse",
		"remove entity"
	},
	{
		"mouse wheel",
		"scroll entity type"
	},
	{
		editor.binds.rotate .." + scroll",
		"rotate entity (props: "..editor.binds.cameraboost.." for fine)"
	},
	{
		editor.binds.moveup..", "..editor.binds.moveleft..", "..editor.binds.movedown..", "..editor.binds.moveright,
		"adjust entity position"
	},
	{
		editor.binds.respawn,
		"reset camera"
	},
	{
		editor.binds.showinfo,
		"toggle entity coordinate information"
	},
	{
		editor.binds.decmovedist,
		"increase entity move distance / angle"
	},
	{
		editor.binds.incmovedist,
		"decrease entity move distance / angle"
	},
	{
		editor.binds.texturesel .. " + scroll",
		"change entity texture, or where a doorway leads"
	},
	{
		editor.binds.surfacesel .. " + scroll",
		"change platform surface (0 = none)"
	},
	{
		editor.binds.musicnext  .. ", " .. editor.binds.musicprev,
		"set world music"
	},
	{
		editor.binds.themecycle,
		"set the world theme"
	},
	{
		editor.binds.mapsettings,
		"map settings: title, description, theme, background, music, colours"
	},
	{
		editor.binds.backgroundtoggle,
		"toggle display of parallax background"
	},
	{
		editor.binds.entcopy,
		"copy entity to clipboard"
	},
	{
		editor.binds.entpaste,
		"paste entity from clipboard"
	},
	{
		editor.binds.savemap,
		"save the map (asks for its name)"
	},
	{
		editor.binds.guidetoggle,
		"toggle entity snapping grid"
	},
	{
		editor.binds.maptoggle,
		"toggle minimap"
	},
	{
		editor.binds.helptoggle,
		"help menu"
	},
	{
		binds.screenshot,
		"take a screenshot"
	},
	{
		binds.savefolder,
		"open local data directory"
	},
	{
		binds.exit,
		"exit to title"
	},
	{
		binds.console,
		"toggle console"
	}

}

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

	if list == "platform" then
		--update the texture value
		self.texturesel = math.max(1,math.min(#platforms.textures,self.texturesel - dy))
		self:showtexmenu(platforms.textures, self.texturesel)
		--TODO, change platforms to polygons, shouldn't need this function when fixed
		platforms:settexture(e,self.texturesel)

	elseif list == "decal" then
		self.texturesel = math.max(1,math.min(#decals.textures,self.texturesel - dy))
		self:showtexmenu(decals.textures, self.texturesel)
		e.texture = self.texturesel

	elseif list == "portal" and e.type == "doorway" then
		self:setdoortarget(e, dy)

	--[[
	elseif list == "crate" then
		self:showtexmenu(crates.textures)
		self.texturesel = math.max(1,math.min(#self.texlist,self.texturesel - dy))
		e.texture = self.texturesel
	--]]

	else
		--empty list
		self.texturesel = 1
		self:showtexmenu({ nil }, self.texturesel)
	end
end


-- where a doorway can lead: back to the map the player came from, or a map
function editor:doortargets()
	local targets = { portals.back }
	for _, map in ipairs(mapio:getmaps()) do
		if map:match("%.lua$") then table.insert(targets, map) end
	end
	return targets
end


-- step a doorway's target through editor:doortargets()
function editor:setdoortarget(e, dy)
	local targets = self:doortargets()
	local n = 1
	for i, target in ipairs(targets) do
		if target == e.target then n = i end
	end
	n = (n - 1 - dy) % #targets + 1
	e.target = targets[n]
	self.saved = { text = "Doorway to " .. (e.target == portals.back and "the previous map" or e.target), time = 2 }
	console:debug("editor", "doorway target %s", e.target)
end


-- the grass (or snow, ...) along a platform's top; 0 for none
function editor:setsurface(dy)
	local list, _, e = self:selected()

	if list == "platform" then
		self.surfacesel = math.max(0,math.min(#platforms.grass,e.surface - dy))
		self:showtexmenu(platforms.grass, self.surfacesel, true)
		e.surface = self.surfacesel
	else
		self:showtexmenu({ nil }, 1)
	end
end


function editor:resize(w, h)
	self.mmapw = w / 3
	self.mmaph = h / 3
	self.mmapcanvas = love.graphics.newCanvas(self.mmapw, self.mmaph)
end


function editor:update(dt)
	--update world before anything else
	if self.paused then
		--only update these when paused
		camera:update(dt)
		player:update(dt)
		camera:follow(player.x+player.w/2, player.y+player.h/2)
	else
		world:update(dt)
	end

	self:updatesave(dt)

	--update active entity selection (not under the save prompt or settings)
	if not self:modal() then self:selection() end

	--adjust mmap scale
	self.mmapscale = camera.scale/4

	--entity menu follows the current placement selection
	self:entmenulayout()
	if self.entlist.selected ~= self.entsel then
		self.entlist.selected = self.entsel
		self.entlist:ensurevisible()
	end
	self.entlist:update(dt)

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
		if key == self.binds.delete then self:remove() end
		if key == self.binds.entcopy then self:copy() end
		if key == self.binds.entpaste then self:paste() end
		if key == self.binds.backgroundtoggle then world.parallax.enabled = not world.parallax.enabled end
		if key == self.binds.entmenutoggle then self.showentmenu = not self.showentmenu end
		if key == self.binds.flip then self:flip() end
		if key == self.binds.guidetoggle then
			self.gridscale = (self.gridscale + 1) % (self.gridscalemax + 1)
		end
		if key == self.binds.respawn then self:sendtospawn() end
		if key == self.binds.showinfo then self.showinfo = not self.showinfo end
		if key == self.binds.showid then self.showid = not self.showid end
		if key == self.binds.savemap then self:opensave() end
		if key == self.binds.mapsettings then self:opensettings() end

		if key == self.binds.musicprev then
			if world.mapmusic == 0 then
				world.mapmusic = #sound.music
			else
				world.mapmusic = world.mapmusic -1
			end

			self:showmusicmenu()
			sound:playbgm(world.mapmusic)
			sound:playambient(world.mapambient)
		end

		if key == self.binds.musicnext then
			if world.mapmusic == #sound.music then
				world.mapmusic = 0
			else
				world.mapmusic = world.mapmusic +1
			end

			self:showmusicmenu()
			sound:playbgm(world.mapmusic)
			sound:playambient(world.mapambient)
		end


		if key == self.binds.themecycle then self:settheme() end


		-- nudge the selected entity one grid step along each held direction
		-- (not while dragging: the mouse moves it then)
		if self.is_selected and not self.dragging then
			local step = self:snapsize()
			if step <= 0 then step = self.gridunit end
			local dx, dy = 0, 0
			if love.keyboard.isDown(self.binds.moveup) then dy = dy - step end
			if love.keyboard.isDown(self.binds.movedown) then dy = dy + step end
			if love.keyboard.isDown(self.binds.moveleft) then dx = dx - step end
			if love.keyboard.isDown(self.binds.moveright) then dx = dx + step end

			if dx ~= 0 or dy ~= 0 then
				self:moveSelected(dx, dy)
				self:nudgepointer(dx, dy)
			end

			return true
		end
	end
end


function editor:checkkeys(dt)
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
	-- travel and scroll speed change by attrrate a second in whole units,
	-- carrying the remainder, so values stay whole at any frame rate
	self.attrcarry = (self.attrcarry or 0) + dir * self.attrrate * dt
	local step = self.attrcarry >= 0 and math.floor(self.attrcarry) or math.ceil(self.attrcarry)
	self.attrcarry = self.attrcarry - step

	local _, _, e = self:selected()
	if not e then return end

	if e.swing then
		-- from the resting angle: after play testing, angle is
		-- wherever the swing stopped
		local base = e.angleorigin or e.angle
		e.angleorigin = math.max(0,math.min(math.pi,base - dir*2 *dt))
		e.angle = e.angleorigin

	elseif e.movex then
		e.movedist = math.max(e.w, e.movedist + step)

	elseif e.movey then
		-- crushers may travel less than their height, others may not
		local min = e.type == "crusher" and 0 or e.h
		e.movedist = math.max(min, e.movedist + step)

	elseif e.scrollspeed then
		e.scrollspeed = e.scrollspeed + step
	end
end


function editor:wheelmoved(dx, dy)
	if self.settings then self:settingswheel(dy) end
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
		--entmenu selection
		self.entsel = math.max(1,math.min(#self.entities,self.entsel - dy))

	end
end


-- zoom by zoomstep per wheel notch, keeping the map point under the mouse
-- pointer still. The camera follows the player in the editor, so both move
function editor:zoom(notches)
	local mx, my = love.mouse.getPosition()
	local before_x, before_y = camera:toWorldCoords(mx, my)
	camera.scale = math.max(self.mincamerascale, math.min(self.maxcamerascale,
		camera.scale * self.zoomstep ^ notches))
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


function editor:snap(value)
	local size = self:snapsize()
	if size <= 0 then return value end
	return math.floor(value / size + 0.5) * size
end

function editor:mouseworld(x, y)
	return camera:toWorldCoords(x, y)
end

function editor:mousepressed(x,y,button)
	--a press under a form is the form's, and so is its release, even if
	--the press closed the form (Cancel, Save)
	if self:modal() then
		self.modalpress = true
		if self.settings then self:settingspressed(x, y, button) end
		return
	end
	if not editing then return end

	local world_x, world_y = self:mouseworld(x, y)
	self.mouse.pressed.x = self:snap(world_x)
	self.mouse.pressed.y = self:snap(world_y)
	self.mouse.old_pos.x = self.mouse.pressed.x
	self.mouse.old_pos.y = self.mouse.pressed.y
	self.dragging = button == 1 and self.is_selected
end


function editor:mousereleased(x,y,button)
	--check if we have selected a draggable entity, then place if necessary
	if self.settings then self:settingsreleased() end
	if self.modalpress or self:modal() then
		self.modalpress = nil
		return
	end
	if not editing then return end

	local world_x, world_y = self:mouseworld(x, y)
	self.mouse.released.x = self:snap(world_x)
	self.mouse.released.y = self:snap(world_y)

	self.drawsel = false
	self.dragging = false

	if button == 1 then
		for _,entity in pairs(self.draggable) do
			if self.entities[self.entsel][1] == entity then
				self:placedraggable(self.mouse.pressed.x, self.mouse.pressed.y, self.mouse.released.x, self.mouse.released.y)
			end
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
	local selection = self.entities[self.entsel][1]
	if selection == "spawn" then
		self:removeall("portal", "spawn")
		portals:add(x,y,"spawn")
	end
	if selection == "goal" then
		self:removeall("portal", "goal")
		portals:add(x,y,"goal")
	end
	if selection == "doorway" then
		portals:add(x,y,"doorway",portals.back)
	end

	for i,ent in pairs(self.entities) do
		if ent[1] == selection then
			if ent[2] == "prop" then
				props:add(x,y,self.entdir,false,ent[1])
			elseif
				ent[2] == "crate" then
				crates:add(x,y,"gem")
			elseif
				ent[2] == "pickup" then
				pickups:add(x,y,ent[1])
			elseif
				ent[2] == "coin" then
				coins:add(x,y)
			elseif
				ent[2] == "checkpoint" then
				checkpoints:add(x,y)
			elseif
				ent[2] == "trap" then
				traps:add(x,y,ent[1])
			elseif
				ent[2] == "spring" then
				springs:add(x,y,self.entdir,ent[1])
			elseif
				ent[2] == "bumper" then
				bumpers:add(x,y)
			elseif
				ent[2] == "tip" then
				tips:add(x,y,"this is a multi line text test to see how everything can fit nicely in the frame")
			elseif
				ent[2] == "enemy" then
				-- movespeed/movedist shouldn't be hardcoded here
				enemies:add(x,y,100,100,self.entdir,ent[1])
			end
		end
	end

	if selection == "platform_s" then platforms:add(x,y,100,20,false,false,false,1.5,0,true,0,self.texturesel,self.surfacesel) end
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
	local ent = self.entities[self.entsel][1]

	local x, y, w, h = self:dragarea(x1, y1, x2, y2)

	--place the platform
	-- TODO should be moved to entities/init.lua as function
	if ent == "platform" then platforms:add(x,y,w,h,true,false,false,0,0,false,0,self.texturesel,self.surfacesel) end
	if ent == "platform_b" then platforms:add(x,y,w,h,false,false,false,0,0,false,0,self.texturesel,self.surfacesel) end
	if ent == "platform_x" then platforms:add(x,y,w,h,false,true,false,100,200,false,0,self.texturesel,self.surfacesel) end
	if ent == "platform_y" then platforms:add(x,y,w,h,false,false,true,100,200,false,0,self.texturesel,self.surfacesel) end
	if ent == "platform_f" then platforms:add(x,y,w,h,true,false,false,0,0,false,0,self.texturesel,self.surfacesel,true) end
	if ent == "platform_fb" then platforms:add(x,y,w,h,false,false,false,0,0,false,0,self.texturesel,self.surfacesel,true) end

	if ent == "decal" then decals:add(x,y,w,h,100,1) end

	if ent == "death" then materials:add(x,y,w,h,"death") end

	if ent == "hole" then holes:add(x,y,w,h) end
end


-- the area dragged out between two corners, in any direction, as x, y, w, h;
-- at least entsizemin each way, so the entity can still be selected
function editor:dragarea(x1, y1, x2, y2)
	local x, y = math.min(x1, x2), math.min(y1, y2)
	local w = math.max(self.entsizemin, math.abs(x2 - x1))
	local h = math.max(self.entsizemin, math.abs(y2 - y1))
	return x, y, w, h
end


function editor:drawgrid()
	-- Draw in world coordinates while the camera is attached.  Grid spacing is
	-- stored in world units, so camera.scale controls only its screen size.
	local left = camera.x - love.graphics.getWidth() / (2 * camera.scale)
	local right = camera.x + love.graphics.getWidth() / (2 * camera.scale)
	local top = camera.y - love.graphics.getHeight() / (2 * camera.scale)
	local bottom = camera.y + love.graphics.getHeight() / (2 * camera.scale)
	local size = self:snapsize()
	local fade = self:gridfade()

	if size > 0 and fade > 0 then
		love.graphics.setColor(1, 1, 1, 0.09 * fade)
		local first_x = math.floor(left / size) * size
		for x = first_x, right, size do
			love.graphics.line(x, top, x, bottom)
		end
		local first_y = math.floor(top / size) * size
		for y = first_y, bottom, size do
			love.graphics.line(left, y, right, y)
		end
	end

	-- The cursor crosshair uses the exact same snapped world position as mouse
	-- placement, so it remains aligned at every camera zoom level.
	love.graphics.setColor(0.78, 0.78, 1, 0.3)
	local cursor_x = self:snap(self.mouse.x)
	local cursor_y = self:snap(self.mouse.y)
	love.graphics.line(cursor_x, top, cursor_x, bottom)
	love.graphics.line(left, cursor_y, right, cursor_y)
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
		ui.toast("BGM track " .. (world.mapmusic or "0"), love.graphics.getWidth() / 2, 12, self.musicmenuopacity)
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



	--interactive editing
	if editing then

		camera:attach()
			self:drawgrid()
			self:drawselbox()
			self:drawcursor()
		camera:detach()


		if world.collision == 0 then
			--notify keybind for camera reset when
			--no entities are in view
			ui.toast("Nothing in view: press " .. self.binds.respawn .. " to reset the camera",
				love.graphics.getWidth() / 2, love.graphics.getHeight() - 70, 1, ui.theme.fonts.body)
		end

		if self.showentmenu then self:drawentmenu() end
		self:drawmusicmenu()
		self:drawtexturesel()
	end

	if self.showmmap then self:drawmmap() end
	self:drawstatus()

	-- selected entity's info, next to the cursor and above the panels
	if editing then
		local x, y = camera:toCameraCoords(self.mouse.x, self.mouse.y)
		self:drawinfo(x + 40, y + 60)
	end

	if self.showhelpmenu then self:drawhelpmenu() end

	self:drawsettings()
	self:drawsaveprompt()

	-- the pointer, above a form, where the mouse is
	if self:modal() then
		local x, y = love.mouse.getPosition()
		love.graphics.setColor(1,1,1,1)
		love.graphics.draw(self.mouse.cursors[1], x-self.mouse.hotspotx, y-self.mouse.hotspoty)
	end
end


-- top right: editing or play testing, current selection and theme
function editor:drawstatus()
	local f = ui.theme.fonts
	local margin, pad = 12, 12
	local w = 210
	local rows = {}
	if editing then
		rows = {
			{ "selection", self.selname or "" },
			{ "theme", world.theme or "default" },
		}
	end
	local _, rows_h = ui.keyvaluesize(rows)
	local header_h = 20 + f.heading:getHeight()
	local h = header_h + (editing and rows_h + 8 or 0)

	local x = love.graphics.getWidth() - w - margin
	local y = game.fpsbox and (game.fpsbox.y + game.fpsbox.h + 8) or margin

	ui.panel(x, y, w, h, { compact = true, solid = true })
	local top = ui.heading(x, y, w, editing and "Editing" or "Play testing",
		self.binds.helptoggle .. " help", nil, f.mono)
	if editing then
		ui.keyvalue(rows, x + pad, top, w - pad * 2)
	end
end


-- true if the selected palette type is dragged out to size when placed
function editor:isdraggable()
	local name = self.entities[self.entsel][1]
	for _, entity in ipairs(self.draggable) do
		if entity == name then return true end
	end
	return false
end


function editor:drawselbox()
	if self.drawsel and not self.is_selected then
		--outline of the area being dragged out, for draggable types
		for _,entity in ipairs(self.draggable) do
			if self.entities[self.entsel][1] == entity then
				love.graphics.setColor(0,1,1,1)
				love.graphics.rectangle("line",
					self:dragarea(self.mouse.pressed.x, self.mouse.pressed.y, self.mouse.x, self.mouse.y))
			end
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


-- centred panel listing every editor key
function editor:drawhelpmenu()
	local c, f = ui.theme.colors, ui.theme.fonts
	local pad = 16
	local lh = f.body:getHeight() + 10
	local keycol = 0
	for _, item in ipairs(self.help) do
		keycol = math.max(keycol, f.mono:getWidth(string.upper(item[1])) + 12)
	end
	local textcol = 0
	for _, item in ipairs(self.help) do
		textcol = math.max(textcol, f.body:getWidth(item[2]))
	end

	local w = pad * 2 + keycol + 16 + textcol
	local header_h = 20 + f.heading:getHeight()
	local h = math.min(love.graphics.getHeight() - 40, header_h + #self.help * lh + pad)
	local x = math.floor((love.graphics.getWidth() - w) / 2)
	local y = math.floor((love.graphics.getHeight() - h) / 2)

	ui.panel(x, y, w, h, { solid = true })
	local top = ui.heading(x, y, w, "Editor help", self.binds.helptoggle .. " close", nil, f.mono)

	love.graphics.setScissor(x, top, w, y + h - top - 8)
	for i, item in ipairs(self.help) do
		local ry = top + (i - 1) * lh
		ui.key(string.upper(item[1]), x + pad, ry, f.mono)
		love.graphics.setFont(f.body)
		ui.color(c.textdim)
		love.graphics.print(item[2], x + pad + keycol + 16, ry + 2)
	end
	love.graphics.setScissor()
end


-- bottom left panel of the entity menu; also sizes its list
function editor:entmenulayout()
	local f = ui.theme.fonts
	local pad, margin = 10, 12
	local row, gap = 22, 2
	local w = 230
	local list_h = self.entlistrows * (row + gap) - gap
	local header_h = 20 + f.heading:getHeight()
	local h = header_h + list_h + pad
	local x = margin
	local y = love.graphics.getHeight() - h - margin
	-- ui.heading puts content at y + header_h
	self.entlist:geometry(x + pad, y + header_h, w - pad * 2, list_h, row, gap)
	return x, y, w, h
end


-- bottom left: entity types to place, with the current one under the cursor
function editor:drawentmenu()
	if not editing then return end

	local c, f = ui.theme.colors, ui.theme.fonts
	local x, y, w, h = self:entmenulayout()

	ui.panel(x, y, w, h, { compact = true, solid = true })
	ui.heading(x, y, w, "Entities", self.binds.entmenutoggle .. " hide", nil, f.mono)

	self.entlist:draw(function(item, ix, iy, iw, ih, active)
		love.graphics.setFont(f.heading)
		ui.color(active and c.textactive or c.text)
		love.graphics.print(item[1], ix + 18, iy + 2)
		love.graphics.setFont(f.small)
		ui.color(active and c.hintactive or c.textfaint)
		love.graphics.printf(item[2] or "", ix, iy + 5, iw - 8, "right")
	end)
end


-- selectable area of an entity, as x, y, w, h
-- must not change while an entity animates in place, or the selection
-- box moves and hit testing changes under the cursor; types whose
-- position or size animates define :selectbounds(e) to return a fixed area
function editor:bounds(e)
	local owner
	if e.group == "enemy" then
		owner = enemies.types[e.type]
	else
		owner = self.boundsowners[e.group]
	end
	if owner and owner.selectbounds then
		return owner:selectbounds(e)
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
				if collision:check(px,py,1,1,bx,by,bw,bh) then
					e.selected = true
					self.is_selected = true
					self.entity_selected = e
					self.selectedlist = list
					self.selname = e.type or e.group
					self.selbox = { x = bx, y = by, w = bw, h = bh }
					self.mouse.cur = 2 -- selection cursor

					-- update texture selection (platforms only for now)
					-- temporary, until other entities use numeric texture id slot
					-- otherwise enemy texture = nil and causes crashing
					if e.group == "platform" then
						self.texturesel = e.texture
					end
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


-- degrees a prop turns per wheel notch, and with cameraboost held
editor.rotatestep = 15
editor.rotatestepfine = 1

function editor:rotate(dy)
	--set rotation value for the entity
	local _, n, e = self:selected()
	if not (e and e.editor_canrotate) then return end

	-- dy wheel notches (a fast wheel gives more than one)
	local notches = math.floor(dy + 0.5)

	if e.group == "prop" then
		-- props are only drawn, so they turn freely
		local step = love.keyboard.isDown(self.binds.cameraboost)
			and self.rotatestepfine or self.rotatestep
		props:setangle(e, e.angle + notches * step, true)
		self:syncentity(e)
		console:debug("editor", "%s#%d rotated angle=%s", e.group, n, e.angle)
		self:clearsel()
		return
	end

	--four directions, 0,1,2,3 at 90degree angles; springs and spikes
	--act on the direction they face
	e.dir = (e.dir + notches) % 4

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

	local list = world.entities[self.clipboardlist]
	table.insert(list, p)
	if p.w and p.h then collision:newShape(p, p.group) end
	console:debug("editor", "pasted %s#%d", self.clipboardlist, #list)
end


-- minimap colours, in drawing order. TODO define a mmap colour for each
-- entity in its own file, so that editor does not name entity lists
editor.mmapcolours = {
	{ "crate",      {0, 1, 1, 1} },
	{ "enemy",      {1, 0.19, 0.19, 1} },
	{ "pickup",     {0.58, 1, 0.58, 1} },
	{ "checkpoint", {0, 1, 1, 1} },
	{ "spring",     {1, 0.11, 1, 1} },
	{ "bumper",     {1, 0.58, 0, 1} },
	{ "trap",       {1, 1, 1, 1} },
}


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

	-- platforms in front of the player, and behind (theme colours)
	for _, platform in ipairs(world.entities.platform) do
		if platform.clip then
			love.graphics.setColor(platform_r, platform_g, platform_b, 1)
		else
			love.graphics.setColor(platform_behind_r, platform_behind_g, platform_behind_b, 1)
		end
		rect("fill", platform)
	end

	for _, entry in ipairs(self.mmapcolours) do
		love.graphics.setColor(entry[2])
		for _, e in ipairs(world.entities[entry[1]]) do
			rect("fill", e)
		end
	end

	love.graphics.setColor(1,1,1,1)
	rect("line", player)

	love.graphics.setCanvas()

	local pad, margin = 6, 12
	local x = love.graphics.getWidth() - margin - self.mmapw - pad * 2
	local y = love.graphics.getHeight() - margin - self.mmaph - pad * 2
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
		ui.tooltip(x - 25, y - 45, (e.type or e.group) .. "#" .. n, lines)
	end
end


function editor:mouse_move_entity()
	local x_move = self.mouse.x - self.mouse.old_pos.x
	local y_move = self.mouse.y - self.mouse.old_pos.y
	self:moveSelected(x_move, y_move)
	self.mouse.old_pos.x = self.mouse.x
	self.mouse.old_pos.y = self.mouse.y
end

function editor:mousemoved(x,y,dx,dy)
	if self.settings then self:settingsdrag(x, y) end
	if not editing or self:modal() then return end

	self.mouse.old_pos.x = self.mouse.x
	self.mouse.old_pos.y = self.mouse.y

	local world_x, world_y = self:mouseworld(x, y)
	self.mouse.x = self:snap(world_x)
	self.mouse.y = self:snap(world_y)
	-- unsnapped, for hit testing: on a coarse grid the snapped point can
	-- miss a small entity under the pointer
	self.mouse.rawx, self.mouse.rawy = world_x, world_y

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


-- true while a form (save prompt, map settings) has the keys and mouse
function editor:modal()
	return self.prompt ~= nil or self.settings ~= nil
end
