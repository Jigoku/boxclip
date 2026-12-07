-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2015 - 2022 Ricky K. Thomson and the Boxclip development team


chainlink = {}

chainlink.textures = {
	["link"]   = love.graphics.newImage("data/images/tiles/link.png"),
	["origin"] = love.graphics.newImage("data/images/tiles/link_origin.png"),
}

function chainlink:draw(entity)
	--origin
	love.graphics.setColor(1,1,1,1)
	love.graphics.draw(self.textures["origin"], entity.xorigin-self.textures["origin"]:getWidth()/2, entity.yorigin-self.textures["origin"]:getHeight()/2, 0,1,1)

	local r = 0

	--link
	while r < entity.radius do
		r = r + self.textures["link"]:getHeight()
		local x = r * math.cos(entity.angle) + entity.xorigin
		local y = r * math.sin(entity.angle) + entity.yorigin

		love.graphics.draw(self.textures["link"], x-self.textures["link"]:getWidth()/2, y-self.textures["link"]:getHeight()/2, 0,1,1)
	end

end
