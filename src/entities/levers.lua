-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

levers = {}
levers.path = "data/images/levers/"
levers.off = love.graphics.newImage(levers.path .. "lever.png")
levers.on = love.graphics.newImage(levers.path .. "lever_on.png")

entities:register("lever", levers, {
	draworder = 58, updateorder = 114, saveorder = 76,
	tab = "Hazards",
	mmap = {0.7, 0.75, 0.85, 1}, -- iron: pale steel
	save = function(e)
		local link = e.link and "," .. e.link or ""
		return "levers:add(" .. math.round(e.x) .. "," .. math.round(e.y) .. link .. ")"
	end,
})
entities:palette("lever", "lever", {
	place = function(x, y) levers:add(x, y) end,
})


function levers:add(x, y, link)
	local e = {
		x = x or 0,
		y = y or 0,
		w = self.off:getWidth(),
		h = self.off:getHeight(),
		group = "lever",
		link = tonumber(link),
		active = false,
	}
	table.insert(world.entities.lever, e)
	return e
end


function levers:update()
	if mode ~= "game" or not player.alive then return end
	for _, e in ipairs(world.entities.lever) do
		if not e.active and collision:check(player.x, player.y, player.w, player.h, e.x, e.y, e.w, e.h) then
			e.active = true
			console:debug("lever", "lever at %d,%d pulled", math.round(e.x), math.round(e.y))
		end
	end
end


function levers:draw()
	local count = 0
	for _, e in ipairs(world.entities.lever) do
		if world:inview(e) then
			count = count + 1
			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(e.active and self.on or self.off, e.x, e.y)
			if editing or game.debug then
				entities:debugbox(e.x, e.y, e.w, e.h, { 1, 0.58, 0, 1 })
			end
		end
	end
	world.levers = count
end
