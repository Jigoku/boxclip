-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

--[[
	weather: snow (the frost theme's, or a map's), rain and wisps keep the
	same particles, all in view and (with enough of them) spread over it,
	at any frame rate and as the camera moves; rain splashes on platforms. Other themes and the
	editor have none. A map's weather is set in the map settings form,
	and kept on save and reload; one the game doesn't know loads as the
	default

	covers: snow, rain and wisps, at any frame rate and as the camera moves; a map's weather set and saved
	run for: src/game/weather.lua
--]]

-- how many particles are in each quarter of the view
local function quarters()
	local left, top, w, h = weather:view()
	local q = { 0, 0, 0, 0 }
	for _, p in ipairs(weather.particles) do
		local x, y = left + p.u * w, top + p.v * h
		local k = (x < left + w / 2 and 1 or 2) + (y < top + h / 2 and 0 or 2)
		q[k] = q[k] + 1
	end
	return q
end

local function splashes()
	local n = 0
	for _, s in ipairs(weather.splashes) do
		if s.t < 1 then n = n + 1 end
	end
	return n
end

-- kind: what to check; set: makes the map show it
local function falling(kind, fps, set)
	T.job(("%s at %dfps"):format(kind, fps), {
		seconds = 3,
		dt = function() return 1 / fps end,
		setup = function(job)
			T.loadmap(mapio.newmap, "game")
			set()
			job.first, job.splashed = nil, 0
		end,
		each = function(job)
			-- the player runs and jumps, so the camera moves
			player.xvel = 400
			if job.frame % 40 == 0 then player.yvel = -800 end
			local n = #weather.particles
			if weather.kind ~= kind or n ~= weather.count[kind] then
				T.fail("%d particles of %s, want %d of %s", n, weather.kind, weather.count[kind], kind)
				job.frames, job.seconds = job.frame, nil
				return
			end
			job.first = job.first or weather.particles[1]
			for _, p in ipairs(weather.particles) do
				if not (p.u >= 0 and p.u < 1 and p.v >= 0 and p.v < 1) then
					T.fail("a particle left the view (%.3f, %.3f)", p.u, p.v)
					job.frames, job.seconds = job.frame, nil
					return
				end
			end
			job.splashed = math.max(job.splashed, splashes())
		end,
		finish = function(job)
			T.check(weather.particles[1] == job.first, "particles were made again while it fell")
			-- a handful (wisps) may bunch up by chance, and rain is
			-- thinner under platforms (near drops splash on them)
			if weather.count[kind] >= 100 then
				local q = quarters()
				for k = 1, 4 do
					T.check(q[k] > weather.count[kind] * 0.08, "%s not spread over the view: %s", kind,
						T.join(q, " "))
				end
			end
			if kind == "rain" then
				T.check(job.splashed > 0, "no rain splashed on the platforms")
			else
				T.check(job.splashed == 0, "%d splashes in the snow", job.splashed)
			end
		end,
	})
end

for _, fps in ipairs({ 144, 60, 20 }) do
	falling("snow", fps, function() world.weather = "snow" end)
	falling("rain", fps, function() world.weather = "rain" end)
	falling("wisps", fps, function() world.weather = "wisps" end)
end
falling("snow", 60, function() world.weather = "snow" end)

--[[
	rain on platforms drawn over one another, at a low frame rate so a
	drop can cross two tops in one frame. place(left, top, w, h) adds the
	platforms and returns the boxes to count splashes on, by name; check
	gets the counts. A splash on a box's top over a later box (drawn over
	it) counts as "<name> covered"
--]]
local function stacked(label, place, check)
	T.job(label, {
		seconds = 4,
		dt = function() return 1 / 15 end,
		setup = function(job)
			T.loadmap(mapio.newmap, "game")
			world.weather = "rain"
			weather:update(1 / 60)
			local boxes = place(weather:view())
			job.counts = {}
			job.splash = weather.splash
			weather.splash = function(self, x, y, z)
				for _, b in ipairs(boxes) do
					if y == b.y and x >= b.x and x <= b.x + b.w then
						local name = b.name
						for _, over in ipairs(boxes) do
							if over.order > b.order and x > over.x and x < over.x + over.w
							and y > over.y and y <= over.y + over.h then
								name = b.name .. " covered"
							end
						end
						job.counts[name] = (job.counts[name] or 0) + 1
					end
				end
				return job.splash(self, x, y, z)
			end
		end,
		each = function()
			-- the camera stays put
			player.xvel, player.yvel = 0, 0
		end,
		finish = function(job)
			weather.splash = job.splash
			local n = function(name) return job.counts[name] or 0 end
			check(n)
		end,
	})
