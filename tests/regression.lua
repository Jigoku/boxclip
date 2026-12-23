-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

--[[
	regression: every built-in map loads and runs in game and editor mode
	(only with MAPS set), code in the save folder never runs, every enemy in the editor palette can be placed,
	a map survives save and reload, and broken maps are reported without
	crashing

	covers: every map in game and editor (only with MAPS=1: off by default), palette enemies, save and reload, broken and hostile maps, a map that can't be saved, code in the save folder not running; `docs/codemap.md` names every Lua file in `src/` (but `maps/` and the submodules)
	run for: src/entities/ src/maps/ src/mapio.lua src/mapdata.lua src/conf.lua src/main.lua src/tools.lua src/textures.lua src/shader.lua src/data/themes.lua src/game/physics.lua src/game/world.lua src/game/backdrop.lua src/game/popups.lua docs/codemap.md | module loading, physics, themes
--]]

-- the save folder's code never runs (run.sh puts some there: it fails the
-- test if it does), and all code is loaded at startup, while the game's own
-- files come first; a saved map does replace a built-in one
local modules, loads = {}, 0
T.job("saved maps, not saved code", {
	frames = 2,
	setup = function()
		for name in pairs(package.loaded) do modules[name] = true end
		local load = love.filesystem.load
		love.filesystem.load = function(...) loads = loads + 1; return load(...) end
		T.check(love.filesystem.getInfo("entities/planted.lua"), "run.sh put no code in the save folder")
		T.check(mapio:issaved("2_act3.lua") and T.loadmap("2_act3.lua", "game"), "the saved map did not load")
		T.check(world.maptitle == "planted", "the built-in map loaded, not the saved one (%s)", world.maptitle)
		love.filesystem.remove("maps/2_act3.lua")
	end,
})


local maps = T.maps()

