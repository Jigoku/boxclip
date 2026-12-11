-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

-- a landed icicle's art (icicle.lua draws it). Maps saved while a landed
-- icicle had this type load it as the icicle it was, hanging again
local icicle_d = enemies:register("icicle_d", {}, {hidden = true})
enemies.textures["icicle_d"] = { love.graphics.newImage( "data/images/enemies/icicle_d.png"),}
enemies:styles("icicle_d", "icicle_d")


function icicle_d:worldInsert(x,y,movespeed,movedist,dir,name)
	enemies.types.icicle:worldInsert(x,y,movespeed,movedist,dir,"icicle")
end


function icicle_d:checkCollision(enemy, dt)
end

function icicle_d:draw(enemy)
	local texture = enemies:image(enemy)
	love.graphics.setColor(1,1,1,1)
	love.graphics.draw(texture, enemy.x, enemy.y, 0,1,1)
end
