-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

gameover = {}

function gameover:init()
	mode = "gameover"
	self.bg = love.graphics.newImage("data/images/platforms/0001.png")
	self.bg:setWrap("repeat", "repeat")
	self.bgquad = love.graphics.newQuad( 0,0, love.graphics.getWidth(), love.graphics.getHeight(), self.bg:getDimensions() )
	self.bgscroll = 0
	self.bgscrollspeed = 25

	sound:playambient(0)
	sound:playbgm("sounds/music/exploration.ogg")

	transitions:fadein()

	console:debug("game", "initialized gameover")
end


function gameover:keypressed(key)
	if not transitions.active then
		title:init()
	end
end


-- any button, as any key
function gameover:gamepadpressed(button)
	self:keypressed(button)
end


function gameover:resize(w, h)
	if self.bg then
		self.bgquad = love.graphics.newQuad(0, 0, w, h, self.bg:getDimensions())
	end
end


function gameover:draw()
	---background
	love.graphics.setBackgroundColor(0,0,0,1)
	love.graphics.setColor(1,1,1,0.19)
	self.bgquad:setViewport(-self.bgscroll,-self.bgscroll,love.graphics.getWidth(), love.graphics.getHeight() )
	love.graphics.draw(self.bg, self.bgquad, 0,0)

	local f = ui.theme.fonts
	local rows = { { "Final score", player.score } }
	local _, rowsh = ui.keyvaluesize(rows, 0, f.subtitle)
	local w, h = 460, 140 + rowsh + 72
	local x = math.floor((love.graphics.getWidth() - w) / 2)
	local y = math.floor((love.graphics.getHeight() - h) / 2)

	ui.panel(x, y, w, h, { solid = true })
	ui.header(x, y, "Out of lives", "Game Over", "Thanks for playing")
	ui.well(x + 18, y + 126, w - 36, rowsh + 28)
	ui.keyvalue(rows, x + 32, y + 140, w - 64, f.subtitle)
	ui.chips({ { keys = "Any key", action = "Title screen" } }, x + 28, y + h - 48, w - 56)

	love.graphics.setFont(fonts.default)
end


function gameover:update(dt)
	-- it scrolls on both axes at once: wrap where the tiling repeats on both
	local w, h = self.bg:getDimensions()
	self.bgscroll = (self.bgscroll + self.bgscrollspeed * dt) % (w * h)
end





