-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2026 Ricky Thomson and the Boxclip development team

--[[
	editor_forms: the editor's windows: New Map, the save prompt, map
	settings, the entity browser and its thumbnails, help, close buttons

	Each job starts from New Map (T.editor.editmap) and puts what it
	tests there (see tests/common.lua)

	covers: New Map, save prompt, map settings, entity browser and thumbnails, help and its scrolling, close buttons, F2 and F3 while play testing
	run for: src/editor/mapsettings.lua src/editor/browser.lua src/editor/help.lua src/editor/saveprompt.lua src/editor/toolbar.lua src/data/themes.lua
--]]

local E = T.editor
local editmap, choose, point, count = E.editmap, E.choose, E.point, E.count


-- "New Map" makes a spawn on one platform, without reading a file
T.job("new map", {
	frames = 30,
	setup = function()
		T.check(T.loadmap(mapio.newmap, "editing"), "new map did not load in the editor")
		T.check(#world.entities.platform == 1, "%d platforms, want 1", #world.entities.platform)
		local spawn = world.entities.portal[1]
		T.check(spawn and spawn.type == "spawn", "no spawn")
		local p = world.entities.platform[1]
		T.check(spawn and spawn.y + spawn.h == p.y, "spawn is not on the platform")
		T.check(not mapio:savemap(mapio.newmap), "saved a new map without a name")
		T.check(not love.filesystem.getInfo("maps/" .. mapio.newmap), "a file was written for the unnamed map")
	end,
})


-- F3 asks for a name, filled in; keys and typing go to the prompt only
T.job("save prompt", {
	frames = 30,
	setup = function()
		T.loadmap(mapio.newmap, "editing")
		love.keypressed(editor.binds.savemap)
		T.check(editor.prompt, "F3 did not open the save prompt")
		if not editor.prompt then return end
		T.check(editor.prompt.name == "map1", "suggested %q, want map1", editor.prompt.name)
		T.check(input.override ~= nil, "the player's actions are not held off")
		T.check(love.keyboard.hasTextInput(), "text input is off, so typing does nothing")

		-- the pointer does not hover or select in the world under the prompt
		editor:clearsel()
		local p = world.entities.platform[1]
		local sx, sy = camera:toCameraCoords(p.x + p.w / 2, p.y + p.h / 2)
		editor:mousemoved(sx, sy, 1, 1)
		point(p.x + p.w / 2, p.y + p.h / 2)
		editor:update(1 / 60)
		T.check(not editor.is_selected, "the platform under the prompt was hovered")

		-- typing: only plain file name characters, backspace
		love.textinput("_a b/c.d")
		T.check(editor.prompt.name == "map1_abcd", "typed name %q", editor.prompt.name)
		love.keypressed("backspace")
		T.check(editor.prompt.name == "map1_abc", "after backspace %q", editor.prompt.name)

		-- editor keys and clicks don't reach the editor
		local count = #world.entities.platform
		love.keypressed(editor.binds.delete)
		editor:mousepressed(400, 300, 1)
		editor:mousereleased(400, 300, 1)
		editor.entsel = 1
		T.check(#world.entities.platform == count, "editor input went through the prompt")

		-- Esc cancels, and stays in the editor
		love.keypressed("escape")
		T.check(not editor.prompt and mode == "editing", "Esc: prompt %s, mode %s", tostring(editor.prompt), mode)
		T.check(input.override == nil, "input override left on after cancelling")
		T.check(not love.keyboard.hasTextInput(), "text input left on after cancelling")
		T.check(world.map == mapio.newmap, "cancelling renamed the map: %s", world.map)

		-- Enter saves under the typed name, and goes on with that file
		love.keypressed(editor.binds.savemap)
		editor.prompt.name = ""
		love.textinput("test_saved")
		love.keypressed("return")
		T.check(not editor.prompt, "Enter did not close the prompt")
		T.check(world.map == "test_saved.lua", "map is now %s", world.map)
		T.check(mapio:issaved("test_saved.lua"), "test_saved.lua was not saved")
		T.check(editor.saved, "no saved toast")

		-- F3 again: the current name, no warning for saving over itself
		love.keypressed(editor.binds.savemap)
		T.check(editor.prompt.name == "test_saved", "second save suggested %q", editor.prompt.name)
		T.check(editor:promptwarning() == nil, "warning when saving over itself: %s", tostring(editor:promptwarning()))
		editor.prompt.name = "tutorial"
		T.check(editor:promptwarning(), "no warning for a built-in map's name")
		love.filesystem.write("maps/test_other.lua", love.filesystem.read("maps/test_saved.lua"))
		editor.prompt.name = "test_other"
		T.check(editor:promptwarning(), "no warning for another saved map's name")
		-- an empty name is not saved
		editor.prompt.name = ""
		love.keypressed("return")
		T.check(editor.prompt, "Enter with no name closed the prompt")
		love.keypressed("escape")
		love.filesystem.remove("maps/test_other.lua")
		love.filesystem.remove("maps/test_saved.lua")
	end,
})


-- the map settings form (F2): fields change the map at once, Esc or Cancel
-- puts back what it had, Save keeps it, and the map file keeps it too
T.job("map settings", {
	frames = 2,
	setup = function()
		editmap()
		local function focus(id)
			for i, f in ipairs(editor.settingsfields) do
				if f.id == id then editor.settings.focus = i end
			end
		end
		local function click(r)
			local x, y = r.x + r.w / 2, r.y + r.h / 2
			editor:mousepressed(x, y, 1)
			editor:mousereleased(x, y, 1)
		end
		local before = {
			title = world.maptitle, description = world.mapdescription, theme = world:themename(), colours = table.copy(world.colours),
			background = world.background, music = world.mapmusic, ambient = world.mapambient,
			sky = { sky_r, sky_g, sky_b },
		}

		love.keypressed(editor.binds.mapsettings)
		T.check(editor.settings, "F2 did not open the map settings")
		if not editor.settings then return end
		T.check(input.override ~= nil, "the player's actions are not held off")
		T.check(love.keyboard.hasTextInput(), "text input is off, so typing does nothing")
		local entities = count()

		-- text: typed into the focused field, backspace, Tab to the next
		love.keypressed("backspace")
		love.textinput("!")
		T.check(world.maptitle == before.title:sub(1, -2) .. "!", "title %q", world.maptitle)
		love.keypressed("tab")
		love.textinput("Héllo")
		love.keypressed("backspace")
		T.check(world.mapdescription == before.description .. "Héll", "description %q", world.mapdescription)

		-- choices: arrows and clicks on the arrows step them, and show at once
		love.keypressed("tab")
		love.keypressed("right")
		T.check(world:themename() ~= before.theme and editor:settingschoice("theme") == world:themename(), "theme did not change")
		love.keypressed("down")
		love.keypressed("right")
		T.check(world.background ~= before.background and #world.parallax.layers > 0 or world.background == "none",
			"background %s, %d layers", world.background, #world.parallax.layers)
		local l = editor:settingslayout()
		-- a sideways scroll over a choice (dy 0) leaves it as it is
		local theme, getpos = world:themename(), love.mouse.getPosition
		local t = l.rows.theme
		love.mouse.getPosition = function() return t.x + t.w / 2, t.y + t.h / 2 end
		T.mouse.wheel(1, 0)
		love.mouse.getPosition = getpos
		T.check(world:themename() == theme, "a sideways scroll changed the theme to %s", tostring(world:themename()))
		local m = l.rows.music
		editor:mousepressed(m.x + m.w - 4, m.y + m.h / 2, 1)
		editor:mousereleased(m.x + m.w - 4, m.y + m.h / 2, 1)
		T.check(world.mapmusic == sound:stepmusic(before.music, 1) and editor:settingschoice("music") == world.mapmusic,
			"music %s after clicking >", tostring(world.mapmusic))
		-- ambience: none, then each sound, playing at once
		focus("ambient")
		love.keypressed("right")
		T.check(world.mapambient == 1 and sound.ambient == sound.ambience[1] and editor:settingschoice("ambient") == "swamp",
			"ambience %s (%s) after >", tostring(world.mapambient), editor:settingschoice("ambient"))
		love.keypressed("left")
		love.keypressed("left")
		T.check(world.mapambient == #sound.ambientnames, "< from none gave %s, not the last", tostring(world.mapambient))

		-- the grid: a drag sets the slot's colour (slot 1, the sky)
		local g = l.grid
		editor:mousepressed(g.x + 2, g.y + g.h / 2, 1)
		editor:mousemoved(g.x + g.w * 2 / 3, g.y + g.h / 2, 1, 1)
		editor:mousereleased(g.x + g.w * 2 / 3, g.y + g.h / 2, 1)
		local r, gg, b = sky_r, sky_g, sky_b
		T.check(world.colours.sky ~= before.colours.sky and b > r and b > gg, "the middle of the grid at 2/3 is not blue: %s", tostring(world.colours.sky))

		-- the hex box: a whole colour applies, a partial one does not
		focus("hex")
		for _ = 1, 7 do love.keypressed("backspace") end
		love.textinput("#12zz34")
		T.check(editor.settings.hex == "#1234", "hex box %q", editor.settings.hex)
		T.check(world.colours.sky ~= "#1234", "a partial colour was applied")
		love.textinput("56")
		T.check(world.colours.sky == "#123456" and math.abs(sky_r - 0x12 / 255) < 1e-6, "typed #123456: %s, sky_r %s",
			tostring(world.colours.sky), sky_r)
		T.check(editor:settingschoice("theme") == "custom", "a map with its own sky shows the theme %s", editor:settingschoice("theme"))
		T.check(count() == entities, "the form's clicks reached the world: %d entities, was %d", count(), entities)

		-- Esc puts everything back
		love.keypressed("escape")
		T.check(not editor.settings and input.override == nil and not love.keyboard.hasTextInput(),
			"Esc did not close the form cleanly")
		T.check(world.maptitle == before.title and world.mapdescription == before.description, "text not put back")
		T.check(world:themename() == before.theme and world.background == before.background and world.mapmusic == before.music,
			"theme %s, background %s, music %s not put back", tostring(world:themename()), world.background, tostring(world.mapmusic))
		T.check(world.colours.sky == before.colours.sky and sky_r == before.sky[1] and sky_b == before.sky[3], "colours not put back")
		T.check(world.mapambient == before.ambient and sound.ambient == sound.ambience[before.ambient],
			"ambience %s not put back", tostring(world.mapambient))

		-- Save (clicked) keeps them, without the click placing anything
		love.keypressed(editor.binds.mapsettings)
		world.mapdescription = ""
		love.keypressed("tab")
		love.textinput("A \"quoted\"\ndescription")
		focus("colour")
		love.keypressed("right")
		focus("hex")
		for _ = 1, 7 do love.keypressed("backspace") end
		love.textinput("#abcdef")
		editor:settingsstep("background", 1)
		local background = world.background
		world.mapmusic = "sounds/music/happy.ogg"
		editor:settingsstep("ambient", 1)
		editor:settingsstep("ambient", 1)
		click(editor:settingslayout().rows.save)
		T.check(not editor.settings, "Save did not close the form")
		T.check(count() == entities, "clicking Save placed something: %d entities, was %d", count(), entities)
		T.check(world.colours.accent == "#abcdef", "accent %s", tostring(world.colours.accent))

		-- and the map keeps them through save and reload
		T.check(mapio:savemap("test_settings.lua"), "could not save")
		world.map = "test_settings.lua"
		world:init("editing")
		T.check(world.mapdescription == "A \"quoted\"\ndescription", "description after reload %q", world.mapdescription)
		T.check(world.background == background, "background after reload %s, want %s", world.background, background)
		T.check(world.mapmusic == "sounds/music/happy.ogg", "music after reload %s", tostring(world.mapmusic))
		T.check(world.mapambient == 2, "ambience after reload %s, not 2", tostring(world.mapambient))
		T.check(world.colours.accent == "#abcdef" and math.abs(accent_g - 0xcd / 255) < 1e-6,
			"accent after reload %s", tostring(world.colours.accent))
		love.filesystem.remove("maps/test_settings.lua")
	end,
})


-- every palette entry gets a thumbnail drawn by its own draw function
-- (not the name in a box), and drawing them leaves the map as it was
-- T: the next theme after the map's own, in name order, from its own colours
T.job("next theme", {
	setup = function()
		T.editor.editmap()
		local themes = editor.themes
		world:settheme(themes[2])
		world.weather = "rain"
		editor:keypressed(editor.binds.themecycle)
		T.check(world:themename() == themes[3 > #themes and 1 or 3], "T went from %s to %s", themes[2], tostring(world:themename()))
		T.check(world.weather == "rain", "T changed the weather to %s", tostring(world.weather))
		-- from colours of the map's own, the first theme, or the last
		world:setcolour("sky", "#123456")
		T.check(world:themename() == nil, "a map with its own sky is still the theme %s", tostring(world:themename()))
		editor:keypressed(editor.binds.themecycle)
		T.check(world:themename() == themes[1], "T from custom colours went to %s", tostring(world:themename()))
		world:setcolour("sky", "#123456")
		editor:settheme(-1)
		T.check(world:themename() == themes[#themes], "back from custom colours went to %s", tostring(world:themename()))
		world:settheme(themes[#themes])
		editor:keypressed(editor.binds.themecycle)
		T.check(world:themename() == themes[1], "T from the last theme went to %s", tostring(world:themename()))
		for i = 2, #themes do T.check(themes[i - 1] < themes[i], "themes not in name order") end
	end,
})


T.job("thumbnails", {
	frames = 2,
	setup = function()
		editmap()
		local counts = {}
		for name, list in pairs(world.entities) do counts[name] = #list end
		world:setcolour("sky", "#123456")
		world.weather, world.nostars = "rain", true
		local colours, sky = world.colours, sky_r
		local labelled = {}
		for n, entry in ipairs(editor.entities) do
			editor.thumbs[n] = nil
			local drew
			local ok = T.try("thumbnail " .. entry[1], function() drew = select(2, editor:thumbnail(n)) end)
			if ok and not drew then labelled[#labelled + 1] = entry[1] end
		end
		T.check(#labelled == 0, "drawn as a name only: %s", T.join(labelled, ", "))
		for name, list in pairs(world.entities) do
			T.check(#list == (counts[name] or 0), "%s: %d entities, was %d", name, #list, counts[name] or 0)
		end
		T.check(world.colours == colours and sky_r == sky and world.weather == "rain" and world.nostars,
			"thumbnails changed the map's colours, weather or stars")
		T.check(editor.entsel == 1, "entsel changed to %d", editor.entsel)
	end,
})


-- the entity browser (E): opens at the chosen entry, tabs hold every
-- entry once, a click or Enter picks, Esc leaves the choice alone, and
-- its clicks don't reach the world
T.job("entity browser", {
	frames = 2,
	setup = function()
		editmap()
		local entities = count()

		-- every palette entry in exactly one tab
		local seen = {}
		for _, tab in ipairs(editor:browsertablist()) do
			for _, n in ipairs(tab.items) do seen[n] = (seen[n] or 0) + 1 end
		end
		for n, entry in ipairs(editor.entities) do
			T.check(seen[n] == 1, "%s is in %d tabs", entry[1], seen[n] or 0)
		end

		-- opens at the chosen entry's tab and tile
		local want
		for n, entry in ipairs(editor.entities) do
			if entry[1] == "spring_m" then want = n end
		end
		editor.entsel = want
		love.keypressed(editor.binds.entbrowser)
		local b = editor.browser
		T.check(b, "E did not open the browser")
		if not b then return end
		T.check(input.override ~= nil, "the player's actions are not held off")
		T.check(b.tabs[b.tab].name == "Bouncy" and b.tabs[b.tab].items[b.grid.selected] == want,
			"opened at %s tile %d", b.tabs[b.tab].name, b.grid.selected)

		-- arrows move, Esc closes without changing the choice
		love.keypressed("right")
		love.keypressed("escape")
		T.check(not editor.browser and input.override == nil, "Esc did not close the browser")
		T.check(editor.entsel == want, "Esc changed the choice to %s", editor.entities[editor.entsel][1])

		-- Tab to the next tab, Enter picks its first entry
		love.keypressed(editor.binds.entbrowser)
		b = editor.browser
		local tab = b.tab
		love.keypressed("tab")
		T.check(b.tab == tab % #b.tabs + 1 and b.grid.selected == 1, "Tab: tab %d tile %d", b.tab, b.grid.selected)
		local first = b.tabs[b.tab].items[1]
		love.keypressed("return")
		T.check(not editor.browser and editor.entsel == first, "Enter picked %s, want %s",
			editor.entities[editor.entsel][1], editor.entities[first][1])

		-- a click on a tab, then on a tile, picks that tile
		love.keypressed(editor.binds.entbrowser)
		b = editor.browser
		local l = editor:browserlayout()
		local props
		for i, t in ipairs(b.tabs) do
			if t.name == "Props" then props = i end
		end
		local box = l.tabs[props]
		editor:mousepressed(box.x + 5, box.y + 5, 1)
		editor:mousereleased(box.x + 5, box.y + 5, 1)
		T.check(b.tab == props, "clicking the Props tab: tab %s", b.tabs[b.tab].name)
		editor:update(1 / 60)
		local x, y, w, h = b.grid:tilebounds(3)
		editor:mousemoved(x + w / 2, y + h / 2, 1, 1)
		T.check(b.grid.hover == 3, "hover on tile 3: %d", b.grid.hover)
		local third = b.tabs[props].items[3]
		editor:mousepressed(x + w / 2, y + h / 2, 1)
		editor:mousereleased(x + w / 2, y + h / 2, 1)
		T.check(not editor.browser and editor.entsel == third, "clicked %s, want %s",
			editor.entities[editor.entsel][1], editor.entities[third][1])
		T.check(count() == entities, "the browser's clicks reached the world: %d entities, was %d", count(), entities)

		-- the close button, and E, close it and leave the choice alone
		local chosen = editor.entsel
		love.keypressed(editor.binds.entbrowser)
		local close = editor:browserlayout().close
		editor:mousemoved(close.x + close.w / 2, close.y + close.h / 2, 1, 1)
		T.check(editor.browser.closehover, "the close button is not lit under the pointer")
		editor:mousepressed(close.x + close.w / 2, close.y + close.h / 2, 1)
		editor:mousereleased(close.x + close.w / 2, close.y + close.h / 2, 1)
		T.check(not editor.browser and editor.entsel == chosen, "the close button: browser %s, choice %s",
			tostring(editor.browser), editor.entities[editor.entsel][1])
		T.check(count() == entities, "clicking close reached the world")
		love.keypressed(editor.binds.entbrowser)
		love.keypressed(editor.binds.entbrowser)
		T.check(not editor.browser and editor.entsel == chosen, "E did not close the browser")

		-- the wheel scrolls a tab longer than the window
		love.keypressed(editor.binds.entbrowser)
		b = editor.browser
		editor:browsertab(props)
		editor:wheelmoved(0, -3)
		for _ = 1, 60 do editor:update(1 / 60) end
		T.check(b.grid.scroll > 0 or b.grid:maxscroll() == 0, "the wheel did not scroll (max %d)", b.grid:maxscroll())
		love.keypressed("escape")
		editor.entsel = 1
	end,
})


-- the close buttons: map settings and the save prompt cancel, help
-- closes; none of the clicks reach the world
T.job("close buttons", {
	frames = 2,
	setup = function()
		editmap()
		local entities = count()
		local function click(box)
			local x, y = box.x + box.w / 2, box.y + box.h / 2
			editor:mousepressed(x, y, 1)
			editor:mousereleased(x, y, 1)
		end

		-- map settings: a change, then close puts it back
		local title = world.maptitle
		love.keypressed(editor.binds.mapsettings)
		love.textinput("!")
		click(editor:settingslayout().close)
		T.check(not editor.settings and world.maptitle == title, "map settings close: open %s, title %q",
			tostring(editor.settings), world.maptitle)

		-- the save prompt (its box is kept when it draws)
		love.keypressed(editor.binds.savemap)
		editor:drawsaveprompt()
		click(editor.promptclose)
		T.check(not editor.prompt and input.override == nil, "save prompt close: prompt %s", tostring(editor.prompt))

		-- help
		editor.showhelpmenu = true
		editor:drawhelpmenu()
		click(editor.helpclose)
		T.check(not editor.showhelpmenu, "help close did not close it")

		T.check(count() == entities, "a close button's click reached the world: %d entities, was %d", count(), entities)
	end,
})


-- the help window holds the mouse and keys like the other windows: a
-- click or key under it doesn't reach the map, the pointer is drawn above
-- it, and H or Escape close it
T.job("help window", {
	frames = 2,
	setup = function()
		editmap()
		local entities = count()
		choose("coin")

		love.keypressed(editor.binds.helptoggle)
		T.check(editor.showhelpmenu and editor:modal(), "H did not open help as a window")

		-- a click in an empty spot would place a coin
		local cx, cy = love.graphics.getWidth() / 2, love.graphics.getHeight() / 2
		editor:mousemoved(cx, cy, 1, 1)
		editor:mousepressed(cx, cy, 1)
		editor:mousereleased(cx, cy, 1)
		editor:mousepressed(cx, cy, 2)
		editor:mousereleased(cx, cy, 2)
		T.check(count() == entities, "a click under help reached the map: %d entities, was %d", count(), entities)

		-- the pointer is drawn once, after the window (above it)
		local above, below = 0, 0
		local helpdrawn = false
		local draw, drawhelp = love.graphics.draw, editor.drawhelpmenu
		editor.drawhelpmenu = function(...) helpdrawn = true return drawhelp(...) end
		love.graphics.draw = function(img, ...)
			for _, cursor in pairs(editor.mouse.cursors) do
				if img == cursor then
					if helpdrawn then above = above + 1 else below = below + 1 end
				end
			end
			return draw(img, ...)
		end
		local ok, err = pcall(editor.draw, editor)
		love.graphics.draw, editor.drawhelpmenu = draw, drawhelp
		T.check(ok, "drawing the editor with help open: %s", tostring(err))
		T.check(above == 1 and below == 0, "the pointer was drawn %d times above help and %d under it", above, below)

		-- keys: none of the editor's act, and none reach the player
		local sel = editor.entsel
		love.keypressed(editor.binds.entselup)
		love.keypressed(editor.binds.entbrowser)
		T.check(editor.entsel == sel and not editor.browser, "a key under help reached the editor")
		love.keypressed(editor.binds.helptoggle)
		T.check(not editor.showhelpmenu and not editor:modal(), "H did not close help")
		love.keypressed(editor.binds.helptoggle)
		love.keypressed("escape")
		T.check(not editor.showhelpmenu and mode == "editing", "Escape: help %s, mode %s",
			tostring(editor.showhelpmenu), mode)
		editor.entsel = 1
	end,
})


-- help is one column that scrolls when taller than the window: the wheel,
-- the keys and the scroll bar, kept within both ends; reopened at the top
T.job("help scrolls", {
	frames = 2,
	setup = function()
		editmap()
		love.keypressed(editor.binds.helptoggle)
		local l = editor:helplayout()
		T.check(l.h <= love.graphics.getHeight() - 40, "help is %d high, taller than the window", l.h)
		T.check(l.max > 0 and l.track, "help fits at %dx%d: nothing to scroll", love.graphics.getDimensions())
		if l.max <= 0 then return end

		T.mouse.wheel(0, -1)
		T.check(editor.helpscroll > 0, "the wheel didn't scroll it")
		love.keypressed("home")
		T.check(editor.helpscroll == 0, "Home left it at %d", editor.helpscroll)
		love.keypressed("down")
		T.check(editor.helpscroll == l.rowh, "Down scrolled %d, not a row", editor.helpscroll)
		love.keypressed("end")
		T.check(editor.helpscroll == l.max, "End scrolled to %d, not %d", editor.helpscroll, l.max)
		love.keypressed("pagedown")
		T.mouse.wheel(0, -5)
		T.check(editor.helpscroll == l.max, "scrolled past the end: %d", editor.helpscroll)
		love.keypressed("pageup")
		T.check(editor.helpscroll < l.max, "Page Up didn't scroll back")

		-- the bar: a press at its top, then a drag to its bottom
		local t = l.track
		editor:mousepressed(t.x + 1, t.y, 1)
		T.check(editor.helpscroll == 0, "a press at the bar's top scrolled to %d", editor.helpscroll)
		editor:mousemoved(t.x + 1, t.y + t.h, 0, t.h)
		editor:mousereleased(t.x + 1, t.y + t.h, 1)
		T.check(editor.helpscroll == l.max and not editor.helpdrag, "a drag to the bar's bottom scrolled to %d", editor.helpscroll)

		love.keypressed("escape")
		love.keypressed(editor.binds.helptoggle)
		T.check(editor.helpscroll == 0, "reopened help is still scrolled")
		love.keypressed("escape")
	end,
})


-- while play testing, F2 and F3 open their forms too (the player held
-- still); saving keeps the entities as they were when play testing began
-- (play moves and breaks things), with settings changed since
T.job("map settings and saving while play testing", {
	frames = 2,
	setup = function()
		editmap()
		coins:add(100, -300)
		local coin = world.entities.coin[#world.entities.coin]
		love.keypressed(editor.binds.edittoggle)
		T.check(not editing, "F1 didn't start play testing")

		love.keypressed(editor.binds.mapsettings)
		T.check(editor.settings and input.override, "F2 didn't open the map settings while play testing")
		world.maptitle = "Play tested"
		editor:savesettings()
		T.check(not editing and input.override == nil, "closing the settings left play testing or held the player")

		-- play moves the coin, and breaks nothing that saves
		coin.x, coin.y = 900, 900
		love.keypressed(editor.binds.savemap)
		T.check(editor.prompt, "F3 didn't open the save prompt while play testing")
		editor.prompt.name = "test_playtest"
		love.keypressed("return")
		local text = love.filesystem.read("maps/test_playtest.lua") or ""
		T.check(text:find("coins:add(100,-300)", 1, true), "the coin wasn't saved where it was placed")
		T.check(not text:find("coins:add(900,900)", 1, true), "the coin was saved where play moved it")
		T.check(text:find('"Play tested"', 1, true), "the title set while play testing wasn't saved")
		love.filesystem.remove("maps/test_playtest.lua")

		-- back to editing: saving writes the map as it is again
		love.keypressed(editor.binds.edittoggle)
		T.check(editing, "F1 didn't go back to editing")
		T.check(mapio:maptext():find("coins:add(900,900)", 1, true), "editing saves a snapshot, not the map")
	end,
})
