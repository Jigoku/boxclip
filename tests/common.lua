-- SPDX-License-Identifier: Zlib
-- Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team

--[[
	test harness, appended to a temporary copy of main.lua by tests/run.sh

	a test queues jobs with T.job(); each job runs inside the real game
	loop (love.update / love.draw), one job after another:

		T.job("label", {
			setup  = function(job) ... end,        -- once, before the first frame
			frames = 90,                           -- or: seconds = 3 (simulated time)
			dt     = function() return 1/60 end,   -- frame time (default 1/60)
			each   = function(job) ... end,        -- after every frame
			finish = function(job) ... end,        -- once, after the last frame
		})

	report with T.log / T.fail / T.check; only "[test]" lines are shown by run.sh

	a job's last frame is drawn before the next job's setup runs, so a
	screenshot taken in "each" on the last frame shows that job's scene
--]]

-- the standard ones, kept: tools.lua replaces table.concat
local traceback = debug.traceback
local concat = table.concat


-- each line written as it's printed, so a run that's killed keeps its log
io.stdout:setvbuf("line")

-- the game's own error handler (main.lua), for regression to try (as
-- T.gameerrorhandler); the harness's replaces it below
local gameerrorhandler = love.errorhandler

-- an error outside a job (in the test files themselves, love.load or the
-- game loop) prints and fails the run, instead of leaving LOVE's error
-- screen open until run.sh times out; set first, to catch errors below
function love.errorhandler(msg)
	print("[test] FAIL error: " .. tostring(msg))
	print(traceback())
	io.stdout:flush()
	return function() return 1 end
end

-- run frames as fast as possible instead of at the display refresh rate
love.window.setVSync(0)

-- files a test writes under "out/" in the save directory are copied
-- to tests/out/ by run.sh (or $OUT)
love.filesystem.createDirectory("out")

T = { jobs = {}, fails = 0, known = 0, frame = 0 }
T.join = concat
T.gameerrorhandler = gameerrorhandler


function T.log(fmt, ...)
	local msg = select("#", ...) > 0 and string.format(fmt, ...) or tostring(fmt)
	print("[test] " .. msg)
end


function T.fail(fmt, ...)
	T.fails = T.fails + 1
	T.log("FAIL " .. fmt, ...)
end

-- failures found by run.sh before the game started (eg; docs/codemap.md
-- missing a file), one a line, counted with the rest
for line in (os.getenv("T_PREFAILS") or ""):gmatch("[^\n]+") do
	T.fail("%s", line)
end


function T.check(cond, fmt, ...)
	if not cond then T.fail(fmt, ...) end
	return cond
end


-- a failure that is already known and not fixed yet; reported, not counted
function T.knownfail(fmt, ...)
	T.known = T.known + 1
	T.log("KNOWN " .. fmt, ...)
end


-- call f, turning an error into a failure; returns true if it ran
function T.try(label, f, ...)
	local ok, err = xpcall(f, traceback, ...)
	if not ok then T.fail("%s: %s", label, err) end
	return ok
end


function T.job(label, opts)
	opts.label = label
	table.insert(T.jobs, opts)
end


--[[
	dialogs: a real one waits for someone to click it, so none is shown.
	T.expectdialog says the current job raises one, whose text contains
	text (plain), and gives the answer showMessageBox returns (a button's
	number, or true if left out); it must come before the job ends. Any
	other dialog fails the test with its text, and is answered as if closed
--]]
local expected = {}

function T.expectdialog(text, answer)
	table.insert(expected, { text = text, answer = answer == nil and true or answer })
end

function love.window.showMessageBox(title, message, ...)
	local arg = { ... }
	local buttons = type(arg[1]) == "table" and arg[1] or nil
	local text = tostring(title) .. ": " .. tostring(message)
	if buttons then text = text .. " [" .. concat(buttons, "] [") .. "]" end
	-- every line of it marked, as only those are shown
	local shown = text:gsub("\n", "\n[test]   ")

	for i, e in ipairs(expected) do
		if text:find(e.text, 1, true) then
			table.remove(expected, i)
			T.log("dialog (expected) %s", shown)
			return e.answer
		end
	end
	T.fail("unexpected dialog %s\n%s", shown, traceback())
	if buttons then return buttons.escapebutton or 0 end
	return true
end

-- a link would open the browser over whatever the user is doing
function love.system.openURL(url)
	T.fail("opened a link: %s", tostring(url))
	return false
end


-- built-in map names, sorted
function T.maps()
	local maps = love.filesystem.getDirectoryItems("maps")
	table.sort(maps)
	return maps
end


