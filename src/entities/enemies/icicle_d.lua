-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2015 - 2022 Ricky Thomson and the Boxclip development team

local icicle_d = enemies:register("icicle_d", {}, {hidden = true})
enemies.textures["icicle_d"] = { love.graphics.newImage( "data/images/enemies/icicle_d.png"),}


function icicle_d:worldInsert(x,y,movespeed,movedist,dir,name)
end


function icicle_d:checkCollision(enemy, dt)
end

function icicle_d:draw(enemy)
	local texture = enemies.textures[enemy.type][1]
	love.graphics.setColor(1,1,1,1)
	love.graphics.draw(texture, enemy.x, enemy.y, 0,1,1)
end
