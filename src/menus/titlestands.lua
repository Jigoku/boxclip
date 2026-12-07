-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

-- what stands on the title's selected row: the player, or a row's icon
-- (title.stands), and the door the player runs into to start a map

-- what stands on a row with stand = name in place of the player (a Back
-- row: back) (tools/gentitleicons.py): its images, drawn over one another;
-- spin, the one that turns about its middle
local function icon(name) return love.graphics.newImage("data/images/ui/title/" .. name .. ".png") end
title.stands = {
	edit = { icon("construction"), icon("pencil") },
	new = { icon("construction"), icon("plus") },
	back = { icon("back") },
	options = { icon("cog"), icon("spanner"), spin = 1 },
	about = { icon("about") },
	quit = { icon("quit") },
	keyboard = { icon("keyboard") },
	sound = { icon("sound") },
	graphics = { icon("graphics") },
	joystick = { icon("joystick") },
	volume = { icon("volume") },
	output = { icon("output") },
	vsync = { icon("vsync") },
	fpslimit = { icon("fpslimit") },
	fullscreen = { icon("fullscreen") },
	home = { icon("home") },
	play = { icon("play") },
}
title.spinspeed = 0.6 -- radians a second


-- the player, idling on the right end of the selected row's platform,
-- facing left, moving with it; kept inside the well
title.playerinset = 14 -- px in from the platform's right end

function title:playerroom()
	return player.sprite.idle[1]:getHeight() + 4
end

-- a row's stand (title.stands) in place of the player: on the right end
-- of its platform, as the player stands
function title:drawstand(stand)
	local list = self.menu
	local w, h = stand[1]:getWidth(), stand[1]:getHeight()
	local x = math.floor(list.x + list.w - self.playerinset - w)
	local y = math.floor(list.cursor_y - h)
	local a = self.wellarea
	love.graphics.setScissor(a.x - 12, a.y - 12, a.w + 24, a.h + 24)
	self:drawicon(stand, x, y, 1, self:enteringalpha())
	love.graphics.setScissor()
end

-- a stand's images (title.stands) with their top left at x, y, scaled by
-- scale
function title:drawicon(stand, x, y, scale, alpha)
	local w, h = stand[1]:getWidth() * scale, stand[1]:getHeight() * scale
	love.graphics.setColor(1, 1, 1, ui.alpha * (alpha or 1))
	for i, img in ipairs(stand) do
		local turn = i == stand.spin and love.timer.getTime() * self.spinspeed or 0
		love.graphics.draw(img, x + w / 2, y + h / 2, turn, scale, scale, img:getWidth() / 2, img:getHeight() / 2)
	end
end

function title:drawplayer()
	local list = self.menu
	if not self:rowinview() then return end
	local item = self.activemenu and self.activemenu[list.selected]
	local stand = item and (item.stand or item.back and "back")
	if stand then
		self:drawstand(self.stands[stand])
		return
	end
	local e = self.entering
	local frames, frame, alpha = player.sprite.idle, nil, 1
	if e and e.t >= self.doorfade then
		-- running to the door, then gone through it
		frames = player.sprite.run
		frame = math.floor(e.t / 0.075)
		alpha = 1 - math.min(1, e.gone / self.doorgone)
	end
	local tex = frames[(frame or math.floor(love.timer.getTime() / 0.4)) % #frames + 1]
	local x = list.x + list.w - self.playerinset - tex:getWidth() - (e and e.run or 0)
	local y = math.floor(list.cursor_y - tex:getHeight())
	local a = self.wellarea
	love.graphics.setScissor(a.x - 12, a.y - 12, a.w + 24, a.h + 24)
	love.graphics.setColor(1, 1, 1, alpha * ui.alpha)
	-- flipped to face left
	love.graphics.draw(tex, math.floor(x) + tex:getWidth(), y, 0, -1, 1)
	love.graphics.setScissor()
end


-- entering a map (picked to play): a door fades in on the left of its
-- row, in place of its name; the player runs left along the platform into
-- it and is gone, then the game starts
title.doorfade = 0.35 -- seconds for the door to fade in
title.doorgone = 0.25 -- seconds for the player to fade inside it
title.doorw, title.doorh = 64, 100
title.runspeed = 500 -- px/s, as the player runs in game

function title:enter(map)
	self.entering = { map = map, t = 0, run = 0, gone = 0 }
	-- its row scrolled into view (it may have been scrolled away)
	self.menu:ensurevisible()
end


-- true if the selected row is in view, to stand the player (and a door)
-- on (or what stands there instead, title.stands). In a menu with content
-- (About) it stands at the right end, clear of the content centred above
function title:rowinview()
	local list = self.menu
	if list.cursor_h <= 1 then return false end
	return list.cursor_y >= list.y - 2 and list.cursor_y <= list.y + list.h
end


-- the door's x, y, w, h: stood on the selected row, where its name starts
function title:doorbounds()
	local list = self.menu
	return list.x + 14, math.floor(list.cursor_y - self.doorh + 6), self.doorw, self.doorh
end


function title:updateentering(dt)
	local e = self.entering
	if not e or e.started then return end
	e.t = e.t + dt
	if e.t < self.doorfade then return end

	local list = self.menu
	local dx, _, dw = self:doorbounds()
	local pw = player.sprite.idle[1]:getWidth()
	local centre = list.x + list.w - self.playerinset - pw / 2 - e.run
	if centre > dx + dw / 2 then
		e.run = e.run + self.runspeed * dt
	else
		e.gone = e.gone + dt
		if e.gone >= self.doorgone then
			e.started = true
			world.map = e.map
			transitions:fadeoutmode("game")
			sound:play(sound.effects["start"])
		end
	end
end


function title:drawdoor()
	local e = self.entering
	if not e or not self:rowinview() then return end
	local a = self.wellarea
	love.graphics.setScissor(a.x - 12, a.y - 12, a.w + 24, a.h + 24)
	local x, y, w, h = self:doorbounds()
	portals:drawdoor(x, y, w, h, math.min(1, e.t / self.doorfade) * ui.alpha)
	love.graphics.setScissor()
end


-- how much of the menu shows while entering: fading as the door appears,
-- leaving the player, the selected row's platform and the door in the well
function title:enteringalpha()
	return self.entering and 1 - math.min(1, self.entering.t / self.doorfade) or 1
end


-- rows while entering: all of them fade as the door appears (the selected
-- one's platform is the cursor, which stays)
function title.drawentering(item, x, y, w, h, active, hovered, alpha)
	ui.list.drawitem(item, x, y, w, h, active, hovered, (alpha or 1) * title:enteringalpha())
end