-- load a map in "game" or "editing" mode, without the act splash or the
-- fade in, so the map itself shows from the first frame
function T.loadmap(name, mode)
	world.map = name
	world:init(mode)
	editing = mode == "editing"
	world.splash.active = false
	world.splash.opacity = 0
	transitions.active, transitions.state_fadein, transitions.fade = false, false, 0
	return world.map == name and mode == _G.mode
end


-- "name=count ..." of enemies by type, for comparing worlds
function T.enemysummary()
	local counts, s = {}, {}
	for _, e in ipairs(world.entities.enemy) do
		counts[e.type] = (counts[e.type] or 0) + 1
	end
	for k, v in pairs(counts) do s[#s+1] = k .. "=" .. v end
	table.sort(s)
	return concat(s, " ")
end


--[[
	editor helpers, for the editor_*.lua tests: each job starts from
	T.editor.editmap(), the title's New Map (one platform, x -300 to 300
	and y 0 to 80, with the spawn on it), and puts what it tests there
--]]
local E = {}
T.editor = E

-- New Map in the editor, grid 1, nothing dragged or being placed
function E.editmap()
	T.loadmap(mapio.newmap, "editing")
	editor.dragging = false
	editor.placing = false
	editor.entsel = 1
	editor.gridscale = 1
end

-- choose palette entry name for placing
function E.choose(name)
	for i, ent in ipairs(editor.entities) do
		if ent[1] == name then editor.entsel = i return end
	end
	T.fail("no palette entry %s", name)
end

-- place palette entry name at world x, y as the editor does (a dragged
-- out type w x h, by default 100 x 40), keeping the chosen entry; the
-- entity placed, and its list
function E.put(name, x, y, w, h)
	local old = {}
	for _, list in pairs(world.entities) do
		for _, e in ipairs(list) do old[e] = true end
	end
	local sel = editor.entsel
	editor:clearsel()
	E.choose(name)
	if editor:isdraggable() then
		editor:placedraggable(x, y, x + (w or 100), y + (h or 40))
	else
		editor:place(x, y)
	end
	editor.entsel = sel
	for list, l in pairs(world.entities) do
		for _, e in ipairs(l) do
			if not old[e] then return e, list end
		end
	end
	T.fail("placing %s added nothing", name)
end

-- put the editor's pointer at world x, y, as moving the mouse there
-- would: the cursor snapped, the pointer itself not
function E.point(x, y)
	editor:pointat(camera:toCameraCoords(x, y))
end

-- make e the editor's selection, as selection() would (for made-up
-- entities in made-up lists, eg; world.entities.probe)
function E.pick(e)
	editor:clearsel()
	for name, list in pairs(world.entities) do
		for _, other in ipairs(list) do
			if other == e then editor.selectedlist = name end
		end
	end
	e.selected = true
	editor.is_selected, editor.entity_selected = true, e
end

-- select e by putting the editor's pointer on it
function E.hover(e)
	local bx, by, bw, bh = editor:bounds(e)
	E.point(bx + bw / 2, by + bh / 2)
	editor:selection()
	return editor.entity_selected == e
end

-- press on e, run action while the button is held, then move the mouse
function E.dragthen(e, action)
	T.check(E.hover(e), "could not select %s", tostring(e and e.group))
	local sx, sy = camera:toCameraCoords(editor.mouse.x, editor.mouse.y)
	editor:mousepressed(sx, sy, 1)
	T.check(editor.dragging, "pressing on %s did not start a drag", e.group)
	action()
	local isdown = love.mouse.isDown
	love.mouse.isDown = function() return true end
	local ok, err = pcall(function() editor:mousemoved(sx + 30, sy + 30, 30, 30) end)
	love.mouse.isDown = isdown
	editor.dragging = false
	return ok, err
end

-- click (press and release without moving) on entity e; returns how many
-- entities list gained
function E.clickon(e, list)
	T.check(E.hover(e), "could not select %s (selected %s)", tostring(e and e.group), tostring(editor.selectedlist))
	local before = #world.entities[list]
	local sx, sy = camera:toCameraCoords(editor.mouse.x, editor.mouse.y)
	editor:mousepressed(sx, sy, 1)
	editor:mousereleased(sx, sy, 1)
	editor.dragging = false
	return #world.entities[list] - before
end

-- drag from world x1, y1 to x2, y2 with the chosen type; returns the
-- entity placed in list, if any
function E.dragplace(list, x1, y1, x2, y2)
	editor:clearsel()
	local before = #world.entities[list]
	editor.mouse.pressed.x, editor.mouse.pressed.y = x1, y1
	local sx, sy = camera:toCameraCoords(x2, y2)
	editor:mousereleased(sx, sy, 1)
	if #world.entities[list] > before then return world.entities[list][#world.entities[list]] end
