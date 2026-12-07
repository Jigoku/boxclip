-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2015 - 2022 Ricky K. Thomson and the Boxclip development team

transitions = {}
transitions.active = false
transitions.fadespeed = 2


function transitions:fadein()
	self.fade = 1
	self.state_fadein = true
	self.active = true
end


function transitions:fadeoutmode(mode)
	--fade out and then execute gamemode change
	self.fade = 0
	self.state_fadeoutmode = true
	self.active = true
	self.mode = mode
end


function transitions:run(dt)
	if self.state_fadeoutmode then
		self.fade = self.fade +self.fadespeed *dt
		sound.bgm:setVolume(sound.bgm:getVolume()-1*dt)
		if self.fade > 1 then
			self.fade = 0
			self.state_fadeoutmode = false
			self.active = false
			love.audio.stop()
			--love.audio.setVolume(1)
			world:init(self.mode)
		end
	end

	if self.state_fadein then
		self.fade = self.fade -self.fadespeed *dt
		if self.fade < 0 then
			self.fade = 1
			self.state_fadein = false
			self.active = false
		end
	end
end


function transitions:draw()
	if self.active then
		love.graphics.setColor(0,0,0,self.fade)
		love.graphics.rectangle("fill", 0,0,love.graphics.getWidth(),love.graphics.getHeight())
	end
end
