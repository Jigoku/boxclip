-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

pickups = {}

pickups.magnet_power = 200
pickups.path = "data/images/pickups/"

entities:register("pickup", pickups, {
	draworder = 100, updateorder = 80, saveorder = 30,
	tab = "Pickups",
	mmap = {0.35, 1, 0.45, 1},   -- treasure: green
	-- one dropped in play (out of a crate or casket) isn't part of the map
	save = function(e)
		if e.dropped then return nil end
		return "pickups:add("..math.round(e.x)..","..math.round(e.y)..","..mapio.quote(e.type)..")"
	end,
	-- one pasted in the editor is placed, and part of the map
	paste = function(e) e.dropped = false end,
})

-- the images' names, in the order textures:load gives the images, so a
-- pickup's place in the list is its image's
local _, names = textures:files(pickups.path)
pickups.list = names
for _, name in ipairs(pickups.list) do
	entities:palette(name, "pickup", { place = function(x, y) pickups:add(x, y, name) end })
end

pickups.textures = textures:load(pickups.path)

-- a pickup type's place in pickups.list (and pickups.textures)
function pickups.slot(type)
	for i, name in ipairs(pickups.list) do
		if name == type then return i end
	end
end

-- what each pickup scores when collected
pickups.scores = { gem = 200, life = 1000, magnet = 1000, shield = 1000, star = 2500 }

-- the gems (tools/gengems.py): each cut in each colour, one picked at
-- random for each gem added. spots are each one's bright pixels in its
-- upper part, where the glint shows
pickups.gems = {}
pickups.glint = love.graphics.newImage(pickups.path .. "gems/glint.png")
do
	local files = love.filesystem.getDirectoryItems(pickups.path .. "gems")
	table.sort(files, textures.naturalless)
	for _, file in ipairs(files) do
		if file:match("^%a+_%a+%.png$") then
			local path = pickups.path .. "gems/" .. file
			local data = love.image.newImageData(path)
			local best, spots = 0, {}
			for y = 0, math.floor(data:getHeight() * 0.65) do
				for x = 0, data:getWidth() - 1 do
					local r, g, b, a = data:getPixel(x, y)
					if a > 0.98 then
						local v = r + g + b
						if v > best + 0.15 then best, spots = v, {} end
						if v >= best - 0.15 then table.insert(spots, { x + 0.5, y + 0.5 }) end
					end
				end
			end
			if #spots == 0 then spots = { { data:getWidth() / 3, data:getHeight() / 3 } } end
			table.insert(pickups.gems, { image = love.graphics.newImage(data), spots = spots })
		end
	end
end

-- the sparkle: every period seconds (each gem its own, from 1.6 to 3.2)
-- a glint grows and fades over glinttime, and the stone brightens a little
pickups.glinttime = 0.45
pickups.glintsize = 11
pickups.glintlift = 0.1


