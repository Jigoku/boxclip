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



enemies = {}


-- registered enemy types, keyed by name (see enemies:register)
enemies.types = {}
enemies.textures = {}

entities:register("enemy", enemies, {
	draworder = 110, updateorder = 110, saveorder = 70,
	tab = "Enemies",
	mmap = {1, 0.19, 0.19, 1},
	-- a start angle (eg; a spikeball's) only when it has one
	save = function(e)
		local angle = e.angleorigin and e.angleorigin ~= 0 and ","..math.round(e.angleorigin * 1000) / 1000 or ""
		return "enemies:add("..math.round(e.xorigin)..","..math.round(e.yorigin)..","..e.movespeed..","..e.movedist ..","..e.dir..","..mapio.quote(e.type)..angle..")"
	end,
	-- [ / ] as the enemy's type has it
	attribute = function(e, dir, dt)
		local def = enemies.types[e.type]
		return def and def.attribute and def:attribute(e, dir, dt)
	end,
})


-- an enemy type's fixed selectable area, if it has one (see editor:bounds)
function enemies:selectbounds(e)
	local def = self.types[e.type]
	if def and def.selectbounds then return def:selectbounds(e) end
end


-- register an enemy type; called by each file in entities/enemies/
-- opts.hidden keeps the type out of the editor palette
function enemies:register(name, def, opts)
	assert(not self.types[name], "duplicate enemy type: " .. name)
	self.types[name] = def
	if not (opts and opts.hidden) then
		-- movespeed/movedist shouldn't be hardcoded here
		entities:palette(name, "enemy", {
			place = function(x, y) enemies:add(x, y, 100, 100, editor.entdir, name) end,
		})
	end
	return def
end


-- angle: where it starts, for types that go round (a spikeball)
function enemies:add(x,y,movespeed,movedist,dir,name,angle)
	local def = self.types[name]
	if not def then
		console:warn("enemy", "unknown type %q", tostring(name))
		return false
	end
	def:worldInsert(x,y,movespeed,movedist,dir,name,angle)
	return true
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

			--update bounds
			--enemy.w = enemy.texture:getWidth()
			--enemy.h = enemy.texture:getHeight()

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

			if editing or debug then
				self.types[enemy.type]:drawdebug(enemy, i)
			end
		end

		-- what an enemy fires can be in view when it isn't
		local def = self.types[enemy.type]
		if def.drawshots then def:drawshots(enemy) end
	end
	world.enemies = count
end








