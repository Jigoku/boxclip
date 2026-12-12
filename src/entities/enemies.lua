-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team



enemies = {}


-- registered enemy types, keyed by name (see enemies:register)
enemies.types = {}
enemies.textures = {}
-- the art of a type with styles, one image per style (enemies:styles), for
-- the texture wheel; and the style new ones of a type take: the last chosen
enemies.styled = {}
enemies.style = {}
enemies.stylesuffixes = { "", "_winter", "_hell" }

entities:register("enemy", enemies, {
	draworder = 110, updateorder = 110, saveorder = 70,
	tab = "Enemies",
	mmap = {1, 0.2, 0.2, 1},     -- danger: red
	-- a start angle (eg; a spikeball's) only when it has one; the speed and
	-- direction it was added with, not the way it's going now
	save = function(e)
		local angle = e.angleorigin and e.angleorigin ~= 0 and ","..math.round(e.angleorigin * 1000) / 1000 or ""
		-- a style other than the first, after the angle (0 if it has none)
		local style = e.style and e.style ~= 1 and ","..e.style or ""
		-- its link id (gates.lua), last, only when it has one
		local link = e.link and ","..e.link or ""
		if link ~= "" and style == "" then style = ","..(e.style or 1) end
		if style ~= "" and angle == "" then angle = ",0" end
		return "enemies:add("..math.round(e.xorigin)..","..math.round(e.yorigin)..","..(e.speedorigin or e.movespeed)..","..e.movedist ..","..(e.dirorigin or e.dir)..","..mapio.quote(e.type)..angle..style..link..")"
	end,
	-- the wheel steps through a styled type's art; new ones take the last
	-- chosen
	texture = function(e, dy)
		local images = enemies.styled[e.type]
		if not (images and e.style) then return end
		e.style = math.max(1, math.min(#images, e.style - dy))
		enemies.style[e.type] = e.style
		editor:showtexmenu(images, e.style)
		return true
	end,
	select = function(e) if e.style then enemies.style[e.type] = e.style end end,
	-- [ / ] as the enemy's type has it
	attribute = function(e, dir, dt)
		local def = enemies.types[e.type]
		return def and def.attribute and def:attribute(e, dir, dt)
	end,
})


-- whether a solid platform is in the way from x1,y1 to x2,y2 (what an
-- enemy can see)
function enemies:blocked(x1, y1, x2, y2)
	local dx, dy = x2 - x1, y2 - y1
	for _, p in ipairs(world.entities.platform) do
		if p.clip then
			-- the segment against the box, one axis at a time
			local t0, t1 = 0, 1
			local hit = true
			for axis = 1, 2 do
				local o, d, lo, hi
				if axis == 1 then o, d, lo, hi = x1, dx, p.x, p.x + p.w
				else o, d, lo, hi = y1, dy, p.y, p.y + p.h end
				if d == 0 then
					if o <= lo or o >= hi then hit = false break end
				else
					local a, b = (lo - o) / d, (hi - o) / d
					if a > b then a, b = b, a end
					t0, t1 = math.max(t0, a), math.min(t1, b)
					if t0 >= t1 then hit = false break end
				end
			end
			if hit then return true end
		end
	end
	return false
end


-- give a type styles: its art from data/images/enemies/<file><suffix>.png
-- for each of stylesuffixes (default, winter, hell), all the same size
function enemies:styles(name, file)
	self.styled[name] = {}
	for i, suffix in ipairs(self.stylesuffixes) do
		self.styled[name][i] = love.graphics.newImage("data/images/enemies/" .. file .. suffix .. ".png")
	end
	self.style[name] = 1
end


-- an enemy's art: in its style if its type (or the type named, eg; a
-- landed icicle's) has styles, else that type's first frame
function enemies:image(e, name)
	name = name or e.type
	local images = self.styled[name]
	return images and images[e.style or 1] or self.textures[name][1]
end


-- an enemy type's fixed selectable area, if it has one (see editor:bounds)
function enemies:selectbounds(e)
	local def = self.types[e.type]
	if def and def.selectbounds then return def:selectbounds(e) end
end


-- register an enemy type; called by each file in entities/enemies/
-- def.killable: the player can kill one, so a gate can wait for it
-- opts.hidden keeps the type out of the editor palette; opts.movedist and
-- opts.movespeed are the travel and speed a placed one starts with (100
-- if not given)
function enemies:register(name, def, opts)
	assert(not self.types[name], "duplicate enemy type: " .. name)
	self.types[name] = def
	if not (opts and opts.hidden) then
		-- movespeed/movedist shouldn't be hardcoded here
		entities:palette(name, "enemy", {
			place = function(x, y)
				enemies:add(x, y, opts and opts.movespeed or 100, opts and opts.movedist or 100, editor.entdir, name, nil, enemies.style[name])
			end,
		})
	end
	return def
end


-- angle: where it starts, for types that go round (a spikeball); style:
-- for a type with styles, which (1, the default, if not given); link: its
-- link id, for a killable type: the gates with it open once every enemy
-- with it is dead (gates.lua)
function enemies:add(x,y,movespeed,movedist,dir,name,angle,style,link)
	local def = self.types[name]
	if not def then
		console:warn("enemy", "unknown type %q", tostring(name))
		return false
	end
	local n = #world.entities.enemy
	def:worldInsert(x,y,movespeed,movedist,dir,name,angle)
	-- a type may add nothing
	if #world.entities.enemy == n then return false end
	-- as added (movers turn, flipping these): what's saved
	local e = world.entities.enemy[#world.entities.enemy]
	e.speedorigin, e.dirorigin = e.movespeed, e.dir
	link = tonumber(link)
	if link and def.killable then e.link = link end
	local images = self.styled[e.type]
	if images then
		e.style = math.max(1, math.min(#images, math.floor(tonumber(style) or 1)))
	end
	return true
end


-- kill an enemy: it stops, and its type lets go of what it holds or has
-- fired (def:kill(e), if the type has one)
function enemies:kill(e)
	e.alive = false
	local def = self.types[e.type]
	if def and def.kill then def:kill(e) end
end


function enemies:update(dt)
	for i, enemy in ipairs(world.entities.enemy) do

		--animate frames if given
		if #self.textures[enemy.type] > 1 then
			enemy.framecycle = math.max(0, enemy.framecycle - dt)

			if enemy.framecycle <= 0 then
				enemy.frame = enemy.frame + 1

				if enemy.frame > #self.textures[enemy.type] then
					enemy.frame = 1
				end

				enemy.framecycle = enemy.framedelay
			end

			enemy.texture = self.textures[enemy.type][math.min(enemy.frame, #self.textures[enemy.type])]

		end

		if enemy.alive then
			enemy.carried = false
			self.types[enemy.type]:checkCollision(enemy, dt)
		end
	end
end


function enemies:draw()
	local count = 0

	for i, enemy in ipairs(world.entities.enemy) do
		if world:inview(enemy) then

			count = count + 1
			if enemy.alive then
				self.types[enemy.type]:draw(enemy)
			end

			if editing or game.debug then
				local def = self.types[enemy.type]
				if def.drawdebug then def:drawdebug(enemy, i) else self:debugbox(enemy) end
			end
		end

		-- what an enemy fires can be in view when it isn't
		local def = self.types[enemy.type]
		if def.drawshots then def:drawshots(enemy) end
	end
	world.enemies = count
end


-- what alive enemies draw over the game, on screen (world:drawhud): each
-- whose type has a drawhud (eg; a boss's health bar)
function enemies:drawhud()
	for _, enemy in ipairs(world.entities.enemy) do
		local def = self.types[enemy.type]
		if enemy.alive and def.drawhud then def:drawhud(enemy) end
	end
end


-- an enemy's debug boxes (a type without its own drawdebug draws these):
-- its bounds, inset (5px), in red, and its hitbox in orange
enemies.debugcolours = {
	bounds = { 1, 0, 0, 1 }, hitbox = { 1, 0.78, 0.39, 1 },
	path = { 1, 0, 1, 1 }, pathfill = { 1, 0, 1, 0.19 },
}

function enemies:debugbox(enemy, inset)
	local c = self.debugcolours
	inset = inset or 5
	entities:debugbox(enemy.x + inset, enemy.y + inset, enemy.w - inset * 2, enemy.h - inset * 2, c.bounds)
	entities:debugbox(enemy.x, enemy.y, enemy.w, enemy.h, c.hitbox)
end


-- an enemy's path, in magenta: by default a walker's, from xorigin across
-- movedist and its frame's width
function enemies:debugpath(enemy, x, y, w, h)
	if not x then
		local frame = self.textures[enemy.type][enemy.frame or 1]
		x, y, w, h = enemy.xorigin, enemy.y, enemy.movedist + frame:getWidth(), frame:getHeight()
	end
	entities:debugbox(x, y, w, h, self.debugcolours.path, self.debugcolours.pathfill)
end