-- every map in both modes: off unless MAPS is set (MAPS=1 tests/run.sh
-- regression), as it's most of the run
if not os.getenv("MAPS") then
	T.log("every-map jobs skipped (%d maps): MAPS=1 to run them", #maps)
	maps = {}
end

for _, mode in ipairs({"game", "editing"}) do
	for _, m in ipairs(maps) do
		T.job(mode .. " " .. m, {
			frames = 90,
			setup = function()
				T.check(T.loadmap(m, mode), "%s did not load in %s mode", m, mode)
				-- the editor saves each platform as the map has it
				if mode ~= "editing" then return end
				local lines = {}
				for line in (love.filesystem.read("maps/" .. m) or ""):gmatch("[^\n]+") do
					lines[line] = true
				end
				for _, e in ipairs(world.entities.platform) do
					local text = platforms:savetext(e)
					T.check(lines[text], "%s: a platform saves as %s, not as in the map", m, text)
				end
			end,
		})
	end
end


-- platforms:add takes its fields one by one, as older maps pass them, or
-- as a table, and both make the same platform
T.job("platform fields", {
	frames = 2,
	setup = function()
		T.loadmap("1_act1.lua", "editing")
		local pts = { 0, 40, 200, 0, 200, 100, 0, 100 }
		local cases = {
			{ { 10, 20, 200, 100, true, false, false, 0, 0, false, 0, 1, 2 },
				{ x = 10, y = 20, w = 200, h = 100, clip = true } },
			{ { 10, 20, 200, 30, false, true, false, 120, 300, false, 0, 4, 0, false },
				{ x = 10, y = 20, w = 200, h = 30, movex = true, movespeed = 120, movedist = 300, texture = 4, surface = 0 } },
			{ { 10, 20, 100, 20, false, false, false, 1.5, 0, true, 30, 5, 0 },
				{ x = 10, y = 20, w = 100, h = 20, swing = true, movespeed = 1.5, movedist = 0, angleorigin = 30, texture = 5, surface = 0 } },
			{ { 10, 20, 160, 30, false, false, false, 0, 0, false, 0, 1, 2, true },
				{ x = 10, y = 20, w = 160, h = 30, fall = true } },
			{ { 10, 20, 200, 100, true, false, false, 0, 0, false, 0, 3, 0, false, pts },
				{ x = 10, y = 20, w = 200, h = 100, clip = true, texture = 3, surface = 0, points = pts } },
		}
		local list = world.entities.platform
		for i, c in ipairs(cases) do
			platforms:add(unpack(c[1]))
			local a = platforms:savetext(list[#list])
			platforms:add(c[2])
			local b = platforms:savetext(list[#list])
			T.check(a == b, "case %d: one by one saves as %s, a table as %s", i, a, b)
			T.log("case %d: %s", i, b)
		end
	end,
})


-- every palette enemy, placed the way the editor does it
local palette = {}
T.job("place palette enemies", {
	frames = 90,
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		for _, ent in ipairs(editor.entities) do
			if ent[2] == "enemy" then
				palette[#palette+1] = ent[1]
				T.check(ent[1] ~= "icicle_d", "icicle_d is in the editor palette")
				T.check(enemies:add(100 + #palette*120, 100, 100, 100, 0, ent[1]), "could not place %s", ent[1])
			end
		end
		T.check(#palette > 0, "no enemies in the editor palette")
		T.check(enemies:add(0, 0, 1, 1, 0, "nosuchenemy") == false, "unknown enemy type accepted")
		T.check(enemies:add(0, 0, 1, 1, 0, "player") == false, "global name accepted as an enemy type")
	end,
	finish = function()
		T.log("placed %d palette enemies: %s", #palette, T.join(palette, ","))
	end,
})

T.job("place palette enemies in game, default movedist", {
	frames = 90,
	setup = function()
		T.loadmap(mapio.newmap, "game")
		for _, name in ipairs(palette) do
			enemies:add(100, 100, 100, nil, 0, name)
		end
	end,
})


-- save a map, load the saved copy, compare
local before
T.job("save 1_act1", {
	frames = 2,
	setup = function()
		T.loadmap("1_act1.lua", "editing")
		before = T.enemysummary()
		mapio:savemap("test_roundtrip.lua")
	end,
})
T.job("reload saved map", {
	frames = 30,
	setup = function()
		T.check(T.loadmap("test_roundtrip.lua", "editing"), "saved map did not load")
		local after = T.enemysummary()
		T.check(before == after, "enemies changed on save/reload: %s -> %s", before, after)
	end,
})


-- broken maps: reported, no crash, back to the title screen
local function writemap(name, body)
	love.filesystem.createDirectory("maps")
	love.filesystem.write("maps/" .. name, body)
end

T.job("a map that can't be saved says so", {
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		-- no such folder in the save folder's maps/
		T.expectdialog("Unable to save the map 'maps/nofolder/test.lua'")
		T.check(mapio:savemap("nofolder/test.lua") == false, "savemap said it saved")
	end,
})

T.job("syntax error in map", {
	frames = 2,
	setup = function()
		writemap("test_broken.lua", "world:settheme(\"default\")\nthis is not lua\n")
		world.map = "test_broken.lua"
		world:init("game")
		T.check(mode == "title", "broken map did not return to the title (mode=%s)", tostring(mode))
	end,
})

-- a map is read, never run: one with anything but plain calls and settings
-- does nothing and goes back to the title
T.job("maps can't run code", {
	frames = 2,
	setup = function()
		local log, errors = console.error, 0
		console.error = function() errors = errors + 1 end
		local function hostile(label, body)
			T.ranmap, errors = nil, 0
			local die = player.die
			player.die = function() T.ranmap = true end
			writemap("test_hostile.lua", 'coins:add(0,0)\n' .. body .. '\n')
			world.map = "test_hostile.lua"
			world:init("game")
			player.die = die
			T.check(not T.ranmap, "%s: ran", label)
			T.check(mode == "title" and errors == 1, "%s: mode %s, %d errors", label, mode, errors)
			T.check(#world.entities.coin == 0, "%s: the lines before it were done", label)
		end
		hostile("assignment", "T.ranmap = true")
		hostile("bare global", "ranmap = true")
		hostile("function call", 'os.execute("true")')
		hostile("other method", "player:die()")
		hostile("another of an entity module's methods", "coins:draw()")
		hostile("another of world's methods", 'world:init("game")')
		hostile("function value", "coins:add((function() T.ranmap = true end)(), 0)")
		hostile("call as a value", "coins:add(player:die(), 0)")
		hostile("variable as a value", "world.maptitle = version")
		hostile("expression", "coins:add(1 + 1, 0)")
		hostile("string method", 'world.maptitle = ("x"):rep(9)')
		hostile("loop", "while true do end")
		hostile("block", "do T.ranmap = true end")
		hostile("block comment", "--[[ \n]] T.ranmap = true")
		hostile("after a string", 'world.maptitle = "a" T.ranmap = true')
		hostile("indexing", 'world["maptitle"] = "a"')
		hostile("a nested field", "world.splash.active = 1")
		hostile("unfinished string", 'world.maptitle = "a')
		hostile("deep table", "coins:add({{{{{{1}}}}}})")
		hostile("bytecode", string.dump(function() T.ranmap = true end))
		console.error = log

		-- what isn't a map's to set is left out, and the rest loads
		local init = world.init
		writemap("test_hostile.lua", 'world.init = "x"\nworld.gravity = "x"\nworld:setcolour("nosuch", "#ffffff")\ncoins:add(5,5)\n')
		T.check(T.loadmap("test_hostile.lua", "game"), "a map with unknown settings did not load")
		T.check(world.init == init and world.gravity == 2000 and nosuch_r == nil, "a map set what it can't")
		T.check(#world.entities.coin == 1, "the rest of a map with unknown settings was left out")
		love.filesystem.remove("maps/test_hostile.lua")
	end,
})


-- any text survives being saved and read back
T.job("text in a map", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		local spawn = world.entities.portal[1]
		T.check(spawn.x == -player.w / 2 and spawn.y == -player.h, "New Map's spawn is at %d,%d", spawn.x, spawn.y)
		local texts = { 'a "quoted" \'text\'', "two\nlines\r\n", "back\\slash\\", "\\n \\\" -- [[ ]]", "\0001\1\0279\127", "Écrivain", "\") os.exit()--" }
		for _, text in ipairs(texts) do
			world.entities.tip = {}
			tips:add(10, -200, text)
			world.maptitle = text
			mapio:savemap("test_text.lua")
			T.check(T.loadmap("test_text.lua", "editing"), "a map with the text %q did not load", text)
			local tip = world.entities.tip[1]
			T.check(world.maptitle == text and tip and tip.text == text, "%q read back as %q", text, world.maptitle)
		end
		love.filesystem.remove("maps/test_text.lua")
	end,
})


T.job("unknown enemy type in map", {
	frames = 30,
	setup = function()
		writemap("test_badenemy.lua", "world:settheme(\"default\")\nenemies:add(0,0,1,1,0,\"nosuch\")\n")
		T.check(T.loadmap("test_badenemy.lua", "game"), "map with an unknown enemy did not load")
		T.check(#world.entities.enemy == 0, "unknown enemy was added")
	end,
})


T.job("missing theme in map", {
	frames = 2,
	setup = function()
		writemap("test_badtheme.lua", "world:settheme(\"nosuchtheme\")\n")
		local errors = {}
		local log = console.error
		console.error = function(self, tag, fmt, ...) errors[#errors + 1] = fmt:format(...); return log(self, tag, fmt, ...) end
		local ok = T.loadmap("test_badtheme.lua", "game")
		console.error = log
		T.check(ok, "map with a missing theme did not load")
		T.check(world:themename() == "default", "theme is %s, not default", tostring(world:themename()))
		T.check(errors[1] and errors[1]:find("theme not found: nosuchtheme"), "no error logged: %s", tostring(errors[1]))
	end,
})


-- the themes, and older maps, which name theirs (world:settheme): each
-- loads with its colours (and its weather, unless the map has its own),
-- and saves them, not the name
T.job("old maps' themes", {
	frames = 2,
	setup = function()
		local slots = world.colourslots
		for name, theme in pairs(world.themes) do
			for _, slot in ipairs(slots) do
				T.check(ui.fromhex(theme[slot.key]), "theme %s has no %s colour", name, slot.key)
			end
			writemap("test_oldtheme.lua", ("world:settheme(%q)\nworld:setcolour(\"crate\", \"#123456\")\n"):format(name))
			for _, from in ipairs({ "old", "saved" }) do
				T.check(T.loadmap("test_oldtheme.lua", "editing"), "%s map with theme %s did not load", from, name)
				for _, slot in ipairs(slots) do
					local want = slot.key == "crate" and "#123456" or theme[slot.key]
					T.check(world.colours[slot.key] == want and ui.tohex(world:getcolour(slot.key)) == want,
						"%s map, theme %s: %s is %s, want %s", from, name, slot.key, tostring(world.colours[slot.key]), want)
				end
				T.check(world.nostars == theme.nostars, "%s map, theme %s: nostars %s", from, name, tostring(world.nostars))
				T.check(world.weather == (name == "frost" and "snow" or nil), "%s map, theme %s: weather %s", from, name, tostring(world.weather))
				local text = mapio:maptext()
				T.check(not text:find("settheme", 1, true), "theme %s was saved by name", name)
				mapio:savemap("test_oldtheme.lua")
			end
		end
		for _, case in ipairs({ { "none", nil }, { "rain", "rain" }, { "hail", "snow" } }) do
			writemap("test_oldtheme.lua", ("world:settheme(\"frost\")\nworld.weather = %q\n"):format(case[1]))
			T.loadmap("test_oldtheme.lua", "game")
			T.check(world.weather == case[2], "old frost map with weather %s: %s", case[1], tostring(world.weather))
		end
		love.filesystem.remove("maps/test_oldtheme.lua")
	end,
})

-- inview follows every camera change (were the visible area ever cached:
-- tried, and measured no faster)
T.job("inview follows the camera", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		local cx, cy = camera:toWorldCoords(love.graphics.getWidth() / 2, love.graphics.getHeight() / 2)
		local e = { x = cx - 5, y = cy - 5, w = 10, h = 10 }
		T.check(world:inview(e), "entity at the screen centre is not in view")

		camera.x = camera.x + 2000
		T.check(not world:inview(e), "still in view after the camera moved 2000 away")

		camera.scale = 0.1
		T.check(world:inview(e), "not in view when zoomed out to 0.1")
		camera.scale = 1
		T.check(not world:inview(e), "still in view after zooming back in")

		camera.x = camera.x - 2000
		T.check(world:inview(e), "not in view after the camera moved back")
	end,
})


-- input.override drives the player like held keys (used by demos)
T.job("input override", {
	frames = 90,
	setup = function(job)
		T.loadmap(mapio.newmap, "game")
		job.x = player.x
	end,
	each = function(job)
		if job.frame == 10 then
			T.check(player.carried, "player not standing at the start")
			job.x = player.x
			input.override = { right = true }
		elseif job.frame == 40 then
			T.check(player.x > job.x + 20, "held right: x %.1f -> %.1f", job.x, player.x)
			input.override = { jump = true }
		elseif job.frame == 42 then
			T.check(player.jumping, "held jump: not jumping")
		elseif job.frame == 90 then
			input.override = nil
			T.check(not input:held("right"), "real input still reads right after the override")
			-- the console takes the keyboard: no player input while open
			T.hold(binds.right)
			T.hold(binds.jump)
			T.check(input:held("right"), "a held key does not read as held")
			console.active = true
			local held = input:held("right") or input:held("jump")
			console.active = false
			T.releaseall()
			T.check(not held, "player input read while the console is open")
		end
	end,
})


-- gems: each cut in each colour loaded with somewhere to glint; each gem
-- added gets one of them at random, and draws with its glint showing
T.job("gems", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "game")
		T.check(#pickups.gems == 80, "%d gem images loaded, not 80", #pickups.gems)
		for i, g in ipairs(pickups.gems) do
			T.check(#g.spots > 0, "gem image %d has no glint spots", i)
		end
		local seen = {}
		for i = 1, 30 do
			local e = pickups:add(i * 40, -400, "gem")
			T.check(e.gem and pickups.gems[e.gem], "a gem has no cut and colour")
			if e.gem then seen[e.gem] = true end
			T.check(e.w == 30 and e.h == 30, "a gem is %sx%s, not 30x30", e.w, e.h)
		end
		T.check(next(seen, next(seen)) ~= nil, "every gem got the same cut and colour")
		T.check(pickups:add(0, -400, "life").gem == nil, "a life pickup was given a gem")
		-- mid glint: the phase puts the clock a fifth of the way through one
		local e = world.entities.pickup[1]
		e.phase = e.period - love.timer.getTime() % e.period + pickups.glinttime * 0.2
		local canvas = love.graphics.newCanvas(64, 64)
		love.graphics.setCanvas(canvas)
		local ok, err = pcall(pickups.drawgem, pickups, e, pickups.textures[e.slot])
		love.graphics.setCanvas()
		T.check(ok, "drawing a gem mid glint: %s", tostring(err))
		T.check(love.graphics.getBlendMode() == "alpha", "the blend mode was left at %s", love.graphics.getBlendMode())
	end,
})


-- popups that fade out together are all removed, none skipped
T.job("popups fade out together", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "game")
		for i = #popups, 1, -1 do popups[i] = nil end
		for i = 1, 3 do
			popups:add(i * 40, 0, "+1")
			local p = popups[#popups]
			p.y, p.o = p.yorigin - 100, 0.001
		end
		popups:update(1 / 60)
		T.check(#popups == 0, "%d of 3 faded popups were left", #popups)
	end,
})


-- props and pickups: one name for each image, in the images' order
T.job("prop and pickup names match their images", {
	setup = function()
		for _, m in ipairs({ { "props", props }, { "pickups", pickups } }) do
			local name, list = m[1], m[2]
			local files = textures:files(list.path)
			T.check(#list.list == #list.textures, "%s: %d names, %d images", name, #list.list, #list.textures)
			for i, n in ipairs(list.list) do
				T.check(files[i]:match("^(.+)%.") == n, "%s: name %d is %s, its image %s", name, i, n, tostring(files[i]))
			end
		end
	end,
})


-- a landed icicle is still an icicle (it saves where it hung); an old
-- map's landed one (type icicle_d) loads as an icicle; a type that adds
-- nothing leaves the enemy before it alone
T.job("icicles land and save as icicles", {
	seconds = 3,
	setup = function(job)
		T.loadmap(mapio.newmap, "game")
		enemies:add(150, -300, 0, 0, 0, "icicle")
		job.ice = world.entities.enemy[#world.entities.enemy]
		job.ice.falling = true
	end,
	each = function(job)
		if job.ice.landed then job.seconds = nil; job.frames = job.frame end
	end,
	finish = function(job)
		local ice = job.ice
		T.check(ice.landed and ice.type == "icicle", "landed %s, type %s", tostring(ice.landed), ice.type)
		local text = mapio:maptext()
		T.check(text:find('enemies:add(150,-300,0,0,0,"icicle")', 1, true), "the landed icicle didn't save where it hung")
		T.check(not text:find("icicle_d", 1, true), "saved as icicle_d")

		enemies:add(10, -200, 0, 0, 0, "icicle_d")
		local old = world.entities.enemy[#world.entities.enemy]
		T.check(old ~= ice and old.type == "icicle" and not old.landed, "an old icicle_d loaded as %s", old.type)

		enemies.types.probe_none = { worldInsert = function() end }
		old.speedorigin = "kept"
		T.check(enemies:add(0, 0, 50, 0, 0, "probe_none") == false, "a type that added nothing returned true")
		T.check(old.speedorigin == "kept", "a type that added nothing changed the enemy before it")
		enemies.types.probe_none = nil
	end,
})


-- coins and pickups home in on the player only while the magnet lasts
T.job("the magnet's pull ends with it", {
	frames = 4,
	setup = function(job)
		T.loadmap(mapio.newmap, "game")
		coins:add(player.x + 120, player.y - 60)
		pickups:add(player.x - 120, player.y - 60, "star")
		job.coin = world.entities.coin[#world.entities.coin]
		job.pickup = world.entities.pickup[#world.entities.pickup]
		player.hasmagnet = true
	end,
	each = function(job)
		if job.frame == 2 then
			T.check(job.coin.attract and job.pickup.attract, "the magnet didn't pull (coin %s, pickup %s)",
				tostring(job.coin.attract), tostring(job.pickup.attract))
			player.hasmagnet = false
		end
	end,
	finish = function(job)
		T.check(not job.coin.attract and not job.pickup.attract, "still pulled after the magnet (coin %s, pickup %s)",
			tostring(job.coin.attract), tostring(job.pickup.attract))
	end,
})


-- bees and birds bob by time, the same at any frame rate
T.job("bees and birds bob by time", {
	setup = function()
		T.loadmap(mapio.newmap, "game")
		for _, kind in ipairs({ "bee", "bird" }) do
			local ys = {}
			for _, fps in ipairs({ 30, 144 }) do
				enemies:add(0, -300, 0, 0, 0, kind)
				local e = world.entities.enemy[#world.entities.enemy]
				e.ticks = 0
				for _ = 1, fps do enemies.types[kind]:checkCollision(e, 1 / fps) end
				ys[#ys + 1] = e.y
			end
			T.check(math.abs(ys[1] - ys[2]) < 1, "%s after 1 s: y %.2f at 30 fps, %.2f at 144", kind, ys[1], ys[2])
		end
	end,
})


-- decals share one shader, given each one's speed as it's drawn
T.job("decals draw with one shader", {
	frames = 2,
	setup = function()
		T.loadmap(mapio.newmap, "game")
		decals:add(-100, -200, 100, 80, 100, 1)
		decals:add(50, -200, 100, 80, 300, 2)
		local speeds, send = {}, decals.shader.send
		local ok, err = pcall(function()
			decals:update(1 / 60)
			decals:draw()
		end)
		T.check(ok, "decals didn't draw: %s", tostring(err))
		T.check(world.decals == 2, "%s of 2 decals drawn", tostring(world.decals))
		for _, d in ipairs(world.entities.decal) do
			T.check(d.shader == nil, "a decal has its own shader")
		end
	end,
})


-- a tip's {version} shows the game's version, and saves as written
T.job("tips show the version", {
	setup = function()
		T.loadmap(mapio.newmap, "game")
		tips:add(0, -300, "Welcome to Boxclip {version}")
		local tip = world.entities.tip[#world.entities.tip]
		T.check(tip.shown == "Welcome to Boxclip " .. version, "the tip shows %q", tip.shown)
		T.check(entities.lists.tip.save(tip):find("{version}", 1, true), "saved as %s", entities.lists.tip.save(tip))
	end,
})


-- coins show on the editor's minimap, and not once collected
T.job("coins on the minimap", {
	setup = function()
		local mmap = entities.lists.coin.mmap
		T.check(type(mmap) == "function", "coins have no minimap colour")
		if type(mmap) ~= "function" then return end
		local shown, gone = mmap({ collected = false }), mmap({ collected = true })
		T.check(shown[4] > 0, "an uncollected coin is invisible on the minimap")
		T.check(gone[4] == 0, "a collected coin still shows on the minimap")
	end,
})


-- console backspace deletes a whole character on the press, nothing more
-- until held 0.4 s, then repeats
T.job("console backspace", {
	frames = 40,
	setup = function(job)
		T.loadmap(mapio.newmap, "game")
		console.active = true
		console.command = "abcdefgé"
		console:keypressed("backspace")
		T.check(console.command == "abcdefg", "one press left %q", console.command)
		T.hold("backspace")
	end,
	each = function(job)
		if job.frame == 20 then
			T.check(console.command == "abcdefg", "repeated before the hold: %q", console.command)
		end
	end,
	finish = function(job)
		T.check(#console.command < 7, "held backspace did not repeat: %q", console.command)
		T.check(#console.command > 0, "repeated too fast: %q", console.command)
		console.active, console.command = false, ""
	end,
})


-- LOVE's error handler uses table.concat, which the game replaces; the
-- game's handler puts it back, so an error shows its screen.
-- Last: the handler resets graphics and stops sound
T.job("the error handler survives the game's globals", {
	setup = function()
		local merge, p = table.concat, print
		print = function() end
		local ok, res = pcall(T.gameerrorhandler, "probe")
		print = p
		T.check(ok and type(res) == "function", "the error handler failed: %s", tostring(res))
		table.concat = merge
	end,
})


-- (the last job) nothing was loaded after startup, when the save folder's
-- files come first
T.job("no code loaded after startup", {
	setup = function()
		T.check(loads == 0, "love.filesystem.load was called %d times after startup", loads)
		for name in pairs(package.loaded) do
			T.check(modules[name], "%s was first loaded after startup: require it in main.lua", name)
		end
	end,
})
