-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

-- the title's About screen: what title.aboutmenu's content draws (the
-- game, the GitHub mark and link, and the credits scrolling below)

title.github = love.graphics.newImage("data/images/ui/github.png")


-- About's content, centred in area: the game and who made it, the
-- GitHub mark, and the project's page as a link (opened by a click;
-- brighter under the pointer); below them the credits (title:drawreel)
-- in the room left, up to title.reelmax. To leave the credits
-- title.reelwant, the mark shrinks, then stands in the line before the
-- link; with less than title.reelmin left, there are none
function title:drawabout(area)
	local c, f = ui.theme.colors, ui.theme.fonts
	local text = homepage:gsub("^https://", "")
	local font = fonts.large
	local credits = self.aboutmenu.credits
	local creditsh = font:getHeight() + 4 + fonts.menu:getHeight() + 20
	local linkh = font:getHeight() + 8 + f.body:getHeight()
	local gap, below = 16, 10 -- px above the credits, and below them (clear of the cursor's grass)
	local s, inline = 72, false
	local function room() return area.h - creditsh - (inline and 0 or s + 14) - linkh - gap - below end
	if room() < self.reelwant then s = math.max(40, s - (self.reelwant - room())) end
	if room() < self.reelwant then inline, s = true, font:getHeight() end
	local reelh = math.min(self.reelmax, room())
	if reelh < self.reelmin then reelh = nil end
	local h = creditsh + (inline and 0 or s + 14) + linkh + (reelh and gap + reelh or 0)
	local cx = area.x + area.w / 2
	local y = math.floor(area.y + (area.h - (reelh and h + below or h)) / 2)

	love.graphics.setFont(font)
	ui.shadowprint(credits[1], area.x, y, c.text, nil, area.w, "center")
	love.graphics.setFont(fonts.menu)
	ui.shadowprint(credits[2], area.x, y + font:getHeight() + 4, c.subtitleworld, nil, area.w, "center")
	y = y + creditsh

	-- the mark above the link, or beside it
	local tw = font:getWidth(text)
	local markx = math.floor(cx - s / 2)
	local linkx = math.floor(cx - tw / 2)
	if inline then
		markx = math.floor(cx - (s + 8 + tw) / 2)
		linkx = markx + s + 8
	end
	love.graphics.setColor(1, 1, 1, 0.92 * ui.alpha)
	love.graphics.draw(self.github, markx, y, 0, s / self.github:getWidth(), s / self.github:getHeight())
	if not inline then y = y + s + 14 end

	self.link = { x = linkx, y = y, w = tw, h = font:getHeight(), url = homepage }
	local hovered = self.pointer.active and ui.over(self.link, self.pointer.x, self.pointer.y)
	love.graphics.setFont(font)
	local colour = hovered and c.text or c.value
	ui.shadowprint(text, self.link.x, y, colour)
	ui.color(colour)
	love.graphics.rectangle("fill", self.link.x, y + font:getHeight() + 1, tw, 2)
	y = y + font:getHeight() + 8

	love.graphics.setFont(f.body)
	ui.shadowprint("Source code, issues and releases", area.x, y, c.subtitleworld, nil, area.w, "center")
	y = y + f.body:getHeight() + gap

	-- narrower than the well, so what stands on Back's row is beside it
	local inset = self.reelinset
	self.reelbox = reelh and { x = area.x + inset, y = y, w = area.w - inset * 2, h = reelh }
	if self.reelbox then self:drawreel(self.reelbox) end
end


-- the credits (data/credits.lua, kept by hand) on About: a
-- reel of who made Boxclip and what it uses, by section, scrolling up through a box and looping. The
-- wheel or held up / down scroll it by hand; it goes on by itself
-- title.reelwait seconds after
title.credits = love.filesystem.load("data/credits.lua")()
title.reelspeed = 24 -- px/s, by itself
title.reelhand = 260 -- px/s, held up / down
title.reelwheel = 40 -- px a wheel step
title.reelwait = 2.5 -- seconds still, on opening About or after scrolling by hand
title.reelfade = 22 -- px faded at its top and bottom
title.reelgap = 48 -- px between the end and the start again
title.reelmin, title.reelwant, title.reelmax = 72, 130, 240 -- px, the box's height
title.reelinset = 76 -- px in from each side of the well
title.reelpos, title.reelidle = 0, 0 -- px scrolled; seconds since scrolled by hand
-- at the end of the reel, before it starts again: thanks, and a line of code
title.reelend = {
	"Thanks for playing, and to everyone who has made Boxclip with us!",
	"collision:overlaps(you, awesome) -- true",
}

-- the reel's lines for a width: { text, font, colour, y, h }..., and its
-- height (built once a width)
function title:reellines(w)
	local cache = self.reelcache
	if cache and cache.w == w then return cache.lines, cache.h end
	local c = ui.theme.colors
	local lines, y = {}, 0
	local function add(text, font, colour, before)
		y = y + (before or 0)
		local _, wrapped = font:getWrap(text, w)
		local h = #wrapped * font:getHeight()
		table.insert(lines, { text = text, font = font, colour = colour, y = y, h = h })
		y = y + h
	end
	for i, section in ipairs(self.credits) do
		add(section[1], fonts.menu, c.value, i > 1 and 18 or 0)
		for j = 2, #section do
			add(section[j], fonts.menu, c.text, j == 2 and 6 or 3)
		end
	end
	add(self.reelend[1], fonts.menu, c.title, 30)
	add(self.reelend[2], ui.theme.fonts.mono, c.value, 8)
	self.reelcache = { w = w, lines = lines, h = y }
	return lines, y
end


function title:drawreel(box)
	local pad = 14
	ui.well(box.x, box.y, box.w, box.h)
	local lines, total = self:reellines(box.w - pad * 2)
	local loop = total + self.reelgap
	local top = box.y + pad - self.reelpos % loop
	love.graphics.push("all")
	love.graphics.setScissor(box.x, box.y, box.w, box.h)
	-- copies of the reel one after another, as many as fill the box
	while top < box.y + box.h do
		for _, l in ipairs(lines) do
			local y = top + l.y
			if y + l.h > box.y and y < box.y + box.h then
				-- fading out towards the box's top and bottom
				local mid = y + l.h / 2
				local edge = math.min(mid - box.y, box.y + box.h - mid)
				local alpha = math.max(0, math.min(1, edge / self.reelfade))
				love.graphics.setFont(l.font)
				ui.shadowprint(l.text, box.x + pad, math.floor(y), l.colour, alpha, box.w - pad * 2, "center")
			end
		end
		top = top + loop
	end
	love.graphics.pop()
end


-- the reel on About moves by itself, or by held up / down (or the stick)
function title:updatereel(dt)
	local dir = 0
	if not transitions.active and not console.active then
		local axis_y = joystick.active and joystick.active:getGamepadAxis("lefty") or 0
		if love.keyboard.isDown("down", "s") or joystick:isDown("dpdown") or axis_y > 0.55 then
			dir = 1
		elseif love.keyboard.isDown("up", "w") or joystick:isDown("dpup") or axis_y < -0.55 then
			dir = -1
		end
	end
	if dir ~= 0 then
		self.reelpos = self.reelpos + dir * self.reelhand * dt
		self.reelidle = 0
	else
		self.reelidle = self.reelidle + dt
		if self.reelidle >= self.reelwait then
			self.reelpos = self.reelpos + self.reelspeed * dt
		end
	end
end
