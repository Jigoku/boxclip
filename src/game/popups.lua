-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2015 - 2022 Ricky K. Thomson and the Boxclip development team

popups = {}

function popups:add(x,y,text,entity)
	table.insert(popups, {
		xorigin = x,
		yorigin = y,
		x = x,
		y = y,
		speed = 150,
		fadespeed = 2,
		text = text,
		o = 1
	})
end


function popups:draw()
	local oldfont = love.graphics.getFont()
	love.graphics.setFont(fonts.popups)
	for _,p in ipairs(popups) do
		--shadow
		love.graphics.setColor(0,0,0,p.o)
		love.graphics.printf(p.text, p.x-fonts.popups:getWidth(p.text)/2+1,p.y+1,fonts.popups:getWidth(p.text),"center")

		-- text
		love.graphics.setColor(1,1,0,p.o)
		love.graphics.printf(p.text, p.x-fonts.popups:getWidth(p.text)/2,p.y,fonts.popups:getWidth(p.text),"center")
	end
	love.graphics.setFont(oldfont)
end


function popups:update(dt)
	-- from the end, so removing one doesn't skip the next
	for i,p in ripairs(popups) do
		p.y = p.y - p.speed *dt
		 if p.y < p.yorigin - 50 then
			p.o = p.o - p.fadespeed *dt
			if p.o <= 0 then
				table.remove(popups,i)
			end
		 end
	end
end
