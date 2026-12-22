-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

player = {}

player.sprite = {
	["idle"     ] = textures:load("data/images/player/idle/"),
	["jump"     ] = textures:load("data/images/player/jump/"),
	["fall"     ] = textures:load("data/images/player/fall/"),
	["run"      ] = textures:load("data/images/player/run/"),
	["dizzy"    ] = textures:load("data/images/player/dizzy/"),
	["faint"    ] = textures:load("data/images/player/faint/"),
	["slide"    ] = textures:load("data/images/player/sliding/"),
	["look_up"  ] = textures:load("data/images/player/look_up/"),
	["look_down"] = textures:load("data/images/player/look_down/"),

}

-- seconds allowed between quick jump presses while held (see player.taps)
player.tapwithin = 0.4

-- seconds off the ground before the player is falling (running off an
-- edge), so a frame or two between platforms doesn't count
player.airborne = 0.06


function player:init()
	--initialize the player defaults
	self.group = "players"

	self.framedelay = 1
	self.framecycle = 0
	self.frame = 1
	self.state = "idle"
	self.texture = self.sprite[self.state][self.frame]

	self.w = self.texture:getWidth()
	self.h = self.texture:getHeight()

	self.spawnX = 0
	self.spawnY = 0
	self.x = self.spawnX
	self.y = self.spawnY
	self.xvel = 0
	self.yvel = 0

	self.speed = 500
	self.friction = 300
	-- px/s up: the feet rise about 152px (jumpheight^2 / 2 / world.gravity)
	self.jumpheight = 780
	self.jumping = false
	self.dir = 0
	self.sliding = false
	self.lastdir = 0
	self.score = 0
	self.alive = true
	self.lives = 3
	self.gems = 0
	self.angle = 0
	self.opacity = 1.0
	self.carried = false
	self.airtime = 0        -- seconds since last on the ground
	self.grabbed = nil      -- what holds the player (a claw), if anything
	self.taps = 0           -- quick jump presses while held, to break free
	self.tapgap = 0         -- seconds since the last of them
	self.jumpwas = false    -- jump was held last frame
	collision:newShape(self, self.group)

	-- used for looking upwards
	self.look_delay = 0.75
	self.look_time = 0
	self.look_offset = 200

	self.shieldscale = 60
	self.invincible = false
	self.invincible_timer = 15

	self.particles = require("game/particles")
	console:debug("player", "initialized")
end


function player:cheats()
	--cheats enabled for entire game
	if cheats.magnet then self.hasmagnet = true else self.hasmagnet = false end
	if cheats.shield then self.hasshield = true else self.hasshield = false end
end


function player:draw()

	if not editing then
		love.graphics.push()

		-- a slide's dust and grit, and a fall's motion lines, behind the player
		self.particles:drawslide()
		self:drawfalllines()

		--draw this powerup behind player
		if self.invincible then
			love.graphics.setColor(1,1,1,1)
			love.graphics.draw(self.particles.invincible, self.x+self.w/2,self.y+self.h/2, 0,0.25,0.25)
		end

		love.graphics.setColor(1,1,1,self.opacity)

		-- active player sprite
		love.graphics.draw(
			self.texture,
			self.x,
			self.y,
			0,
			(self.lastdir == -1 and -1 or 1),
			1,
			(self.lastdir == -1 and self.texture:getWidth() or 0),
			0
		)

		love.graphics.pop()
	end

	--other powerups drawn in front
	if self.hasmagnet then
		--
	end

	if self.hasshield then
		love.graphics.setColor(0.4,1,1,0.4)
		love.graphics.circle("fill", self.x+self.w/2, self.y+self.h/2, self.shieldscale, self.shieldscale)
		love.graphics.setColor(0.1,0.3,0.3,0.4)
		love.graphics.circle("line", self.x+self.w/2, self.y+self.h/2, self.shieldscale, self.shieldscale)
	end


	if editing or game.debug then
		self:drawdebug()
	end

end


-- motion lines behind a fall: streaks above the player along the path it
-- fell (player.trail), so they curve as it drifts; longer and brighter the
-- faster it falls (none below player.linesfrom px/s, full at
-- player.linesfull)
player.linesfrom = 550
player.linesfull = 1600
player.lines = { 0.12, 0.34, 0.56, 0.78, 0.92 } -- across the player, 0 - 1
player.trailstep = 6 -- px between the path's points
player.traillen = 220 -- px of path kept