end

-- every entity in the map, counted
function E.count()
	local n = 0
	for _, list in pairs(world.entities) do n = n + #list end
	return n
end


-- the game pauses when its window loses focus (love.focus); a test must
-- not depend on which window has focus, so ignore it (T.focus is the
-- game's own, for tests of it)
T.focus = love.focus
function love.focus() end


-- simulated keyboard: keys held here read as down to the game, and no
-- others, so keys held on the real keyboard can't change results
local held = {}
love.keyboard.isDown = function(...)
	for _, k in ipairs({...}) do
		if held[k] then return true end
	end
	return false
end
function T.hold(key) held[key] = true end
function T.releaseall() held = {} end

-- the real mouse buttons read as up (tests stand in for them themselves)
love.mouse.isDown = function() return false end

-- the real keyboard's and gamepads' events go nowhere (tests call the
-- handlers, eg; love.keypressed, themselves); a gamepad plugged in isn't
-- used either (on the first update, as love.load finds them)
for _, name in ipairs({ "keypressed", "keyreleased", "textinput", "textedited",
	"gamepadpressed", "gamepadreleased", "gamepadaxis", "joystickpressed",
	"joystickreleased", "joystickaxis", "joystickhat", "joystickadded", "joystickremoved" }) do
	love.handlers[name] = function() end
end


-- drive the queued jobs from the real game loop
local game_update, game_draw = love.update, love.draw
local job

local function nextjob()
	if job and job.finish then T.try(job.label .. " finish", job.finish, job) end
	for _, e in ipairs(expected) do
		T.fail("%s: no dialog saying '%s'", job and job.label or "?", e.text)
	end
	expected = {}
	T.releaseall()

	job = table.remove(T.jobs, 1)
	if not job then
		T.log("DONE %s fails=%d known=%d", T.fails == 0 and "PASS" or "FAIL", T.fails, T.known)
		love.event.quit(T.fails == 0 and 0 or 1)
		return
	end

	job.frame, job.t = 0, 0
	if job.setup and not T.try(job.label .. " setup", job.setup, job) then
		job.finish = nil
		return nextjob()
	end
end


function love.update(dt)
	if not T.started then
		T.started = true
		love.audio.setVolume(0) -- after sound:init, which sets the volume
		love.math.setRandomSeed(1) -- the same "random" values on every run
		-- ignore the real mouse: tests call the mouse handlers themselves
		-- (the game's, as T.mouse has them), and a pointer moving over the
		-- window must not change results
		T.mouse = { moved = love.mousemoved, pressed = love.mousepressed,
			released = love.mousereleased, wheel = love.wheelmoved }
		love.mousemoved, love.mousepressed, love.mousereleased, love.wheelmoved = nil, nil, nil, nil
		joystick.pads, joystick.active = {}, false
		nextjob()
	elseif job and job.done then
		nextjob()
	end
	if not job then return end

	local step = job.dt and job.dt() or 1/60
	job.frame = job.frame + 1
	job.t = job.t + step

	if not T.try(job.label .. " update", game_update, step)
	or (job.each and not T.try(job.label .. " each", job.each, job)) then
		job.finish = nil
		return nextjob()
	end

	-- finish on the next update, so this frame is still drawn
	if (job.frames and job.frame >= job.frames)
	or (job.seconds and job.t >= job.seconds)
	or not (job.frames or job.seconds) then
		job.done = true
	end
end


--[[
	filling pixels is nearly all of a test's time, drawn in software, and
	few frames are looked at: on the others only one pixel of the screen is
	filled. The game's drawing all still runs, and what it draws to a
	canvas is whole. T.pixels(), before a frame is drawn (eg; in "each"),
	has that frame drawn whole, for a screenshot; SHOW=1 draws them all
--]]
local clipping, whole = false, false
local setscissor, setcanvas = love.graphics.setScissor, love.graphics.setCanvas

function T.pixels() whole = true end

local function clip() setscissor(0, 0, 1, 1) end

function love.graphics.setScissor(...)
	if clipping and not love.graphics.getCanvas() then return clip() end
	return setscissor(...)
end

function love.graphics.setCanvas(...)
	setcanvas(...)
	if clipping then
		if love.graphics.getCanvas() then setscissor() else clip() end
	end
end


function love.draw()
	clipping = not (whole or os.getenv("SHOW"))
	whole = false
	if clipping then clip() end
	local ok = not job or T.try(job.label .. " draw", game_draw)
	if clipping then
		clipping = false
		setscissor()
	end
	if not ok then
		job.finish = nil
		nextjob()
	end
end

