-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

portals = {}

portals.textures = {
	["goal"] = love.graphics.newImage("data/images/portals/goal.png"),
	["goal_activated"] = love.graphics.newImage("data/images/portals/goal_activated.png"),
	-- the spawn stands on a teleporter pad, lit (the checkpoints' pad)
	["spawn"] = love.graphics.newImage("data/images/checkpoints/pad_on.png"),
}

portals.mmap = {0.4, 0.65, 1, 1}
portals.mmapgoal = {1, 1, 1, 1}

entities:register("portal", portals, {
	draworder = 80, updateorder = 40, saveorder = 100,
	tab = "Markers",
	-- progress: the spawn and doorways blue, the goal white
	mmap = function(e) return e.type == "goal" and portals.mmapgoal or portals.mmap end,
	save = function(e)
		local target = e.target and ","..mapio.quote(e.target) or ""
		return "portals:add("..math.round(e.x)..","..math.round(e.y)..","..mapio.quote(e.type)..target..")"
	end,
	-- the wheel steps a doorway through where it can lead
	texture = function(e, dy)
		if e.type ~= "doorway" then return false end
		portals:steptarget(e, dy)
		return true
	end,
	-- a map has one spawn and one goal: a pasted one replaces it
	paste = function(e)
		if e.type == "spawn" or e.type == "goal" then editor:removeall("portal", e.type) end
	end,
})

-- where a doorway can lead: back to the map the player came from, or a map
function portals:targets()
	local targets = { self.back }
	for _, map in ipairs(mapio:getmaps()) do
		if map:match("%.lua$") then table.insert(targets, map) end
	end
	return targets
end

-- step a doorway's target through portals:targets()
function portals:steptarget(e, dy)
	local targets = self:targets()
	local n = 1
	for i, target in ipairs(targets) do
		if target == e.target then n = i end
	end
	n = (n - 1 - dy) % #targets + 1
	e.target = targets[n]
	editor:toast("Doorway to " .. (e.target == self.back and "the previous map" or e.target))
	console:debug("editor", "doorway target %s", e.target)
end
-- a map has one spawn and one goal: placing one moves it
entities:palette("spawn", "portal", {
	place = function(x, y)
		editor:removeall("portal", "spawn")
		portals:add(x, y, "spawn")
	end,
})
entities:palette("goal", "portal", {
	place = function(x, y)
		editor:removeall("portal", "goal")
		portals:add(x, y, "goal")
	end,
})

-- a doorway's target that returns to the map the player came from
portals.back = "back"
entities:palette("doorway", "portal", { place = function(x, y) portals:add(x, y, "doorway", portals.back) end })

-- a doorway's size: wide and tall enough to stand the player in
portals.doorw = 80
portals.doorh = 120

-- up was held last update; a doorway is entered when up is pressed
portals.upheld = false


-- target is only used by a doorway: the map file it leads to (eg;
-- "bonus.lua"), or portals.back
function portals:add(x,y,type,target)
	if type == "spawn" then
		table.insert(world.entities.portal, {
			--dimensions
			x = x or 0,
			y = y or 0,
			w = player.w,
			h = player.h,
			--properties
			group = "portal",
			type = type,
		})

	elseif type == "goal" then
		table.insert(world.entities.portal, {
			--dimensions
			x = x or 0,
			y = y or 0,
			w = self.textures[type]:getWidth(),
			h = self.textures[type]:getHeight(),
			--properties
			group = "portal",
			type = type,
			activated = false,
		})

	elseif type == "doorway" then
		table.insert(world.entities.portal, {
			--dimensions
			x = x or 0,
			y = y or 0,
			w = self.doorw,
			h = self.doorh,
			--properties
			group = "portal",
			type = type,
			target = target or self.back,
		})
	end

end


function portals:update(dt)
	if mode == "editing" then return end

	-- up pressed this update, not held from before (eg; from going
	-- through the last doorway)
	local up = input:held("up")
	local enter = up and not self.upheld
	self.upheld = up
	enter = enter and player.alive and not world.complete

	for _, portal in ipairs(world.entities.portal) do
		if world:inview(portal) then
			if collision:check(player.x,player.y,player.w,player.h,
				portal.x, portal.y,portal.w,portal.h) then

				if portal.type == "goal" then
					if not portal.activated then
						portal.activated = true
						popups:add(portal.x+portal.w/2,portal.y+portal.h/2,"LEVEL COMPLETE")
						sound:play(sound.effects["goal"])
						sound:playbgm("sounds/music/level_complete.ogg")
						console:info("world", "goal reached")
						world:endoflevel()
					end

				elseif portal.type == "doorway" and enter then
					-- taken by world:update once this update is done
					world.door = portal
				end

			end
		end
	end
end


function portals:draw()
	local count = 0

	for i, portal in ipairs(world.entities.portal) do
		if world:inview(portal) then
		count = count + 1

			if portal.type == "doorway" then
				self:drawdoorway(portal)

			elseif portal.type == "spawn" then
				--the pad, its bottom middle at the spawn's
				local texture = self.textures["spawn"]
				love.graphics.setColor(1,1,1,1)
				love.graphics.draw(texture,
					math.round(portal.x + portal.w/2 - texture:getWidth()/2),
					portal.y + portal.h - texture:getHeight())

			elseif portal.type == "goal" then
				love.graphics.setColor(1,1,1,1)

				local texture = self.textures[portal.activated and "goal_activated" or "goal"]
				love.graphics.draw(texture, portal.x, portal.y, 0,1,1)

				if portal.activated then
					--debug
					love.graphics.setFont(fonts.large)
					love.graphics.setColor(1,0,0,1)
					love.graphics.print("next map in: " .. math.round(world.scoreboard.timer,0),portal.x-10,portal.y-20)
					love.graphics.setFont(fonts.default)
				end
			end

			if editing or game.debug then
				self:drawdebug(portal, i)
			end

		end
	end
	world.portals = count
end


-- a doorway's arch, its opening and step, in x, y, w, h (also drawn on
-- the title screen, to enter a map)
function portals:drawdoor(x, y, w, h, alpha)
	local a = alpha or 1
	local r = w / 2 - 8

	--frame, in the theme's platform colour
	love.graphics.setColor(platform_r*0.6, platform_g*0.6, platform_b*0.6, a)
	love.graphics.rectangle("fill", x, y + r + 8, w, h - r - 8)
	love.graphics.arc("fill", x + w/2, y + r + 8, r + 8, math.pi, math.pi*2)

	--dark opening
	love.graphics.setColor(0.06, 0.05, 0.08, a)
	love.graphics.rectangle("fill", x + 8, y + r + 8, w - 16, h - r - 8)
	love.graphics.arc("fill", x + w/2, y + r + 8, r, math.pi, math.pi*2)

	--step
	love.graphics.setColor(platform_top_r, platform_top_g, platform_top_b, a)
	love.graphics.rectangle("fill", x - 4, y + h - 6, w + 8, 6)
end


function portals:drawdoorway(portal)
	local x, y, w, h = portal.x, portal.y, portal.w, portal.h
	self:drawdoor(x, y, w, h)

	if mode == "editing" then
		--where it leads
		love.graphics.setFont(fonts.default)
		love.graphics.setColor(1, 1, 1, 1)
		local text = portal.target == self.back and "(back)" or portal.target:gsub("%.lua$", "")
		love.graphics.printf(text, x - 40, y + h/2 - 6, w + 80, "center")

	elseif collision:check(player.x,player.y,player.w,player.h, x,y,w,h) then
		--the player can go in: an arrow above the doorway
		local bob = math.sin(love.timer.getTime() * 6) * 4
		local cx, ty = x + w/2, y - 26 + bob
		love.graphics.setColor(1, 1, 1, 0.9)
		love.graphics.polygon("fill", cx, ty, cx + 12, ty + 14, cx - 12, ty + 14)
	end
end


function portals:drawdebug(portal, i)
	entities:debugbox(portal.x, portal.y, portal.w, portal.h, { 1, 0, 0, 1 }, { 1, 0.39, 0, 0.19 })
end



