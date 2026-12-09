-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2015 - 2022 Ricky Thomson and the Boxclip development team

--[[
	crusher: a heavy block that drops movedist px from where it was placed,
	fast, lands with a crush when it lands on a platform in view, and climbs
	back slowly. A player beneath it is killed; a player partly under it,
	or walking into its side, is pushed out to the side they're on. While
	selected in the editor it stays still, to be picked up and moved.

	movespeed is positive while it drops and negative while it climbs (it
	flips as it turns); maps save the speed it was added with.
--]]

local crusher = enemies:register("crusher", {})
enemies.textures.crusher = { love.graphics.newImage("data/images/enemies/crusher.png") }

-- its hurting box, this far inside its image all round
local INSET = 5
-- px/s, as multiples of movespeed: dropping and climbing
local DROP, CLIMB = 6, 1 / 3


function crusher:worldInsert(x, y, movespeed, movedist, dir, name)
	local texture = enemies.textures[name][1]
	x, y = x or 0, y or 0
	table.insert(world.entities.enemy, {
		x = x, y = y,
		xorigin = x, yorigin = y,
		w = texture:getWidth(), h = texture:getHeight(),
		movespeed = movespeed or 100,
		movedist = movedist or 400,
		movey = 1,
		group = "enemy",
		type = name,
		dir = 0,
		frame = 1,
		alive = true,
	})
end


-- the crush, if it came down on a platform in view
function crusher:landed(c)
	if not world:inview(c) then return end
	local bottom = c.y + c.h
	for _, p in ipairs(world.entities.platform) do
		if world:inview(p) and collision:check(c.x + INSET, bottom - 1, c.w - INSET * 2, 2, p.x, p.y, p.w, p.h) then
			sound:play(sound.effects["crush"])
			return
		end
	end
end


-- up and down between yorigin and yorigin + movedist, turning at each end
function crusher:update(c, dt)
	local bottom = c.yorigin + c.movedist
	if (editing and c.selected) or c.movespeed == 0 or c.movedist <= 0 then
		-- still: held in the editor, or with nowhere to go
		c.newY = math.max(c.yorigin, math.min(c.y, bottom))
	elseif c.movespeed > 0 then
		c.newY = c.y + c.movespeed * DROP * dt
		if c.newY >= bottom then
			c.newY, c.movespeed = bottom, -c.movespeed
			physics:update(c)
			self:landed(c)
			return
		end
	else
		c.newY = c.y + c.movespeed * CLIMB * dt
		if c.newY <= c.yorigin then
			c.newY, c.movespeed = c.yorigin, -c.movespeed
		end
	end
	physics:update(c)
end


function crusher:checkCollision(c, dt)
	self:update(c, dt)
	if mode ~= "game" or not player.alive then return end

	local left, right = c.x + INSET, c.x + c.w - INSET
	-- from beneath or the side only: nothing happens to a player above its top
	if player.y <= c.y or not collision:check(player.x, player.y, player.w, player.h,
		left, c.y + INSET, right - left, c.h - INSET * 2) then
		return
	end

	if player.x >= left and player.x + player.w <= right then
		player:die(c.type)
	elseif player.x + player.w / 2 < (left + right) / 2 then
		player.x = left - player.w
		player.xvel = math.min(player.xvel, 0)
	else
		player.x = right
		player.xvel = math.max(player.xvel, 0)
	end
	player.newX = player.x
end


function crusher:draw(c)
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(enemies.textures.crusher[1], c.x, c.y)
end


function crusher:drawdebug(c)
	enemies:debugbox(c, INSET)
	-- its drop, down from yorigin
	enemies:debugpath(c, c.x, c.yorigin, c.w, c.movedist + c.h)
end