-- a pickup of type (its file's name) with its top left at x, y; returns it
function pickups:add(x,y,type,dropped)
	for i,pickup in ipairs(pickups.list) do
		--loop over entity.list, find matching name
		-- then only insert when a match is found
		if pickup == type then

			local e = {
				x =x or 0,
				y =y or 0,
				w = self.textures[i]:getWidth(),
				h = self.textures[i]:getHeight(),
				group = "pickup",
				type = type,
				collected = false,
				dropped = dropped or false,
				attract = false,
				bounce = true,
				slot = i,
				-- a gem's cut and colour (its place in pickups.gems), and
				-- its sparkle's period and phase
				gem = type == "gem" and #pickups.gems > 0 and love.math.random(#pickups.gems) or nil,
				period = 1.6 + love.math.random() * 1.6,
				phase = love.math.random() * 3.2,
				-- slows to a stop once thrown sideways (by a spring)
				friction = 1500, dir = 0, lastdir = 0,
				xvel = 0,
				yvel = 0,
				score = pickups.scores[type] or 0,
			}
			table.insert(world.entities.pickup, e)
			return e
		end
	end
end


function pickups:update(dt)
	for i, pickup in ipairs(world.entities.pickup) do
		if not pickup.collected then
			--pulls all gems to player when attract = true, while the
			--player has the magnet
			if pickup.attract and not player.hasmagnet then pickup.attract = false end
			if pickup.attract then
				pickup.speed = pickup.speed + (pickups.magnet_power*2) *dt
				if player.alive then
					local angle = math.atan2(player.y+player.h/2 - pickup.h/2 - pickup.y, player.x+player.w/2 - pickup.w/2 - pickup.x)
					pickup.newX = pickup.x + (math.cos(angle) * pickup.speed * dt)
					pickup.newY = pickup.y + (math.sin(angle) * pickup.speed * dt)
				end
			else
				pickup.speed = 100
				physics:applyGravity(pickup, dt)
				-- one thrown (out of a casket) keeps its sideways speed
				-- until it first lands or bounces
				local friction, falling = pickup.friction, pickup.yvel < 0
				if pickup.thrown then pickup.friction = 0 end
				physics:applyVelocity(pickup,dt)
				pickup.friction = friction
				physics:traps(pickup,dt)
				physics:platforms(pickup, dt)
				physics:crates(pickup, dt)
				if pickup.thrown and falling and pickup.yvel >= 0 then pickup.thrown = nil end
			end

			physics:update(pickup)

			-- one just thrown can't be collected yet
			if pickup.wait then
				pickup.wait = pickup.wait - dt
				if pickup.wait <= 0 then pickup.wait = nil end
			end

			if mode == "game" and not pickup.collected and not pickup.wait then
				if player.hasmagnet then
					if collision:check(player.x-pickups.magnet_power,player.y-pickups.magnet_power,
						player.w+(pickups.magnet_power*2),player.h+(pickups.magnet_power*2),
						pickup.x, pickup.y,pickup.w,pickup.h) then

						if not pickup.attract then
							pickup.attract = true
						end
					end
				end

				if player.alive and collision:check(player.x,player.y,player.w,player.h,
					pickup.x, pickup.y,pickup.w,pickup.h) then
						popups:add(pickup.x+pickup.w/2,pickup.y+pickup.h/2,"+"..pickup.score)
						console:debug("world", "%s#%d collected", pickup.group, i)
						player:collect(pickup)
						pickup.collected = true

				end
			end
		end
	end
end


function pickups:draw()
	local count = 0
	for i, pickup in ipairs(world.entities.pickup) do
		if not pickup.collected and world:inview(pickup) then
			count = count + 1

			local texture = self.textures[pickup.slot]

			if pickup.type == "gem" then
				pickups:drawgem(pickup, texture)
			end

			if pickup.type == "life" then
				love.graphics.setColor(1,0,0, 1)
				love.graphics.draw(texture, pickup.x, pickup.y, 0, 1, 1)
			end

			if pickup.type == "magnet" then
				love.graphics.setColor(1,1,1, 1)
				love.graphics.draw(texture, pickup.x, pickup.y, 0, 1, 1)
			end

			if pickup.type == "shield" then
				love.graphics.setColor(1,1,1, 1)
				love.graphics.draw(texture, pickup.x, pickup.y, 0, 1, 1)
			end

			if pickup.type == "star" then
				love.graphics.setColor(1,1,1, 1)
				love.graphics.draw(texture, pickup.x, pickup.y, 0, 1, 1)
			end

			if editing or game.debug then
				pickups:drawdebug(pickup, i)
			end
		end
	end
	world.pickups = count
end


-- a gem, and its glint while one shows
function pickups:drawgem(pickup, texture)
	local gem = pickup.gem and self.gems[pickup.gem]
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(gem and gem.image or texture, pickup.x, pickup.y)
	if not gem or not pickup.period then return end

	local t = love.timer.getTime() + pickup.phase
	local u = (t % pickup.period) / self.glinttime
	if u >= 1 then return end
	local k = math.sin(u * math.pi)
	-- a different spot each time round
	local spot = gem.spots[math.floor(t / pickup.period) % #gem.spots + 1]
	love.graphics.setBlendMode("add")
	love.graphics.setColor(1, 1, 1, self.glintlift * k)
	love.graphics.draw(gem.image, pickup.x, pickup.y)
	local g = self.glint
	local s = self.glintsize * k / g:getWidth()
	love.graphics.setColor(1, 1, 1, math.min(1, k * 1.4))
	love.graphics.draw(g, pickup.x + spot[1], pickup.y + spot[2], u * math.pi / 4, s, s, g:getWidth() / 2, g:getHeight() / 2)
	love.graphics.setBlendMode("alpha")
end


function pickups:drawdebug(pickup, i)
	entities:debugbox(pickup.x, pickup.y, pickup.w, pickup.h, { 0.39, 1, 0.39, 0.39 })
end


function pickups:destroy(pickups, i)
	-- fade/collect animation can be added here
	table.remove(pickups, i)
end


