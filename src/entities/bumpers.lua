-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

bumpers = {}
bumpers.scalespeed =  5
bumpers.maxscale = 1.5

bumpers.textures = textures:load("data/images/bumpers/")


entities:register("bumper", bumpers, {
	draworder = 50, updateorder = 100, saveorder = 120,
	tab = "Bouncy",
	mmap = {1, 0.6, 0.8, 1},     -- bouncy: pink
	save = function(e)
		return "bumpers:add("..math.round(e.x)..","..math.round(e.y)..")"
	end,
})
entities:palette("bumper", "bumper", { place = function(x, y) bumpers:add(x, y) end })


function bumpers:add(x,y)

	table.insert(world.entities.bumper, {
		--position
		x = x or 0,
		y = y or 0,
		w = self.textures[1]:getWidth(),
		h = self.textures[1]:getHeight(),
		texture = self.textures[1],
		--properties
		score = 25,
		totalscore = 250,
		force = 1000,
		group = "bumper",
		scale = 1,

	})

end


function bumpers:update(dt)
	for i, bumper in ipairs(world.entities.bumper) do
		if bumper.scale > 1 then
			bumper.scale = bumper.scale - bumpers.scalespeed *dt
			if bumper.scale <= 1 then
				bumper.scale = 1
			end
		end
	end
end


function bumpers:draw()
	local count = 0

	for i, bumper in ipairs(world.entities.bumper) do
		if world:inview(bumper) then
			count = count + 1
			love.graphics.setColor(1,1,1,1)

			--offset for centred scaling
			local ox, oy = bumper.w *.5, bumper.h * .5


			if bumper.scale > 1 then
			love.graphics.draw(
				bumper.texture, bumper.x+ox+love.math.random(-5,5), bumper.y+oy+love.math.random(-5,5), 0,
				bumper.scale, bumper.scale,
				ox,oy
			)
			else
			love.graphics.draw(
				bumper.texture, bumper.x+ox, bumper.y+oy, 0,
				bumper.scale, bumper.scale,
				ox,oy
			)
			end

			if editing or game.debug then
				love.graphics.setColor(1,0.58,0,1)
				love.graphics.rectangle("line", bumper.x, bumper.y, bumper.w, bumper.h)
			end
		end
	end
	world.bumpers = count
end




