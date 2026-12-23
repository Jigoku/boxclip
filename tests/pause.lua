-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

--[[
	pause: the pause key (or a gamepad's Start) pauses and resumes the game, its music and its
	ambient sound, and works on a map with neither; out of focus the sound
	is muted, the music going on on the title and pausing in a game

	covers: pause and resume, music and ambient sound, maps with and without; the slide sound loops for a slide
	run for: src/sound.lua src/binds.lua src/input.lua | pausing, the slide sound
--]]

local function press()
	local ok, err = pcall(love.keypressed, binds.pause)
	T.check(ok, "the pause key: %s", tostring(err))
end

T.job("pause without music", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "game")
		sound:playbgm(nil)
		sound:playambient(0)
		press()
		T.check(paused, "the pause key didn't pause")
		press()
		T.check(not paused, "the pause key didn't resume")
		paused = false
	end,
})

-- the gamepad's Start button pauses and resumes too (a stand-in pad)
T.job("pause by gamepad", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "game")
		local active, pad = joystick.active, {}
		joystick.active = pad
		local ok, err = pcall(love.gamepadpressed, pad, binds.joystick.pause)
		T.check(ok and paused, "Start didn't pause: %s", tostring(err))
		pcall(love.gamepadpressed, pad, binds.joystick.pause)
		T.check(not paused, "Start didn't resume")
		joystick.active = active
		paused = false
	end,
})

T.job("pause with music and ambient sound", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "game")
		sound:playbgm(sound.musiclist[1])
		sound:playambient(1)
		press()
		T.check(paused and not sound.bgm:isPlaying() and not sound.ambient:isPlaying(),
			"paused: music playing %s, ambient playing %s", tostring(sound.bgm:isPlaying()),
			tostring(sound.ambient:isPlaying()))
		press()
		T.check(not paused and sound.bgm:isPlaying() and sound.ambient:isPlaying(),
			"resumed: music playing %s, ambient playing %s", tostring(sound.bgm:isPlaying()),
			tostring(sound.ambient:isPlaying()))
		paused = false
		sound:playbgm(nil)
		sound:playambient(0)
	end,
})


-- out of focus the sound is muted; on the title the music goes on, in a
-- game it pauses with the game; back in focus it's heard (and the game
-- and its music resume)
T.job("music out of focus", {
	frames = 2,
	setup = function()
		local enabled = sound.enabled
		sound.enabled = true
		for _, m in ipairs({ "title", "game" }) do
			if m == "title" then title:init() else T.loadmap(mapio.newmap, "game") end
			sound:playbgm(sound.musiclist[1])
			T.focus(false)
			T.check(sound.bgm:isPlaying() == (m == "title"), "%s: the music %s out of focus", m,
				sound.bgm:isPlaying() and "played on" or "stopped")
			T.check(love.audio.getVolume() == 0, "%s: not muted out of focus: %.2f", m, love.audio.getVolume())
			T.check((m == "game") == (paused == true), "%s: paused is %s out of focus", m, tostring(paused))
			T.focus(true)
			T.check(sound.bgm:isPlaying(), "%s: the music isn't playing back in focus", m)
			T.check(love.audio.getVolume() > 0, "%s: still muted back in focus", m)
			T.check(not paused, "%s: still paused back in focus", m)
		end
		sound:playbgm(nil)
		sound.enabled = enabled
		love.audio.setVolume(0) -- the tests stay quiet
		paused = false
	end,
})


-- a stand-in for the slide sound, counting how it is played
local function fakeslide()
	local fx = { plays = 0, stops = 0, playing = false }
	function fx:play() self.plays = self.plays + 1; self.playing = true end
	function fx:stop() self.stops = self.stops + 1; self.playing = false end
	function fx:isPlaying() return self.playing end
	function fx:setLooping(on) self.looping = on end
	function fx:setVolume(v) self.volume = v end
	return fx
end

-- the slide sound plays once, looping, for a whole slide along the
-- ground, not again each frame; it stops when the slide ends, and while
-- paused
T.job("the slide sound loops for a slide", {
	frames = 200,
	dt = function() return 1 / 60 end,
	setup = function(job)
		T.loadmap(mapio.newmap, "game")
		world.splash.opacity = 0
		job.real = sound.effects["slide"]
		job.fx = fakeslide()
		sound.effects["slide"] = job.fx
	end,
	each = function(job)
		local fx = job.fx
		if job.frame == 30 then
			-- on the ground by now: slide
			player.sliding, player.xvel = true, 300
		elseif job.frame == 40 then
			T.check(fx.plays == 1 and fx.playing and fx.looping, "sliding: played %d times, playing %s, looping %s",
				fx.plays, tostring(fx.playing), tostring(fx.looping))
			press()
		elseif job.frame == 41 then
			T.check(not fx.playing, "the slide sound played on while paused")
			press()
		elseif job.frame == 43 then
			T.check(fx.playing and fx.plays == 2, "after pausing: played %d times, playing %s", fx.plays, tostring(fx.playing))
		elseif job.frame > 43 and not player.sliding and not job.ended then
			job.ended = job.frame
			job.plays = fx.plays
		end
	end,
	finish = function(job)
		local fx = job.fx
		sound.effects["slide"] = job.real
		paused = false
		T.check(job.ended, "the slide didn't end")
		T.check(job.plays == 2, "played %s times over the slide, want 2 (and once after pausing)", tostring(job.plays))
		T.check(not fx.playing, "the slide sound played on after the slide")
	end,
})