-- adds the player's position to the path behind a fall (top left, newest
-- last), dropping the oldest past player.traillen; empties it otherwise
function player:falltrail()
	local trail = self.trail or {}
	self.trail = trail
	if not self.alive or self.state ~= "fall" then
		for i = #trail, 1, -1 do trail[i] = nil end
		return
	end
	local last = trail[#trail]
	if last and math.abs(self.x - last[1]) + math.abs(self.y - last[2]) < self.trailstep then return end
	table.insert(trail, { self.x, self.y })
	-- keep only the length needed
	local len = 0
	for i = #trail, 2, -1 do
		len = len + math.sqrt((trail[i][1] - trail[i - 1][1]) ^ 2 + (trail[i][2] - trail[i - 1][2]) ^ 2)
		if len > self.traillen then
			for _ = 1, i - 2 do table.remove(trail, 1) end
			break
		end
	end
end


-- the part of a path (x, y, x, y, ...) from distance from to distance to
-- along it, as a flat list of points
local function along(path, from, to)
	local out, d = {}, 0
	for i = 1, #path - 2, 2 do
		local x1, y1, x2, y2 = path[i], path[i + 1], path[i + 2], path[i + 3]
		local seg = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
		if seg > 0 then
			local a, b = math.max(from, d), math.min(to, d + seg)
			if a < b then
				if #out == 0 then
					local t = (a - d) / seg
					table.insert(out, x1 + (x2 - x1) * t)
					table.insert(out, y1 + (y2 - y1) * t)
				end
				local t = (b - d) / seg
				table.insert(out, x1 + (x2 - x1) * t)
				table.insert(out, y1 + (y2 - y1) * t)
			end
			d = d + seg
			if d >= to then break end
		end
	end
	return out
end


-- the lines, each a list of points { x, y, x, y, ... } running back along
-- the path, and how strong they are (0 - 1)
function player:falllines()
	if not self.alive or self.state ~= "fall" or not self.trail then return {}, 0 end
	local k = math.max(0, math.min(1, (-self.yvel - self.linesfrom) / (self.linesfull - self.linesfrom)))
	if k <= 0 then return {}, 0 end
	local t = love.timer.getTime()
	local lines = {}
	for i, across in ipairs(self.lines) do
		-- the path from the player back, at this line's place across it
		local ox = self.w * across
		local path = { self.x + ox, self.y }
		for j = #self.trail, 1, -1 do
			table.insert(path, self.trail[j][1] + ox)
			table.insert(path, self.trail[j][2])
		end
		-- each its own length, flickering a little
		local flicker = 0.75 + 0.25 * math.sin(t * 31 + i * 1.9)
		local len = (30 + 110 * k) * flicker * (0.7 + 0.3 * ((i * 37) % 10) / 10)
		local gap = 4 + (i % 2) * 10
		local points = along(path, gap, gap + len)
		if #points >= 4 then table.insert(lines, points) end
	end
	return lines, k
end


-- each line fading towards its tail
function player:drawfalllines()
	local lines, k = self:falllines()
	if k <= 0 then return end
	love.graphics.setLineWidth(2)
	love.graphics.setLineStyle("smooth")
	for _, l in ipairs(lines) do
		local n = #l / 2 - 1
		for j = 1, n do
			love.graphics.setColor(1, 1, 1, 0.5 * k * self.opacity * (1 - (j - 1) / n))
			love.graphics.line(l[j * 2 - 1], l[j * 2], l[j * 2 + 1], l[j * 2 + 2])
		end
	end
	love.graphics.setLineWidth(1)
end


function player:drawdebug()
	love.graphics.setColor(1,0,0,0.6)
	love.graphics.rectangle("line", self.x, self.y, self.w, self.h)
end


function player:camera(dt)
	-- camera follows player
	local focus = { ["x"] = self.x+self.w/2, ["y"] = self.y+self.h/2 }

	if self.alive then
		if not world.complete then
			camera:follow(focus["x"], focus["y"])
			if editing then return false end
		end
	end

	self.look_up = false
	self.look_down = false

	if self.xvel == 0 and self.carried then
		if input:held("up") then
			self.look_time = math.max(0, self.look_time - dt)
			if self.look_time <= 0 then
				self.look_time = 0
				self.look_up = true
				if not world.complete then
					camera:follow(focus["x"], focus["y"] - self.look_offset)
				end
			end
		elseif input:held("down") then
			self.look_time = math.max(0, self.look_time - dt)
			if self.look_time <= 0 then
				self.look_time = 0
				self.look_down = true
				if not world.complete then
					camera:follow(focus["x"], focus["y"] + self.look_offset)
				end
			end
		else
			self.look_time = self.look_delay
		end
	else
		self.look_time = self.look_delay
	end
end


function player:update(dt)
	self:camera(dt)
	if paused or editing or world.splash.active then return end

	-- jump presses while held: quick ones in a row (each within
	-- player.tapwithin of the last) count toward breaking free
	local jump = input:held("jump")
	self.tapgap = self.tapgap + dt
	if self.grabbed and jump and not self.jumpwas then
		self.taps = self.tapgap <= self.tapwithin and self.taps + 1 or 1
		self.tapgap = 0
	elseif not self.grabbed then
		self.taps = 0
	end
	self.jumpwas = jump

	-- player input / movement (none while something holds the player)

	if self.alive and not self.grabbed then
		if (input:held("slide")) and self.carried then
			self.sliding = true
		end

		if input:held("right") then
			self:move(1)

		elseif input:held("left") then
			self:move(-1)

		else
			self.dir = 0
		end

		if input:held("jump") then
			if input:held("down") then
				self:drop()
			else
				self:jump()
			end
		else
			self.canjump = true
		end
	end

	-- player frame/sprite animation
	self.framecycle = math.max(0, self.framecycle - dt)

	if self.framecycle <= 0 then
		self.frame = self.frame + 1

		if self.frame > #self.sprite[self.state] then
			self.frame = 1
		end

		self.framecycle = self.framedelay
	end

	-- old/previous state
	local ostate = self.state

	if self.alive and self.grabbed then
		-- held, lying down
		self.framedelay = 0.075
		self.state = "slide"
	elseif self.alive then
		-- in the air: jumping, or off an edge for a moment
		if self.jumping or self.airtime > self.airborne then
			self.framedelay = 0

			if self.yvel < 0 then
				--falling animation
				self.state = "fall"
			else
				--jumping animation
				self.state = "jump"
			end

		else
			if self.xvel ~= 0 then
				--running animation
				self.framedelay = 0.075
				if self.sliding then
					self.state = "slide"
				else
					self.state = "run"
				end
			else
				self.framedelay = 0.2
				if self.look_up then
					self.state = "look_up"
				elseif self.look_down then
						self.state = "look_down"
				else
					--idle animation
					self.state = "idle"
				end

			end
		end
	else
		--death animation
		self.framedelay = 0.1
		self.state = "dizzy"
	end

	-- set the correct texture based on player state
	self.texture = self.sprite[self.state][math.min(self.frame, #self.sprite[self.state])]

	-- only do this if state has changed
	if ostate ~= self.state then
		--update player bounds
		self.w = self.texture:getWidth()
		self.h = self.texture:getHeight()

		-- reset frame counter if state changed
		self.frame = 1

		-- reposition player y position if state differs
		-- difference between oldstate/newstate :getHeight()
		-- this keeps the sprite in place relative to the characters head
		local oldtex_h = self.sprite[ostate][self.frame]:getHeight()
		local newtex_h = self.sprite[self.state][self.frame]:getHeight()

		local oldtex_w = self.sprite[ostate][self.frame]:getWidth()
		local newtex_w = self.sprite[self.state][self.frame]:getWidth()

		-- the feet stay where they were, in the air too: if the head stayed
		-- instead, a shorter sprite would lift the feet (7px as a jump
		-- turns to a fall, a frame or two past its top, so by an amount
		-- that varied with the frame rate)
		self.y = self.y + (oldtex_h - newtex_h)

		if self.lastdir == 1 then
			self.x = self.x + (oldtex_w - newtex_w)
		end

		if newtex_w > oldtex_w then
			self:outofwalls(newtex_w - oldtex_w)
		end

		collision:updateShape(self)
	end

	-- invincibility check
	if self.invincible then
		self.particles.invincible:update(dt)
		self.invincible_timer = math.max(0, self.invincible_timer - dt)

		if self.invincible_timer <= 0 then
			sound:playbgm(world.mapmusic)
			self.invincible = false
			self.particles.invincible:stop()
			console:debug("player", "invincibility ended")
		end
	end

	-- give a life at 100 gems
	--[[
	if player.gems >= 100 then
		player.gems = 0
		player.lives = player.lives +1
		sound:play(sound.effects["lifeup"])
	end
	--]]

	-- where this update's step starts: only a step of its own physics
	-- (springs:update tests the path from there; a respawn or a claw
	-- isn't one)
	self.fromx, self.fromy = nil, nil

	if self.grabbed then
		-- held (eg; by a claw), which moves the player, lying down
		self.sliding, self.jumping, self.xvel, self.yvel = true, false, 0, 0
		collision:updateShape(self)

	elseif self.alive then
		self.carried = false
		self.fromx, self.fromy = self.x, self.y
		physics:applyVelocity(self, dt)
		physics:applyGravity(self, dt)
		physics:carry(self)
		physics:traps(self,dt)
		physics:crates(self,dt)
		physics:bumpers(self,dt)
		physics:platforms(self, dt)
		physics:update(self)
		self.airtime = self.carried and 0 or self.airtime + dt

	else
		--death physics (float up)
		player.y = player.y - (250 * dt)
		collision:updateShape(self)

		if self.y < self.newY-600 then
			self.lives = self.lives -1
			if self.lives < 0 then
				-- the last life: game over at once, no respawn or splash
				console:info("player", "game over")
				gameover:init()
			else
				self:respawn()
				world:initsplash()
			end
		end
	end

	-- dust and grit behind a slide along the ground (none if not sliding;
	-- what's thrown fades out)
	self.particles:slide(self.x + self.w / 2, self.y + self.h - 2,
		self:groundsliding() and self.xvel or 0, self.speed, dt)

	-- the path behind a fall, for its motion lines
	self:falltrail()
end


function player:respawn()
	-- restart bgm/ambient on respawn
	sound:playbgm(world.mapmusic)
	sound:playambient(world.mapambient)

	-- load the previously stored state
	world:loadstate()

	-- set the spawn
	self.x = self.spawnX
	self.y = self.spawnY
	self.newX = self.spawnX
	self.newY = self.spawnY
	collision:updateShape(self)

	-- reset properties
	self.xvel = 0
	self.xvelboost = 0
	self.yvel = 0
	self.jumping = false
	self.dir = 0
	self.sliding = false
	self.grabbed = nil
	self.carrier = nil
	self.lastdir = 0
	self.alive = true
	self.candrop = false
	self.invincible = false
	self.opacity = 1.0
	camera.x = player.spawnX
	camera.y = player.spawnY

	-- fade in camera
	camera:fade(1, {0,0,0,0})

	self:cheats()

	-- the checkpoint respawned at plays its effect
	checkpoints:respawned()

	console:debug("player", "respawned")
end


function player:die(this)
	-- nothing hurts once the goal is reached (the scoreboard is showing,
	-- and the player can still walk on, out of view)
	if world.complete then return end

	if mode == "game" then

		if self.hasshield then
			self:jump()
			sound:play(sound.effects["shield"])
			self.hasshield = false
			return
		end

		if self.hasmagnet then
			self.hasmagnet = false
			for _,pickup in ipairs(world.entities.pickup) do
				pickup.attract = false
			end
		end

		self.opacity = 0.5
		camera:shake(8, 1, 60, 'XY')
		camera:fade(2, {0,0,0,1})
		joystick:vibrate(2,2,1)

		console:info("player", "killed by %s", this)
		self.grabbed = nil
		sound:play(sound.effects["die"])
		self.alive = false
		self.angle = 0
		self.xvel = 0
		self.yvel = 0
		self.jumping = false
	end
end


function player:collect(pickup)
	--increase score when pickups are collected

	if pickup.type == "gem" then
		sound:play(sound.effects["gem"])
		self.score = self.score + pickup.score
		self.gems = self.gems +1
	elseif pickup.type == "life" then
		sound:play(sound.effects["lifeup"])
		self.score = self.score + pickup.score
		self.lives = self.lives +1
	elseif pickup.type == "magnet" then
		sound:play(sound.effects["magnet"])
		self.score = self.score + pickup.score
		self.hasmagnet = true
	elseif pickup.type == "shield" then
		sound:play(sound.effects["shield"])
		self.score = self.score + pickup.score
		self.hasshield = true
	elseif pickup.type == "star" then
		sound:play(sound.effects["lifeup"])
		self.score = self.score + pickup.score
		player:invincibility()
	end
end


function player:invincibility()
	if not self.invincible then
		sound:playbgm("sounds/music/rainbow.ogg")
		self.invincible = true
		self.particles.invincible:start()
	end

	self.invincible_timer = 15
	console:debug("player", "invincibility started")
end


function player:attack(enemy)
	-- increase score when attacking an enemy
	self.score = self.score + enemy.score
end


function player:jump()
	if self.alive and self.canjump and not self.jumping or cheats.jetpack then
		sound:play(sound.effects["jump"])
		self.jumping = true
		self.sliding = false
		self.canjump = false
		self.yvel = self.jumpheight
	end
end


function player:drop()
	if self.alive and not self.jumping then

		if self.candrop then
			self.jumping = true
			self.sliding = false

			--fix this value to stop twitching
			self.y = self.y + self.h/4
			self.yvel = -20
		else
			self:jump()
		end
	end
end


-- standing still, whatever the player was doing (eg; the editor taking over
-- mid slide): the box is the idle sprite's, with the feet where they were
function player:idle()
	self.xvel, self.yvel, self.xvelboost = 0, 0, 0
	self.dir, self.angle = 0, 0
	self.jumping, self.sliding, self.carried = false, false, false
	self.grabbed, self.carrier, self.taps = nil, nil, 0
	self.airtime = 0
	self.look_up, self.look_down, self.look_time = false, false, self.look_delay

	self.state, self.frame, self.framecycle = "idle", 1, 0
	self.texture = self.sprite.idle[1]
	local w, h = self.texture:getWidth(), self.texture:getHeight()
	if self.lastdir == 1 then self.x = self.x + (self.w - w) end
	self.y = self.y + (self.h - h)
	self.w, self.h = w, h
	self.newX, self.newY = self.x, self.y
	collision:updateShape(self)
end


-- the box has just grown by grew px behind the player (eg; into a slide):
-- out of a solid wall or brick that part now reaches into, or a slide
-- toward it (backwards) starts inside it, which the side tests don't see,
-- and passes through. (a shaped platform's walls allow for it themselves:
-- physics.edgetolerance)
function player:outofwalls(grew)
	local left = self.lastdir == 1
	local function wall(b)
		-- level with the body, not what the feet stand on
		if not (self.y < b.y + b.h and self.y + self.h - 10 > b.y) then return end
		if left then
			local r = b.x + b.w
			if r > self.x and r <= self.x + grew then
				self.x = r + physics.gap
			end
		else
			local r = self.x + self.w
			if b.x < r and b.x >= r - grew then
				self.x = b.x - self.w - physics.gap
			end
		end
	end
	for _, p in ipairs(world.entities.platform) do
		if p.clip and not p.points then wall(p) end
	end
	for _, t in ipairs(world.entities.trap) do
		if t.type == "brick" and t.active and not t.falling then wall(t) end
	end
end


-- whether the player is sliding along the ground
function player:groundsliding()
	return self.alive and self.sliding and self.carried and self.xvel ~= 0
end


-- the slide sound loops while the player slides along the ground, and
-- stops when the slide does, or the game is paused or left
function player:slidesound()
	local playing = (mode == "game" or (mode == "editing" and not editing)) and not paused
		and self:groundsliding()
	local fx = sound.effects["slide"]
	sound:loopwhile(fx, playing or false)
	-- quieter as it slows, so it fades out rather than cutting off
	if playing then
		fx:setVolume(0.25 + 0.75 * math.min(1, math.abs(self.xvel) / self.speed))
	end
end


function player:move(dir)
	if not self.sliding then
		self.lastdir = self.dir
		self.dir = dir
	end
end


function player:keypressed(key)
	if paused or editing or world.splash.active then return end
	--if/when an "interact" key is implemented, this function could be used
	-- for example, press "E" to activate, etc.
	-- one idea was to add levers of some kind, to trigger certain entities.
end