end

-- add a platform (solid or a background one), and keep its box
local function add(boxes, name, x, y, w, h, solid)
	platforms:add({ x = x, y = y, w = w, h = h, clip = solid })
	boxes[#boxes + 1] = { name = name, x = x, y = y, w = w, h = h, order = #world.entities.platform }
end

-- a solid platform stacked on the left half of another's top
stacked("no splashes on a covered top", function(left, top, w, h)
	local boxes = {}
	add(boxes, "low", left + w * 0.1, top + h * 0.6, w * 0.8, 40, true)
	add(boxes, "high", left + w * 0.1, top + h * 0.6 - 30, w * 0.4, 60, true)
	return boxes
end, function(n)
	T.check(n("low covered") == 0, "%d splashes on the covered part of a top", n("low covered"))
	T.check(n("low") > 0, "no splashes on the open part of the low platform")
	T.check(n("high") > 0, "no splashes on the platform on top")
end)

-- a small background platform placed within a big one shows its top
stacked("splashes on a platform placed within another", function(left, top, w, h)
	local boxes = {}
	add(boxes, "big", left + w * 0.1, top + h * 0.3, w * 0.8, h * 0.6, false)
	add(boxes, "small", left + w * 0.3, top + h * 0.6, w * 0.4, 30, false)
	return boxes
end, function(n)
	T.check(n("big") > 0, "no splashes on the big platform")
	T.check(n("small") > 0, "no splashes on the small platform placed within it")
end)

-- but not if the big one is drawn over it
stacked("no splashes on a platform hidden within another", function(left, top, w, h)
	local boxes = {}
	add(boxes, "small", left + w * 0.3, top + h * 0.6, w * 0.4, 30, false)
	add(boxes, "big", left + w * 0.1, top + h * 0.3, w * 0.8, h * 0.6, false)
	return boxes
end, function(n)
	T.check(n("big") > 0, "no splashes on the big platform")
	T.check(n("small") + n("small covered") == 0, "%d splashes on a platform hidden within another",
		n("small") + n("small covered"))
end)

-- rain on a shaped platform (a slope down to the right, inside its box)
-- splashes on its outline, not along its box's top
T.job("splashes on a shaped platform's outline", {
	seconds = 4,
	dt = function() return 1 / 30 end,
	setup = function(job)
		T.loadmap(mapio.newmap, "game")
		world.weather = "rain"
		weather:update(1 / 60)
		local left, top, w, h = weather:view()
		local pw, ph = w * 0.6, h * 0.4
		platforms:add({ x = left + w * 0.2, y = top + h * 0.4, w = pw, h = ph, clip = true, surface = 0, points = { 0, 0, pw, ph * 0.75, pw, ph, 0, ph } })
		local p = world.entities.platform[#world.entities.platform]
		job.p, job.on, job.off = p, 0, 0
		job.splash = weather.splash
		weather.splash = function(self, x, y, z)
			-- in this platform's box, and not on another platform's top
			-- (the map's own may cross the box)
			local other = false
			for _, q in ipairs(world.entities.platform) do
				if q ~= p and q.y == y and x >= q.x and x <= q.x + q.w then other = true end
			end
			if not other and x > p.x and x < p.x + p.w and y >= p.y - 1 and y <= p.y + p.h then
				local floor = collision.edgeat(p, "floor", x, p.y - 10)
				if floor and math.abs(y - floor) <= 1 then job.on = job.on + 1 else job.off = job.off + 1 end
			end
			return job.splash(self, x, y, z)
		end
	end,
	each = function()
		player.xvel, player.yvel = 0, 0
	end,
	finish = function(job)
		weather.splash = job.splash
		T.check(job.on > 0, "no splashes on the slope")
		T.check(job.off == 0, "%d splashes off the outline (on the box's top?)", job.off)
	end,
})

T.job("no weather on other themes or in the editor", {
	frames = 10,
	setup = function()
		T.loadmap(mapio.newmap, "game")
		world:settheme("sunny")
	end,
	each = function(job)
		if #weather.particles ~= 0 then
			T.fail("%d particles on the sunny theme", #weather.particles)
			job.frames = job.frame
		end
	end,
	finish = function()
		world.weather = nil
		weather:update(1 / 60)
		T.check(#weather.particles == 0, "%d particles with no weather", #weather.particles)

		T.loadmap(mapio.newmap, "editing")
		world.weather = "rain"
		weather:update(1 / 60)
		T.check(#weather.particles == 0, "%d particles in the editor", #weather.particles)
	end,
})

T.job("weather in the map settings, saved", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		world.weather = "snow"
		editor:opensettings()
		weather:update(1 / 60)
		T.check(weather.kind == "snow", "the form doesn't show the snow (%s)", weather.kind)
		T.check(editor:settingschoice("weather") == "snow", "weather row shows %q",
			editor:settingschoice("weather"))
		-- none, snow, rain, wisps
		editor:settingsstep("weather", 1)
		T.check(world.weather == "rain", "a step on gave %s", tostring(world.weather))
		editor:settingsstep("weather", 1)
		T.check(world.weather == "wisps", "two steps on gave %s", tostring(world.weather))
		editor:settingsstep("weather", 1)
		T.check(world.weather == nil, "stepping past wisps gave %s", tostring(world.weather))
		editor:settingsstep("weather", -1)
		editor:cancelsettings()
		T.check(world.weather == "snow", "cancel left the weather at %s", tostring(world.weather))

		editor:opensettings()
		editor:settingsstep("weather", 1)
		editor:settingsstep("weather", 1)
		editor:savesettings()
		T.check(world.weather == "wisps", "save left the weather at %s", tostring(world.weather))
		mapio:savemap("test_weather.lua")
	end,
})

T.job("weather kept on reload", {
	frames = 2,
	setup = function()
		T.check(T.loadmap("test_weather.lua", "game"), "saved map did not load")
		T.check(world.weather == "wisps", "weather after reload: %s", tostring(world.weather))
		T.loadmap(mapio.newmap, "game")
		T.check(world.weather == nil, "a new map kept the weather %s", tostring(world.weather))
	end,
})


-- a map's settings the game doesn't know load as the defaults: weather
-- unknown here goes to none, an ambient sound with no id to none;
-- an old map's music number plays the track it named
T.job("unknown settings load as defaults", {
	frames = 2,
	setup = function()
		love.filesystem.write("maps/test_settings.lua", mapio.blank
			.. 'world.weather = "hail"\nworld.mapambient = 9\nworld.mapmusic = 3\n')
		T.check(T.loadmap("test_settings.lua", "game"), "the map did not load")
		T.check(world.weather == nil, "weather %s, not none", tostring(world.weather))
		T.check(world.mapambient == 0, "ambient sound %s, not none", tostring(world.mapambient))
		T.check(world.mapmusic == "sounds/music/intro.ogg", "music %s, not intro", tostring(world.mapmusic))
		T.check(sound.music[world.mapmusic], "no music %s", tostring(world.mapmusic))
		love.filesystem.remove("maps/test_settings.lua")
		T.loadmap(mapio.newmap, "game")
	end,
})


-- stars come out when the sky is dark: a theme's, or a map's own colour
T.job("stars in a dark sky", {
	frames = 10,
	setup = function()
		T.loadmap(mapio.newmap, "game")
		world:settheme("sunny")
		T.check(world:starlight() == 0, "stars in a day sky (%.2f)", world:starlight())
		world:settheme("night")
		T.check(world:starlight() == 1, "the night theme's sky shows stars at %.2f", world:starlight())
		-- a day theme with a dark sky of the map's own
		world:settheme("sunny")
		world:setcolour("sky", "#141a30")
		T.check(world:starlight() > 0.5, "a dark sky colour shows stars at %.2f", world:starlight())
		world:setcolour("sky", "#1e2a40")
		local dusk = world:starlight()
		T.check(dusk > 0 and dusk < 1, "a dusk sky shows stars at %.2f, want some", dusk)
	end,
})
