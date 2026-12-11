-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

tips = {}

entities:register("tip", tips, {
	draworder = 150, updateorder = 120, saveorder = 150,
	tab = "Markers",
	save = function(e)
		return "tips:add("..math.round(e.xorigin)..","..math.round(e.yorigin)..","..mapio.quote(e.text)..")"
	end,
})
entities:palette("tip", "tip", {
	place = function(x, y)
		tips:add(x,y,"this is a multi line text test to see how everything can fit nicely in the frame")
	end,
})

-- the text a tip shows: {version} is the game's version (conf.lua), so a
-- map can name it and stay current; the map keeps the text as written
function tips.expand(text)
	return (text:gsub("{version}", function() return version end))
end


function tips:add(x,y,text)

	local shown = tips.expand(text)
	local wrapw, t = fonts.tips:getWrap(shown, love.math.random(100,300))
	local padding = 10

	local w = wrapw+padding*2
	local h = (fonts.tips:getHeight()+fonts.tips:getLineHeight())*(#t) + padding*2

	table.insert(world.entities.tip,{
		x = x ,
		y = y,
		xorigin = x,
		yorigin = y,

		w = w,
		h = h,

		padding = padding,
		text = text,
		shown = shown,
		time = love.math.random(100),
		yspeed = 1,
		xspeed = 2,
		group = "tip"
	})
end


-- editor selection: the placed position, not the bobbing one
function tips:selectbounds(tip)
	return tip.xorigin, tip.yorigin, tip.w, tip.h
end


function tips:update(dt)
	if paused then return end
	for _, tip in ipairs(world.entities.tip) do
		if world:inview(tip) then
			tip.x = tip.xorigin - math.sin(tip.time*tip.xspeed*math.pi) * 3
			tip.y = tip.yorigin - math.sin(tip.time*tip.yspeed*math.pi) * 3
			tip.time = tip.time + dt
		end
	end
end


function tips:draw()
	local count = 0

	local lw = love.graphics.getLineWidth()
	love.graphics.setLineWidth(2)

	for i, tip in ipairs(world.entities.tip) do
		if world:inview(tip) then
			count = count + 1

			local corners = 15

			--background
			love.graphics.setColor(1,1,1,0.78)
			love.graphics.rectangle("fill", tip.x, tip.y, tip.w, tip.h-tip.padding,corners)

			--frame
			love.graphics.setColor(0,0,0,1)
			love.graphics.rectangle("line", tip.x, tip.y, tip.w, tip.h-tip.padding,corners)

			--tip text
			love.graphics.setFont(fonts.tips)
			love.graphics.printf(tip.shown, tip.x+tip.padding, tip.y+tip.padding, tip.w-tip.padding*2, "center")

			if game.debug or editing then
				self:drawdebug(tip, i)
			end
		end

	end
	world.tips = count

	love.graphics.setLineWidth(lw)
end

function tips:drawdebug(tip, i)
	entities:debugbox(tip.xorigin, tip.yorigin, tip.w, tip.h, { 0, 1, 1, 0.39 })
end
