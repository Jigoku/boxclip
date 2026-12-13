-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

physics = {}

-- gap left between an object and a surface it is stopped against sideways
-- (or past the top it's put on, or under the one it hit from below).
-- must be smaller than one frame of acceleration from rest (speed * dt^2),
-- or pushing into a wall fails to touch it on some frames, xvel is left
-- non-zero and the player flickers between the idle and run animations.
-- (it was 1 *dt, which varies with the frame time)
physics.gap = 0.0001

-- fastest fall, in px/s (about the speed after a 1000px drop)
physics.maxfall = 2000

function physics:applyVelocity(object, dt)
	--allow extra movement whilst jumping
	local multiplier = 1.3

	if not object.sliding then
		-- x-axis friction
		if object.dir == 1 then
			--if we are not travelling at max speed
			if object.xvel < object.speed then
				if object.jumping then
					object.xvel = (object.xvel + object.speed *multiplier *dt)
				else
					--if we were travelling left
					if object.xvel < 0 then object.xvel = (object.xvel + object.speed/multiplier *dt) end
					object.xvel = (object.xvel + object.speed *dt)
				end
				-- reaching max speed, not passing it by up to a frame's worth
				object.xvel = math.min(object.xvel, object.speed)
			end

		end
		if object.dir == -1 then
			--if we are not travelling at max speed
			if not (object.xvel < -object.speed) then
				if object.jumping then
					object.xvel = (object.xvel - object.speed *multiplier *dt)
				else
					--if we were travelling right
					if object.xvel > 0 then object.xvel = (object.xvel - object.speed/ multiplier *dt) end
					object.xvel = (object.xvel - object.speed *dt)
				end
				object.xvel = math.max(object.xvel, -object.speed)
			end
		end
	else
		if object.xvel == 0 then
			object.sliding = false
		end
	end

	-- increase friction when 'idle' until velocity is zero
	if (object.dir == 0 or object.sliding) and not object.jumping then
		object.dir = object.lastdir
		if object.xvel > 0 then
			object.xvel = math.max(0,object.xvel - ((object.sliding and object.friction/2 or object.friction) *dt))
		elseif object.xvel < 0 then
			object.xvel = math.min(0,object.xvel + ((object.sliding and object.friction/2 or object.friction) *dt))
		end
	end

	object.newX = object.x + (object.xvel *dt)
end


function physics:applyGravity(object, dt)
	--simulate gravity
	if editing and object.selected and editor.dragging then
		-- held by the editor's pointer; drops from rest once let go
		object.yvel = 0
		object.newY = object.y
	else
		-- moved by its average speed over the update: exact for steady
		-- gravity, so a jump is as high at any frame rate
		local yvel = object.yvel
		object.yvel = math.max(-self.maxfall, yvel - (world.gravity *dt))
		object.newY = object.y - ((yvel + object.yvel) / 2 *dt)
	end
end


function physics:applyRotation(object,n,dt)
	if object.jumping then
		object.angle = object.angle + dt * n
		object.angle = object.angle % (2*math.pi)
	else
		object.angle = 0
	end
end


-- p, a step that may have passed lo or hi: back off that end by the rest
-- of the step, and whether it turned there. So a mover turns within the
-- update and its round trip takes the same time at any frame rate (held
-- at the end instead, it lost the rest of the step)
local function reflect(p, lo, hi)
	if p > hi then return math.max(lo, 2 * hi - p), true end
	if p < lo then return math.min(hi, 2 * lo - p), true end
	return p, false
end


function physics:swing(object,dt)
	if not editing then
		local angle, turned
		if object.reverse then
			angle, turned = reflect(object.angle -(object.movespeed * dt), 0, math.pi)
		else
			angle, turned = reflect(object.angle + (object.movespeed * dt), 0, math.pi)
		end
		object.angle = angle
		if turned then object.reverse = not object.reverse end
	end
	object.x_old = object.x 
	object.x = object.radius * math.cos(object.angle) + object.xorigin - object.w/2
	object.x_dist =  object.x - object.x_old
	
	object.y_old = object.y 
	object.y = object.radius * math.sin(object.angle) + object.yorigin
	object.y_dist =  object.y - object.y_old
	if object.shape then collision:updateShape(object) end
end


function physics:movex(object, dt)
	local x = object.x
	if editing and object.selected then
		-- traverse x-axis
		object.newX = object.x
	else

		if object.x > object.xorigin + object.movedist then
			object.x = object.xorigin + object.movedist
			object.movespeed = -object.movespeed
			object.dir = 0
		end

		if object.x < object.xorigin then
			object.x = object.xorigin
			object.movespeed = -object.movespeed
			object.dir = 1
		end

		local nx, turned = reflect(object.x + object.movespeed *dt, object.xorigin, object.xorigin + object.movedist)
		if turned then
			object.movespeed = -object.movespeed
			object.dir = object.movespeed > 0 and 1 or 0
		end
		object.newX = nx
	end
	-- how far it moves this update, a turn included (physics:land)
	object.x_dist = object.newX - x
	if object.shape then collision:updateShape(object) end
end


function physics:movey(object, dt)
	--traverse y-axis
	local y = object.y
	if editing and object.selected then
		object.newY = object.y
	else
		if object.y > object.yorigin + object.movedist then
			object.y = object.yorigin + object.movedist
			object.movespeed = -object.movespeed
		end
		if object.y < object.yorigin  then
			object.y = object.yorigin
			object.movespeed = -object.movespeed
		end

		local ny, turned = reflect(object.y + object.movespeed *dt, object.yorigin, object.yorigin + object.movedist)
		if turned then object.movespeed = -object.movespeed end
		object.newY = ny
	end
	-- how far it moves this update, a turn included (physics:carry)
	object.y_dist = object.newY - y
	if object.shape then collision:updateShape(object) end
end


-- object stood on a platform moving up or down in the last update, which
-- has already moved this update: moved with it first, so it lands on it
-- again at any speed and frame rate. Call after applyGravity
function physics:carry(object)
	local platform = object.carrier
	object.carrier = nil
	if platform and platform.movey and not object.jumping then
		object.y = object.y + platform.y_dist
		object.newY = object.newY + platform.y_dist
	end
end


function physics:world(dt)
	self:trapsworld(dt)
	self:deadzone(dt)
end


function physics:deadzone(dt)
	for _,t in pairs(world.entities) do
		for n,e in ipairs(t) do
			if e.y+e.h > world.deadzone then
				e.yvel = 0
				e.xvel = 0
				e.y = world.deadzone - e.h +self.gap

				if not e.out_of_bounds then
					console:debug("physics", "%s#%d out of bounds x=%d y=%d", e.group, n, math.round(e.x), math.round(e.y))
					e.out_of_bounds = true
				end
			end
		end
	end
end


function physics:bounce(object,dt)
	object.yvel = -object.yvel/1.5
end


function physics:crates(object,dt)
	for i, crate in ipairs(world.entities.crate) do
		if not crate.destroyed and (collision:swept(object, crate) or collision:crossed(object, crate)) then
			if (object.jumping or object.sliding) and mode == "game" then
				console:debug("world", "crate#%d destroyed item=%s", i, crate.type)
				popups:add(crate.x+crate.w/2,crate.y+crate.h/2,"+"..crate.score)
				crate.destroyed = true
				collision:removeShape(crate)
				crates:shatter(crate)
				player.score = player.score+crate.score
				joystick:vibrate(0.5,0.5,0.25)
				sound:play(sound.effects["crate"])
				-- what the crate held, centred on it by its own size
				local pickup = pickups:add(crate.x+crate.w/2, crate.y+crate.h/2, crate.type, true)
				if pickup then
					pickup.x, pickup.y = pickup.x - pickup.w/2, pickup.y - pickup.h/2
				end
			end
			self:solidbox(object, crate, dt)
		end
	end

	-- shut gates are walls (gates.lua)
	for _, gate in ipairs(world.entities.gate) do
		if gate.open < 1 then
			local box = gate.box
			if collision:swept(object, box) or collision:crossed(object, box) then
				self:wall(object, box)
			end
		end
	end

	-- caskets are solid only from above, as a one-way platform, so they
	-- can be walked past and jumped up through; they don't break. The
	-- player landing on a closed one opens it, and hops off it. Its top
	-- follows its tilt: what is on it stands at the top's height under
	-- its feet's middle, and walking down a tilted one stays on it, as on
	-- a slope (object.oncasket: the one it stood on last update)
	local was = object.oncasket
	object.oncasket = nil
	for _, casket in ipairs(world.entities.casket) do
		local box = casket ~= object and caskets:solid(casket)
		local top, x1, x2, landed
		if box and object.yvel and object.yvel <= 0 and collision:swept(object, box) then
			local w, feet, newfeet = object.w, object.y + object.h, object.newY + object.h
			top, x1, x2 = caskets:top(casket, object.newX + w / 2)
			if object.newX < x2 and x1 < object.newX + w then
				if newfeet > top and feet - 10 < caskets:top(casket, object.x + w / 2) then
					landed = true
				elseif was == casket and not object.jumping then
					local reach = 10 + math.abs(object.newX - object.x) * math.tan(platforms.maxslope)
					landed = top - newfeet <= self.stepup + reach
				end
			end
		end
		if landed then
			local opens = object == player and mode == "game" and not casket.opened and not object.sliding
			object.carried, object.candrop = true, false
			object.oncasket = casket
			object.newY = top - object.h -self.gap
			if object.bounce then
				self:bounce(object)
			else
				object.jumping = false
				object.yvel = 0
			end
			if opens then
				caskets:open(casket)
				object.jumping = true
				object.yvel = player.jumpheight * 0.55
			end
		end
	end
end


-- object against a crate: stopped at its sides, top and bottom; one
-- jumping onto its top bounces off it
function physics:solidbox(object, box, dt)
	object.candrop = false
	object.carried = false

	if not object.sliding then
		if collision:top(object,box) then
			object.carried = true
			object.newY = box.y - object.h -self.gap

			if object.jumping then
				object.yvel = player.jumpheight
			elseif object.bounce then
				self:bounce(object)
			else
				object.yvel = 0
			end

		--extra checks to stop falling underneath
		elseif collision:bottom(object,box) and not collision:left(object,box) and not collision:right(object,box) then
			object.newY = box.y +box.h  +self.gap

			if object.jumping then
				object.yvel = -player.jumpheight
			else
				object.yvel = 0
			end

		elseif collision:right(object,box) then
			object.newX = box.x+box.w +self.gap
			object.xvelboost = 0

			if object.jumping then
				object.xvel = player.jumpheight
			else
				object.xvel = 0
			end

		elseif collision:left(object,box) then
			object.newX = box.x-object.w -self.gap
			object.xvelboost = 0

			if object.jumping then
				object.xvel = -player.jumpheight
			else
				object.xvel = 0
			end
		end
	end
end


-- object against a wall's box (a shut gate): stopped at its sides, its
-- top and its bottom. Unlike a crate's, sliding doesn't pass it and a
-- jump onto it doesn't bounce
function physics:wall(object, box)
	if collision:top(object, box) and object.yvel <= 0 then
		object.carried, object.candrop = true, false
		object.newY = box.y - object.h - self.gap
		if object.bounce then
			self:bounce(object)
		else
			object.jumping = false
			object.yvel = 0
		end
	elseif collision:bottom(object, box) and not collision:left(object, box) and not collision:right(object, box) then
		object.newY = box.y + box.h + self.gap
		if object.yvel > 0 then object.yvel = 0 end
	elseif collision:right(object, box) then
		object.newX = box.x + box.w + self.gap
		object.xvel, object.xvelboost = 0, 0
	elseif collision:left(object, box) then
		object.newX = box.x - object.w - self.gap
		object.xvel, object.xvelboost = 0, 0
	end
end


function physics:bumpers(object,dt)
	for i, bumper in ipairs(world.entities.bumper) do
		if collision:overlaps(object, bumper, object.newX, object.newY) then

			object.jumping = true
			object.sliding = false

			bumper.scale = bumpers.maxscale
			joystick:vibrate(1,1,0.25)
			sound:play(sound.effects["bumper"])

			if bumper.totalscore > 0 then
				player.score = player.score + bumper.score
				bumper.totalscore = bumper.totalscore - bumper.score
				popups:add(bumper.x+bumper.w/2,bumper.y+bumper.h/2,"+"..bumper.score)
			end

		if collision:right(object,bumper) and not collision:top(object,bumper) then
			object.newX = bumper.x+bumper.w +self.gap
			object.xvel = bumper.force

			elseif collision:left(object,bumper) and not collision:top(object,bumper) then
				object.newX = bumper.x-object.w -self.gap
				object.xvel = -bumper.force

			elseif collision:bottom(object,bumper) then
				object.newY = bumper.y +bumper.h +self.gap
				object.yvel = -bumper.force

			elseif collision:top(object,bumper) then
				object.newY = bumper.y - object.h -self.gap
				object.yvel = bumper.force
			end

		end
	end
end


function physics:platforms(object, dt)
	for i, platform in ipairs(world.entities.platform) do
		-- (a shaped platform stood on is tested even if left in one step,
		-- so it's left properly: off the end of a slope, launched)
		if collision:swept(object, platform) or (platform.clip and collision:crossed(object, platform))
		or (platform.points and object.ground == platform) then

			if platform.points then
				-- a shaped platform: its outline, not its box
				self:shaped(object, platform, dt)

			else

			-- if anything collides, check which sides did
			-- adjust position/velocity if neccesary

			-- only check these when clip is true
			if platform.clip then

				-- right side
				if collision:right(object,platform)
				and not collision:top(object,platform)
				and not collision:left(object,platform) then
					object.xvel = 0
					object.xvelboost = 0
					object.newX = platform.x+platform.w +self.gap

				-- left side
				elseif collision:left(object,platform)
				and not collision:top(object,platform)
				and not collision:right(object,platform) then
					object.xvel = 0
					object.xvelboost = 0
					object.newX = platform.x-object.w -self.gap

				-- bottom side
				elseif collision:bottom(object,platform)
				and not collision:right(object,platform)
				and not collision:left(object,platform) then
					object.yvel = 0
					object.newY = platform.y + platform.h +self.gap
					-- bottom side
				end
			end

			-- top side
			if collision:top(object,platform) then
				self:land(object, platform, platform.y, dt)
			else
				-- (not object.carried: its owner clears that each update,
				-- and another platform, eg; the floor under a wall, may
				-- have set it this update)
				platform.carrying = false
			end
			end
		end
	end
end


-- object is on platform, whose top (or floor, if shaped) is at top here:
-- carried by it, landing if it was falling, and moved with it
function physics:land(object, platform, top, dt)
	object.carried = true
	platform.carrying = true
	if platform.fall and object.group == "players" then platform.ridden = true end

	if platform.clip then
		object.candrop = false
	else
		object.candrop = true
	end

	if object.yvel < 0 then
		if object.bounce then
			self:bounce(object)
		elseif object.jumping then
			sound:play(sound.effects["hit"])
			object.jumping = false
			object.yvel = 0
		else
			object.yvel = 0
		end

		object.newY = top - object.h +self.gap
	end

	-- a slide ends when it stops (its sound: player:slidesound)
	if not (object.xvel ~= 0 and object.sliding) then
		object.sliding = false
	end

	if platform.movex then
		-- moved as far as the platform moved this update (it has already)
		object.newX = object.newX + platform.x_dist
	end

	if platform.swing then
		object.newX =  object.newX + platform.x_dist
		object.newY = top - object.h +self.gap
		object.yvel = -player.jumpheight/2 -- this looks okay at half jumpheight, but still needs fixing properly
	end

	if platform.movey then
		-- moved with it next update (physics:carry)
		object.carrier = platform
	end
end


--[[
	object against a shaped platform's outline (platforms:reshape): its
	walls (solid platforms only) stop it sideways, its floors carry it,
	following their slopes, and its ceilings stop it going up. Walls and
	ceilings test the object's box against the edge; floors where the
	feet were against where they're going. So it can't pass through an
	edge between updates
--]]
physics.stepup = 12      -- px: a wall this low is stepped over, by the floor
physics.slideslope = 0.7 -- of gravity along a slope, speeding a slide down it
physics.maxlaunch = 1200 -- px/s: the most a slope's end launches upward
-- px: how far a box may already be past a wall or ceiling's line and still
-- count as meeting it from outside (it grows on a change of state: 60px
-- wide standing, 83 sliding)
physics.edgetolerance = 25

-- how far the box x, y, w, h is past edge e's line (of a platform at px,
-- py), into the solid side: how far its corner deepest that way is (above
-- 0: past it)
local function pastline(e, px, py, x, y, w, h)
	local nx, ny = e.nx, e.ny
	local cx, cy = nx > 0 and x or x + w, ny > 0 and y or y + h
	return -(nx * (cx - e.ax - px) + ny * (cy - e.ay - py))
end

-- how far the box x, y, w, h is into edge e, if it overlaps the edge
-- (crosses its line, within its ends); else nil. Only the part of the box
-- alongside the edge counts (within a wall's height, a ceiling's width):
-- the line goes on past the edge's ends, and a corner out there (eg; the
-- feet, a little into the floor at a wall's foot) would be pushed too far
local function intoedge(e, px, py, x, y, w, h)
	local ax, ay, bx, by = e.ax + px, e.ay + py, e.bx + px, e.by + py
	local x1, x2 = math.min(ax, bx), math.max(ax, bx)
	local y1, y2 = math.min(ay, by), math.max(ay, by)
	if x >= x2 or x + w <= x1 or y >= y2 or y + h <= y1 then
		return nil
	end
	if y2 - y1 >= x2 - x1 then
		local top, bottom = math.max(y, y1), math.min(y + h, y2)
		y, h = top, bottom - top
	else
		local left, right = math.max(x, x1), math.min(x + w, x2)
		x, w = left, right - left
	end
	local depth = pastline(e, px, py, x, y, w, h)
	-- (and the corner farthest from the solid side is out of it)
	local nx, ny = e.nx, e.ny
	local fx, fy = nx > 0 and x + w or x, ny > 0 and y + h or y
	if depth > 0 and nx * (fx - ax) + ny * (fy - ay) > 0 then return depth end
	return nil
end

-- how far the box at newx (and y, w, h) is past wall e's line, if the
-- step from x carried it right across the wall (level with it, the old box
-- not past the line), else nil: a fast step at a low frame rate, which
-- intoedge, testing only where the box ends up, misses
local function crossedwall(e, px, py, x, newx, y, w, h)
	local ax, ay, bx, by = e.ax + px, e.ay + py, e.bx + px, e.by + py
	local x1, x2 = math.min(ax, bx), math.max(ax, bx)
	local y1, y2 = math.min(ay, by), math.max(ay, by)
	if y >= y2 or y + h <= y1 then return nil end
	if math.max(x, newx) + w <= x1 or math.min(x, newx) >= x2 then return nil end
	-- (only the part of the box alongside the wall, as intoedge)
	local top, bottom = math.max(y, y1), math.min(y + h, y2)
	if pastline(e, px, py, x, top, w, bottom - top) > 0 then return nil end
	local depth = pastline(e, px, py, newx, top, w, bottom - top)
	if depth > 0 then return depth end
	return nil
end

-- how far object's box, where it's going, has come into edge e this
-- update from outside it, or nil: it doesn't touch it, or was already
-- past its line (inside the platform, or behind the edge). wall: a wall,
-- which a fast step may also have crossed right over
function physics:enteredge(object, e, px, py, wall)
	local depth = intoedge(e, px, py, object.newX, object.newY, object.w, object.h)
	if not depth and wall then
		depth = crossedwall(e, px, py, object.x, object.newX, object.newY, object.w, object.h)
	end
	if not depth then return nil end
	if pastline(e, px, py, object.x, object.y, object.w, object.h) > self.edgetolerance then return nil end
	return depth
end

local function connected(a, b)
	return a and b and (a == b
		or (a.ax == b.ax and a.ay == b.ay)
		or (a.ax == b.bx and a.ay == b.by)
		or (a.bx == b.ax and a.by == b.ay)
		or (a.bx == b.bx and a.by == b.by))
end

function physics:shaped(object, platform, dt)
	local px, py = platform.x, platform.y
	local w, h = object.w, object.h

	-- walls: pushed back out sideways (so a steep slope can't be climbed,
	-- and one landed on slides the object down it). A wall whose top is
	-- within a step of the feet is left to the floor, which steps up it
	if platform.clip then
		for _, e in ipairs(platform.edges) do
			local top = math.min(e.ay, e.by) + py
			-- (and one the feet were above is come down onto: the floor's)
			if e.kind == "wall" and top < object.newY + h - self.stepup and top < object.y + h then
				local depth = self:enteredge(object, e, px, py, true)
				if depth then
					local dir = e.nx > 0 and 1 or -1
					object.newX = object.newX + dir * (depth / math.abs(e.nx) + self.gap)
					if object.xvel * dir < 0 then object.xvel, object.xvelboost = 0, 0 end
				end
			end
		end
	end

	-- floors: under the feet's middle (or, past a floor's end, a corner),
	-- the nearest below where the feet were, less a step up the slope
	local feet, newfeet = object.y + h, object.newY + h
	local reach = 10 + math.abs(object.newX - object.x) * math.tan(platforms.maxslope)
	local from = feet - reach
	local floor, edge = collision.edgeat(platform, "floor", object.newX + w / 2, from)
	if not floor then
		local f1, e1 = collision.edgeat(platform, "floor", object.newX + 1, from)
		local f2, e2 = collision.edgeat(platform, "floor", object.newX + w - 1, from)
		if f1 and (not f2 or f1 < f2) then floor, edge = f1, e1 else floor, edge = f2, e2 end
	end

	local landed = false
	if floor and object.yvel <= 0 then
		if newfeet >= floor then
			-- reached it (or walking up it)
			landed = true
		elseif object.ground == platform and not object.jumping
		and connected(object.slope, edge) and floor - newfeet <= self.stepup + reach then
			-- follow a connected slope, not a lower floor past a steep edge
			landed = true
		end
	end

	if landed then
		self:land(object, platform, floor, dt)
		object.newY = floor - h + self.gap
		object.ground = platform
		object.slope = edge
		-- a slide speeds up down a slope
		if object.sliding and edge.nx ~= 0 then
			local down = edge.nx > 0 and 1 or -1
			object.xvel = object.xvel + down * world.gravity * math.abs(edge.nx) * self.slideslope * dt
		end
	elseif object.ground == platform then
		-- off it (carried is cleared each update by its owner, and may be
		-- set by another platform)
		object.ground = nil
		platform.carrying = false
		-- off the end of a slope going up it: launched along it
		local e = object.slope
		if e and not object.jumping and e.bx ~= e.ax then
			local up = -object.xvel * (e.by - e.ay) / (e.bx - e.ax)
			if up > object.yvel then object.yvel = math.min(up, self.maxlaunch) end
		end
	end

	-- ceilings: going up, the head (any of it) stops under them
	if platform.clip and object.yvel > 0 then
		for _, e in ipairs(platform.edges) do
			if e.kind == "ceil" then
				local depth = self:enteredge(object, e, px, py)
				if depth then
					object.newY = object.newY + depth / e.ny + self.gap
					object.yvel = 0
				end
			end
		end
	end
end


function physics:update(object)
	if object.newY then object.y = object.newY end
	if object.newX then object.x = object.newX end
	if object.shape then collision:updateShape(object) end
end


function physics:trapsworld(dt)
	for i, trap in ipairs(world.entities.trap) do
		if trap.falling and trap.active then
			trap.timer = math.max(0, trap.timer - dt)

			if trap.timer <= 0 then

				if trap.type == "brick" then
					trap.segments[1].x = trap.segments[1].x - trap.xvel *dt
					trap.segments[2].x = trap.segments[2].x + trap.xvel *dt
					trap.segments[3].x = trap.segments[3].x - trap.xvel*0.5 *dt
					trap.segments[4].x = trap.segments[4].x + trap.xvel*0.5 *dt
				end

				physics:applyGravity(trap, dt)
				physics:update(trap)
				if not world:inview(trap) then
					trap.active = false
				end
			end

		-- a fallen log or bridge comes back once its spot is out of view,
		-- so going back the way you came never leaves a gap
		elseif trap.origin and not trap.active and not world:inview(trap.origin) then
			trap.x, trap.y = trap.origin.x, trap.origin.y
			trap.timer = trap.origin.timer
			trap.yvel = 0
			trap.falling = false
			trap.active = true
			trap.origin = nil
			collision:updateShape(trap)
			console:debug("trap", "trap#%d %s back at x=%d y=%d", i, trap.type, math.round(trap.x), math.round(trap.y))
		end
	end
end


function physics:traps(object, dt)
	for i, trap in ipairs(world.entities.trap) do
		if trap.active then
			if collision:swept(object, trap) or (trap.type == "brick" and collision:crossed(object, trap)) then
				if trap.type == "log" or trap.type == "bridge" then
					if collision:top(object,trap) and object.yvel < 0 then
						object.newY = trap.y - object.h -self.gap
						object.carried = true

						if object.jumping then
							object.jumping = false
						elseif object.bounce then
							self:bounce(object)
						end

						if not (object.group == "pickup") then
							object.yvel = 0
						end

						-- only player can make logs fall
						if object.group == "players" then
							if mode == "game" then
								if not trap.falling then
									trap.origin = { x = trap.x, y = trap.y, w = trap.w, h = trap.h, timer = trap.timer }
								end
								trap.falling = true
								joystick:vibrate(0.25,0.25,0.5)
								sound:play(sound.effects["creek"])
							end
						end
					end
				end

				if trap.type == "brick" then
					if not trap.falling then
						if collision:right(object,trap) and not collision:top(object,trap) then
							object.newX = trap.x+trap.w +self.gap
							object.xvel = 0

						elseif collision:left(object,trap) and not collision:top(object,trap) then
							object.newX = trap.x-object.w -self.gap
							object.xvel = 0

						elseif collision:bottom(object,trap) then
							object.newY = trap.y +trap.h +self.gap
							object.yvel = 0

						elseif collision:top(object,trap) then
							object.carried = true

							if object.jumping then
								object.newY = trap.y - object.h -self.gap
								object.yvel = math.max(-object.yvel/1.5,player.jumpheight/2)
									if mode == "game" and object.group == "players" then
										popups:add(trap.x+trap.w/2,trap.y+trap.h/2,"+"..trap.score)
										player.score = player.score +trap.score
										world:sendtofront(world.entities.trap,i)
										trap.yvel = 500
										trap.falling = true
										sound:play(sound.effects["brick"])
										joystick:vibrate(0.4,0.4,0.5)
										camera:shake(8, 1, 30, 'XY')
									end
							else
								if not (object.xvel ~= 0 and object.sliding) then
									object.sliding = false
								end

								object.newY = trap.y - object.h -self.gap
								object.yvel = 0
							end
						end
					end
				end
			end
		end
	end
end
